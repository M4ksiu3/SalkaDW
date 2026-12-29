@echo off
rem SalaSzkolen - pobranie i uruchomienie instalacji (Windows, wiersz polecen cmd)
rem Uzycie: cmd jako administrator, potem jedno polecenie:
rem   curl -fsSLo "%TEMP%\sala.cmd" ADRES/start.cmd && "%TEMP%\sala.cmd"
rem Pobiera curl.exe i rozpakowuje tar.exe (sa w Windows 10 1803+ i 11), bez PowerShella.
rem Ten plik celowo nie ma polskich znakow.
setlocal

set "ADRES_PACZKI=https://raw.githubusercontent.com/M4ksiu3/SalkaDW/main/dist/SalaSzkolen.zip"
set "REPO=M4ksiu3/SalkaDW"
set "FOLDER=%ProgramData%\SalaSzkolen-pobrane"

net session >nul 2>&1
if errorlevel 1 (
    echo.
    echo Uruchom wiersz polecen JAKO ADMINISTRATOR:
    echo   Start, wpisz cmd, prawy przycisk na "Wiersz polecenia" ^> Uruchom jako administrator
    echo i wklej polecenie jeszcze raz.
    exit /b 1
)

rem Najnowsza wersja z GitHuba - pobieramy paczke spod adresu przypietego do commita,
rem zeby zadna pamiec podreczna nie podala starej paczki.
if not "%REPO%"=="" (
    for /f "usebackq delims=" %%s in (`curl -fsSL -H "Accept: application/vnd.github.sha" "https://api.github.com/repos/%REPO%/commits/main"`) do set "SHA=%%s"
)
if defined SHA (
    set "ADRES_PACZKI=https://raw.githubusercontent.com/%REPO%/%SHA%/dist/SalaSzkolen.zip"
    echo Wersja paczki: %SHA:~0,7%
)

echo Pobieram paczke: %ADRES_PACZKI%
if exist "%FOLDER%" rmdir /s /q "%FOLDER%"
mkdir "%FOLDER%"
curl -fL --retry 3 -o "%FOLDER%\paczka.zip" "%ADRES_PACZKI%"
if errorlevel 1 (
    echo BLAD pobierania paczki.
    exit /b 1
)
rem Suma kontrolna: uszkodzonej albo niepelnej paczki nie instalujemy
curl -fsSL --retry 3 -o "%FOLDER%\paczka.sha256" "%ADRES_PACZKI%.sha256"
if errorlevel 1 (
    echo BLAD pobierania sumy kontrolnej.
    exit /b 1
)
set "MA_BYC="
set "JEST="
for /f "usebackq tokens=1" %%h in ("%FOLDER%\paczka.sha256") do if not defined MA_BYC set "MA_BYC=%%h"
for /f "skip=1 delims=" %%h in ('certutil -hashfile "%FOLDER%\paczka.zip" SHA256') do if not defined JEST set "JEST=%%h"
if not defined MA_BYC goto zla_suma
if not defined JEST goto zla_suma
rem starsze Windows wypisuja sume ze spacjami
set "JEST=%JEST: =%"
if /i not "%JEST%"=="%MA_BYC%" goto zla_suma
echo Suma kontrolna paczki: OK

tar -xf "%FOLDER%\paczka.zip" -C "%FOLDER%"
if errorlevel 1 (
    echo BLAD rozpakowania paczki.
    exit /b 1
)
if not exist "%FOLDER%\SalaSzkolen\instaluj.cmd" (
    echo W paczce nie ma SalaSzkolen\instaluj.cmd
    exit /b 1
)

call "%FOLDER%\SalaSzkolen\instaluj.cmd"
exit /b %errorlevel%

:zla_suma
echo Suma SHA-256 paczki sie nie zgadza - paczka jest uszkodzona. Nic nie zainstalowano.
echo Sprobuj ponownie za kilka minut.
exit /b 1
