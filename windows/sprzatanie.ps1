# =====================================================================
#  SalaSzkolen - SPRZĄTANIE PULPITU (Windows)
#  Uruchamia się przy każdym logowaniu (folder Autostart),
#  na koncie zalogowanego użytkownika, bez uprawnień administratora.
#
#  1. Usuwa z pulpitu pliki i foldery użytkowników (dokumenty, pobrane pliki, nowe
#     foldery, skróty do dokumentów). Skróty do zainstalowanych programów zostają.
#     Usuwane pliki trafiają do kosza bezpieczeństwa C:\SalaSzkolen-kosz (tylko dla administratora).
#  2. Przywraca pliki testowe dokładnie takie jak we wzorcu.
#  3. Odtwarza skróty: Eksplorator, Firefox, Chrome, Edge.
#  4. Włącza ikony Kosz i Ten komputer.
#  5. Opróżnia Kosz (jeśli tak ustawiono).
#  6. Ustawia tapetę MADKOM (jeśli tak ustawiono).
#  7. Czyści foldery Pobrane, Dokumenty, Obrazy (lista w ustawieniach).
#  8. Kasuje ciasteczka, dane stron i zapisane hasła w Chrome, Edge i Firefox (historia zostaje).
#  9. Wyłącza wygaszacz ekranu, porady i reklamy Windows, autostart Teams i OneDrive.
# 10. Ustawia domyślną drukarkę "Microsoft Print to PDF".
# 11. Przywraca polską klawiaturę i polski format daty i liczb.
# 12. Co 7 dni czyści pliki tymczasowe konta i pamięć podręczną przeglądarek.
# 13. Czyści listy ostatnio używanych plików i niezapisane karty Notatnika.
# 14. W trybie odchudzonym wyłącza animacje, przezroczystość i zbędny autostart.
#
#  Wyłączenie: Menedżer zadań > Aplikacje autostartu > "Sprzątanie pulpitu" > Wyłącz
# =====================================================================

$ErrorActionPreference = 'Continue'
$Folder  = $PSScriptRoot
$Wzorzec = Join-Path $Folder 'wzorzec'

. (Join-Path $Folder 'ustawienia.ps1')

# --- Dziennik (w profilu użytkownika, bo zwykły użytkownik nie pisze do Program Files) ---
$FolderDziennika = Join-Path $env:LOCALAPPDATA 'SalaSzkolen'
New-Item -ItemType Directory -Force -Path $FolderDziennika | Out-Null
$Dziennik = Join-Path $FolderDziennika 'sprzatanie.log'
if ((Test-Path $Dziennik) -and (Get-Item $Dziennik).Length -gt 1MB) { Remove-Item $Dziennik -Force }
function Zapisz([string]$tekst) {
    "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')  $tekst" | Add-Content -Path $Dziennik -Encoding UTF8
}

# --- Konta pominięte ---------------------------------------------------
if ($Ustawienia.KontaPominiete -contains $env:USERNAME) {
    Zapisz "Konto $env:USERNAME jest na liście pominiętych - nic nie robię."
    exit 0
}

if (-not (Test-Path $Wzorzec)) {
    Zapisz "Brak folderu wzorca ($Wzorzec) - przerywam, żeby niczego nie skasować przez pomyłkę."
    exit 1
}

$Pulpit = [Environment]::GetFolderPath('Desktop')   # działa też, gdy pulpit jest w OneDrive
if (-not $Pulpit -or -not (Test-Path $Pulpit)) {
    Zapisz "Nie znaleziono pulpitu - przerywam."
    exit 1
}
Zapisz "=== Start sprzątania: użytkownik $env:USERNAME, pulpit $Pulpit"

function Utworz-Klucz([string]$klucz) {
    # New-Item -Force na istniejącym kluczu kasuje jego wartości - dlatego najpierw Test-Path
    if (-not (Test-Path -LiteralPath $klucz)) { New-Item -Path $klucz -Force | Out-Null }
}
function Usun-Element($el) {
    if ($el.PSIsContainer) {
        # .NET usuwa dowiązania (junction) bez wchodzenia do folderów, na które wskazują
        try { [IO.Directory]::Delete($el.FullName, $true) }
        catch { Remove-Item -LiteralPath $el.FullName -Recurse -Force -ErrorAction Stop }
    } else {
        Remove-Item -LiteralPath $el.FullName -Force -ErrorAction Stop
    }
}
# --- Kosz bezpieczeństwa ---------------------------------------------------
# Zamiast kasować, przenosimy do C:\SalaSzkolen-kosz\<data> <konto> <losowe>\<skąd>.
# Uczestnik może tam tylko wkładać - nie widzi zawartości. Gdy się nie da - kasujemy jak dawniej.
$KoszGlowny = Join-Path $env:SystemDrive 'SalaSzkolen-kosz'
$KoszSesji  = $null
function Do-Kosza($el, [string]$skad) {
    if ($Ustawienia.KoszBezpieczenstwa -and (Test-Path -LiteralPath $KoszGlowny)) {
        try {
            if (-not $script:KoszSesji) {
                $los = -join ((48..57) + (97..122) | Get-Random -Count 8 | ForEach-Object { [char]$_ })
                $script:KoszSesji = Join-Path $KoszGlowny "$(Get-Date -Format 'yyyy-MM-dd HH-mm-ss') $env:USERNAME $los"
            }
            $folder = Join-Path $script:KoszSesji $skad
            [void][IO.Directory]::CreateDirectory($folder)
            $cel = Join-Path $folder $el.Name
            if ($el.PSIsContainer) { [IO.Directory]::Move($el.FullName, $cel) } else { [IO.File]::Move($el.FullName, $cel) }
            return
        } catch {
            Zapisz "Kosz bezpieczeństwa niedostępny ($($_.Exception.Message)) - usuwam: $($el.FullName)"
        }
    }
    Usun-Element $el
}
function Skad([string]$sciezka) {   # np. C:\Users\x\Desktop\Pliki testowe -> Pulpit\Pliki testowe
    if ($sciezka.StartsWith($Pulpit, [StringComparison]::OrdinalIgnoreCase)) { return 'Pulpit' + $sciezka.Substring($Pulpit.Length) }
    return (Split-Path $sciezka -Leaf)
}

try {
    Add-Type -Namespace SalaSzkolen -Name Systemowe -MemberDefinition @'
[System.Runtime.InteropServices.DllImport("user32.dll", CharSet = System.Runtime.InteropServices.CharSet.Unicode)]
public static extern int SystemParametersInfo(int uAction, int uParam, string lpvParam, int fuWinIni);
[System.Runtime.InteropServices.DllImport("shell32.dll")]
public static extern void SHChangeNotify(int eventId, int flags, System.IntPtr item1, System.IntPtr item2);
'@
} catch { Zapisz "Add-Type: $($_.Exception.Message)" }

# --- Skróty, które mają być na pulpicie --------------------------------
function Znajdz-Plik([string[]]$sciezki) {
    foreach ($s in $sciezki) { if ($s -and (Test-Path $s)) { return $s } }
    return $null
}

$Skroty = [ordered]@{}
if ($Ustawienia.SkrotEksplorator) {
    $Skroty['Eksplorator plików'] = "$env:WINDIR\explorer.exe"
}
if ($Ustawienia.SkrotFirefox) {
    $Skroty['Firefox'] = Znajdz-Plik @("$env:ProgramFiles\Mozilla Firefox\firefox.exe",
                                       "${env:ProgramFiles(x86)}\Mozilla Firefox\firefox.exe")
}
if ($Ustawienia.SkrotChrome) {
    $Skroty['Google Chrome'] = Znajdz-Plik @("$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
                                             "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe",
                                             "$env:LOCALAPPDATA\Google\Chrome\Application\chrome.exe")
}
if ($Ustawienia.SkrotEdge) {
    $Skroty['Microsoft Edge'] = Znajdz-Plik @("${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe",
                                              "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe")
}

# --- Skróty do programów ---------------------------------------------------
# Skrót zostaje, jeśli prowadzi do zainstalowanego programu (.exe/.msc/.cpl poza pulpitem)
# albo do aplikacji ze Sklepu / elementu systemu (skrót bez ścieżki docelowej).
# Skróty do dokumentów, folderów i stron WWW (.url) są usuwane jak inne pliki.
$Powloka = New-Object -ComObject WScript.Shell
function Cel-Skrotu([string]$sciezka) {
    try { return $Powloka.CreateShortcut($sciezka).TargetPath } catch { return $null }
}
function Skrot-Programu($el) {
    if ($el.PSIsContainer) { return $false }
    switch ($el.Extension.ToLower()) {
        '.appref-ms' { return $true }
        '.lnk' {
            $cel = Cel-Skrotu $el.FullName
            if ([string]::IsNullOrEmpty($cel)) { return $true }
            if ($cel -notmatch '\.(exe|msc|cpl)$') { return $false }
            if ($cel.StartsWith($Pulpit, [StringComparison]::OrdinalIgnoreCase)) { return $false }
            return (Test-Path -LiteralPath $cel)
        }
    }
    return $false
}

# Programy, które mają już skrót na pulpicie publicznym (np. Chrome z instalatora) -
# nie dokładamy drugiego takiego samego skrótu na pulpicie użytkownika.
$CeleNaPublicznym = New-Object System.Collections.Generic.HashSet[string] ([StringComparer]::OrdinalIgnoreCase)
$PulpitPubliczny = [Environment]::GetFolderPath('CommonDesktopDirectory')
Get-ChildItem -LiteralPath $PulpitPubliczny -Filter '*.lnk' -Force -ErrorAction SilentlyContinue | ForEach-Object {
    $c = Cel-Skrotu $_.FullName
    if ($c) { [void]$CeleNaPublicznym.Add($c) }
}
foreach ($nazwa in @($Skroty.Keys)) {
    if ($Skroty[$nazwa] -and $CeleNaPublicznym.Contains($Skroty[$nazwa])) { $Skroty[$nazwa] = $null }
}

# --- Lista rzeczy dozwolonych na pulpicie ------------------------------
$Dozwolone = New-Object System.Collections.Generic.HashSet[string] ([StringComparer]::OrdinalIgnoreCase)
[void]$Dozwolone.Add('desktop.ini')
foreach ($nazwa in $Skroty.Keys) { if ($Skroty[$nazwa]) { [void]$Dozwolone.Add("$nazwa.lnk") } }
foreach ($nazwa in @($Ustawienia.ZachowajNaPulpicie)) { if ($nazwa) { [void]$Dozwolone.Add($nazwa) } }

$ZrodloPlikow = Join-Path $Wzorzec 'Pliki testowe'
$NazwaFolderu = $Ustawienia.FolderPlikowTestowych
if ($NazwaFolderu) {
    [void]$Dozwolone.Add($NazwaFolderu)
} else {
    Get-ChildItem -LiteralPath $ZrodloPlikow -Force | ForEach-Object { [void]$Dozwolone.Add($_.Name) }
}

# --- 1. Usuwanie plików i folderów użytkowników -----------------------
foreach ($el in Get-ChildItem -LiteralPath $Pulpit -Force -ErrorAction SilentlyContinue) {
    if ($Dozwolone.Contains($el.Name)) { continue }
    if ($Ustawienia.ZachowajSkrotyProgramow -ne $false -and (Skrot-Programu $el)) { continue }
    try {
        Do-Kosza $el 'Pulpit'
        Zapisz "Usunięto: $($el.Name)"
    } catch {
        Zapisz "NIE udało się usunąć: $($el.Name) - $($_.Exception.Message)"
    }
}

# --- 2. Przywracanie plików testowych ----------------------------------
function Plik-Taki-Sam([string]$a, [string]$b) {
    if (-not (Test-Path -LiteralPath $b)) { return $false }
    $fa = Get-Item -LiteralPath $a -Force; $fb = Get-Item -LiteralPath $b -Force
    if ($fa.Length -ne $fb.Length) { return $false }
    return (Get-FileHash -LiteralPath $a).Hash -eq (Get-FileHash -LiteralPath $b).Hash
}

function Synchronizuj([string]$zrodlo, [string]$cel, [bool]$usuwajNadmiarowe) {
    if (-not (Test-Path -LiteralPath $cel)) { New-Item -ItemType Directory -Path $cel -Force | Out-Null }
    $wzor = @{}
    foreach ($el in Get-ChildItem -LiteralPath $zrodlo -Force) {
        $wzor[$el.Name] = $true
        $docelowy = Join-Path $cel $el.Name
        if ($el.PSIsContainer) {
            if ((Test-Path -LiteralPath $docelowy) -and -not (Get-Item -LiteralPath $docelowy -Force).PSIsContainer) {
                Remove-Item -LiteralPath $docelowy -Force
            }
            Synchronizuj $el.FullName $docelowy $true
        } elseif (-not (Plik-Taki-Sam $el.FullName $docelowy)) {
            try {
                # zmieniony plik testowy (np. praca uczestnika) - do kosza bezpieczeństwa
                if (Test-Path -LiteralPath $docelowy) { Do-Kosza (Get-Item -LiteralPath $docelowy -Force) (Skad $cel) }
                Copy-Item -LiteralPath $el.FullName -Destination $docelowy -Force -ErrorAction Stop
                (Get-Item -LiteralPath $docelowy -Force).IsReadOnly = $false
                Zapisz "Przywrócono: $docelowy"
            } catch {
                Zapisz "NIE udało się przywrócić: $docelowy - $($_.Exception.Message)"
            }
        }
    }
    if ($usuwajNadmiarowe) {
        foreach ($el in Get-ChildItem -LiteralPath $cel -Force -ErrorAction SilentlyContinue) {
            if (-not $wzor.ContainsKey($el.Name)) {
                try {
                    Do-Kosza $el (Skad $cel)
                    Zapisz "Usunięto nadmiarowy: $($el.FullName)"
                } catch {
                    Zapisz "NIE udało się usunąć: $($el.FullName) - $($_.Exception.Message)"
                }
            }
        }
    }
}

if (Test-Path -LiteralPath $ZrodloPlikow) {
    if ($NazwaFolderu) {
        $CelPlikow = Join-Path $Pulpit $NazwaFolderu
        if ((Test-Path -LiteralPath $CelPlikow) -and -not (Get-Item -LiteralPath $CelPlikow -Force).PSIsContainer) {
            Remove-Item -LiteralPath $CelPlikow -Force
        }
        Synchronizuj $ZrodloPlikow $CelPlikow $true
    } else {
        Synchronizuj $ZrodloPlikow $Pulpit $false   # nadmiar na pulpicie usunął już krok 1
    }
}

# --- 3. Skróty ----------------------------------------------------------
foreach ($nazwa in $Skroty.Keys) {
    $cel = $Skroty[$nazwa]
    if (-not $cel) { continue }   # brak programu albo skrót jest już na pulpicie publicznym
    try {
        $lnk = $Powloka.CreateShortcut((Join-Path $Pulpit "$nazwa.lnk"))
        $lnk.TargetPath       = $cel
        $lnk.WorkingDirectory = Split-Path $cel
        $lnk.IconLocation     = "$cel,0"
        $lnk.Save()
    } catch {
        Zapisz "NIE udało się utworzyć skrótu $nazwa - $($_.Exception.Message)"
    }
}

# --- 4. Ikony systemowe: Kosz, Ten komputer -----------------------------
$Klucz = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\HideDesktopIcons\NewStartPanel'
Utworz-Klucz $Klucz
$Ikony = @{
    '{645FF040-5081-101B-9F08-00AA002F954E}' = -not $Ustawienia.IkonaKosz          # Kosz
    '{20D04FE0-3AEA-1069-A2D8-08002B30309D}' = -not $Ustawienia.IkonaTenKomputer   # Ten komputer
    '{59031a47-3f72-44a7-89c5-5595fe6b30ee}' = $true    # Pliki użytkownika
    '{F02C1A0D-BE21-4350-88B0-7367FC96EF3C}' = $true    # Sieć
    '{5399E694-6CE5-4D6C-8FCE-1D8870FDCBA0}' = $true    # Panel sterowania
    '{2cc5ca98-6485-489a-920e-b3e88a6ccce3}' = $true    # "Dowiedz się więcej o tym obrazie"
}
foreach ($guid in $Ikony.Keys) {
    Set-ItemProperty -Path $Klucz -Name $guid -Value ([int]$Ikony[$guid]) -Type DWord
}
# Ikony na pulpicie muszą być w ogóle włączone
Set-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' -Name 'HideIcons' -Value 0 -Type DWord -ErrorAction SilentlyContinue

# --- 5. Kosz --------------------------------------------------------------
if ($Ustawienia.OproznijKosz) {
    try { Clear-RecycleBin -Force -ErrorAction Stop; Zapisz 'Kosz opróżniony.' } catch { }
}

# --- 6. Tapeta -----------------------------------------------------------
$Tapeta = Join-Path $Wzorzec 'tapeta-madkom.jpg'
if ($Ustawienia.Tapeta -ne $false -and (Test-Path -LiteralPath $Tapeta)) {
    try {
        $klucz = 'HKCU:\Control Panel\Desktop'
        Set-ItemProperty -Path $klucz -Name 'WallpaperStyle' -Value '10'   # wypełnienie
        Set-ItemProperty -Path $klucz -Name 'TileWallpaper'  -Value '0'
        # 0x14 = SPI_SETDESKWALLPAPER, 3 = zapisz w profilu i powiadom
        [void][SalaSzkolen.Systemowe]::SystemParametersInfo(0x14, 0, $Tapeta, 3)
        Zapisz 'Ustawiono tapetę MADKOM.'
    } catch {
        Zapisz "NIE udało się ustawić tapety - $($_.Exception.Message)"
    }
}

# --- 7. Foldery użytkownika (Pobrane, Dokumenty, Obrazy...) ---------------
$ZnaneFoldery = @{
    'Pobrane'   = {
        $p = $null
        try { $p = (New-Object -ComObject Shell.Application).NameSpace('shell:Downloads').Self.Path } catch { }
        if (-not $p) { $p = Join-Path $env:USERPROFILE 'Downloads' }
        $p
    }
    'Dokumenty' = { [Environment]::GetFolderPath('MyDocuments') }
    'Obrazy'    = { [Environment]::GetFolderPath('MyPictures') }
    'Muzyka'    = { [Environment]::GetFolderPath('MyMusic') }
    'Wideo'     = { [Environment]::GetFolderPath('MyVideos') }
}
$Profil = $env:USERPROFILE.TrimEnd('\') + '\'
foreach ($nazwa in @($Ustawienia.CzyscFoldery)) {
    if (-not $nazwa) { continue }
    if (-not $ZnaneFoldery.ContainsKey($nazwa)) { Zapisz "CzyscFoldery: nieznana nazwa '$nazwa' - pomijam."; continue }
    $sciezka = try { & $ZnaneFoldery[$nazwa] } catch { $null }
    if (-not $sciezka -or -not (Test-Path -LiteralPath $sciezka)) { continue }
    # Bezpiecznik: tylko foldery w profilu użytkownika, nie w OneDrive (skasowałoby pliki w chmurze),
    # nie na dysku sieciowym i nie sam pulpit
    if (-not $sciezka.StartsWith($Profil, [StringComparison]::OrdinalIgnoreCase) -or $sciezka -match '\\OneDrive' -or
        $sciezka.TrimEnd('\') -ieq $Pulpit.TrimEnd('\')) {
        Zapisz "Pomijam folder $nazwa ($sciezka) - poza profilem, w OneDrive albo to pulpit."
        continue
    }
    foreach ($el in Get-ChildItem -LiteralPath $sciezka -Force -ErrorAction SilentlyContinue) {
        if ($el.Name -ieq 'desktop.ini') { continue }
        # ukryte dowiązania systemowe (np. "Moja muzyka" w Dokumentach) zostają
        if ($el.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
        try {
            Do-Kosza $el $nazwa
            Zapisz "Usunięto ($nazwa): $($el.Name)"
        } catch {
            Zapisz "NIE udało się usunąć ($nazwa): $($el.Name) - $($_.Exception.Message)"
        }
    }
}

# --- 8. Ciasteczka i zapisane hasła w przeglądarkach ----------------------------
# Ciasteczka i dane stron (zalogowania) oraz zapisane hasła. Historia i zakładki zostają.
# Działającej przeglądarki nie ruszamy - jej ciasteczka skasuje zasada przy zamknięciu.
$CoChrome = @(); $CoFirefox = @()
if ($Ustawienia.CzyscCiasteczka) {
    $CoChrome  += 'Network\Cookies', 'Network\Cookies-journal', 'Cookies', 'Cookies-journal', 'Local Storage', 'Session Storage', 'IndexedDB'
    $CoFirefox += 'cookies.sqlite', 'cookies.sqlite-wal', 'cookies.sqlite-shm', 'webappsstore.sqlite', 'webappsstore.sqlite-wal',
                  'webappsstore.sqlite-shm', 'sessionstore.jsonlz4', 'sessionstore-backups', 'storage\default'
}
if ($Ustawienia.BezZapisywaniaHasel) {
    $CoChrome  += 'Login Data', 'Login Data-journal', 'Login Data For Account', 'Login Data For Account-journal'
    $CoFirefox += 'logins.json', 'logins-backup.json'
}
$Sesja = (Get-Process -Id $PID).SessionId
function Dziala([string]$proces) {
    [bool](Get-Process -Name $proces -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $Sesja })
}
if ($CoChrome.Count -or $CoFirefox.Count) {
    function Usun-Dane([string]$przegladarka, [string]$folderProfilu, [string[]]$co) {
        $ile = 0
        foreach ($c in $co) {
            $p = Join-Path $folderProfilu $c
            if (Test-Path -LiteralPath $p) {
                try { Remove-Item -LiteralPath $p -Recurse -Force -ErrorAction Stop; $ile++ }
                catch { Zapisz "$($przegladarka): NIE udało się usunąć $p - $($_.Exception.Message)" }
            }
        }
        return $ile
    }
    $Chromowe = [ordered]@{
        'Chrome' = @("$env:LOCALAPPDATA\Google\Chrome\User Data", 'chrome')
        'Edge'   = @("$env:LOCALAPPDATA\Microsoft\Edge\User Data", 'msedge')
    }
    foreach ($przegladarka in $Chromowe.Keys) {
        $dane, $proces = $Chromowe[$przegladarka]
        if (-not (Test-Path -LiteralPath $dane)) { continue }
        if (Dziala $proces) { Zapisz "$($przegladarka) działa - ciasteczek i haseł nie ruszam."; continue }
        $ile = 0
        Get-ChildItem -LiteralPath $dane -Directory -Force -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -eq 'Default' -or $_.Name -like 'Profile *' } |
            ForEach-Object { $ile += Usun-Dane $przegladarka $_.FullName $CoChrome }
        if ($ile) { Zapisz "$($przegladarka): usunięto ciasteczka / zapisane hasła ($ile)." }
    }
    $ProfileFirefox = Join-Path $env:APPDATA 'Mozilla\Firefox\Profiles'
    if ($CoFirefox.Count -and (Test-Path -LiteralPath $ProfileFirefox)) {
        if (Dziala 'firefox') { Zapisz 'Firefox działa - ciasteczek i haseł nie ruszam.' }
        else {
            $ile = 0
            Get-ChildItem -LiteralPath $ProfileFirefox -Directory -Force -ErrorAction SilentlyContinue |
                ForEach-Object { $ile += Usun-Dane 'Firefox' $_.FullName $CoFirefox }
            if ($ile) { Zapisz "Firefox: usunięto ciasteczka / zapisane hasła ($ile)." }
        }
    }
}

# --- 9. Wygaszacz, porady i reklamy Windows, autostart Teams i OneDrive ------
if ($Ustawienia.BezUsypiania) {
    Set-ItemProperty -Path 'HKCU:\Control Panel\Desktop' -Name 'ScreenSaveActive' -Value '0' -ErrorAction SilentlyContinue
    try { [void][SalaSzkolen.Systemowe]::SystemParametersInfo(0x11, 0, $null, 3) } catch { }   # SPI_SETSCREENSAVEACTIVE = wyłączony
}
$Autostart = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
if ($Ustawienia.BezRozpraszaczy) {
    try {
        $Cdm = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
        Utworz-Klucz $Cdm
        foreach ($n in 'SubscribedContent-338389Enabled',   # porady i sugestie
                       'SubscribedContent-310093Enabled',   # "co nowego" po aktualizacji
                       'SubscribedContent-338388Enabled',   # sugestie w menu Start
                       'SubscribedContent-338393Enabled', 'SubscribedContent-353694Enabled',
                       'SubscribedContent-353696Enabled',   # sugestie w Ustawieniach
                       'SystemPaneSuggestionsEnabled', 'SoftLandingEnabled', 'SilentInstalledAppsEnabled') {
            Set-ItemProperty -LiteralPath $Cdm -Name $n -Value 0 -Type DWord
        }
        $Upe = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement'
        Utworz-Klucz $Upe
        Set-ItemProperty -LiteralPath $Upe -Name 'ScoobeSystemSettingEnabled' -Value 0 -Type DWord   # "Dokończ konfigurowanie urządzenia"
        Set-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' -Name 'ShowCopilotButton' -Value 0 -Type DWord
        # Teams: stary (wpis w Autostarcie) i nowy (zadanie startowe aplikacji ze Sklepu)
        foreach ($n in 'com.squirrel.Teams.Teams', 'Teams') { Remove-ItemProperty -LiteralPath $Autostart -Name $n -ErrorAction SilentlyContinue }
        $Aplikacje = 'HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppModel\SystemAppData'
        Get-ChildItem -LiteralPath $Aplikacje -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -like '*Teams*' } |
            ForEach-Object { Get-ChildItem -LiteralPath $_.PSPath -ErrorAction SilentlyContinue } |
            Where-Object { $_.PSChildName -like '*Startup*' } |
            ForEach-Object { Set-ItemProperty -LiteralPath $_.PSPath -Name 'State' -Value 1 -Type DWord }   # 1 = wyłączone
    } catch { Zapisz "Wyłączanie porad i autostartu: $($_.Exception.Message)" }
}
if ($Ustawienia.WylaczOneDrive) {
    Remove-ItemProperty -LiteralPath $Autostart -Name 'OneDrive' -ErrorAction SilentlyContinue
}

# --- 10. Domyślna drukarka: Microsoft Print to PDF ---------------------------
if ($Ustawienia.DrukarkaPdf) {
    try {
        # Windows nie zmienia już sam domyślnej drukarki ("ostatnio używana")
        Set-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Windows' -Name 'LegacyDefaultPrinterMode' -Value 1 -Type DWord
        $Drukarka = Get-CimInstance -ClassName Win32_Printer -ErrorAction Stop |
            Where-Object { $_.Name -eq 'Microsoft Print to PDF' -or $_.DriverName -like 'Microsoft Print To PDF*' } | Select-Object -First 1
        if (-not $Drukarka) { Zapisz 'Brak drukarki Microsoft Print to PDF.' }
        elseif (-not $Drukarka.Default) {
            Invoke-CimMethod -InputObject $Drukarka -MethodName SetDefaultPrinter -ErrorAction Stop | Out-Null
            Zapisz "Domyślna drukarka: $($Drukarka.Name)"
        }
    } catch { Zapisz "Drukarka PDF: $($_.Exception.Message)" }
}

# --- 11. Ustawienia regionalne: polska klawiatura, format daty i liczb ---------
if ($Ustawienia.UstawieniaRegionalne) {
    try {
        if ((Get-Culture).Name -ne 'pl-PL') { Set-Culture -CultureInfo 'pl-PL'; Zapisz 'Format daty i liczb: polski.' }
        if ((Get-WinHomeLocation).GeoId -ne 191) { Set-WinHomeLocation -GeoId 191 }   # 191 = Polska
        # Tylko jedna klawiatura: Polski (programisty). Znika przełączanie Alt+Shift
        # na angielską albo na "Polski (214)" z literami w innych miejscach.
        $Uklad = if ($Ustawienia.UkladKlawiatury) { $Ustawienia.UkladKlawiatury } else { '0415:00000415' }
        $Jezyki = Get-WinUserLanguageList
        $Dobrze = $Jezyki.Count -eq 1 -and $Jezyki[0].LanguageTag -eq 'pl-PL' -and
                  $Jezyki[0].InputMethodTips.Count -eq 1 -and $Jezyki[0].InputMethodTips[0] -eq $Uklad
        if (-not $Dobrze) {
            $Nowe = New-WinUserLanguageList -Language 'pl-PL'
            $Nowe[0].InputMethodTips.Clear()
            $Nowe[0].InputMethodTips.Add($Uklad)
            Set-WinUserLanguageList -LanguageList $Nowe -Force
            Zapisz "Klawiatura: tylko polska ($Uklad)."
        }
    } catch { Zapisz "Ustawienia regionalne: $($_.Exception.Message)" }
}

# --- 12. Raz na kilka dni: pliki tymczasowe i pamięć podręczna przeglądarek -----
# Historia, zakładki i ustawienia przeglądarek zostają - znika tylko pamięć podręczna stron.
if ([int]$Ustawienia.CzyszczenieCoDni -gt 0) {
    $Znacznik = Join-Path $FolderDziennika 'ostatnie-czyszczenie.txt'
    $Ostatnio = [datetime]::MinValue
    try { $Ostatnio = [datetime]::ParseExact((Get-Content -LiteralPath $Znacznik -TotalCount 1), 'yyyy-MM-dd', $null) } catch { }
    if ((Get-Date).Date -ge $Ostatnio.AddDays([int]$Ustawienia.CzyszczenieCoDni)) {
        $Zwolniono = 0
        function Wyczysc([string]$sciezka, [switch]$TylkoZawartosc) {
            if (-not (Test-Path -LiteralPath $sciezka)) { return }
            $elementy = if ($TylkoZawartosc) { Get-ChildItem -LiteralPath $sciezka -Force -ErrorAction SilentlyContinue }
                        else { Get-Item -LiteralPath $sciezka -Force -ErrorAction SilentlyContinue }
            foreach ($el in $elementy) {
                $rozmiar = if ($el.PSIsContainer) {
                    (Get-ChildItem -LiteralPath $el.FullName -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
                } else { $el.Length }
                try { Usun-Element $el; $script:Zwolniono += [long]$rozmiar } catch { }   # w użyciu - następnym razem
            }
        }
        Wyczysc $env:TEMP -TylkoZawartosc
        foreach ($p in @(@("$env:LOCALAPPDATA\Google\Chrome\User Data", 'chrome'), @("$env:LOCALAPPDATA\Microsoft\Edge\User Data", 'msedge'))) {
            $dane, $proces = $p
            if (-not (Test-Path -LiteralPath $dane) -or (Dziala $proces)) { continue }
            Get-ChildItem -LiteralPath $dane -Directory -Force -ErrorAction SilentlyContinue |
                Where-Object { $_.Name -eq 'Default' -or $_.Name -like 'Profile *' } | ForEach-Object {
                    foreach ($c in 'Cache', 'Code Cache', 'GPUCache', 'Service Worker\CacheStorage', 'Service Worker\ScriptCache') {
                        Wyczysc (Join-Path $_.FullName $c)
                    }
                }
        }
        $CacheFirefox = Join-Path $env:LOCALAPPDATA 'Mozilla\Firefox\Profiles'
        if ((Test-Path -LiteralPath $CacheFirefox) -and -not (Dziala 'firefox')) {
            Get-ChildItem -LiteralPath $CacheFirefox -Directory -Force -ErrorAction SilentlyContinue |
                ForEach-Object { Wyczysc (Join-Path $_.FullName 'cache2'); Wyczysc (Join-Path $_.FullName 'startupCache') }
        }
        Set-Content -LiteralPath $Znacznik -Value (Get-Date -Format 'yyyy-MM-dd')
        Zapisz "Czyszczenie plików tymczasowych i pamięci przeglądarek: zwolniono $([math]::Round($Zwolniono / 1MB)) MB."
    }
}

# --- 13. Ślady po poprzednim uczestniku: ostatnio używane pliki ------------------
if ($Ustawienia.CzyscOstatnioUzywane) {
    try {
        # Windows: Ostatnie pliki, Szybki dostęp i listy skoków na pasku zadań
        $Ostatnie = [Environment]::GetFolderPath('Recent')
        foreach ($p in $Ostatnie, (Join-Path $Ostatnie 'AutomaticDestinations'), (Join-Path $Ostatnie 'CustomDestinations'),
                       (Join-Path $env:APPDATA 'Microsoft\Office\Recent')) {
            Get-ChildItem -LiteralPath $p -File -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -ne 'desktop.ini' } |
                Remove-Item -Force -ErrorAction SilentlyContinue
        }
        # Eksplorator: Win+R, wpisane ścieżki, wyszukiwania, ostatnie dokumenty, okna Otwórz/Zapisz
        $Eksplorator = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer'
        foreach ($k in 'RunMRU', 'TypedPaths', 'WordWheelQuery', 'RecentDocs', 'ComDlg32\OpenSavePidlMRU',
                       'ComDlg32\LastVisitedPidlMRU', 'ComDlg32\CIDSizeMRU') {
            Remove-Item -LiteralPath (Join-Path $Eksplorator $k) -Recurse -Force -ErrorAction SilentlyContinue
        }
        foreach ($k in 'Paint\Recent File List', 'Wordpad\Recent File List') {
            Remove-Item -LiteralPath "HKCU:\Software\Microsoft\Windows\CurrentVersion\Applets\$k" -Recurse -Force -ErrorAction SilentlyContinue
        }
        # Microsoft Office: listy ostatnich plików i miejsc (wszystkie wersje i programy)
        if (Test-Path -LiteralPath 'HKCU:\Software\Microsoft\Office') {
            @(Get-ChildItem -LiteralPath 'HKCU:\Software\Microsoft\Office' -Recurse -ErrorAction SilentlyContinue |
                Where-Object { $_.PSChildName -in 'File MRU', 'Place MRU' }) |
                ForEach-Object { Remove-Item -LiteralPath $_.PSPath -Recurse -Force -ErrorAction SilentlyContinue }
        }
        # Adobe Acrobat / Reader
        foreach ($k in 'Adobe Acrobat', 'Acrobat Reader') {
            foreach ($l in 'cRecentFiles', 'cRecentFolders') {
                Remove-Item -LiteralPath "HKCU:\Software\Adobe\$k\DC\AVGeneral\$l" -Recurse -Force -ErrorAction SilentlyContinue
            }
        }
        # LibreOffice i OpenOffice: lista ostatnich dokumentów (z miniaturami) w registrymodifications.xcu
        if (-not (Dziala 'soffice.bin')) {
            foreach ($xcu in "$env:APPDATA\LibreOffice\4\user\registrymodifications.xcu",
                             "$env:APPDATA\OpenOffice\4\user\registrymodifications.xcu") {
                if (-not (Test-Path -LiteralPath $xcu)) { continue }
                $linie = [IO.File]::ReadAllLines($xcu)
                $nowe = @($linie | Where-Object { $_ -notmatch 'org\.openoffice\.Office\.Histories/Histories|org\.openoffice\.Office\.Common/History/(PickList|HistoryList)' })
                if ($nowe.Count -lt $linie.Count) {
                    [IO.File]::WriteAllLines($xcu, $nowe, (New-Object Text.UTF8Encoding($false)))
                    Zapisz "Wyczyszczono ostatnie dokumenty: $xcu"
                }
            }
        }
        # Notatnik w Windows 11 pamięta otwarte karty, także niezapisane
        $Notatnik = Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.WindowsNotepad_8wekyb3d8bbwe\LocalState'
        if ((Test-Path -LiteralPath $Notatnik) -and -not (Dziala 'Notepad')) {
            foreach ($p in 'TabState', 'WindowState') {
                Get-ChildItem -LiteralPath (Join-Path $Notatnik $p) -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
            }
        }
        Zapisz 'Wyczyszczono listy ostatnio używanych plików.'
    } catch { Zapisz "Ostatnio używane: $($_.Exception.Message)" }
}

# --- 14. Tryb odchudzony: bez animacji, przezroczystości i zbędnego autostartu ----
# Znacznik tryb-odchudzony.txt tworzy instaluj.ps1. Gdy zniknie, efekty wracają.
$MojZnacznik = Join-Path $FolderDziennika 'tryb-odchudzony.txt'
$Lekko = Test-Path -LiteralPath (Join-Path $Folder 'tryb-odchudzony.txt')
if ($Lekko -or (Test-Path -LiteralPath $MojZnacznik)) {
    try {
        $Efekty = [int](-not $Lekko)
        $Explorer = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer'
        $Motyw = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
        Utworz-Klucz $Motyw
        Utworz-Klucz "$Explorer\VisualEffects"
        Set-ItemProperty -LiteralPath $Motyw -Name 'EnableTransparency' -Value $Efekty -Type DWord
        Set-ItemProperty -LiteralPath "$Explorer\Advanced" -Name 'TaskbarAnimations' -Value $Efekty -Type DWord
        Set-ItemProperty -LiteralPath "$Explorer\VisualEffects" -Name 'VisualFXSetting' -Value $(if ($Lekko) { 3 } else { 0 }) -Type DWord   # 3 = własne, 0 = wybiera Windows
        Set-ItemProperty -LiteralPath 'HKCU:\Control Panel\Desktop\WindowMetrics' -Name 'MinAnimate' -Value "$Efekty" -Type String
        if ($Lekko) {
            [void][SalaSzkolen.Systemowe]::SystemParametersInfo(0x1043, 0, $null, 3)   # SPI_SETCLIENTAREAANIMATION = wyłączone
            $klucz = Get-Item -LiteralPath $Autostart -ErrorAction SilentlyContinue
            foreach ($n in $(if ($klucz) { $klucz.GetValueNames() })) {
                if (-not ($Ustawienia.OdchudzonyAutostart | Where-Object { $n -like $_ })) { continue }
                Utworz-Klucz "$Explorer\StartupApproved\Run"
                Set-ItemProperty -LiteralPath "$Explorer\StartupApproved\Run" -Name $n -Value ([byte[]](3,0,0,0,0,0,0,0,0,0,0,0)) -Type Binary
                Zapisz "Autostart: wyłączono $n"
            }
            Set-Content -LiteralPath $MojZnacznik -Value '1'
        } else {
            Remove-Item -LiteralPath $MojZnacznik -Force -ErrorAction SilentlyContinue
        }
        Zapisz "Animacje i przezroczystość: $(if ($Lekko) { 'wyłączone (tryb odchudzony)' } else { 'przywrócone' })."
    } catch { Zapisz "Tryb odchudzony: $($_.Exception.Message)" }
}

# --- Odświeżenie pulpitu -------------------------------------------------
try { [SalaSzkolen.Systemowe]::SHChangeNotify(0x08000000, 0x1000, [IntPtr]::Zero, [IntPtr]::Zero) } catch { }

Zapisz '=== Koniec sprzątania.'

# --- Skrót "Aktualizuj salę" w prawym górnym rogu -----------------------------
# Na samym końcu: gdyby Windows odmówił przesunięcia ikony, reszta sprzątania jest już zrobiona.
if ($Ustawienia.SkrotAktualizacji) {
    try {
        Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using System.Text;
namespace SalaSzkolen {
  [StructLayout(LayoutKind.Sequential)] public struct Punkt { public int X; public int Y; }

  [ComImport, Guid("85CB6900-4D95-11CF-960C-0080C7F4EE85"), InterfaceType(ComInterfaceType.InterfaceIsDual)]
  interface IShellWindows {
    int Count { get; }
    [return: MarshalAs(UnmanagedType.IDispatch)] object Item(object index);
    [return: MarshalAs(UnmanagedType.IUnknown)] object _NewEnum();
    int Register([MarshalAs(UnmanagedType.IDispatch)] object pid, int hwnd, int swClass);
    int RegisterPending(int threadId, ref object loc, ref object root, int swClass);
    void Revoke(int cookie);
    void OnNavigate(int cookie, ref object loc);
    void OnActivated(int cookie, bool active);
    [return: MarshalAs(UnmanagedType.IDispatch)]
    object FindWindowSW(ref object loc, ref object root, int swClass, out int hwnd, int options);
  }
  [ComImport, Guid("6d5140c1-7436-11ce-8034-00aa006009fa"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
  interface IDostawca {
    [return: MarshalAs(UnmanagedType.IUnknown)] object QueryService(ref Guid service, ref Guid riid);
  }
  [ComImport, Guid("000214E2-0000-0000-C000-000000000046"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
  interface IShellBrowser {
    void GetWindow(); void ContextSensitiveHelp(); void InsertMenusSB(); void SetMenuSB(); void RemoveMenusSB();
    void SetStatusTextSB(); void EnableModelessSB(); void TranslateAcceleratorSB(); void BrowseObject();
    void GetViewStateStream(); void GetControlWindow(); void SendControlMsg();
    [return: MarshalAs(UnmanagedType.IUnknown)] object QueryActiveShellView();
  }
  [ComImport, Guid("000214E6-0000-0000-C000-000000000046"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
  interface IShellFolder {
    void ParseDisplayName(); void EnumObjects(); void BindToObject(); void BindToStorage(); void CompareIDs();
    void CreateViewObject(); void GetAttributesOf(); void GetUIObjectOf();
    void GetDisplayNameOf(IntPtr pidl, uint flags, IntPtr strret);
  }
  [ComImport, Guid("cde725b0-ccc9-4519-917e-325d72fab4ce"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
  interface IFolderView {
    void GetCurrentViewMode(); void SetCurrentViewMode();
    [return: MarshalAs(UnmanagedType.IUnknown)] object GetFolder(ref Guid riid);
    IntPtr Item(int index);
    int ItemCount(uint flags);
    void Items(); void GetSelectionMarkedItem(); void GetFocusedItem(); void GetItemPosition();
    void GetSpacing(out Punkt p);
    void GetDefaultSpacing();
    [PreserveSig] int GetAutoArrange();
    void SelectItem();
    void SelectAndPositionItems(uint count, [MarshalAs(UnmanagedType.LPArray)] IntPtr[] pidls,
                                [MarshalAs(UnmanagedType.LPArray)] Punkt[] points, uint flags);
  }
  public static class Ikona {
    [DllImport("shlwapi.dll", CharSet = CharSet.Unicode)]
    static extern int StrRetToBufW(IntPtr strret, IntPtr pidl, StringBuilder buf, uint size);
    [DllImport("user32.dll")] static extern int GetSystemMetrics(int index);
    [DllImport("user32.dll")] static extern IntPtr SetThreadDpiAwarenessContext(IntPtr context);

    public static string PrawyGornyRog(string nazwa) {
      try { SetThreadDpiAwarenessContext(new IntPtr(-4)); } catch (EntryPointNotFoundException) { }
      object okna = Activator.CreateInstance(Type.GetTypeFromCLSID(new Guid("9BA05972-F6A8-11CF-A442-00A0C90A8F39")));
      object loc = 0, root = null; int hwnd;
      object pulpit = ((IShellWindows)okna).FindWindowSW(ref loc, ref root, 8, out hwnd, 1);
      if (pulpit == null) return "nie znaleziono pulpitu";
      Guid sid = new Guid("4C96BE40-915C-11CF-99D3-00AA004AE837"), iidB = typeof(IShellBrowser).GUID, iidF = typeof(IShellFolder).GUID;
      IFolderView widok = (IFolderView)((IShellBrowser)((IDostawca)pulpit).QueryService(ref sid, ref iidB)).QueryActiveShellView();
      if (widok.GetAutoArrange() == 0) return "włączone automatyczne rozmieszczanie ikon - ikona zostaje na swoim miejscu";
      IShellFolder folder = (IShellFolder)widok.GetFolder(ref iidF);
      Punkt odstep; widok.GetSpacing(out odstep);
      int ile = widok.ItemCount(2);   // SVGIO_ALLVIEW
      for (int i = 0; i < ile; i++) {
        IntPtr pidl = widok.Item(i), strret = Marshal.AllocCoTaskMem(512);
        try {
          StringBuilder buf = new StringBuilder(260);
          folder.GetDisplayNameOf(pidl, 0, strret);
          StrRetToBufW(strret, pidl, buf, 260);
          string n = buf.ToString();
          if (!n.Equals(nazwa, StringComparison.OrdinalIgnoreCase) && !n.Equals(nazwa + ".lnk", StringComparison.OrdinalIgnoreCase)) continue;
          Punkt p;   // 0 = szerokość ekranu głównego, 76/77 = początek wszystkich ekranów
          p.X = GetSystemMetrics(0) - GetSystemMetrics(76) - odstep.X;
          p.Y = -GetSystemMetrics(77);
          widok.SelectAndPositionItems(1, new IntPtr[] { pidl }, new Punkt[] { p }, 0x80);   // SVSI_POSITIONITEM
          return "ustawiona w prawym górnym rogu";
        } finally { Marshal.FreeCoTaskMem(strret); Marshal.FreeCoTaskMem(pidl); }
      }
      return "brak skrótu na pulpicie";
    }
  }
}
'@
        Zapisz "Ikona Aktualizuj salę: $([SalaSzkolen.Ikona]::PrawyGornyRog('Aktualizuj salę'))"
    } catch { Zapisz "Ikona Aktualizuj salę: $($_.Exception.Message)" }
}
