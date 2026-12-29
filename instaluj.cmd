@echo off
rem SalaSzkolen - instalacja z pendrive, udzialu sieciowego albo pobranej paczki.
rem Kliknij dwukrotnie. Parametry (-Aktualizuj, -Odinstaluj) tylko z wiersza polecen jako administrator.
rem Pliki kopiuje robocopy (nie PowerShell) - niektore antywirusy blokuja PowerShellowi zapis skryptow.
rem SALA_BEZ_PAUZY=1 (ustawia automatyczna aktualizacja) - bez czekania na klawisz na koncu.
setlocal
title Sala szkoleniowa MADKOM
net session >nul 2>&1
if %errorlevel% neq 0 (
    powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)

set "PACZKA=%~dp0"
set "CEL=%ProgramFiles%\SalaSzkolen"

if /i "%~1"=="-Odinstaluj" (
    powershell -NoProfile -ExecutionPolicy Bypass -File "%PACZKA%windows\instaluj.ps1" -Odinstaluj
    if not defined SALA_BEZ_PAUZY pause
    exit /b
)

if not exist "%PACZKA%wzorzec\Pliki testowe\" (
    echo Nie widze folderu "%PACZKA%wzorzec\Pliki testowe" - uruchamiasz z pelnej paczki?
    if not defined SALA_BEZ_PAUZY pause
    exit /b 1
)

echo Kopiuje pliki do %CEL%
set "BLAD="
robocopy "%PACZKA%windows" "%CEL%" instaluj.ps1 sprzatanie.ps1 ustawienia.ps1 bezczynnosc.ps1 klawiatura.ps1 /R:2 /W:2 /NJH /NJS /NP /NDL >nul
if errorlevel 8 set "BLAD=skrypty"
robocopy "%PACZKA%wzorzec" "%CEL%\wzorzec" /MIR /R:2 /W:2 /NJH /NJS /NP /NDL >nul
if errorlevel 8 set "BLAD=%BLAD% wzorzec"
robocopy "%PACZKA%aplikacje" "%CEL%\aplikacje" *.msi /MIR /R:2 /W:2 /NJH /NJS /NP /NDL >nul
if errorlevel 8 set "BLAD=%BLAD% aplikacje"
if exist "%PACZKA%wersja.txt" copy /y "%PACZKA%wersja.txt" "%CEL%\wersja.txt" >nul
if defined BLAD (
    echo.
    echo NIE MOGE SKOPIOWAC PLIKOW DO %CEL% ^(%BLAD%^)
    echo Szczegoly ponizej. Zrob zdjecie tego okna.
    robocopy "%PACZKA%windows" "%CEL%" instaluj.ps1 /R:0 /W:0 /NJH /NP
    if not defined SALA_BEZ_PAUZY pause
    exit /b 1
)

powershell -NoProfile -ExecutionPolicy Bypass -File "%CEL%\instaluj.ps1" -PoKopiowaniu %*
set "KOD=%errorlevel%"
if not defined SALA_BEZ_PAUZY pause
exit /b %KOD%
