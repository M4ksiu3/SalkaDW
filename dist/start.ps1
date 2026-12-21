# SalaSzkolen - pobranie i uruchomienie instalacji (Windows)
# Uzycie (jedno polecenie w PowerShell):
#   irm http://ADRES/start.ps1 | iex
# Ten plik celowo nie ma polskich znakow (irm | iex psuje kodowanie).

$AdresPaczki = 'https://raw.githubusercontent.com/M4ksiu3/SalkaDW/main/dist/SalaSzkolen.zip'

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

$tmp = Join-Path $env:TEMP ('SalaSzkolen-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Path $tmp | Out-Null
$zip = Join-Path $tmp 'paczka.zip'

Write-Host "Pobieram paczke: $AdresPaczki" -ForegroundColor Cyan
Invoke-WebRequest -Uri $AdresPaczki -OutFile $zip -UseBasicParsing
Expand-Archive -LiteralPath $zip -DestinationPath $tmp -Force

$skrypt = Join-Path $tmp 'SalaSzkolen\windows\instaluj.ps1'
if (-not (Test-Path $skrypt)) { throw "W paczce nie ma $skrypt" }

Write-Host 'Uruchamiam instalacje jako administrator (potwierdz okno UAC)...' -ForegroundColor Cyan
Start-Process powershell.exe -Verb RunAs `
     -ArgumentList "-NoProfile -ExecutionPolicy Bypass -NoExit -File `"$skrypt`""
