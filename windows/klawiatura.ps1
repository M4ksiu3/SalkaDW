# =====================================================================
#  SalaSzkolen - KLAWIATURA (Windows): dokładnie jeden układ, domyślnie Polski (programisty), QWERTY
#  Wczytują go sprzatanie.ps1 (przy logowaniu) i instaluj.ps1 (od razu po aktualizacji).
#
#  0415:00000415 = Polski (programisty), QWERTY
#  0415:00010415 = Polski (214), QWERTZ - tego nie chcemy
#  Windows pamięta układ w kilku miejscach, a wystarczy jedno stare, żeby QWERTZ wrócił:
#  lista języków, domyślna metoda wprowadzania, Preload i Substitutes w rejestrze.
# =====================================================================
function Uklad-W-Rejestrze([string]$korzen, [string]$uklad) {   # $korzen = HKCU: albo Registry::HKEY_USERS\...
    # Zwraca $true, gdy trzeba było coś poprawić
    $jezyk, $klid = $uklad -split ':'
    $podstawowy = "0000$jezyk"
    $preload = "$korzen\Keyboard Layout\Preload"
    $podmiany = "$korzen\Keyboard Layout\Substitutes"
    foreach ($k in $preload, $podmiany) { if (-not (Test-Path -LiteralPath $k)) { New-Item -Path $k -Force | Out-Null } }
    $zmiana = $false
    foreach ($n in (Get-Item -LiteralPath $preload).GetValueNames()) {
        if ($n -ne '1') { Remove-ItemProperty -LiteralPath $preload -Name $n; $zmiana = $true }
    }
    if ((Get-Item -LiteralPath $preload).GetValue('1') -ne $podstawowy) {
        Set-ItemProperty -LiteralPath $preload -Name '1' -Value $podstawowy -Type String; $zmiana = $true
    }
    # Podmiana "00000415 -> 00010415" zamienia programisty na 214, choć w Ustawieniach widać dobry język
    foreach ($n in (Get-Item -LiteralPath $podmiany).GetValueNames()) {
        if ($klid -eq $podstawowy -or $n -ne $podstawowy) { Remove-ItemProperty -LiteralPath $podmiany -Name $n; $zmiana = $true }
    }
    if ($klid -ne $podstawowy -and (Get-Item -LiteralPath $podmiany).GetValue($podstawowy) -ne $klid) {
        Set-ItemProperty -LiteralPath $podmiany -Name $podstawowy -Value $klid -Type String; $zmiana = $true
    }
    return $zmiana
}

function Ustaw-Klawiature([string]$uklad) {   # bieżące konto, działa od razu; zwraca opis do dziennika
    $klid = ($uklad -split ':')[1]
    $jezyki = Get-WinUserLanguageList
    $dobrze = $jezyki.Count -eq 1 -and $jezyki[0].LanguageTag -eq 'pl-PL' -and
              $jezyki[0].InputMethodTips.Count -eq 1 -and $jezyki[0].InputMethodTips[0] -eq $uklad
    if (-not $dobrze) {
        $nowe = New-WinUserLanguageList -Language 'pl-PL'
        $nowe[0].InputMethodTips.Clear()
        $nowe[0].InputMethodTips.Add($uklad)
        Set-WinUserLanguageList -LanguageList $nowe -Force
    }
    Set-WinDefaultInputMethodOverride -InputTip $uklad
    $rejestr = Uklad-W-Rejestrze 'HKCU:' $uklad

    if (-not ('SalaSzkolen.Klawiatura' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace SalaSzkolen {
  public static class Klawiatura {
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr LoadKeyboardLayoutW(string klid, uint flags);
    [DllImport("user32.dll")] static extern bool UnloadKeyboardLayout(IntPtr hkl);
    [DllImport("user32.dll")] static extern int GetKeyboardLayoutList(int count, [Out] IntPtr[] list);
    [DllImport("user32.dll")] static extern bool SystemParametersInfoW(uint action, uint param, ref IntPtr value, uint flags);
    [DllImport("user32.dll")] static extern bool PostMessageW(IntPtr hwnd, uint msg, IntPtr w, IntPtr l);
    // Włącza układ w otwartych programach i usuwa pozostałe układy z sesji
    public static string Wlacz(string klid) {
      IntPtr hkl = LoadKeyboardLayoutW(klid, 0x1 | 0x8);            // KLF_ACTIVATE | KLF_REORDER
      if (hkl == IntPtr.Zero) return "nie udało się włączyć układu " + klid;
      IntPtr v = hkl;
      SystemParametersInfoW(0x5A, 0, ref v, 3);                      // SPI_SETDEFAULTINPUTLANG
      PostMessageW(new IntPtr(0xFFFF), 0x50, IntPtr.Zero, hkl);      // WM_INPUTLANGCHANGEREQUEST do wszystkich okien
      IntPtr[] lista = new IntPtr[32];
      int ile = GetKeyboardLayoutList(32, lista), usuniete = 0;
      for (int i = 0; i < ile; i++) if (lista[i] != hkl && UnloadKeyboardLayout(lista[i])) usuniete++;
      return "aktywny 0x" + (hkl.ToInt64() & 0xFFFFFFFF).ToString("X8") + ", usunięte inne układy: " + usuniete;
    }
  }
}
'@
    }
    $sesja = [SalaSzkolen.Klawiatura]::Wlacz($klid)
    "Klawiatura $uklad - lista języków: $(if ($dobrze) { 'dobra' } else { 'poprawiona' }), rejestr: $(if ($rejestr) { 'poprawiony' } else { 'dobry' }), $sesja"
}
