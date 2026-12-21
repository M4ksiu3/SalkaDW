# =====================================================================
#  SalaSzkolen - SPRZĄTANIE PULPITU (Windows)
#  Uruchamia się przy każdym logowaniu (folder Autostart),
#  na koncie zalogowanego użytkownika, bez uprawnień administratora.
#
#  1. Usuwa z pulpitu pliki i foldery użytkowników (dokumenty, pobrane pliki, nowe
#     foldery, skróty do dokumentów). Skróty do zainstalowanych programów zostają.
#  2. Przywraca pliki testowe dokładnie takie jak we wzorcu.
#  3. Odtwarza skróty: Eksplorator, Firefox, Chrome, Edge.
#  4. Włącza ikony Kosz i Ten komputer.
#  5. Opróżnia Kosz (jeśli tak ustawiono).
#  6. Ustawia tapetę MADKOM (jeśli tak ustawiono).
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
        Remove-Item -LiteralPath $el.FullName -Recurse -Force -ErrorAction Stop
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
                if (Test-Path -LiteralPath $docelowy) { Remove-Item -LiteralPath $docelowy -Recurse -Force -ErrorAction Stop }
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
                    Remove-Item -LiteralPath $el.FullName -Recurse -Force -ErrorAction Stop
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
New-Item -Path $Klucz -Force | Out-Null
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
        Add-Type -Namespace SalaSzkolen -Name Tapeta -MemberDefinition @'
[System.Runtime.InteropServices.DllImport("user32.dll", CharSet = System.Runtime.InteropServices.CharSet.Unicode)]
public static extern int SystemParametersInfo(int uAction, int uParam, string lpvParam, int fuWinIni);
'@
        # 0x14 = SPI_SETDESKWALLPAPER, 3 = zapisz w profilu i powiadom
        [void][SalaSzkolen.Tapeta]::SystemParametersInfo(0x14, 0, $Tapeta, 3)
        Zapisz 'Ustawiono tapetę MADKOM.'
    } catch {
        Zapisz "NIE udało się ustawić tapety - $($_.Exception.Message)"
    }
}

# --- Odświeżenie pulpitu -------------------------------------------------
try {
    Add-Type -Namespace SalaSzkolen -Name Powloka -MemberDefinition @'
[System.Runtime.InteropServices.DllImport("shell32.dll")]
public static extern void SHChangeNotify(int eventId, int flags, System.IntPtr item1, System.IntPtr item2);
'@
    [SalaSzkolen.Powloka]::SHChangeNotify(0x08000000, 0x1000, [IntPtr]::Zero, [IntPtr]::Zero)
} catch { }

Zapisz '=== Koniec sprzątania.'
