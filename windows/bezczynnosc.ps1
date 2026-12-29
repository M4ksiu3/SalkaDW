# =====================================================================
#  SalaSzkolen - POMIAR BEZCZYNNOŚCI (Windows)
#  Uruchamia go co 5 minut zadanie "SalaSzkolen - pomiar bezczynnosci" na koncie
#  zalogowanego użytkownika (tylko ono wie, kiedy ostatnio ruszono myszą).
#  Po BezczynnoscMinut minutach uruchamia zadanie SYSTEM: aktualizacje, potem wyłączenie.
#  Dopóki nikt nie rusza myszą, trzyma blokadę (mutex); jej brak = ktoś wrócił, nie wyłączać.
# =====================================================================
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'ustawienia.ps1')
$Limit = [int]$Ustawienia.BezczynnoscMinut * 60
if ($Limit -le 0 -or $Ustawienia.KontaPominiete -contains $env:USERNAME) { exit 0 }

Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace SalaSzkolen {
  public static class Bezczynnosc {
    [StructLayout(LayoutKind.Sequential)] struct LastInput { public uint Size; public uint Time; }
    [DllImport("user32.dll")] static extern bool GetLastInputInfo(ref LastInput info);
    [DllImport("kernel32.dll")] static extern uint WTSGetActiveConsoleSessionId();
    public static uint Sekundy() {
      LastInput i = new LastInput(); i.Size = 8;
      if (!GetLastInputInfo(ref i)) return 0;
      return unchecked((uint)Environment.TickCount - i.Time) / 1000;
    }
    public static bool PrzyKomputerze(int sesja) { return WTSGetActiveConsoleSessionId() == (uint)sesja; }
  }
}
'@
# Konto w tle (przełączony użytkownik) nie może wyłączyć komputera osobie, która pracuje
if (-not [SalaSzkolen.Bezczynnosc]::PrzyKomputerze((Get-Process -Id $PID).SessionId)) { exit 0 }
if ([SalaSzkolen.Bezczynnosc]::Sekundy() -lt $Limit) { exit 0 }

$Zadanie = 'SalaSzkolen - wylaczanie po bezczynnosci'
$Blokada = New-Object Threading.Mutex($false, 'Global\SalaSzkolenBezczynny')
$Poprzednio = [SalaSzkolen.Bezczynnosc]::Sekundy()
$ErrorActionPreference = 'Continue'
& schtasks.exe /run /tn $Zadanie 2>$null | Out-Null
$Nieaktywne = 0
while ($Nieaktywne -lt 10) {              # 10 minut po zakończeniu zadania: nie wyłączyło komputera
    for ($i = 0; $i -lt 30; $i++) {
        Start-Sleep -Seconds 2
        $teraz = [SalaSzkolen.Bezczynnosc]::Sekundy()
        if ($teraz -lt $Poprzednio) {     # ktoś ruszył myszą albo nacisnął klawisz
            $Blokada.Dispose()
            & shutdown.exe /a 2>$null
            exit 0
        }
        $Poprzednio = $teraz
    }
    $stan = (Get-ScheduledTask -TaskName $Zadanie -ErrorAction SilentlyContinue).State
    if ("$stan" -eq 'Running') { $Nieaktywne = 0 } else { $Nieaktywne++ }
}
$Blokada.Dispose()
