# =====================================================================
#  SalaSzkolen - USTAWIENIA (Windows)
#  To jedyny plik, który zwykle trzeba zmieniać.
#  Po zmianie uruchom instalację ponownie albo skopiuj plik do
#  C:\Program Files\SalaSzkolen\ustawienia.ps1
# =====================================================================

$Ustawienia = @{

    # --- Pliki testowe na pulpicie ---------------------------------
    # Nazwa folderu z plikami testowymi na pulpicie.
    # Wpisz '' (pusty napis), jeśli pliki mają leżeć luzem na pulpicie.
    FolderPlikowTestowych = 'Pliki testowe'

    # --- Co ma zostać na pulpicie ----------------------------------
    IkonaKosz           = $true    # Kosz
    IkonaTenKomputer    = $true    # Ten komputer
    SkrotEksplorator    = $true    # Eksplorator plików
    SkrotFirefox        = $true
    SkrotChrome         = $true
    SkrotEdge           = $true
    # "Aktualizuj salę" w prawym górnym rogu: pobiera paczkę z GitHuba na nowo i ją instaluje.
    # Na koncie administratora wystarczy kliknąć "Tak" (bez hasła, jeśli konto go nie ma).
    SkrotAktualizacji   = $true

    # Skróty do zainstalowanych programów (OpenOffice, LibreOffice, Chrome...) zostają
    # na pulpicie. $false = zostają tylko skróty wymienione wyżej.
    ZachowajSkrotyProgramow = $true

    # Dodatkowe nazwy, które mają zostać na pulpicie, np. @('EZD RP.url', 'Instrukcja.pdf')
    ZachowajNaPulpicie  = @()

    # Tapeta MADKOM (wzorzec\tapeta-madkom.jpg) ustawiana przy każdym logowaniu
    Tapeta              = $true

    # Opróżniać Kosz przy każdym logowaniu?
    OproznijKosz        = $true

    # Kosz bezpieczeństwa: pliki usuwane przez sprzątanie (pulpit, Pobrane, Dokumenty, Obrazy,
    # zmienione pliki testowe) trafiają do C:\SalaSzkolen-kosz zamiast znikać na zawsze.
    # Przegląda go tylko administrator (prowadzący); uczestnik może tam tylko wkładać.
    # Trzymane DniWKoszu dni, najwyżej KoszMaksGB GB (najstarsze znikają pierwsze).
    KoszBezpieczenstwa  = $true
    DniWKoszu           = 7
    KoszMaksGB          = 20

    # Ślady po poprzednim uczestniku: listy ostatnio otwieranych plików (Windows, Szybki dostęp,
    # okna Otwórz/Zapisz, Win+R, wyszukiwanie, Office, LibreOffice, OpenOffice, Acrobat, Paint)
    # i niezapisane karty Notatnika - czyszczone przy każdym logowaniu.
    CzyscOstatnioUzywane = $true

    # Foldery użytkownika czyszczone przy każdym logowaniu (wszystko w środku jest usuwane).
    # Możliwe: 'Pobrane', 'Dokumenty', 'Obrazy', 'Muzyka', 'Wideo'.  @() = nie czyścić.
    # Folderów w OneDrive i na dyskach sieciowych skrypt nie rusza.
    CzyscFoldery        = @('Pobrane', 'Dokumenty', 'Obrazy')

    # Przeglądarki (Chrome, Edge, Firefox): ciasteczka i dane stron kasowane po zamknięciu
    # przeglądarki i przy logowaniu - kolejna osoba nie wejdzie na konto poprzedniej.
    # Historia i zakładki ZOSTAJĄ.
    CzyscCiasteczka     = $true

    # Strona startowa przeglądarek (Chrome, Edge, Firefox) i przycisk "Strona główna".
    # '' = przeglądarka startuje od nowej karty.
    StronaStartowa      = 'https://madkom.pl'

    # Zakładki na pasku zakładek, w folderze NazwaFolderuZakladek. Uczestnik ich nie usunie
    # ani nie zmieni; historia i jego własne zakładki zostają.  [ordered]@{} = bez zakładek.
    # Dopisz tu adresy systemów szkoleniowych, np. 'SIDAS - szkolenie' = 'https://...'
    NazwaFolderuZakladek = 'Sala szkoleniowa'
    Zakladki            = [ordered]@{
        'MADKOM' = 'https://madkom.pl'
        'ePUAP'  = 'https://epuap.gov.pl/wps/portal'
        'EZD RP' = 'https://www.gov.pl/web/ezd-rp/'
    }

    # Przeglądarki nie proponują zapisywania haseł, a hasła zapisane wcześniej
    # są kasowane przy logowaniu (kolejna osoba nie zaloguje się cudzym hasłem).
    BezZapisywaniaHasel = $true

    # Konta, których pulpitu skrypt NIGDY nie rusza (np. konto prowadzącego).
    # Wpisz nazwy kont dokładnie tak, jak w C:\Users\<nazwa>
    KontaPominiete      = @('Administrator')

    # --- Spokój podczas szkolenia -----------------------------------
    # Windows Update nie restartuje komputera w tych godzinach (zakres najwyżej 18 godzin).
    BezRestartow        = $true
    GodzinyPracyOd      = 7
    GodzinyPracyDo      = 19

    # Ekran nie gaśnie, komputer nie usypia (zasilanie z sieci), wygaszacz wyłączony.
    BezUsypiania        = $true

    # Bez wyskakujących okien: porady i reklamy Windows, widżety, Copilot, czat Teams,
    # autostart Teams, ekrany powitalne przeglądarek, pytania "ustaw jako domyślną".
    BezRozpraszaczy     = $true
    WylaczOneDrive      = $true    # OneDrive nie uruchamia się (pliki nie wysyłają się do chmury)

    # Domyślne programy: dokumenty OpenDocument (.odt, .ods, .odp) -> LibreOffice,
    # PDF -> Adobe Acrobat Reader. Gdy nie ma Microsoft Office, także .docx/.xlsx/.pptx -> LibreOffice.
    DomyslneProgramy    = $true

    # Domyślna drukarka "Microsoft Print to PDF" - nic nie wydrukuje się przez pomyłkę na papierze.
    DrukarkaPdf         = $true

    # Ustawienia regionalne przywracane przy logowaniu: tylko polska klawiatura
    # (Polski programisty), polski format daty i liczb; strefa czasowa ustawiana przy kontroli.
    UstawieniaRegionalne = $true
    # Uwaga: 0415:00010415 to "Polski (214)", układ maszynistki z zamienionymi Y i Z.
    UkladKlawiatury     = '0415:00000415'                    # Polski (programisty)
    StrefaCzasowa       = 'Central European Standard Time'   # Warszawa

    # Synchronizacja zegara przy starcie komputera i przy każdej kontroli. Podpis elektroniczny
    # (Madkom Sygnatura) i logowanie do systemów nie działają, gdy zegar się rozjedzie.
    # Serwery: Główny Urząd Miar (czas urzędowy w Polsce) i Microsoft. W domenie zegar
    # ustawia kontroler domeny - wtedy tylko wymuszamy synchronizację.
    SynchronizujZegar   = $true
    SerweryCzasu        = 'tempus1.gum.gov.pl, tempus2.gum.gov.pl, time.windows.com'

    # Co ile dni czyścić pliki tymczasowe i pamięć podręczną przeglądarek (historia,
    # zakładki, ciasteczka nie są ruszane) oraz pliki tymczasowe Windows.  0 = nigdy.
    CzyszczenieCoDni    = 7

    # --- Wyłączanie wieczorem ---------------------------------------
    # O tej godzinie komputer: pobiera nową paczkę (automatyczna aktualizacja), doinstalowuje
    # brakujące aplikacje, instaluje aktualizacje Windows i się wyłącza.
    # Gdy ktoś jest zalogowany - dostaje 10 minut ostrzeżenia (anulowanie: Win+R, shutdown /a).
    # Wyłączony o tej godzinie komputer niczego nie nadrabia rano.  '' = nie wyłączać.
    GodzinaWylaczenia   = '20:00'
    AktualizacjeWindows = $true    # instalować aktualizacje Windows przed wyłączeniem
    # Przed wyłączeniem aktualizować też LibreOffice, OpenOffice, Firefox, 7-Zip i .NET.
    # Program, który jest akurat otwarty, zaktualizuje się następnym razem.
    AktualizacjeProgramow = $true

    # Bezczynność: po tylu minutach bez ruchu myszy i klawiatury komputer pobiera i instaluje
    # aktualizacje (jak wieczorem), a dopiero potem się wyłącza. Ruch myszy anuluje wyłączenie.
    # Niezapisane dokumenty przepadają. Nie dotyczy kont z KontaPominiete.  0 = nie wyłączać.
    BezczynnoscMinut    = 120

    # Punkt przywracania Windows przed aktualizacją, najwyżej jeden dziennie (do 5 GB na C:).
    # Przywracanie: Win+R, rstrui
    PunktPrzywracania   = $true

    # --- Aplikacje do zainstalowania -------------------------------
    InstalujFirefox     = $true
    InstalujChrome      = $true
    InstalujEdge        = $true    # zwykle już jest w Windows 10/11
    InstalujDotNet      = $true    # .NET 10 Desktop Runtime x64 (wymagany przez QuickScan)
    InstalujNaskDesk    = $true    # NASK Desk 2.0 (EZD RP)
    InstalujQuickScan   = $true    # QuickScan (EZD RP, skanowanie)
    InstalujLibreOffice = $true    # LibreOffice (najnowsza wersja stabilna, ok. 350 MB)
    InstalujOpenOffice  = $true    # Apache OpenOffice (najnowsza wersja, polska, ok. 140 MB)
    InstalujSygnatura   = $true    # Madkom Sygnatura (SIDAS Podpis Elektroniczny) - z paczki, folder aplikacje\
    InstalujAcrobat     = $true    # Adobe Acrobat Reader (darmowy, 64-bit, ok. 800 MB)
    Instaluj7Zip        = $true    # 7-Zip (darmowy, także do użytku firmowego)

    # --- Tryb odchudzony (słabe komputery) --------------------------
    # 'auto' = włącza się sam, gdy komputer ma najwyżej OdchudzonyDoGB GB pamięci RAM
    # albo dysk systemowy (partycja C:) ma najwyżej OdchudzonyDyskGB GB.
    # $true = zawsze, $false = nigdy. Instaluje się wtedy tylko jedna przeglądarka
    # (OdchudzonyPrzegladarka) i pomijane są aplikacje z listy OdchudzonyPomija.
    TrybOdchudzony      = 'auto'
    OdchudzonyDoGB      = 4
    OdchudzonyDyskGB    = 64                                 # 0 = nie patrz na dysk
    OdchudzonyPrzegladarka = 'Edge'                          # 'Edge' (jest już w Windows), 'Chrome' albo 'Firefox'
    # Możliwe: 'OpenOffice', 'Acrobat', 'LibreOffice', 'DotNet', 'NaskDesk', 'QuickScan', 'Sygnatura', '7Zip'
    OdchudzonyPomija    = @('OpenOffice', 'Acrobat')         # PDF otwiera wtedy przeglądarka
    # Odinstalować w trybie odchudzonym to, co już jest, a jest zbędne: pozostałe przeglądarki
    # oraz OpenOffice i Acrobat Reader, jeśli są na liście OdchudzonyPomija. OpenOffice znika tylko,
    # gdy jest LibreOffice, przeglądarki - gdy jest wybrana. Edge i płatny Acrobat zawsze zostają.
    OdchudzonyOdinstaluj = $true
    # Oszczędzanie w trybie odchudzonym: bez animacji i przezroczystości, usypianie
    # nieużywanych kart (Edge, Chrome) i wyłączenie z autostartu programów z listy.
    # Program wyłączony z autostartu dalej działa, tylko nie uruchamia się sam.
    OdchudzonyOszczedzanie = $true
    OdchudzonyAutostart = @('MicrosoftEdgeAutoLaunch*', 'GoogleChromeAutoLaunch*', 'Skype*', 'Spotify*', 'Discord*',
                            'Steam*', 'Opera*', 'EpicGames*', 'CCleaner*', 'iTunesHelper', 'SunJavaUpdateSched', 'Adobe*')

    # Aplikacja instaluje się tylko wtedy, gdy po instalacji zostanie co najmniej tyle GB
    # wolnego miejsca na dysku C:.  0 = nie sprawdzaj.
    MinWolneGB          = 5

    # --- Blokada zmian ustawień ---------------------------------------
    # Uczestnik nie zmieni tapety MADKOM i nie zobaczy w Ustawieniach stron z listy UkryteUstawienia
    # (nazwy jak w adresach ms-settings:). Nie dotyczy kont z KontaPominiete.
    BlokadaUstawien     = $true
    UkryteUstawienia    = @('personalization-background', 'personalization-colors', 'themes', 'lockscreen',
                            'regionlanguage', 'regionformatting', 'keyboard', 'dateandtime', 'powersleep',
                            'signinoptions', 'emailandaccounts', 'otherusers', 'workplace',
                            'defaultapps', 'windowsupdate', 'recovery')

    # Sprawdzanie przy starcie komputera i codziennie o GodzinaKontroli, czy aplikacje
    # są zainstalowane (doinstalowuje brakujące, czyści pulpit publiczny).
    KontrolaPrzyStarcie = $true
    GodzinaKontroli     = '07:00'

    # Automatyczna aktualizacja: przy kontroli komputer sprawdza, czy na GitHubie
    # ($Adresy.Aktualizacje) jest nowa paczka, i sam ją instaluje.
    AutoAktualizacja    = $true

    # Czyścić pulpit publiczny (C:\Users\Public\Desktop) przy starcie komputera?
    # Skróty do programów zostają (Chrome, OpenOffice, LibreOffice...), znikają
    # tylko inne pliki i foldery.
    CzyscPulpitPubliczny = $true
}

# --- Adresy instalatorów (zmieniaj tylko, gdy przestaną działać) ------
$Adresy = @{
    NaskDesk  = 'https://pliki.ezdrp.eadministracja.nask.pl/naskdesk.zip'
    QuickScan = 'https://pliki.ezdrp.eadministracja.nask.pl/quickscan.zip'
    DotNet    = 'https://aka.ms/dotnet/10.0/windowsdesktop-runtime-win-x64.exe'
    Firefox   = 'https://download.mozilla.org/?product=firefox-msi-latest-ssl&os=win64&lang=pl'
    Chrome    = 'https://dl.google.com/dl/chrome/install/googlechromestandaloneenterprise64.msi'
    Edge      = 'https://go.microsoft.com/fwlink/?LinkID=2093437'
    # Najnowsza wersja jest wyszukiwana w tych katalogach przy każdej instalacji
    LibreOffice = 'https://download.documentfoundation.org/libreoffice/stable/'
    OpenOffice  = 'https://archive.apache.org/dist/openoffice/'
    AcrobatWersja = 'https://rdc.adobe.io/reader/products?lang=mui&site=enterprise&os=Windows%2011&api_key=dc-get-adobereader-cdn'
    Acrobat       = 'https://ardownload2.adobe.com/pub/adobe/acrobat/win/AcrobatDC/'
    FirefoxWersja = 'https://product-details.mozilla.org/1.0/firefox_versions.json'
    DotNetWersja  = 'https://builds.dotnet.microsoft.com/dotnet/WindowsDesktop/10.0/latest.version'
    SiedemZip     = 'https://api.github.com/repos/ip7z/7zip/releases/latest'
    SiedemZipStrona = 'https://www.7-zip.org/download.html'
    # Skąd automatyczna aktualizacja pobiera paczkę (folder z SalaSzkolen.zip i wersja.txt)
    Aktualizacje  = 'https://raw.githubusercontent.com/M4ksiu3/SalkaDW/main/dist'
}

# Własne zmiany ustawień, których nie nadpisze aktualizacja: plik ustawienia-lokalne.ps1
# obok tego pliku, np. z linijką   $Ustawienia.Tapeta = $false
$UstawieniaLokalne = Join-Path $PSScriptRoot 'ustawienia-lokalne.ps1'
if (Test-Path -LiteralPath $UstawieniaLokalne) { . $UstawieniaLokalne }
