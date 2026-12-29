# =====================================================================
#  SalaSzkolen - INSTALACJA (Windows 10/11, uruchamiać jako administrator)
#
#  instaluj.ps1              pełna instalacja (aplikacje + sprzątanie przy logowaniu)
#  instaluj.ps1 -Kontrola    tylko doinstalowanie brakujących aplikacji
#                            (to uruchamia zadanie przy starcie komputera)
#  instaluj.ps1 -Aktualizuj  pobiera i instaluje NASK Desk i QuickScan nawet,
#                            gdy już są (np. po nowej wersji EZD RP)
#  Zwykle uruchamiane przez instaluj.cmd, które najpierw kopiuje pliki
#  do C:\Program Files\SalaSzkolen (robocopy), a potem woła ten skrypt z -PoKopiowaniu.
#
#  instaluj.ps1 -Wylacz      kontrola jak wyżej + aktualizacje Windows + wyłączenie komputera
#                            (to uruchamia zadanie "SalaSzkolen - wylaczanie wieczorem")
#  instaluj.ps1 -Odinstaluj  usuwa sprzątanie, zadania i ustawione zasady
#                            (aplikacje i pliki na pulpitach zostają)
#
#  Zadanie "SalaSzkolen - kontrola aplikacji" (przy starcie i codziennie) uruchamia -Kontrola:
#  najpierw sprawdza, czy na GitHubie jest nowa paczka (automatyczna aktualizacja),
#  potem doinstalowuje brakujące aplikacje i przywraca ustawienia systemu.
# =====================================================================
param(
    [switch]$Kontrola,
    [switch]$Aktualizuj,
    [switch]$Odinstaluj,
    [switch]$PoKopiowaniu,  # pliki skopiował już instaluj.cmd (robocopy) - nie kopiujemy ich PowerShellem
    [switch]$Wylacz,        # wieczorem: kontrola, aktualizacje Windows, wyłączenie komputera
    [switch]$Blokady,       # tylko blokada zmian ustawień (zadanie przy logowaniu)
    [switch]$PobierzPaczke, # skrót "Aktualizuj salę": pobiera i instaluje paczkę, nawet gdy jest aktualna
    [switch]$Bezczynnosc,   # jak -Wylacz, ale nie wyłącza, gdy ktoś wrócił do komputera
    [switch]$BezPaczki      # paczka przed chwilą się zaktualizowała - nie sprawdzaj jej drugi raz
)
if ($Bezczynnosc) { $Wylacz = [switch]$true }
if ($Wylacz -or $Blokady -or $PobierzPaczke) { $Kontrola = [switch]$true }
$Odchudzony = $false       # ustawia Ustaw-Tryb-Odchudzony

$ErrorActionPreference = 'Stop'
$ProgressPreference    = 'SilentlyContinue'   # bez paska postępu pobieranie jest wielokrotnie szybsze
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

$Docelowy     = Join-Path $env:ProgramFiles 'SalaSzkolen'
$StaryDocelowy = Join-Path $env:ProgramData 'SalaSzkolen'   # tu instalowały się wersje do 2026-12-21 (5)
$Logi         = Join-Path $Docelowy 'logi'
$NazwaZadania = 'SalaSzkolen - kontrola aplikacji'
$NazwaWylaczania = 'SalaSzkolen - wylaczanie wieczorem'
$NazwaBlokad = 'SalaSzkolen - blokada ustawien'
$NazwaPomiaru = 'SalaSzkolen - pomiar bezczynnosci'
$NazwaBezczynnosci = 'SalaSzkolen - wylaczanie po bezczynnosci'
$Ikona = Join-Path $Docelowy 'wzorzec\ikona-madkom.ico'
$SkrotAktualizacji = Join-Path ([Environment]::GetFolderPath('CommonDesktopDirectory')) 'Aktualizuj salę.lnk'
$SkrotAutostartu = Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs\StartUp\Sprzątanie pulpitu.lnk'

# Skąd uruchomiono skrypt: paczka (pendrive / pobrany zip) albo już zainstalowana kopia
$FolderSkryptu = $PSScriptRoot
$FolderPaczki  = Split-Path $FolderSkryptu -Parent

# --- Administrator? ------------------------------------------------------
$konto = [Security.Principal.WindowsIdentity]::GetCurrent()
$JestSystem = $konto.IsSystem
$tozsamosc = [Security.Principal.WindowsPrincipal]$konto
if (-not $tozsamosc.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host 'Ten skrypt trzeba uruchomić jako administrator.' -ForegroundColor Red
    Write-Host 'Kliknij PowerShell prawym przyciskiem > Uruchom jako administrator.'
    exit 1
}

function Napisz([string]$tekst, [string]$kolor = 'Gray') {
    Write-Host "$(Get-Date -Format 'HH:mm:ss')  $tekst" -ForegroundColor $kolor
}
Napisz 'SalaSzkolen - instalator, wersja 2026-12-29 (18)' 'DarkGray'

# Programy typu icacls/takeown/dism piszą komunikaty na wyjście błędów, a Windows PowerShell 5.1
# przy $ErrorActionPreference = 'Stop' przerywa wtedy cały skrypt. Tu błędy mają tylko trafić do tekstu.
function Uruchom-Program([string]$program, [string[]]$argumenty) {
    $stary = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try { (& $program @argumenty 2>&1 | ForEach-Object { "$_" }) -join "`n" }
    finally { $ErrorActionPreference = $stary }
}

# --- Zasady (polityki) w rejestrze HKLM --------------------------------------
# Grupa = przełącznik w ustawienia.ps1 (albo gotowe $true/$false). Włączony - wartość
# jest ustawiana, wyłączony - usuwana.
function Lista-Zasad {
    $chrome  = 'HKLM:\SOFTWARE\Policies\Google\Chrome'
    $edge    = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'
    $firefox = 'HKLM:\SOFTWARE\Policies\Mozilla\Firefox'
    $wu      = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'
    $okna    = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows'
    # Strona startowa i zakładki (zakładki jako JSON - ten sam format w Chrome, Edge i Firefox)
    $strona   = "$($Ustawienia.StronaStartowa)".Trim()
    $startowa = [bool]$strona
    $zakladkiJson = ''
    if ($Ustawienia.Zakladki -and $Ustawienia.Zakladki.Count -gt 0) {
        $lista = @([ordered]@{ toplevel_name = "$($Ustawienia.NazwaFolderuZakladek)" })
        foreach ($nazwa in $Ustawienia.Zakladki.Keys) { $lista += [ordered]@{ name = "$nazwa"; url = "$($Ustawienia.Zakladki[$nazwa])" } }
        $zakladkiJson = ConvertTo-Json -InputObject $lista -Compress
    }
    $zakladki = [bool]$zakladkiJson
    # Start: strona startowa (4) albo nowa karta (5) - nigdy przywracanie poprzedniej sesji,
    # bo przywróciłoby też zalogowania
    $restart = [bool]$Ustawienia.CzyscCiasteczka -or $startowa
    $trybStartu = if ($startowa) { 4 } else { 5 }
    $oszczedzanie = $Odchudzony -and [bool]$Ustawienia.OdchudzonyOszczedzanie
    @(
        @($restart,  $chrome, 'RestoreOnStartup', $trybStartu),
        @($restart,  $edge,   'RestoreOnStartup', $trybStartu),
        @($startowa, "$chrome\RestoreOnStartupURLs", '1', $strona),
        @($startowa, "$edge\RestoreOnStartupURLs", '1', $strona),
        @($startowa, $chrome, 'HomepageLocation', $strona),
        @($startowa, $chrome, 'HomepageIsNewTabPage', 0),
        @($startowa, $chrome, 'ShowHomeButton', 1),
        @($startowa, $edge,   'HomepageLocation', $strona),
        @($startowa, $edge,   'HomepageIsNewTabPage', 0),
        @($startowa, $edge,   'ShowHomeButton', 1),
        @($startowa, "$firefox\Homepage", 'URL', $strona),
        @($startowa, "$firefox\Homepage", 'StartPage', 'homepage'),
        @($zakladki, $chrome,  'ManagedBookmarks', $zakladkiJson),
        @($zakladki, $chrome,  'BookmarkBarEnabled', 1),
        @($zakladki, $edge,    'ManagedFavorites', $zakladkiJson),
        @($zakladki, $edge,    'FavoritesBarEnabled', 1),
        @($zakladki, $firefox, 'ManagedBookmarks', $zakladkiJson),
        @($zakladki, $firefox, 'DisplayBookmarksToolbar', 1),
        # Tryb odchudzony: nieużywane karty zwalniają pamięć (Edge po 5 minutach)
        @($oszczedzanie, $edge,   'SleepingTabsEnabled', 1),
        @($oszczedzanie, $edge,   'SleepingTabsTimeout', 300),
        @($oszczedzanie, $chrome, 'HighEfficiencyModeEnabled', 1),
        # Ciasteczka i dane stron tylko na czas pracy przeglądarki; historia zostaje.
        # Przeglądarka nie działa w tle po zamknięciu okna.
        @('CzyscCiasteczka', $chrome, 'DefaultCookiesSetting', 4),
        @('CzyscCiasteczka', $chrome, 'BackgroundModeEnabled', 0),
        @('CzyscCiasteczka', $edge, 'DefaultCookiesSetting', 4),
        @('CzyscCiasteczka', $edge, 'BackgroundModeEnabled', 0),
        @('CzyscCiasteczka', $edge, 'StartupBoostEnabled', 0),
        @('CzyscCiasteczka', "$firefox\SanitizeOnShutdown", 'Cookies', 1),
        @('CzyscCiasteczka', "$firefox\SanitizeOnShutdown", 'Sessions', 1),
        # Bez zapisywania haseł (zapisane wcześniej kasuje sprzątanie przy logowaniu)
        @('BezZapisywaniaHasel', $chrome, 'PasswordManagerEnabled', 0),
        @('BezZapisywaniaHasel', $edge, 'PasswordManagerEnabled', 0),
        @('BezZapisywaniaHasel', $firefox, 'PasswordManagerEnabled', 0),
        @('BezZapisywaniaHasel', $firefox, 'OfferToSaveLogins', 0),
        # Windows Update: bez restartu w godzinach szkolenia i przy zalogowanym użytkowniku
        @('BezRestartow', $wu, 'SetActiveHours', 1),
        @('BezRestartow', $wu, 'ActiveHoursStart', [int]$Ustawienia.GodzinyPracyOd),
        @('BezRestartow', $wu, 'ActiveHoursEnd', [int]$Ustawienia.GodzinyPracyDo),
        @('BezRestartow', "$wu\AU", 'NoAutoRebootWithLoggedOnUsers', 1),
        # Rozpraszacze: porady i reklamy, widżety, Copilot, czat Teams, ekrany powitalne
        @('BezRozpraszaczy', "$okna\CloudContent", 'DisableWindowsConsumerFeatures', 1),
        @('BezRozpraszaczy', "$okna\CloudContent", 'DisableSoftLanding', 1),
        @('BezRozpraszaczy', "$okna\CloudContent", 'DisableConsumerAccountStateContent', 1),
        @('BezRozpraszaczy', "$okna\Windows Feeds", 'EnableFeeds', 0),
        @('BezRozpraszaczy', 'HKLM:\SOFTWARE\Policies\Microsoft\Dsh', 'AllowNewsAndInterests', 0),
        @('BezRozpraszaczy', "$okna\WindowsCopilot", 'TurnOffWindowsCopilot', 1),
        @('BezRozpraszaczy', "$okna\Windows Chat", 'ChatIcon', 3),
        @('BezRozpraszaczy', $chrome, 'DefaultBrowserSettingEnabled', 0),
        @('BezRozpraszaczy', $chrome, 'PromotionalTabsEnabled', 0),
        @('BezRozpraszaczy', $edge, 'HideFirstRunExperience', 1),
        @('BezRozpraszaczy', $edge, 'DefaultBrowserSettingEnabled', 0),
        @('BezRozpraszaczy', $firefox, 'DontCheckDefaultBrowser', 1),
        @('BezRozpraszaczy', $firefox, 'OverrideFirstRunPage', ''),
        @('BezRozpraszaczy', $firefox, 'OverridePostUpdatePage', ''),
        @('BezRozpraszaczy', 'HKLM:\SOFTWARE\Policies\Adobe\Adobe Acrobat\DC\FeatureLockDown', 'bAcroSuppressUpsell', 1),
        @('BezRozpraszaczy', 'HKLM:\SOFTWARE\Policies\Adobe\Adobe Acrobat\DC\FeatureLockDown', 'bToggleFTE', 1),
        @('BezRozpraszaczy', 'HKLM:\SOFTWARE\Policies\Adobe\Adobe Acrobat\DC\FeatureLockDown', 'bIsSCReducedModeEnforcedEx', 1),
        @('BezRozpraszaczy', 'HKLM:\SOFTWARE\Policies\Adobe\Adobe Acrobat\DC\FeatureLockDown\cIPM', 'bShowMsgAtLaunch', 0),
        @('BezRozpraszaczy', 'HKLM:\SOFTWARE\Policies\Adobe\Acrobat Reader\DC\FeatureLockDown', 'bAcroSuppressUpsell', 1),
        @('BezRozpraszaczy', 'HKLM:\SOFTWARE\Policies\Adobe\Acrobat Reader\DC\FeatureLockDown', 'bToggleFTE', 1),
        @('BezRozpraszaczy', 'HKLM:\SOFTWARE\Policies\Adobe\Acrobat Reader\DC\FeatureLockDown\cIPM', 'bShowMsgAtLaunch', 0),
        @('WylaczOneDrive', "$okna\OneDrive", 'DisableFileSyncNGSC', 1),
        # Bez komunikatu "Nowa aplikacja może otwierać ten typ pliku"
        @('DomyslneProgramy', "$okna\Explorer", 'NoNewAppAlert', 1)
    )
}

function Utworz-Klucz([string]$klucz) {
    # New-Item -Force na istniejącym kluczu kasuje jego wartości - dlatego najpierw Test-Path
    if (-not (Test-Path -LiteralPath $klucz)) { New-Item -Path $klucz -Force | Out-Null }
}

function Ustaw-Zasady([switch]$UsunWszystkie) {
    foreach ($z in Lista-Zasad) {
        $grupa, $klucz, $nazwa, $wartosc = $z
        $wlaczone = if ($grupa -is [bool]) { $grupa } else { $Ustawienia[$grupa] -eq $true }
        # Każda zasada osobno: jedna odrzucona przez Windows nie może zatrzymać pozostałych
        try {
            if (-not $UsunWszystkie -and $wlaczone) {
                # Już ustawiona - nie zapisujemy drugi raz
                $obecna = (Get-ItemProperty -LiteralPath $klucz -Name $nazwa -ErrorAction SilentlyContinue).$nazwa
                if ($null -ne $obecna -and "$obecna" -ceq "$wartosc") { continue }
                Utworz-Klucz $klucz
                $typ = if ($wartosc -is [string]) { 'String' } else { 'DWord' }
                Set-ItemProperty -LiteralPath $klucz -Name $nazwa -Value $wartosc -Type $typ -ErrorAction Stop
            } elseif (Test-Path -LiteralPath $klucz) {
                Remove-ItemProperty -LiteralPath $klucz -Name $nazwa -ErrorAction SilentlyContinue
            }
        } catch {
            if ($klucz -like '*\Policies\Microsoft\Dsh') {
                # Nowsze Windows 11 same chronią to ustawienie przed skryptami - to nie jest błąd instalacji
                Napisz 'Widżety: Windows nie pozwala skryptowi ich wyłączyć - pomijam.' 'Yellow'
            } else {
                Napisz "Zasada $nazwa ($klucz): $($_.Exception.Message)" 'Yellow'
                if ($null -ne $Bledy) { $Bledy.Add("Zasada $nazwa - $($_.Exception.Message)") }
            }
        }
    }
}

# --- Blokada zmian ustawień (zasady użytkownika) --------------------------------
# Zwykły użytkownik nie może pisać do swoich kluczy Policies, dlatego wpisuje je tam SYSTEM:
# zadanie przy logowaniu, instalacja i kontrola. Ruszamy tylko konta zalogowane - otwieranie
# rejestru konta, które właśnie się loguje, mogłoby dać mu profil tymczasowy.
function Zasady-Konta([string]$korzen, [bool]$wlacz) {
    $polityki = "$korzen\Software\Microsoft\Windows\CurrentVersion\Policies"
    $znacznik = "$polityki\SalaSzkolen"      # jest = zasady wpisał ten skrypt
    if (Test-Path -LiteralPath $znacznik) {
        Remove-ItemProperty -LiteralPath "$polityki\Explorer" -Name 'SettingsPageVisibility' -ErrorAction SilentlyContinue
        foreach ($n in 'Wallpaper', 'WallpaperStyle') { Remove-ItemProperty -LiteralPath "$polityki\System" -Name $n -ErrorAction SilentlyContinue }
        Remove-Item -LiteralPath $znacznik -Recurse -Force -ErrorAction SilentlyContinue
    }
    if (-not $wlacz) { return }
    Utworz-Klucz $znacznik
    $strony = @($Ustawienia.UkryteUstawienia | Where-Object { $_ })
    if ($strony.Count) {
        Utworz-Klucz "$polityki\Explorer"
        Set-ItemProperty -LiteralPath "$polityki\Explorer" -Name 'SettingsPageVisibility' -Value ('hide:' + ($strony -join ';')) -Type String
    }
    $tapeta = Join-Path $Docelowy 'wzorzec\tapeta-madkom.jpg'
    if ($Ustawienia.Tapeta -ne $false -and (Test-Path -LiteralPath $tapeta)) {
        Utworz-Klucz "$polityki\System"
        Set-ItemProperty -LiteralPath "$polityki\System" -Name 'Wallpaper' -Value $tapeta -Type String
        Set-ItemProperty -LiteralPath "$polityki\System" -Name 'WallpaperStyle' -Value '4' -Type String   # 4 = wypełnienie
    }
}
function Konta-Komputera {   # konta użytkowników z profilem: Sid, Folder, Nazwy
    Get-ChildItem 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList' |
        Where-Object { $_.PSChildName -match '^S-1-(5-21|12-1)-[\d-]+$' } | ForEach-Object {
            $folder = "$($_.GetValue('ProfileImagePath'))"
            $nazwy = @(if ($folder) { Split-Path $folder -Leaf })
            try { $nazwy += ((New-Object Security.Principal.SecurityIdentifier $_.PSChildName).Translate([Security.Principal.NTAccount]).Value -split '\\')[-1] } catch { }
            [pscustomobject]@{ Sid = $_.PSChildName; Folder = $folder; Nazwy = $nazwy }
        }
}
function Ustaw-Blokady {
    foreach ($konto in Konta-Komputera) {
        $korzen = "Registry::HKEY_USERS\$($konto.Sid)"
        if (-not (Test-Path -LiteralPath $korzen)) { continue }   # niezalogowane - dostanie zasady przy logowaniu
        $pominiete = [bool]($konto.Nazwy | Where-Object { $Ustawienia.KontaPominiete -contains $_ })
        Zasady-Konta $korzen ($Ustawienia.BlokadaUstawien -eq $true -and $konto.Nazwy.Count -gt 0 -and -not $pominiete)
    }
}
function Usun-Blokady {   # odinstalowanie: także konta niezalogowane
    foreach ($konto in Konta-Komputera) {
        $korzen = "Registry::HKEY_USERS\$($konto.Sid)"
        if (Test-Path -LiteralPath $korzen) { Zasady-Konta $korzen $false; continue }
        $plik = Join-Path $konto.Folder 'NTUSER.DAT'
        if (-not (Test-Path -LiteralPath $plik)) { continue }
        Uruchom-Program 'reg.exe' @('load', 'HKU\SalaSzkolenTmp', $plik) | Out-Null
        if ($LASTEXITCODE -ne 0) { Napisz "Nie udało się zdjąć blokady ustawień z konta $($konto.Nazwy[0])." 'Yellow'; continue }
        try { Zasady-Konta 'Registry::HKEY_USERS\SalaSzkolenTmp' $false }
        finally {
            [GC]::Collect(); [GC]::WaitForPendingFinalizers()
            Uruchom-Program 'reg.exe' @('unload', 'HKU\SalaSzkolenTmp') | Out-Null
        }
    }
}

# --- Miejsce na dysku systemowym (GB) i autostart ----------------------------------
function Rozmiar-Dysku { [double](New-Object IO.DriveInfo $env:SystemDrive).TotalSize / 1GB }
function Wolne-Miejsce { [double](New-Object IO.DriveInfo $env:SystemDrive).AvailableFreeSpace / 1GB }
function Wylacz-Autostart {   # programy wszystkich kont; wpisy konta wyłącza sprzątanie przy logowaniu
    # Tak samo wyłącza Menedżer zadań - tam można program włączyć z powrotem
    $zatwierdzone = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved'
    foreach ($para in @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run', 'Run'),
                      @('HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run', 'Run32')) {
        $klucz = Get-Item -LiteralPath $para[0] -ErrorAction SilentlyContinue
        if (-not $klucz) { continue }
        foreach ($n in $klucz.GetValueNames()) {
            if (-not ($Ustawienia.OdchudzonyAutostart | Where-Object { $n -like $_ })) { continue }
            Utworz-Klucz "$zatwierdzone\$($para[1])"
            Set-ItemProperty -LiteralPath "$zatwierdzone\$($para[1])" -Name $n -Value ([byte[]](3,0,0,0,0,0,0,0,0,0,0,0)) -Type Binary
            Napisz "Autostart: wyłączono $n"
        }
    }
}
$KluczSkojarzen = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'
$KoszGlowny = Join-Path $env:SystemDrive 'SalaSzkolen-kosz'

# =====================================================================
#  ODINSTALOWANIE
# =====================================================================
if ($Odinstaluj) {
    Napisz 'Usuwam sprzątanie pulpitu i zadanie startowe...' 'Cyan'
    Remove-Item -LiteralPath $SkrotAutostartu, $SkrotAktualizacji -Force -ErrorAction SilentlyContinue
    Unregister-ScheduledTask -TaskName $NazwaZadania -Confirm:$false -ErrorAction SilentlyContinue
    Unregister-ScheduledTask -TaskName $NazwaWylaczania -Confirm:$false -ErrorAction SilentlyContinue
    Remove-ItemProperty -Path 'HKLM:\SOFTWARE\Policies\Microsoft\EdgeUpdate' -Name 'CreateDesktopShortcutDefault' -ErrorAction SilentlyContinue
    foreach ($n in $NazwaBlokad, $NazwaPomiaru, $NazwaBezczynnosci) { Unregister-ScheduledTask -TaskName $n -Confirm:$false -ErrorAction SilentlyContinue }
    Usun-Blokady
    Ustaw-Zasady -UsunWszystkie
    Remove-ItemProperty -LiteralPath $KluczSkojarzen -Name 'DefaultAssociationsConfiguration' -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $StaryDocelowy -Recurse -Force -ErrorAction SilentlyContinue
    if ($FolderSkryptu -ne $Docelowy) {
        Remove-Item -LiteralPath $Docelowy -Recurse -Force -ErrorAction SilentlyContinue
    } else {
        Napisz "Folder $Docelowy usuń ręcznie (skrypt z niego działa)." 'Yellow'
    }
    if (Test-Path -LiteralPath $KoszGlowny) {
        Napisz "Kosz bezpieczeństwa $KoszGlowny zostaje (są w nim pliki uczestników) - usuń go ręcznie, gdy nie będzie potrzebny." 'Yellow'
    }
    Napisz 'Gotowe. Aplikacje zostały zainstalowane - usuń je w Ustawieniach, jeśli trzeba.' 'Green'
    exit 0
}

# =====================================================================
#  1. Kopiowanie plików do C:\Program Files\SalaSzkolen  (pełna instalacja uruchomiona
#     bezpośrednio, bez instaluj.cmd - zwykle kopiuje instaluj.cmd)
# =====================================================================
if (-not $Kontrola -and -not $PoKopiowaniu) {
    $wzorzecZrodlo = Join-Path $FolderPaczki 'wzorzec'
    if (-not (Test-Path (Join-Path $wzorzecZrodlo 'Pliki testowe'))) {
        Napisz "Nie widzę folderu $wzorzecZrodlo\Pliki testowe - uruchamiasz skrypt z pełnej paczki?" 'Red'
        exit 1
    }
    Napisz "Kopiuję pliki do $Docelowy" 'Cyan'
    if ($FolderSkryptu -eq $Docelowy) {
        Napisz "Uruchom instalację z paczki (pendrive / rozpakowany zip), nie z $Docelowy." 'Red'
        exit 1
    }
    if (Test-Path -LiteralPath $Docelowy) {
        # Folder po poprzedniej instalacji: zatrzymujemy działającą kontrolę przy starcie,
        # przejmujemy folder dla Administratorów (takeown), przywracamy uprawnienia i zdejmujemy
        # atrybut "tylko do odczytu" - inaczej nadpisanie plików kończy się "Odmowa dostępu".
        Stop-ScheduledTask -TaskName $NazwaZadania -ErrorAction SilentlyContinue
        foreach ($tak in 'Y', 'T') {   # odpowiedź "tak" dla takeown zależy od języka Windows
            Uruchom-Program 'takeown.exe' @('/F', $Docelowy, '/A', '/R', '/D', $tak) | Out-Null
            if ($LASTEXITCODE -eq 0) { break }
        }
        Uruchom-Program 'icacls.exe' @($Docelowy, '/reset', '/T', '/C', '/Q') | Out-Null
        Uruchom-Program 'icacls.exe' @($Docelowy, '/grant', '*S-1-5-32-544:(OI)(CI)F', '*S-1-5-18:(OI)(CI)F', '/T', '/C', '/Q') | Out-Null
        Get-ChildItem -LiteralPath $Docelowy -Recurse -Force -File -ErrorAction SilentlyContinue |
            ForEach-Object { try { $_.Attributes = 'Normal' } catch { } }
    }
    function Kopiuj-Skrypty {   # zwraca $null albo opis błędu
        New-Item -ItemType Directory -Force -Path $Docelowy -ErrorAction Stop | Out-Null
        foreach ($plik in 'instaluj.ps1', 'sprzatanie.ps1', 'ustawienia.ps1', 'bezczynnosc.ps1', 'klawiatura.ps1') {
            $cel = Join-Path $Docelowy $plik
            $blad = $null
            for ($proba = 1; $proba -le 3; $proba++) {
                try {
                    Copy-Item -LiteralPath (Join-Path $FolderSkryptu $plik) -Destination $cel -Force -ErrorAction Stop
                    $blad = $null; break
                } catch {
                    $blad = "$cel - $($_.Exception.Message)"
                    Start-Sleep -Seconds 2
                }
            }
            if ($blad) { return $blad }
        }
        return $null
    }
    $blad = try { Kopiuj-Skrypty } catch { "$Docelowy - $($_.Exception.Message)" }
    if ($blad) {
        # Starego folderu nie da się nadpisać - odsuwamy go w całości i instalujemy do nowego.
        # (Przeniesienie wymaga uprawnień do folderu nadrzędnego, a nie do plików w środku.)
        $odsuniety = 'SalaSzkolen-stary-' + (Get-Date -Format 'yyyyMMdd-HHmmss')
        $nadrzedny = Split-Path $Docelowy -Parent
        Napisz "Nie mogę nadpisać plików w $Docelowy - przenoszę stary folder do $nadrzedny\$odsuniety" 'Yellow'
        try {
            Rename-Item -LiteralPath $Docelowy -NewName $odsuniety -ErrorAction Stop
            $blad = try { Kopiuj-Skrypty } catch { "$Docelowy - $($_.Exception.Message)" }
            if (-not $blad) { Napisz "Stary folder przeniesiony. Można go później usunąć: $nadrzedny\$odsuniety" 'Yellow' }
        } catch {
            $blad = "$blad`n  Przeniesienie starego folderu też się nie udało: $($_.Exception.Message)"
        }
    }
    if ($blad) {
        $cel = Join-Path $Docelowy 'instaluj.ps1'
        Napisz "Nie mogę zapisać plików w $Docelowy" 'Red'
        Napisz "  $blad" 'Red'
        # Diagnostyka - przepisz albo zrób zdjęcie tego, co niżej
        Write-Host ''
        Napisz '--- DIAGNOSTYKA ---' 'Yellow'
        Write-Host (Uruchom-Program 'icacls.exe' @($cel))
        try {
            $cfa = (Get-MpPreference -ErrorAction Stop).EnableControlledFolderAccess
            Napisz "Kontrolowany dostęp do folderów (Defender): $cfa  (0 = wyłączony, 1 = włączony, 2 = tylko inspekcja)" 'Yellow'
        } catch { Napisz 'Defender: brak informacji (inny antywirus?)' 'Yellow' }
        try {
            Get-WinEvent -LogName 'Microsoft-Windows-Windows Defender/Operational' -MaxEvents 200 -ErrorAction Stop |
                Where-Object { $_.Id -in 1116, 1117, 1123, 1124 -and $_.Message -match 'SalaSzkolen' } |
                Select-Object -First 3 | ForEach-Object { Napisz "Defender [$($_.Id)] $($_.TimeCreated): $($_.Message -split "`n" | Select-Object -First 6)" 'Yellow' }
        } catch { }
        try {
            Get-CimInstance -Namespace 'root/SecurityCenter2' -ClassName AntiVirusProduct -ErrorAction Stop |
                ForEach-Object { Napisz "Antywirus: $($_.displayName)" 'Yellow' }
        } catch { }
        Write-Host ''
        Napisz '  Najczęściej blokuje to antywirus (zapis skryptów PowerShell) albo' 'Yellow'
        Napisz '  Zabezpieczenia Windows > Ochrona przed wirusami > Kontrolowany dostęp do folderów.' 'Yellow'
        Napisz '  Dodaj wyjątek dla powershell.exe albo wyłącz ochronę na czas instalacji i uruchom ponownie.' 'Yellow'
        exit 1
    }
    # Wzorzec plików testowych - zastępowany w całości, żeby był 1:1 z paczką
    Remove-Item -LiteralPath (Join-Path $Docelowy 'wzorzec') -Recurse -Force -ErrorAction SilentlyContinue
    Copy-Item -LiteralPath $wzorzecZrodlo -Destination (Join-Path $Docelowy 'wzorzec') -Recurse -Force

    # Instalatory z paczki (Madkom Sygnatura) - kopia zostaje na dysku, żeby kontrola
    # przy starcie mogła doinstalować aplikację bez pendrive'a i bez internetu
    $aplikacjeZrodlo = Join-Path $FolderPaczki 'aplikacje'
    $aplikacjeCel    = Join-Path $Docelowy 'aplikacje'
    Remove-Item -LiteralPath $aplikacjeCel -Recurse -Force -ErrorAction SilentlyContinue
    New-Item -ItemType Directory -Force -Path $aplikacjeCel | Out-Null
    Get-ChildItem -LiteralPath $aplikacjeZrodlo -Filter '*.msi' -ErrorAction SilentlyContinue |
        ForEach-Object { Copy-Item -LiteralPath $_.FullName -Destination $aplikacjeCel -Force }
    # Wersja paczki - porównywana przez automatyczną aktualizację
    $wersjaZrodlo = Join-Path $FolderPaczki 'wersja.txt'
    if (Test-Path -LiteralPath $wersjaZrodlo) { Copy-Item -LiteralPath $wersjaZrodlo -Destination $Docelowy -Force }
    # Uprawnienia: C:\Program Files ma je od Windows - administratorzy i SYSTEM pełne,
    # zwykli użytkownicy tylko odczyt. Niczego nie zmieniamy.
}

# Stary folder instalacji (C:\ProgramData\SalaSzkolen) - już niepotrzebny
if (-not $Kontrola -and (Test-Path -LiteralPath $StaryDocelowy)) {
    Remove-Item -LiteralPath $StaryDocelowy -Recurse -Force -ErrorAction SilentlyContinue
    if (Test-Path -LiteralPath $StaryDocelowy) {
        Napisz "Nie udało się usunąć starego folderu $StaryDocelowy - nie przeszkadza, można go usunąć później." 'Yellow'
    } else {
        Napisz "Usunięto stary folder $StaryDocelowy" 'Gray'
    }
}

New-Item -ItemType Directory -Force -Path $Logi | Out-Null
. (Join-Path $Docelowy 'ustawienia.ps1')

if ($Blokady) { Ustaw-Blokady; exit 0 }

if ($Kontrola -and -not $Wylacz -and -not $PobierzPaczke -and -not $Ustawienia.KontrolaPrzyStarcie) { exit 0 }

$NazwaLogu = if ($Bezczynnosc) { 'bezczynnosc' } elseif ($Wylacz) { 'wylaczanie' } elseif ($PobierzPaczke) { 'aktualizacja-reczna' } elseif ($Kontrola) { 'kontrola' } else { 'instalacja' }
Start-Transcript -Path (Join-Path $Logi "$NazwaLogu-$(Get-Date -Format 'yyyyMMdd-HHmmss').log") | Out-Null
# Stare logi (powyżej 30) kasujemy
Get-ChildItem $Logi -Filter '*.log' | Sort-Object LastWriteTime -Descending | Select-Object -Skip 30 | Remove-Item -Force -ErrorAction SilentlyContinue

$Pobrane = Join-Path $env:TEMP 'SalaSzkolen-pobrane'
New-Item -ItemType Directory -Force -Path $Pobrane | Out-Null
$Bledy = New-Object System.Collections.Generic.List[string]

# =====================================================================
#  Funkcje pomocnicze
# =====================================================================
function Pobierz([string]$adres, [string]$plik) {
    Napisz "  pobieram $adres"
    $curl = Get-Command curl.exe -ErrorAction SilentlyContinue
    if ($curl) {
        & $curl.Source -fsSL --retry 3 --retry-delay 5 -o $plik $adres
        if ($LASTEXITCODE -eq 0 -and (Test-Path $plik)) { return }
        Napisz '  curl.exe nie dał rady, próbuję Invoke-WebRequest...' 'Yellow'
    }
    Invoke-WebRequest -Uri $adres -OutFile $plik -UseBasicParsing
}

function Zainstalowane([string]$wzorNazwy) {
    $klucze = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
              'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
    Get-ItemProperty $klucze -ErrorAction SilentlyContinue |
        Where-Object { $_.DisplayName -and $_.DisplayName -like $wzorNazwy }
}

function Instaluj-Msi([string]$msi, [string]$nazwa, [string[]]$parametry = @()) {
    $log  = Join-Path $Logi "msi-$nazwa.log"
    $argumenty = @('/i', "`"$msi`"", '/qn', '/norestart', "/l*v `"$log`"") + $parametry
    Napisz "  instaluję $nazwa (msiexec)..."
    $p = Start-Process -FilePath 'msiexec.exe' -ArgumentList $argumenty -Wait -PassThru
    if ($p.ExitCode -in 0, 1641, 3010) {
        Napisz "  $nazwa - zainstalowano." 'Green'
        if ($p.ExitCode -ne 0) { Napisz '  (wymagany restart komputera)' 'Yellow' }
    } else {
        $Bledy.Add("$nazwa - msiexec zwrócił kod $($p.ExitCode), szczegóły: $log")
        Napisz "  $nazwa - BŁĄD, kod $($p.ExitCode). Log: $log" 'Red'
    }
}

function Odinstaluj-Msi($wpis) {
    if ($wpis.PSChildName -match '^\{[0-9A-Fa-f-]{36}\}$') {
        Napisz "  odinstalowuję $($wpis.DisplayName) $($wpis.DisplayVersion)"
        Start-Process msiexec.exe -ArgumentList '/x', $wpis.PSChildName, '/qn', '/norestart' -Wait | Out-Null
    } else {
        $Bledy.Add("Odinstaluj ręcznie: $($wpis.DisplayName) (nie jest pakietem MSI)")
    }
}

# --- Tryb odchudzony: odinstalowanie zbędnych programów -------------------------------
function Zbedne-Programy {   # nazwy programów do usunięcia
    if (-not $Odchudzony -or -not $Ustawienia.OdchudzonyOdinstaluj) { return }
    $jestWybrana = ($Ustawienia.InstalujEdge -and (Istnieje $sciezkiEdge)) -or
                   ($Ustawienia.InstalujChrome -and (Istnieje $sciezkiChrome)) -or
                   ($Ustawienia.InstalujFirefox -and (Istnieje $sciezkiFirefox))
    if ($jestWybrana) {
        if (-not $Ustawienia.InstalujChrome  -and (Istnieje $sciezkiChrome))  { 'Chrome' }
        if (-not $Ustawienia.InstalujFirefox -and (Istnieje $sciezkiFirefox)) { 'Firefox' }
    }
    if ($Ustawienia.OdchudzonyPomija -contains 'OpenOffice' -and (Zainstalowane '*OpenOffice*') -and (Zainstalowane 'LibreOffice*')) { 'OpenOffice' }
    if ($Ustawienia.OdchudzonyPomija -contains 'Acrobat' -and (Wpis-Readera)) { 'Acrobat' }
}
function Wpis-Readera {
    # Darmowy Reader 64-bit i płatny Acrobat mają tę samą nazwę - rozróżnia je SCAPackageLevel (1 = Reader)
    $poziom = (Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Adobe\Adobe Acrobat\DC\Installer' -ErrorAction SilentlyContinue).SCAPackageLevel
    Zainstalowane 'Adobe Acrobat*' | Where-Object { $_.DisplayName -like '*Reader*' -or ($_.DisplayName -like '*64-bit*' -and $poziom -eq 1) }
}
function Odinstaluj-Program([string]$nazwa) {
    $proces, $wpisy = switch ($nazwa) {
        'Chrome'     { 'chrome',   @(Zainstalowane 'Google Chrome') }
        'Firefox'    { 'firefox',  @(Zainstalowane 'Mozilla Firefox*') }
        'OpenOffice' { 'soffice*', @(Zainstalowane '*OpenOffice*') }
        'Acrobat'    { 'Acro*',    @(Wpis-Readera) }
    }
    if (Get-Process -Name $proces -ErrorAction SilentlyContinue) {
        Napisz "Zbędny program: $nazwa jest otwarty - usunę go następnym razem." 'Yellow'; return
    }
    foreach ($w in $wpisy) {
        Napisz "Odinstalowuję zbędny program: $($w.DisplayName)" 'Cyan'
        if ($w.PSChildName -match '^\{[0-9A-Fa-f-]{36}\}$') {
            $p = Start-Process -FilePath 'msiexec.exe' -ArgumentList '/x', $w.PSChildName, '/qn', '/norestart' -Wait -PassThru
            if ($p.ExitCode -notin 0, 1605, 1641, 3010) { $Bledy.Add("$nazwa - odinstalowanie, msiexec zwrócił kod $($p.ExitCode)") }
        } elseif ($nazwa -in 'Chrome', 'Firefox' -and "$($w.UninstallString)" -match '^"?([^"]+?\.exe)"?') {
            $argumenty = if ($nazwa -eq 'Firefox') { @('/S') } else { @('--uninstall', '--system-level', '--force-uninstall') }
            Start-Process -FilePath $Matches[1] -ArgumentList $argumenty -Wait | Out-Null
        } else {
            $Bledy.Add("$nazwa - odinstaluj ręcznie ($($w.DisplayName))")
        }
    }
    # Deinstalator Firefoksa kończy pracę w tle - czekamy najwyżej 2 minuty
    $pliki = switch ($nazwa) { 'Chrome' { $sciezkiChrome } 'Firefox' { $sciezkiFirefox } }
    for ($i = 0; $pliki -and $i -lt 24 -and (Istnieje $pliki); $i++) { Start-Sleep -Seconds 5 }
    if ($pliki -and (Istnieje $pliki)) { $Bledy.Add("$nazwa - nie udało się odinstalować") }
    else { Napisz "  $nazwa - koniec odinstalowania." 'Green' }
}

function Rozpakuj-Msi([string]$zip, [string]$folder) {
    Remove-Item -LiteralPath $folder -Recurse -Force -ErrorAction SilentlyContinue
    Expand-Archive -LiteralPath $zip -DestinationPath $folder -Force
    $msi = Get-ChildItem -LiteralPath $folder -Recurse -Filter '*.msi' | Select-Object -First 1
    if (-not $msi) { throw "W archiwum $zip nie ma pliku .msi" }
    return $msi.FullName
}

function Najnowsza-Wersja([string]$katalog, [string]$wzor) {
    # Czyta listę folderów z wersjami (np. 26.8.3/) i zwraca najwyższą
    $html = Join-Path $Pobrane 'lista.html'
    Pobierz $katalog $html
    $tekst = Get-Content -LiteralPath $html -Raw
    $wersje = [regex]::Matches($tekst, $wzor) | ForEach-Object { [version]$_.Groups[1].Value }
    if (-not $wersje) { throw "Nie znalazłem wersji na stronie $katalog" }
    return ($wersje | Sort-Object -Descending | Select-Object -First 1)
}

function Czekaj-Na-Internet([string]$serwer = 'pliki.ezdrp.eadministracja.nask.pl') {
    for ($i = 0; $i -lt 30; $i++) {
        try { [void][System.Net.Dns]::GetHostAddresses($serwer); return $true } catch { Start-Sleep -Seconds 10 }
    }
    return $false
}

# --- Punkt przywracania Windows (przed aktualizacją, najwyżej jeden dziennie) -------
function Utworz-Punkt-Przywracania {
    if (-not $Ustawienia.PunktPrzywracania) { return }
    try {
        $wolne = Wolne-Miejsce
        if ($wolne -lt [double]$Ustawienia.MinWolneGB + 5) {
            Napisz "Punkt przywracania: pomijam, za mało miejsca na dysku ($([math]::Round($wolne, 1)) GB)." 'Yellow'; return
        }
        Enable-ComputerRestore -Drive "$($env:SystemDrive)\" -ErrorAction Stop
        $dzisiaj = Get-ComputerRestorePoint -ErrorAction SilentlyContinue | Where-Object {
            $_.Description -like 'SalaSzkolen*' -and [Management.ManagementDateTimeConverter]::ToDateTime($_.CreationTime).Date -eq (Get-Date).Date }
        if ($dzisiaj) { return }
        Uruchom-Program 'vssadmin.exe' @('Resize', 'ShadowStorage', "/For=$($env:SystemDrive)", "/On=$($env:SystemDrive)", '/MaxSize=5GB') | Out-Null
        # Windows domyślnie pozwala na jeden punkt na dobę (liczy też cudze) - na chwilę zdejmujemy limit
        $klucz = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore'
        $stary = (Get-ItemProperty -LiteralPath $klucz -ErrorAction SilentlyContinue).SystemRestorePointCreationFrequency
        Set-ItemProperty -LiteralPath $klucz -Name 'SystemRestorePointCreationFrequency' -Value 0 -Type DWord
        try { Checkpoint-Computer -Description 'SalaSzkolen - przed aktualizacją' -RestorePointType MODIFY_SETTINGS -ErrorAction Stop }
        finally {
            if ($null -ne $stary) { Set-ItemProperty -LiteralPath $klucz -Name 'SystemRestorePointCreationFrequency' -Value $stary -Type DWord }
            else { Remove-ItemProperty -LiteralPath $klucz -Name 'SystemRestorePointCreationFrequency' -ErrorAction SilentlyContinue }
        }
        Napisz 'Punkt przywracania: utworzony.' 'Green'
    } catch { Napisz "Punkt przywracania: nie udało się utworzyć - $($_.Exception.Message)" 'Yellow' }
}

# --- Nowe wersje programów (tylko przed wyłączeniem) ---------------------------------
# Chrome, Edge i Acrobat aktualizują się same. NASK Desk i QuickScan: instaluj.ps1 -Aktualizuj
# (muszą pasować do wersji EZD RP).
function Wersja3([string]$tekst) {   # "26.8.3.2" -> 26.8.3, "26.01" -> 26.1.0
    $m = [regex]::Match($tekst, '^(\d+)(?:\.(\d+))?(?:\.(\d+))?')
    if (-not $m.Success) { return [version]'0.0.0' }
    [version]('{0}.{1}.{2}' -f $m.Groups[1].Value, [int]('0' + $m.Groups[2].Value), [int]('0' + $m.Groups[3].Value))
}
function Wersja-Zainstalowana([string]$wzor) {
    Zainstalowane $wzor | ForEach-Object { Wersja3 $_.DisplayVersion } | Sort-Object -Descending | Select-Object -First 1
}
function Nieaktualne-Programy {
    $sprawdz = [ordered]@{
        'LibreOffice' = @('InstalujLibreOffice', 'soffice*', { Wersja-Zainstalowana 'LibreOffice*' },
                          { Wersja3 (Najnowsza-Wersja $Adresy.LibreOffice 'href="(\d+\.\d+\.\d+)/"') })
        # OpenOffice 4.1.17 zapisuje się w systemie jako 4.117.x
        'OpenOffice'  = @('InstalujOpenOffice', 'soffice*',
                          { Zainstalowane '*OpenOffice*' | Where-Object { $_.DisplayVersion -match '^4\.(\d)(\d\d)\.' } |
                                ForEach-Object { [version]"4.$([int]$Matches[1]).$([int]$Matches[2])" } | Sort-Object -Descending | Select-Object -First 1 },
                          { Wersja3 (Najnowsza-Wersja $Adresy.OpenOffice 'href="(4\.\d+\.\d+)/"') })
        'Firefox'     = @('InstalujFirefox', 'firefox',
                          { $exe = $sciezkiFirefox | Where-Object { Test-Path $_ } | Select-Object -First 1
                            if ($exe) { Wersja3 (Get-Item -LiteralPath $exe).VersionInfo.ProductVersion } },
                          { Wersja3 (Invoke-RestMethod -Uri $Adresy.FirefoxWersja -UseBasicParsing -TimeoutSec 60).LATEST_FIREFOX_VERSION })
        '7-Zip'       = @('Instaluj7Zip', '7zFM', { Wersja-Zainstalowana '7-Zip*' },
                          { Wersja3 (Invoke-RestMethod -Uri $Adresy.SiedemZip -UserAgent 'SalaSzkolen' -UseBasicParsing -TimeoutSec 60).tag_name })
        'DotNet'      = @('InstalujDotNet', 'QuickScan*',
                          { Get-ChildItem "$env:ProgramFiles\dotnet\shared\Microsoft.WindowsDesktop.App\10.*" -ErrorAction SilentlyContinue |
                                ForEach-Object { Wersja3 $_.Name } | Sort-Object -Descending | Select-Object -First 1 },
                          { Wersja3 "$(Invoke-RestMethod -Uri $Adresy.DotNetWersja -UseBasicParsing -TimeoutSec 60)".Trim() })
    }
    foreach ($nazwa in $sprawdz.Keys) {
        $przelacznik, $proces, $obecnaWersja, $nowaWersja = $sprawdz[$nazwa]
        if (-not $Ustawienia[$przelacznik]) { continue }
        try {
            $mam = & $obecnaWersja
            if (-not $mam) { continue }          # niezainstalowany - zajmie się nim zwykła kontrola
            $jest = & $nowaWersja
            if ($jest -le $mam) { continue }
            if (Get-Process -Name $proces -ErrorAction SilentlyContinue) {
                Napisz "Nowa wersja: $nazwa $jest (jest $mam) - program jest otwarty, zaktualizuję następnym razem." 'Yellow'
                continue
            }
            Napisz "Nowa wersja: $nazwa $jest (jest $mam)" 'Cyan'
            $nazwa
        } catch { Napisz "Nie udało się sprawdzić wersji $nazwa - $($_.Exception.Message)" 'Yellow' }
    }
}

# --- Automatyczna aktualizacja (tylko -Kontrola) ---------------------------
# Porównuje wersja.txt z GitHuba z zainstalowaną. Gdy jest nowsza paczka: pobiera ją,
# rozpakowuje i uruchamia jej instaluj.cmd (bez pauzy na końcu). Zwraca $true, gdy aktualizowała.
function Sprawdz-Aktualizacje([switch]$Wymus) {   # -Wymus: pobierz też aktualną paczkę i pokaż przebieg w oknie
    $adres = "$($Adresy.Aktualizacje)".TrimEnd('/')
    if (-not $adres) { return $false }
    $serwer = ([uri]$adres).Host
    if (-not (Czekaj-Na-Internet $serwer)) {
        Napisz 'Aktualizacja: brak internetu - sprawdzę przy następnej kontroli.' 'Yellow'
        return $false
    }
    # GitHub trzyma pliki spod .../main/... w pamięci podręcznej - przypinamy adres do najnowszego commita
    if ($adres -match '^https://raw\.githubusercontent\.com/([^/]+)/([^/]+)/main/(.+)$') {
        try {
            $commit = Invoke-RestMethod -Uri "https://api.github.com/repos/$($Matches[1])/$($Matches[2])/commits/main" `
                      -UserAgent 'SalaSzkolen' -UseBasicParsing -TimeoutSec 60
            $adres = "https://raw.githubusercontent.com/$($Matches[1])/$($Matches[2])/$($commit.sha)/$($Matches[3])"
        } catch {
            Napisz "Aktualizacja: nie udało się odczytać najnowszej wersji z GitHuba - $($_.Exception.Message)" 'Yellow'
        }
    }
    $folder = Join-Path $env:TEMP 'SalaSzkolen-aktualizacja'
    Remove-Item -LiteralPath $folder -Recurse -Force -ErrorAction SilentlyContinue
    New-Item -ItemType Directory -Force -Path $folder | Out-Null
    try {
        Pobierz "$adres/wersja.txt" (Join-Path $folder 'wersja.txt')
        $nowa = (Get-Content -LiteralPath (Join-Path $folder 'wersja.txt') -TotalCount 1).Trim()
        $obecna = if (Test-Path -LiteralPath (Join-Path $Docelowy 'wersja.txt')) {
            (Get-Content -LiteralPath (Join-Path $Docelowy 'wersja.txt') -TotalCount 1).Trim() } else { '' }
        if (-not $nowa) { throw 'nie udało się odczytać wersji paczki' }
        if ($nowa -eq $obecna -and -not $Wymus) {
            Napisz "Aktualizacja: paczka jest aktualna ($obecna)." 'Green'
            return $false
        }
        Napisz "Aktualizacja: nowa paczka $nowa (zainstalowana: $(if ($obecna) { $obecna } else { 'nieznana' }))" 'Cyan'
        $zip = Join-Path $folder 'SalaSzkolen.zip'
        Pobierz "$adres/SalaSzkolen.zip" $zip
        # Suma kontrolna: uszkodzonej albo niepełnej paczki nie instalujemy
        Pobierz "$adres/SalaSzkolen.zip.sha256" "$zip.sha256"
        $maByc = ((Get-Content -LiteralPath "$zip.sha256" -TotalCount 1) -split '\s+')[0]
        $jest  = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash
        if ($maByc -notmatch '^[0-9a-fA-F]{64}$' -or $jest -ne $maByc) {
            throw "suma SHA-256 paczki się nie zgadza (jest $jest, ma być $maByc) - nie instaluję"
        }
        $tar = Join-Path $env:WINDIR 'System32\tar.exe'
        if (Test-Path -LiteralPath $tar) { Uruchom-Program $tar @('-xf', $zip, '-C', $folder) | Out-Null }
        else { Expand-Archive -LiteralPath $zip -DestinationPath $folder -Force }
        $cmd = Join-Path $folder 'SalaSzkolen\instaluj.cmd'
        if (-not (Test-Path -LiteralPath $cmd)) { throw "w paczce nie ma $cmd" }
        Utworz-Punkt-Przywracania
        $env:SALA_BEZ_PAUZY = '1'
        $log = Join-Path $Logi "aktualizacja-$(Get-Date -Format 'yyyyMMdd-HHmmss').log"
        Napisz "Aktualizacja: instaluję nową paczkę (przebieg: $log)" 'Cyan'
        $opcje = @{ FilePath = 'cmd.exe'; ArgumentList = "/c `"`"$cmd`"`""; Wait = $true; PassThru = $true; NoNewWindow = $true }
        if (-not $Wymus) { $opcje.RedirectStandardOutput = $log; $opcje.RedirectStandardError = "$log.bledy" }
        $p = Start-Process @opcje
        if ($p.ExitCode -eq 0) { Napisz 'Aktualizacja: zakończona.' 'Green' }
        else { Napisz "Aktualizacja: instalator zakończył się kodem $($p.ExitCode) - szczegóły w $log" 'Yellow' }
        return $true
    } catch {
        Napisz "Aktualizacja: BŁĄD - $($_.Exception.Message)" 'Red'
        return $false
    } finally {
        Remove-Item -LiteralPath $folder -Recurse -Force -ErrorAction SilentlyContinue
    }
}

# --- Wieczorem: aktualizacje Windows i wyłączenie (tylko -Wylacz) ---------------
function Aktualizuj-Windows {
    Napisz 'Windows Update: szukam aktualizacji...' 'Cyan'
    try {
        $sesja = New-Object -ComObject Microsoft.Update.Session
        $sesja.ClientApplicationID = 'SalaSzkolen'
        $wynik = $sesja.CreateUpdateSearcher().Search("IsInstalled=0 and IsHidden=0 and Type='Software'")
        $lista = New-Object -ComObject Microsoft.Update.UpdateColl
        foreach ($u in $wynik.Updates) {
            if ($u.BrowseOnly) { continue }   # opcjonalne (np. nowa wersja Windows) pomijamy
            if (-not $u.EulaAccepted) { $u.AcceptEula() }
            [void]$lista.Add($u)
        }
        if ($lista.Count -eq 0) { Napisz 'Windows Update: brak nowych aktualizacji.' 'Green'; return }
        Napisz "Windows Update: $($lista.Count) aktualizacji - pobieram i instaluję" 'Cyan'
        foreach ($u in $lista) { Napisz "  $($u.Title)" }
        $pobieranie = $sesja.CreateUpdateDownloader(); $pobieranie.Updates = $lista
        [void]$pobieranie.Download()
        $instalacja = $sesja.CreateUpdateInstaller(); $instalacja.Updates = $lista
        $w = $instalacja.Install()
        # ResultCode: 2 = udane, 3 = udane z błędami, 4 = nieudane
        Napisz "Windows Update: zakończono (wynik $($w.ResultCode), dokończy się przy wyłączaniu: $($w.RebootRequired))" 'Green'
    } catch {
        Napisz "Windows Update: BŁĄD - $($_.Exception.Message)" 'Yellow'
    }
}
# Czy nadal nikt nie używa komputera? Blokadę trzyma bezczynnosc.ps1 na koncie użytkownika.
function Nadal-Bezczynny {
    try { [Threading.Mutex]::OpenExisting('Global\SalaSzkolenBezczynny').Dispose(); return $true }
    catch [UnauthorizedAccessException] { return $true }
    catch { return $false }
}
function Film-Na-Ekranie {   # odtwarzacz albo pokaz slajdów prosi Windows, żeby nie gasił ekranu
    (Uruchom-Program 'powercfg.exe' @('/requests')) -match 'DISPLAY:\s*\['
}
function Wylacz-Komputer {
    if ($Bezczynnosc -and -not (Nadal-Bezczynny)) { Napisz 'Ktoś wrócił do komputera - nie wyłączam.' 'Yellow'; return }
    if ($Ustawienia.AktualizacjeWindows) { Utworz-Punkt-Przywracania; Aktualizuj-Windows }
    if ($Bezczynnosc) {
        if (-not (Nadal-Bezczynny)) { Napisz 'Ktoś wrócił do komputera - nie wyłączam.' 'Yellow'; return }
        Napisz 'Aktualizacje gotowe, nikt nie używa komputera - wyłączam za 5 min.' 'Cyan'
        Uruchom-Program 'shutdown.exe' @('/s', '/t', '300', '/d', 'p:0:0',
            '/c', 'Nikt nie używa komputera: wyłączy się za 5 minut. Aby anulować, rusz myszą.') | Out-Null
        return
    }
    $ktos = (Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction SilentlyContinue).UserName
    $sekundy = if ($ktos) { 600 } else { 60 }
    Napisz "Wyłączam komputer za $($sekundy / 60) min$(if ($ktos) { " (zalogowany: $ktos)" })" 'Cyan'
    Uruchom-Program 'shutdown.exe' @('/s', '/t', "$sekundy", '/d', 'p:0:0',
        '/c', 'Sala szkoleniowa: komputer wyłączy się za 10 minut. Aby anulować: Win+R, wpisz shutdown /a i Enter.') | Out-Null
}

if ($PobierzPaczke) {
    try { $Host.UI.RawUI.WindowTitle = 'Aktualizacja sali szkoleniowej - MADKOM' } catch { }
    $zajete = Get-ScheduledTask -TaskName $NazwaZadania, $NazwaWylaczania, $NazwaBezczynnosci -ErrorAction SilentlyContinue | Where-Object { $_.State -eq 'Running' }
    if ($zajete) {
        Napisz 'Komputer właśnie sam sprawdza aplikacje i aktualizacje. Spróbuj ponownie za kilkanaście minut.' 'Yellow'
    } elseif (-not (Sprawdz-Aktualizacje -Wymus)) {
        Napisz 'Paczka nie została zainstalowana - powód jest wyżej.' 'Red'
    }
    Stop-Transcript | Out-Null
    Read-Host 'Naciśnij Enter, aby zamknąć okno' | Out-Null
    exit 0
}
if ($Bezczynnosc -and -not $BezPaczki) {
    $powod = ''
    if (Film-Na-Ekranie) { $powod = 'na ekranie jest film albo prezentacja' }
    elseif ((Get-ScheduledTask -TaskName $NazwaWylaczania -ErrorAction SilentlyContinue).State -eq 'Running') { $powod = 'trwa już wyłączanie wieczorne' }
    if ($powod) { Napisz "Bezczynność: nic nie robię - $powod."; Stop-Transcript | Out-Null; exit 0 }
    # Trwa zwykła kontrola - czekamy, aż skończy (najwyżej godzinę)
    for ($i = 0; $i -lt 120 -and (Get-ScheduledTask -TaskName $NazwaZadania -ErrorAction SilentlyContinue).State -eq 'Running'; $i++) { Start-Sleep -Seconds 30 }
}
if ($Kontrola -and $Ustawienia.AutoAktualizacja -and -not $BezPaczki) {
    if (Sprawdz-Aktualizacje) {
        # Nowa paczka zainstalowała się w całości (z brakującymi aplikacjami) - kontrola zrobiona
        Stop-Transcript | Out-Null
        if ($Wylacz) {   # resztę (nowe wersje programów, Windows Update, wyłączenie) robi już nowy skrypt
            $dalej = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $Docelowy 'instaluj.ps1'), '-Wylacz', '-BezPaczki')
            if ($Bezczynnosc) { $dalej += '-Bezczynnosc' }
            & "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe" @dalej
        }
        exit 0
    }
}

# =====================================================================
#  2. Co trzeba zainstalować?
# =====================================================================
# --- Tryb odchudzony: mało pamięci RAM albo mały dysk = jedna przeglądarka i mniej aplikacji ---
function Ustaw-Tryb-Odchudzony {
    $tryb = "$($Ustawienia.TrybOdchudzony)"
    if ($tryb -notin 'auto', 'True') { return }
    $ram = 0; $dysk = 0
    try { $ram = [double](Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction Stop).TotalPhysicalMemory / 1GB } catch { }
    try { $dysk = Rozmiar-Dysku } catch { }
    if ($tryb -eq 'auto') {
        if ($ram -le 0) { Napisz 'Nie udało się odczytać ilości RAM - patrzę tylko na dysk.' 'Yellow' }
        # +0,5 GB zapasu: Windows podaje pamięć pomniejszoną albo lekko zaokrągloną
        $maloRam  = $ram -gt 0 -and $ram -le [double]$Ustawienia.OdchudzonyDoGB + 0.5
        $malyDysk = $dysk -gt 0 -and $dysk -le [double]$Ustawienia.OdchudzonyDyskGB
        if (-not $maloRam -and -not $malyDysk) { return }
    }
    $script:Odchudzony = $true
    $przegladarka = "$($Ustawienia.OdchudzonyPrzegladarka)"
    if ($przegladarka -notin 'Edge', 'Chrome', 'Firefox') { $przegladarka = 'Edge' }
    foreach ($p in 'Edge', 'Chrome', 'Firefox') { $Ustawienia["Instaluj$p"] = ($p -eq $przegladarka) }
    foreach ($a in $Ustawienia.OdchudzonyPomija) { $Ustawienia["Instaluj$a"] = $false }
    Napisz "Tryb odchudzony (RAM: $([math]::Round($ram, 1)) GB, dysk: $([math]::Round($dysk)) GB): przeglądarka $przegladarka, bez: $($Ustawienia.OdchudzonyPomija -join ', ')" 'Cyan'
}
Ustaw-Tryb-Odchudzony

$sciezkiFirefox = "$env:ProgramFiles\Mozilla Firefox\firefox.exe", "${env:ProgramFiles(x86)}\Mozilla Firefox\firefox.exe"
$sciezkiChrome  = "$env:ProgramFiles\Google\Chrome\Application\chrome.exe", "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe"
$sciezkiEdge    = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe", "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe"
function Istnieje([string[]]$sciezki) { foreach ($s in $sciezki) { if (Test-Path $s) { return $true } }; return $false }

$jestDotNet     = Test-Path "$env:ProgramFiles\dotnet\shared\Microsoft.WindowsDesktop.App\10.*"
$jestNaskDesk   = [bool](Zainstalowane 'Nask*Desk*' | Where-Object { $_.DisplayVersion -notlike '1.*' })
$jestQuickScan  = [bool](Zainstalowane 'QuickScan*')
$jestLibre      = [bool](Zainstalowane 'LibreOffice*')
$jestOpen       = [bool](Zainstalowane '*OpenOffice*')
$jestAcrobat    = [bool](Zainstalowane 'Adobe Acrobat*')
$jest7Zip       = [bool](Zainstalowane '7-Zip*')

# Madkom Sygnatura: instalator z paczki, np. MadkomSygnaturaSetup-v1.2.2-x64.msi.
# Instalujemy, gdy jej nie ma albo zainstalowana wersja jest starsza niż w paczce.
function Wersja([string]$tekst) { $v = $null; if ([version]::TryParse($tekst, [ref]$v)) { $v } else { [version]'0.0' } }
$msiSygnatura = Get-ChildItem -LiteralPath (Join-Path $Docelowy 'aplikacje') -Filter 'MadkomSygnaturaSetup-v*.msi' -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -match '-v(\d+(\.\d+)+)' } |
    Sort-Object { Wersja ([regex]::Match($_.Name, '-v(\d+(\.\d+)+)').Groups[1].Value) } -Descending |
    Select-Object -First 1
$wersjaSygnatury = if ($msiSygnatura) { Wersja ([regex]::Match($msiSygnatura.Name, '-v(\d+(\.\d+)+)').Groups[1].Value) }
$jestSygnatura  = [bool](Zainstalowane '*SIDAS Podpis Elektroniczny*' |
                         Where-Object { $wersjaSygnatury -and (Wersja $_.DisplayVersion) -ge $wersjaSygnatury })

$doZrobienia = @()
if ($Ustawienia.InstalujDotNet    -and -not $jestDotNet)                    { $doZrobienia += 'DotNet' }
if ($Ustawienia.InstalujFirefox   -and -not (Istnieje $sciezkiFirefox))     { $doZrobienia += 'Firefox' }
if ($Ustawienia.InstalujChrome    -and -not (Istnieje $sciezkiChrome))      { $doZrobienia += 'Chrome' }
if ($Ustawienia.InstalujEdge      -and -not (Istnieje $sciezkiEdge))        { $doZrobienia += 'Edge' }
if ($Ustawienia.InstalujNaskDesk  -and ($Aktualizuj -or -not $jestNaskDesk))  { $doZrobienia += 'NaskDesk' }
if ($Ustawienia.InstalujQuickScan -and ($Aktualizuj -or -not $jestQuickScan)) { $doZrobienia += 'QuickScan' }
if ($Ustawienia.InstalujLibreOffice -and -not $jestLibre)                 { $doZrobienia += 'LibreOffice' }
if ($Ustawienia.InstalujOpenOffice  -and -not $jestOpen)                  { $doZrobienia += 'OpenOffice' }
if ($Ustawienia.InstalujAcrobat     -and -not $jestAcrobat)               { $doZrobienia += 'Acrobat' }
if ($Ustawienia.Instaluj7Zip        -and -not $jest7Zip)                  { $doZrobienia += '7-Zip' }
if ($Ustawienia.InstalujSygnatura) {
    if (-not $msiSygnatura) { $Bledy.Add('Madkom Sygnatura - brak instalatora MadkomSygnaturaSetup-v*.msi w folderze aplikacje paczki') }
    elseif (-not $jestSygnatura) { $doZrobienia += 'Sygnatura' }
}

if ($Wylacz -and $Ustawienia.AktualizacjeProgramow -and (Czekaj-Na-Internet 'github.com')) {
    $nowsze = @(Nieaktualne-Programy | Where-Object { $_ -notin $doZrobienia })
    if ($nowsze.Count) { Utworz-Punkt-Przywracania; $doZrobienia += $nowsze }
}

if ($doZrobienia.Count -eq 0) {
    Napisz 'Wszystkie aplikacje są już zainstalowane.' 'Green'
} else {
    Napisz "Do zainstalowania: $($doZrobienia -join ', ')" 'Cyan'
    if ($Kontrola -and ($doZrobienia | Where-Object { $_ -ne 'Sygnatura' }) -and -not (Czekaj-Na-Internet)) {
        Napisz 'Brak internetu - spróbuję przy następnym uruchomieniu (Madkom Sygnatura instaluje się z dysku).' 'Yellow'
        $doZrobienia = @($doZrobienia | Where-Object { $_ -eq 'Sygnatura' })
    }
}

# =====================================================================
#  3. Instalacja
# =====================================================================
# Miejsce potrzebne na pobranie i instalację (GB, z zapasem)
$PotrzebneGB = @{ DotNet = 1; Firefox = 1; Chrome = 2; Edge = 2; NaskDesk = 2; QuickScan = 1; LibreOffice = 3
                  OpenOffice = 2; Acrobat = 4; '7-Zip' = 0.5; Sygnatura = 0.5 }
foreach ($co in $doZrobienia) {
    if ([double]$Ustawienia.MinWolneGB -gt 0) {
        $wolne = try { Wolne-Miejsce } catch { $null }
        $trzeba = $PotrzebneGB[$co] + [double]$Ustawienia.MinWolneGB
        if ($null -ne $wolne -and $wolne -lt $trzeba) {
            $Bledy.Add("$co - za mało miejsca na dysku $($env:SystemDrive) (wolne $([math]::Round($wolne, 1)) GB, potrzeba $trzeba GB)")
            Napisz "$co - pomijam, za mało miejsca na dysku." 'Yellow'
            continue
        }
    }
    try {
        switch ($co) {
            'DotNet' {
                Napisz '.NET 10 Desktop Runtime (x64) - wymagany przez QuickScan' 'Cyan'
                $exe = Join-Path $Pobrane 'windowsdesktop-runtime-win-x64.exe'
                Pobierz $Adresy.DotNet $exe
                $p = Start-Process -FilePath $exe -ArgumentList '/install', '/quiet', '/norestart' -Wait -PassThru
                if ($p.ExitCode -in 0, 1641, 3010) { Napisz '  .NET - zainstalowano.' 'Green' }
                else { $Bledy.Add(".NET Desktop Runtime - kod $($p.ExitCode)") }
            }
            'Firefox' {
                Napisz 'Mozilla Firefox' 'Cyan'
                $msi = Join-Path $Pobrane 'firefox.msi'
                Pobierz $Adresy.Firefox $msi
                Instaluj-Msi $msi 'Firefox' @('DESKTOP_SHORTCUT=false')
            }
            'Chrome' {
                Napisz 'Google Chrome' 'Cyan'
                $msi = Join-Path $Pobrane 'chrome.msi'
                Pobierz $Adresy.Chrome $msi
                Instaluj-Msi $msi 'Chrome'
            }
            'Edge' {
                Napisz 'Microsoft Edge' 'Cyan'
                $msi = Join-Path $Pobrane 'edge.msi'
                Pobierz $Adresy.Edge $msi
                Instaluj-Msi $msi 'Edge'
            }
            'NaskDesk' {
                Napisz 'NASK Desk 2.0 (EZD RP)' 'Cyan'
                # Wymóg NASK: przed NASK Desk 2.0 odinstalować NASK Desk 1.x i FileMonitor
                Zainstalowane '*FileMonitor*' | ForEach-Object { Odinstaluj-Msi $_ }
                Zainstalowane 'Nask*Desk*' | Where-Object { $_.DisplayVersion -like '1.*' } | ForEach-Object { Odinstaluj-Msi $_ }
                $netFx = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full' -ErrorAction SilentlyContinue).Release
                if ($netFx -lt 528040) {
                    $Bledy.Add('NASK Desk wymaga .NET Framework 4.8 - zaktualizuj Windows (Windows Update) i uruchom skrypt ponownie.')
                    break
                }
                $zip = Join-Path $Pobrane 'naskdesk.zip'
                Pobierz $Adresy.NaskDesk $zip
                Instaluj-Msi (Rozpakuj-Msi $zip (Join-Path $Pobrane 'naskdesk')) 'NaskDesk' @('ALLUSERS=1')
            }
            'QuickScan' {
                Napisz 'QuickScan (EZD RP)' 'Cyan'
                $zip = Join-Path $Pobrane 'quickscan.zip'
                Pobierz $Adresy.QuickScan $zip
                Instaluj-Msi (Rozpakuj-Msi $zip (Join-Path $Pobrane 'quickscan')) 'QuickScan' @('ALLUSERS=1')
            }
            'LibreOffice' {
                $v = Najnowsza-Wersja $Adresy.LibreOffice 'href="(\d+\.\d+\.\d+)/"'
                Napisz "LibreOffice $v" 'Cyan'
                $msi = Join-Path $Pobrane 'libreoffice.msi'
                Pobierz "$($Adresy.LibreOffice)$v/win/x86_64/LibreOffice_$($v)_Win_x86-64.msi" $msi
                # Skrót na pulpicie publicznym. Pliki Microsoft Office (.docx, .xlsx...) LibreOffice
                # przejmuje tylko wtedy, gdy na komputerze nie ma Microsoft Office.
                $jestOffice = (Test-Path 'HKLM:\SOFTWARE\Classes\Word.Application') -or
                              [bool](Zainstalowane 'Microsoft Office*') -or [bool](Zainstalowane 'Microsoft 365*')
                $typyMso = if ($jestOffice) { 'REGISTER_NO_MSO_TYPES=1' } else { 'REGISTER_ALL_MSO_TYPES=1' }
                Instaluj-Msi $msi 'LibreOffice' @('ALLUSERS=1', 'CREATEDESKTOPLINK=1', $typyMso,
                                                  'ISCHECKFORPRODUCTUPDATES=0', 'QUICKSTART=0', 'REBOOTYESNO=No')
            }
            'OpenOffice' {
                $v = Najnowsza-Wersja $Adresy.OpenOffice 'href="(4\.\d+\.\d+)/"'
                Napisz "Apache OpenOffice $v (polski)" 'Cyan'
                $exe = Join-Path $Pobrane 'openoffice.exe'
                Pobierz "$($Adresy.OpenOffice)$v/binaries/pl/Apache_OpenOffice_$($v)_Win_x86_install_pl.exe" $exe
                # Instalator to opakowanie NSIS: najpierw tylko rozpakowanie (/EXTRACTONLY=ON),
                # potem biblioteki Visual C++ 2008 i cicha instalacja MSI z własnym dziennikiem.
                $folderOO = Join-Path $Pobrane 'openoffice'
                Remove-Item -LiteralPath $folderOO -Recurse -Force -ErrorAction SilentlyContinue
                Start-Process -FilePath $exe -ArgumentList '/S', '/EXTRACTONLY=ON', "/D=$folderOO" -Wait | Out-Null
                $msiOO = Get-ChildItem -LiteralPath $folderOO -Filter 'openoffice*.msi' -ErrorAction SilentlyContinue | Select-Object -First 1
                if (-not $msiOO) { throw "Nie udało się rozpakować instalatora OpenOffice do $folderOO" }
                $vc = Join-Path $folderOO 'redist\vcredist_x86.exe'
                if (Test-Path -LiteralPath $vc) { Start-Process -FilePath $vc -ArgumentList '/q', '/norestart' -Wait | Out-Null }
                Instaluj-Msi $msiOO.FullName 'OpenOffice' @('ALLUSERS=1', 'CREATEDESKTOPLINK=1', 'REBOOT=ReallySuppress')
            }
            'Acrobat' {
                # Darmowy Adobe Acrobat Reader 64-bit (wielojęzyczny - po polsku w polskim Windows).
                # Numer najnowszej wersji podaje serwis Adobe, np. 26.003.22210 -> plik ...2600322210_MUI.exe
                $info = Invoke-RestMethod -Uri $Adresy.AcrobatWersja -UseBasicParsing -TimeoutSec 60
                $v = ($info.products.reader | Where-Object { $_.displayName -like '*64*bit*' } | Select-Object -First 1).version
                if (-not $v) { throw 'serwis Adobe nie podał numeru wersji Readera' }
                $nr = $v -replace '\.', ''
                Napisz "Adobe Acrobat Reader $v (ok. 800 MB)" 'Cyan'
                $exe = Join-Path $Pobrane 'acrobat-reader.exe'
                Pobierz "$($Adresy.Acrobat)$nr/AcroRdrDCx64$($nr)_MUI.exe" $exe
                Napisz '  instaluję Adobe Acrobat Reader...'
                $p = Start-Process -FilePath $exe -ArgumentList '/sAll', '/rs', '/msi', 'EULA_ACCEPT=YES' -Wait -PassThru
                if ($p.ExitCode -in 0, 1641, 3010) { Napisz '  Adobe Acrobat Reader - zainstalowano.' 'Green' }
                else { $Bledy.Add("Adobe Acrobat Reader - instalator zwrócił kod $($p.ExitCode)") }
            }
            '7-Zip' {
                # Najnowszy instalator MSI z GitHuba autora; gdy się nie uda - ze strony 7-zip.org
                $adres7z = $null
                try {
                    $wydanie = Invoke-RestMethod -Uri $Adresy.SiedemZip -UserAgent 'SalaSzkolen' -UseBasicParsing -TimeoutSec 60
                    $adres7z = ($wydanie.assets | Where-Object { $_.name -match '^7z\d+-x64\.msi$' } | Select-Object -First 1).browser_download_url
                } catch { }
                if (-not $adres7z) {
                    $strona = Join-Path $Pobrane '7zip.html'
                    Pobierz $Adresy.SiedemZipStrona $strona
                    $plik7z = [regex]::Match((Get-Content -LiteralPath $strona -Raw), 'a/7z\d+-x64\.msi').Value
                    if (-not $plik7z) { throw 'nie znalazłem instalatora 7-Zip' }
                    $adres7z = "https://www.7-zip.org/$plik7z"
                }
                Napisz "7-Zip ($(Split-Path $adres7z -Leaf))" 'Cyan'
                $msi = Join-Path $Pobrane '7zip.msi'
                Pobierz $adres7z $msi
                Instaluj-Msi $msi '7-Zip'
            }
            'Sygnatura' {
                Napisz "Madkom Sygnatura (SIDAS Podpis Elektroniczny) $wersjaSygnatury" 'Cyan'
                # ADDLOCAL=ALL - razem z autostartem komponentu przy starcie Windows
                Instaluj-Msi $msiSygnatura.FullName 'MadkomSygnatura' @('ALLUSERS=1', 'ADDLOCAL=ALL')
            }
        }
    } catch {
        $Bledy.Add("$co - $($_.Exception.Message)")
        Napisz "  $co - BŁĄD: $($_.Exception.Message)" 'Red'
    }
}
Remove-Item -LiteralPath $Pobrane -Recurse -Force -ErrorAction SilentlyContinue

# Po instalacji, żeby zamienniki (LibreOffice, wybrana przeglądarka) były już na miejscu
$zbedne = @(Zbedne-Programy)
if ($zbedne.Count) {
    Utworz-Punkt-Przywracania
    foreach ($co in $zbedne) {
        try { Odinstaluj-Program $co } catch { $Bledy.Add("$co - odinstalowanie: $($_.Exception.Message)") }
    }
}

# =====================================================================
#  4. Pulpit publiczny i Edge (żeby instalatory nie dokładały ikon)
# =====================================================================
Utworz-Klucz 'HKLM:\SOFTWARE\Policies\Microsoft\EdgeUpdate'
Set-ItemProperty -Path 'HKLM:\SOFTWARE\Policies\Microsoft\EdgeUpdate' -Name 'CreateDesktopShortcutDefault' -Value 0 -Type DWord

if ($Ustawienia.CzyscPulpitPubliczny) {
    # Skróty do programów zostają (instalatory kładą tu Chrome, OpenOffice, LibreOffice...),
    # usuwane są inne pliki i foldery.
    $publiczny = [Environment]::GetFolderPath('CommonDesktopDirectory')
    $powlokaP = New-Object -ComObject WScript.Shell
    Get-ChildItem -LiteralPath $publiczny -Force -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -ne 'desktop.ini' } |
        ForEach-Object {
            if (-not $_.PSIsContainer -and $_.Extension -in '.lnk', '.appref-ms') {
                $cel = if ($_.Extension -eq '.lnk') { $powlokaP.CreateShortcut($_.FullName).TargetPath } else { '' }
                if (-not $cel -or ($cel -match '\.(exe|msc|cpl)$' -and (Test-Path -LiteralPath $cel))) { return }
            }
            Remove-Item -LiteralPath $_.FullName -Recurse -Force -ErrorAction SilentlyContinue
            Napisz "Pulpit publiczny: usunięto $($_.Name)"
        }
}

# Skrót "Aktualizuj salę" - na pulpicie publicznym, więc uczestnik go nie usunie.
# W prawym górnym rogu ustawia go sprzątanie przy logowaniu.
if ($Ustawienia.SkrotAktualizacji) {
    try {
        $lnk = (New-Object -ComObject WScript.Shell).CreateShortcut($SkrotAktualizacji)
        $lnk.TargetPath   = "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe"
        $lnk.Arguments    = "-NoProfile -ExecutionPolicy Bypass -File `"$Docelowy\instaluj.ps1`" -PobierzPaczke"
        $lnk.Description  = 'Pobiera paczkę sali szkoleniowej z GitHuba i instaluje ją na nowo (administrator)'
        $lnk.IconLocation = "$Ikona,0"
        $lnk.Save()
        # Bit "Uruchom jako administrator" w nagłówku pliku .lnk
        $bajty = [IO.File]::ReadAllBytes($SkrotAktualizacji)
        $bajty[0x15] = $bajty[0x15] -bor 0x20
        [IO.File]::WriteAllBytes($SkrotAktualizacji, $bajty)
    } catch { $Bledy.Add("Skrót Aktualizuj salę - $($_.Exception.Message)") }
} else {
    Remove-Item -LiteralPath $SkrotAktualizacji -Force -ErrorAction SilentlyContinue
}

# =====================================================================
#  5. Ustawienia systemu (przy instalacji i każdej kontroli - wracają, gdy ktoś je zmieni)
# =====================================================================
try {
    Ustaw-Zasady
    Napisz 'Zasady przeglądarek i Windows: ustawione.'
} catch { $Bledy.Add("Zasady (rejestr) - $($_.Exception.Message)") }
try { Ustaw-Blokady } catch { $Bledy.Add("Blokada ustawień - $($_.Exception.Message)") }

# Znacznik dla sprzątania: na tym komputerze wyłącz animacje i zbędny autostart
$ZnacznikOdchudzony = Join-Path $Docelowy 'tryb-odchudzony.txt'
if ($Odchudzony -and $Ustawienia.OdchudzonyOszczedzanie) {
    Set-Content -LiteralPath $ZnacznikOdchudzony -Value 'Tryb odchudzony - plik tworzy instaluj.ps1' -Encoding UTF8
    try { Wylacz-Autostart } catch { $Bledy.Add("Autostart - $($_.Exception.Message)") }
} else {
    Remove-Item -LiteralPath $ZnacznikOdchudzony -Force -ErrorAction SilentlyContinue
}

if ($Ustawienia.UstawieniaRegionalne -and $Ustawienia.StrefaCzasowa) {
    try {
        if ((Get-TimeZone).Id -ne $Ustawienia.StrefaCzasowa) {
            Set-TimeZone -Id $Ustawienia.StrefaCzasowa
            Napisz "Strefa czasowa: $($Ustawienia.StrefaCzasowa)" 'Cyan'
        }
    } catch { $Bledy.Add("Strefa czasowa - $($_.Exception.Message)") }
}

# --- Klawiatura: ekran logowania i konto, na którym działa instalacja --------------
# Układ z ekranu logowania przechodzi do sesji użytkownika, więc też musi być dobry.
if ($Ustawienia.UstawieniaRegionalne) {
    try {
        . (Join-Path $Docelowy 'klawiatura.ps1')
        $uklad = if ($Ustawienia.UkladKlawiatury) { $Ustawienia.UkladKlawiatury } else { '0415:00000415' }
        if (Uklad-W-Rejestrze 'Registry::HKEY_USERS\.DEFAULT' $uklad) { Napisz "Klawiatura na ekranie logowania: poprawiona ($uklad)." 'Cyan' }
        if (-not $JestSystem -and $Ustawienia.KontaPominiete -notcontains $env:USERNAME) { Napisz (Ustaw-Klawiature $uklad) 'Cyan' }
    } catch { $Bledy.Add("Klawiatura - $($_.Exception.Message)") }
}

# --- Zegar: synchronizacja z serwerami czasu -----------------------------------
if ($Ustawienia.SynchronizujZegar) {
    try {
        Set-Service -Name w32time -StartupType Automatic
        $klucz = 'HKLM:\SYSTEM\CurrentControlSet\Services\W32Time\Config'
        # Bez limitu korekty - domyślnie Windows nie poprawia zegara rozjechanego o wiele godzin
        Set-ItemProperty -LiteralPath $klucz -Name 'MaxPosPhaseCorrection' -Value 0xFFFFFFFF -Type DWord
        Set-ItemProperty -LiteralPath $klucz -Name 'MaxNegPhaseCorrection' -Value 0xFFFFFFFF -Type DWord
        if ((Get-Service -Name w32time).Status -ne 'Running') { Start-Service -Name w32time }
        $wDomenie = [bool](Get-CimInstance -ClassName Win32_ComputerSystem).PartOfDomain
        if (-not $wDomenie -and $Ustawienia.SerweryCzasu) {
            $serwery = ($Ustawienia.SerweryCzasu -split '[,; ]+' | Where-Object { $_ } | ForEach-Object { "$_,0x9" }) -join ' '
            Uruchom-Program 'w32tm.exe' @('/config', "/manualpeerlist:$serwery", '/syncfromflags:manual', '/update') | Out-Null
        } else {
            Uruchom-Program 'w32tm.exe' @('/config', '/update') | Out-Null
        }
        $wynik = ''
        for ($proba = 1; $proba -le 3; $proba++) {   # tuż po zmianie ustawień usługa potrzebuje chwili
            Start-Sleep -Seconds 3
            $wynik = Uruchom-Program 'w32tm.exe' @('/resync', '/force')
            if ($LASTEXITCODE -eq 0) { break }
        }
        if ($LASTEXITCODE -eq 0) { Napisz "Zegar zsynchronizowany: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" }
        else { Napisz "Zegar: synchronizacja nieudana (Windows spróbuje sam później) - $($wynik -replace '\s+', ' ')" 'Yellow' }
    } catch { Napisz "Zegar: $($_.Exception.Message)" 'Yellow' }
}

# --- Kosz bezpieczeństwa: założenie i porządki --------------------------------
if ($Ustawienia.KoszBezpieczenstwa) {
    try {
        if (-not (Test-Path -LiteralPath $KoszGlowny)) {
            New-Item -ItemType Directory -Path $KoszGlowny | Out-Null
            # Administratorzy i SYSTEM - pełny dostęp; Użytkownicy - tylko zakładanie folderów
            # i wkładanie plików (bez przeglądania zawartości)
            Uruchom-Program 'icacls.exe' @($KoszGlowny, '/inheritance:r', '/grant:r', '*S-1-5-32-544:(OI)(CI)F',
                                           '*S-1-5-18:(OI)(CI)F', '*S-1-5-32-545:(CI)(AD,WD,X,RA)') | Out-Null
            $k = Get-Item -LiteralPath $KoszGlowny -Force
            $k.Attributes = $k.Attributes -bor [IO.FileAttributes]::Hidden
            Napisz "Kosz bezpieczeństwa: $KoszGlowny" 'Cyan'
        }
        function Usun-Z-Kosza($folder) {
            try { [IO.Directory]::Delete($folder.FullName, $true) }
            catch { Remove-Item -LiteralPath $folder.FullName -Recurse -Force -ErrorAction SilentlyContinue }
        }
        $wpisy = @(Get-ChildItem -LiteralPath $KoszGlowny -Directory -Force -ErrorAction SilentlyContinue | Sort-Object CreationTime)
        $granica = (Get-Date).AddDays(-[int]$Ustawienia.DniWKoszu)
        $zostaja = @()
        foreach ($w in $wpisy) { if ($w.CreationTime -lt $granica) { Usun-Z-Kosza $w } else { $zostaja += $w } }
        $limit = [double]$Ustawienia.KoszMaksGB * 1GB
        if ($limit -gt 0 -and $zostaja.Count) {
            $rozmiary = foreach ($w in $zostaja) {
                [pscustomobject]@{ Folder = $w; Bajty = [long](Get-ChildItem -LiteralPath $w.FullName -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum }
            }
            $suma = [long]($rozmiary | Measure-Object Bajty -Sum).Sum
            foreach ($r in $rozmiary) {   # od najstarszych
                if ($suma -le $limit) { break }
                Usun-Z-Kosza $r.Folder; $suma -= $r.Bajty
            }
        }
    } catch { Napisz "Kosz bezpieczeństwa: $($_.Exception.Message)" 'Yellow' }
}

# --- Raz na kilka dni: pliki tymczasowe Windows ---------------------------------
# (pliki tymczasowe i pamięć podręczną przeglądarek kont czyści sprzątanie przy logowaniu)
if ([int]$Ustawienia.CzyszczenieCoDni -gt 0) {
    $znacznik = Join-Path $Logi 'ostatnie-czyszczenie.txt'
    $ostatnio = [datetime]::MinValue
    try { $ostatnio = [datetime]::ParseExact((Get-Content -LiteralPath $znacznik -TotalCount 1), 'yyyy-MM-dd', $null) } catch { }
    if ((Get-Date).Date -ge $ostatnio.AddDays([int]$Ustawienia.CzyszczenieCoDni)) {
        $granica = (Get-Date).AddDays(-2)   # świeżych plików nie ruszamy - mogą być w użyciu
        $zwolniono = 0
        foreach ($folder in "$env:WINDIR\Temp", "$env:ProgramData\Microsoft\Windows\WER\ReportArchive",
                            "$env:ProgramData\Microsoft\Windows\WER\ReportQueue") {
            Get-ChildItem -LiteralPath $folder -Force -ErrorAction SilentlyContinue |
                Where-Object { $_.LastWriteTime -lt $granica -and $_.Name -notlike 'SalaSzkolen*' } | ForEach-Object {
                    $rozmiar = if ($_.PSIsContainer) {
                        (Get-ChildItem -LiteralPath $_.FullName -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
                    } else { $_.Length }
                    try {
                        if ($_.PSIsContainer) { [IO.Directory]::Delete($_.FullName, $true) } else { Remove-Item -LiteralPath $_.FullName -Force -ErrorAction Stop }
                        $zwolniono += [long]$rozmiar
                    } catch { }   # plik w użyciu - zostaje do następnego razu
                }
        }
        # Pamięć podręczna Optymalizacji dostarczania (pobrane aktualizacje dzielone w sieci)
        try { Delete-DeliveryOptimizationCache -Force -ErrorAction Stop } catch { }
        Set-Content -LiteralPath $znacznik -Value (Get-Date -Format 'yyyy-MM-dd')
        Napisz "Czyszczenie plików tymczasowych Windows: zwolniono $([math]::Round($zwolniono / 1MB)) MB."
    }
}

if ($Ustawienia.BezUsypiania) {
    # Zasilanie z sieci: ekran nie gaśnie, komputer nie usypia (na baterii bez zmian)
    foreach ($co in 'monitor-timeout-ac', 'standby-timeout-ac', 'hibernate-timeout-ac') {
        Uruchom-Program 'powercfg.exe' @('/change', $co, '0') | Out-Null
    }
}

if ($Ustawienia.DrukarkaPdf) {
    try {
        $funkcja = Get-WindowsOptionalFeature -Online -FeatureName 'Printing-PrintToPDFServices-Features' -ErrorAction Stop
        if ($funkcja.State -ne 'Enabled') {
            Napisz 'Włączam drukarkę Microsoft Print to PDF' 'Cyan'
            Enable-WindowsOptionalFeature -Online -FeatureName 'Printing-PrintToPDFServices-Features' -All -NoRestart -ErrorAction Stop | Out-Null
        }
    } catch { $Bledy.Add("Microsoft Print to PDF - $($_.Exception.Message)") }
}

# --- Domyślne programy -----------------------------------------------------
# Plik skojarzeń (jak z "dism /Export-DefaultAppAssociations"), stosowany przez Windows
# przy każdym logowaniu (zasada DefaultAssociationsConfiguration) i dla nowych kont (dism).
# Program dobierany po identyfikatorze (ProgId), który instalator zarejestrował dla rozszerzenia.
function Program-Dla([string]$rozszerzenie, [string]$wzor) {
    $klucz = "HKLM:\SOFTWARE\Classes\$rozszerzenie"
    $kandydaci = @()
    $domyslny = (Get-ItemProperty -LiteralPath $klucz -ErrorAction SilentlyContinue).'(default)'
    if ($domyslny) { $kandydaci += $domyslny }
    $lista = Get-Item -LiteralPath "$klucz\OpenWithProgids" -ErrorAction SilentlyContinue
    if ($lista) { $kandydaci += $lista.GetValueNames() }
    $kandydaci | Where-Object { $_ -like $wzor -and (Test-Path -LiteralPath "HKLM:\SOFTWARE\Classes\$_") } | Select-Object -First 1
}
$PlikSkojarzen = Join-Path $Docelowy 'domyslne-programy.xml'
if ($Ustawienia.DomyslneProgramy) {
    $mapa = [ordered]@{}
    foreach ($r in '.odt', '.ott', '.ods', '.ots', '.odp', '.otp', '.odg') { $mapa[$r] = 'LibreOffice*' }
    # Pliki Microsoft Office -> LibreOffice tylko wtedy, gdy nie ma danego programu Office
    if (-not (Test-Path 'HKLM:\SOFTWARE\Classes\Word.Application'))       { foreach ($r in '.doc', '.docx', '.rtf') { $mapa[$r] = 'LibreOffice*' } }
    if (-not (Test-Path 'HKLM:\SOFTWARE\Classes\Excel.Application'))      { foreach ($r in '.xls', '.xlsx') { $mapa[$r] = 'LibreOffice*' } }
    if (-not (Test-Path 'HKLM:\SOFTWARE\Classes\PowerPoint.Application')) { foreach ($r in '.ppt', '.pptx') { $mapa[$r] = 'LibreOffice*' } }
    # Bez Acrobata PDF otwiera Edge
    $mapa['.pdf'] = if (Zainstalowane 'Adobe Acrobat*') { 'Acro*' } else { 'MSEdgePDF' }
    $wiersze = foreach ($r in $mapa.Keys) {
        $progId = Program-Dla $r $mapa[$r]
        if ($progId) {
            $aplikacja = if ($mapa[$r] -eq 'Acro*') { 'Adobe Acrobat Reader' } elseif ($r -eq '.pdf') { 'Microsoft Edge' } else { 'LibreOffice' }
            "  <Association Identifier=`"$r`" ProgId=`"$progId`" ApplicationName=`"$aplikacja`" />"
        }
    }
    if ($wiersze) {
        $xml = "<?xml version=`"1.0`" encoding=`"UTF-8`"?>`r`n<DefaultAssociations>`r`n" + ($wiersze -join "`r`n") + "`r`n</DefaultAssociations>`r`n"
        $stary = if (Test-Path -LiteralPath $PlikSkojarzen) { [IO.File]::ReadAllText($PlikSkojarzen) } else { '' }
        if ($xml -ne $stary) {
            [IO.File]::WriteAllText($PlikSkojarzen, $xml, (New-Object Text.UTF8Encoding($false)))
            Uruchom-Program 'dism.exe' @('/Online', "/Import-DefaultAppAssociations:$PlikSkojarzen") | Out-Null
            Napisz "Domyślne programy: $(@($wiersze).Count) typów plików (LibreOffice, Acrobat Reader)" 'Cyan'
        }
        Utworz-Klucz $KluczSkojarzen
        Set-ItemProperty -LiteralPath $KluczSkojarzen -Name 'DefaultAssociationsConfiguration' -Value $PlikSkojarzen -Type String
    }
} else {
    Remove-ItemProperty -LiteralPath $KluczSkojarzen -Name 'DefaultAssociationsConfiguration' -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $PlikSkojarzen -Force -ErrorAction SilentlyContinue
}

# =====================================================================
#  6. Autostart i zadanie startowe (tylko pełna instalacja)
# =====================================================================
if (-not $Kontrola) {
    Napisz 'Dodaję sprzątanie pulpitu do Autostartu (dla wszystkich kont)' 'Cyan'
    $powloka = New-Object -ComObject WScript.Shell
    $lnk = $powloka.CreateShortcut($SkrotAutostartu)
    $lnk.TargetPath  = "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe"
    $lnk.Arguments   = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$Docelowy\sprzatanie.ps1`""
    $lnk.WindowStyle = 7          # zminimalizowane
    $lnk.Description = 'Sprzątanie pulpitu po szkoleniu'
    $lnk.IconLocation = "$Ikona,0"
    $lnk.Save()

    if ($Ustawienia.KontrolaPrzyStarcie) {
        $kiedy = 'przy starcie komputera'
        $wyzwalacze = @(New-ScheduledTaskTrigger -AtStartup)
        $wyzwalacze[0].Delay = 'PT2M'
        if ($Ustawienia.GodzinaKontroli) {
            $wyzwalacze += New-ScheduledTaskTrigger -Daily -At $Ustawienia.GodzinaKontroli
            $kiedy += " i codziennie o $($Ustawienia.GodzinaKontroli)"
        }
        Napisz "Tworzę zadanie '$NazwaZadania' ($kiedy, konto SYSTEM)" 'Cyan'
        $akcja = New-ScheduledTaskAction -Execute 'powershell.exe' `
                 -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$Docelowy\instaluj.ps1`" -Kontrola"
        $konto = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
        $opcje = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
                 -ExecutionTimeLimit (New-TimeSpan -Hours 4)
        # -Force zamiast usuwania zadania: instalacja uruchomiona przez automatyczną aktualizację
        # działa wewnątrz tego zadania i nie może go skasować
        Register-ScheduledTask -TaskName $NazwaZadania -Action $akcja -Trigger $wyzwalacze -Principal $konto -Settings $opcje -Force `
            -Description 'Sala szkoleniowa: doinstalowuje brakujące aplikacje, przywraca ustawienia i pobiera nową paczkę (automatyczna aktualizacja).' | Out-Null
    } else {
        Unregister-ScheduledTask -TaskName $NazwaZadania -Confirm:$false -ErrorAction SilentlyContinue
    }

    if ([int]$Ustawienia.BezczynnoscMinut -gt 0) {
        Napisz "Tworzę zadania wyłączania po $($Ustawienia.BezczynnoscMinut) min bezczynności" 'Cyan'
        $akcja = New-ScheduledTaskAction -Execute 'powershell.exe' `
                 -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$Docelowy\instaluj.ps1`" -Bezczynnosc"
        $konto = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
        $opcje = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Hours 4)
        Register-ScheduledTask -TaskName $NazwaBezczynnosci -Action $akcja -Principal $konto -Settings $opcje -Force `
            -Description 'Sala szkoleniowa: aktualizacje i wyłączenie nieużywanego komputera. Uruchamia je pomiar bezczynności.' | Out-Null
        # Zwykły użytkownik może to zadanie uruchomić (nie zmienić) - pomiar działa na jego koncie
        $harmonogram = New-Object -ComObject Schedule.Service
        $harmonogram.Connect()
        $harmonogram.GetFolder('\').GetTask($NazwaBezczynnosci).SetSecurityDescriptor('D:(A;;FA;;;BA)(A;;FA;;;SY)(A;;GRGX;;;BU)', 0)

        # conhost --headless: bez okna migającego co 5 minut
        $akcja = New-ScheduledTaskAction -Execute "$env:WINDIR\System32\conhost.exe" `
                 -Argument "--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$Docelowy\bezczynnosc.ps1`""
        $wyzwalacz = New-ScheduledTaskTrigger -Once -At (Get-Date).Date -RepetitionInterval (New-TimeSpan -Minutes 5)
        $konto = New-ScheduledTaskPrincipal -GroupId 'S-1-5-32-545' -RunLevel Limited
        $opcje = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -MultipleInstances IgnoreNew `
                 -ExecutionTimeLimit (New-TimeSpan -Hours 5)
        Register-ScheduledTask -TaskName $NazwaPomiaru -Action $akcja -Trigger $wyzwalacz -Principal $konto -Settings $opcje -Force `
            -Description 'Sala szkoleniowa: co 5 minut sprawdza, czy ktoś używa komputera.' | Out-Null
    } else {
        foreach ($n in $NazwaPomiaru, $NazwaBezczynnosci) { Unregister-ScheduledTask -TaskName $n -Confirm:$false -ErrorAction SilentlyContinue }
    }

    # Zadanie zostaje też przy wyłączonej blokadzie - wtedy przy logowaniu zdejmuje zasady z kont
    Napisz "Tworzę zadanie '$NazwaBlokad' (przy logowaniu, konto SYSTEM)" 'Cyan'
    $akcja = New-ScheduledTaskAction -Execute 'powershell.exe' `
             -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$Docelowy\instaluj.ps1`" -Blokady"
    $konto = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
    $opcje = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -MultipleInstances Queue `
             -ExecutionTimeLimit (New-TimeSpan -Minutes 5)
    Register-ScheduledTask -TaskName $NazwaBlokad -Action $akcja -Trigger (New-ScheduledTaskTrigger -AtLogOn) -Principal $konto -Settings $opcje -Force `
        -Description 'Sala szkoleniowa: uczestnik nie zmieni tapety ani wybranych ustawień Windows.' | Out-Null

    if ($Ustawienia.GodzinaWylaczenia) {
        Napisz "Tworzę zadanie '$NazwaWylaczania' (codziennie o $($Ustawienia.GodzinaWylaczenia): aktualizacje i wyłączenie)" 'Cyan'
        $akcja = New-ScheduledTaskAction -Execute 'powershell.exe' `
                 -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$Docelowy\instaluj.ps1`" -Wylacz"
        $wyzwalacz = New-ScheduledTaskTrigger -Daily -At $Ustawienia.GodzinaWylaczenia
        $konto = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
        # Bez "uruchom jak najszybciej po pominięciu" - komputer włączony rano nie może się wyłączyć
        $opcje = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
                 -ExecutionTimeLimit (New-TimeSpan -Hours 4)
        Register-ScheduledTask -TaskName $NazwaWylaczania -Action $akcja -Trigger $wyzwalacz -Principal $konto -Settings $opcje -Force `
            -Description 'Sala szkoleniowa: wieczorem pobiera nową paczkę, instaluje aktualizacje Windows i wyłącza komputer.' | Out-Null
    } else {
        Unregister-ScheduledTask -TaskName $NazwaWylaczania -Confirm:$false -ErrorAction SilentlyContinue
    }
}

# =====================================================================
#  Podsumowanie
# =====================================================================
Write-Host ''
if ($Bledy.Count -gt 0) {
    Napisz 'ZAKOŃCZONO Z BŁĘDAMI:' 'Red'
    $Bledy | ForEach-Object { Napisz " - $_" 'Red' }
} else {
    Napisz 'ZAKOŃCZONO BEZ BŁĘDÓW.' 'Green'
}
if (-not $Kontrola) {
    Write-Host ''
    Napisz 'Pulpit zostanie wyczyszczony przy następnym logowaniu każdego konta' 'Cyan'
    Napisz "(oprócz kont: $($Ustawienia.KontaPominiete -join ', ')). Logi: $Logi" 'Cyan'
}
if ($Wylacz) { Wylacz-Komputer }
Stop-Transcript | Out-Null
if ($Bledy.Count -gt 0) { exit 2 }
