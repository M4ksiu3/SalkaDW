@echo off
rem SalaSzkolen - instalacja z pendrive lub udzialu sieciowego.
rem Kliknij dwukrotnie. Parametry (-Aktualizuj, -Odinstaluj) tylko z wiersza polecen jako administrator.
net session >nul 2>&1
if %errorlevel% neq 0 (
    powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0windows\instaluj.ps1" %*
pause
