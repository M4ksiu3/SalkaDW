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

    # Skróty do zainstalowanych programów (OpenOffice, LibreOffice, Chrome...) zostają
    # na pulpicie. $false = zostają tylko skróty wymienione wyżej.
    ZachowajSkrotyProgramow = $true

    # Dodatkowe nazwy, które mają zostać na pulpicie, np. @('EZD RP.url', 'Instrukcja.pdf')
    ZachowajNaPulpicie  = @()

    # Tapeta MADKOM (wzorzec\tapeta-madkom.jpg) ustawiana przy każdym logowaniu
    Tapeta              = $true

    # Opróżniać Kosz przy każdym logowaniu?
    OproznijKosz        = $true

    # Konta, których pulpitu skrypt NIGDY nie rusza (np. konto prowadzącego).
    # Wpisz nazwy kont dokładnie tak, jak w C:\Users\<nazwa>
    KontaPominiete      = @('Administrator')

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

    # Sprawdzanie przy starcie komputera, czy aplikacje są zainstalowane
    # (doinstalowuje brakujące, czyści pulpit publiczny).
    KontrolaPrzyStarcie = $true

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
}
