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

# GitHub (i serwery posredniczace) trzymaja pliki spod .../main/... w pamieci podrecznej
# przez kilka minut. Pobieramy wiec paczke spod adresu przypietego do najnowszego commita.
if ($AdresPaczki -match '^https://raw\.githubusercontent\.com/([^/]+)/([^/]+)/main/(.+)$') {
    try {
        $commit = Invoke-RestMethod -Uri "https://api.github.com/repos/$($Matches[1])/$($Matches[2])/commits/main" `
                  -UserAgent 'SalaSzkolen' -Headers @{ 'Cache-Control' = 'no-cache' } -UseBasicParsing
        $AdresPaczki = "https://raw.githubusercontent.com/$($Matches[1])/$($Matches[2])/$($commit.sha)/$($Matches[3])"
        Write-Host "Wersja paczki: $($commit.sha.Substring(0, 7))" -ForegroundColor Cyan
    } catch {
        Write-Host 'Nie udalo sie ustalic najnowszej wersji - pobieram z galezi main.' -ForegroundColor Yellow
    }
}

Write-Host "Pobieram paczke: $AdresPaczki" -ForegroundColor Cyan
Invoke-WebRequest -Uri $AdresPaczki -OutFile $zip -UseBasicParsing -Headers @{ 'Cache-Control' = 'no-cache' }
Expand-Archive -LiteralPath $zip -DestinationPath $tmp -Force

# instaluj.cmd kopiuje pliki przez robocopy (nie PowerShell) i uruchamia instalacje;
# na koncu czeka na klawisz, wiec wynik zostaje na ekranie.
$skrypt = Join-Path $tmp 'SalaSzkolen\instaluj.cmd'
if (-not (Test-Path $skrypt)) { throw "W paczce nie ma $skrypt" }

Write-Host 'Uruchamiam instalacje jako administrator (potwierdz okno UAC)...' -ForegroundColor Cyan
Start-Process -FilePath $skrypt -Verb RunAs
