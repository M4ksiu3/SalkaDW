# Sala szkoleniowa: automatyczne sprzątanie pulpitu i instalacja aplikacji

## Co to robi

**Przy każdym logowaniu** (na każdym koncie oprócz wykluczonych):

1. Usuwa z pulpitu wszystko, co zostawili uczestnicy: dokumenty (`.odt`, `.docx`, `.txt`, `.pdf`...), pobrane pliki, nowe foldery, skróty do dokumentów i stron WWW.
2. **Skróty do zainstalowanych programów zostają** (OpenOffice, LibreOffice, Chrome, NASK Desk...).
3. Przywraca folder **Pliki testowe** dokładnie w stanie ze wzorca. Brakujące pliki wracają, zmienione są podmieniane na oryginał, nadmiarowe znikają.
4. Odtwarza skróty: **Eksplorator plików, Firefox, Google Chrome, Microsoft Edge** (Linux także LibreOffice i OpenOffice), jeśli nie ma ich już na pulpicie publicznym.
5. Włącza ikony **Kosz** i **Ten komputer** i opróżnia Kosz.
6. Ustawia **tapetę MADKOM** (`wzorzec/tapeta-madkom.jpg`).
7. Czyści foldery **Pobrane, Dokumenty i Obrazy**. Folderów w OneDrive i na dyskach sieciowych nie rusza.
8. Kasuje **ciasteczka, dane stron i zapisane hasła** w Chrome, Edge i Firefox, więc kolejna osoba nie trafi na zalogowane konto poprzedniej. Przeglądarki nie proponują też zapisywania haseł. **Historia i zakładki zostają**, więc do systemu da się wejść z historii.
9. Wyłącza wygaszacz i gaszenie ekranu. W Windows wyłącza też porady, reklamy, Copilota, widżety, autostart Teams i OneDrive.
10. Ustawia domyślną drukarkę **Microsoft Print to PDF** (Linux: drukarka PDF, wydruki trafiają do `~/PDF`).
11. Zostawia **tylko polską klawiaturę** (Polski programisty), więc Alt+Shift nie przełącza już na inny układ. Ustawia polski format daty i liczb, a przy kontroli strefę czasową Warszawa.
12. Czyści **ślady po poprzednim uczestniku**: listy ostatnio otwieranych plików w Windows (Szybki dostęp, okna Otwórz/Zapisz, Win+R, wyszukiwanie), Office, LibreOffice, OpenOffice, Acrobacie i Paincie oraz niezapisane karty Notatnika w Windows 11. Linux: ostatnie pliki menedżera plików, LibreOffice, OpenOffice i historia terminala.
13. **Co 7 dni** (`CzyszczenieCoDni`) czyści pliki tymczasowe konta i pamięć podręczną przeglądarek, żeby dysk się nie zapychał. Historia, zakładki i ustawienia przeglądarek zostają.

**Wieczorem o 20:00** (`GodzinaWylaczenia`; Windows: zadanie „SalaSzkolen - wylaczanie wieczorem”, Linux: timer `sala-szkolen-wylaczanie`):

1. Pobiera nową paczkę, jeśli jest (automatyczna aktualizacja), i doinstalowuje brakujące aplikacje.
2. Instaluje aktualizacje Windows (Linux: `apt-get upgrade` / `dnf upgrade`). Pomija aktualizacje opcjonalne, np. przejście na nową wersję Windows.
3. Wyłącza komputer. Gdy ktoś jest zalogowany, wyłączenie nastąpi za 10 minut, z komunikatem na ekranie. Anulowanie w Windows: Win+R, `shutdown /a`; w Linuksie: `sudo shutdown -c`.

Komputer wyłączony o 20:00 niczego nie nadrabia. Gdyby nadrabiał, wyłączyłby się rano zaraz po włączeniu.

**Przy starcie komputera i codziennie o 7:00** (Windows: zadanie systemowe, Linux: usługa i timer systemd):

- **Automatyczna aktualizacja.** Sprawdza, czy na GitHubie jest nowa paczka (`dist/wersja.txt`). Jeśli jest, pobiera ją i instaluje sama. Nie trzeba chodzić z pendrive'em do każdego komputera.
- Sprawdza, czy aplikacje są zainstalowane, i doinstalowuje brakujące.
- Przywraca ustawienia systemu, gdyby ktoś je zmienił:
  - Windows Update nie restartuje komputera między 7:00 a 19:00;
  - komputer nie usypia przy zasilaniu z sieci;
  - przeglądarki kasują ciasteczka przy zamknięciu;
  - Chrome, Edge i Firefox startują od **strony startowej** (`StronaStartowa`, domyślnie madkom.pl) i mają przycisk „Strona główna”;
  - na pasku zakładek jest folder **„Sala szkoleniowa”** z zakładkami MADKOM, ePUAP i EZD RP (`Zakladki`). Uczestnik nie może ich usunąć ani zmienić. Jego historia i własne zakładki zostają;
  - dokumenty `.odt`, `.ods`, `.odp` otwiera LibreOffice, a PDF Adobe Acrobat Reader. Gdy na komputerze nie ma Microsoft Office, LibreOffice otwiera też `.docx`, `.xlsx` i `.pptx`.
- **Synchronizuje zegar** z serwerami Głównego Urzędu Miar (`tempus1.gum.gov.pl`, `tempus2.gum.gov.pl`) i Microsoftu. Poprawia go nawet wtedy, gdy rozjechał się o wiele godzin, np. po wyczerpaniu baterii płyty głównej. Bez dobrego zegara nie działa podpis elektroniczny (Madkom Sygnatura) ani logowanie do części systemów. W domenie zegar ustawia kontroler domeny, więc skrypt tylko wymusza synchronizację. Linux: chrony albo systemd-timesyncd (doinstalowuje się, jeśli nie ma żadnego).
- Co 7 dni usuwa stare pliki tymczasowe Windows (`C:\Windows\Temp`, raporty błędów, pamięć Optymalizacji dostarczania). Linux: pamięć pakietów (`apt-get clean` / `dnf clean packages`) i dzienniki systemu starsze niż 4 tygodnie.
- Porządkuje pulpit publiczny (Windows): skróty do programów zostają, inne pliki znikają.

Aplikacje (Windows):

| Aplikacja | Skąd | Uwagi |
|---|---|---|
| NASK Desk 2.0 | https://pliki.ezdrp.eadministracja.nask.pl/naskdesk.zip | ma .NET 10 w sobie; wymaga .NET Framework 4.8, który jest w Windows 10/11 |
| QuickScan (x64) | https://pliki.ezdrp.eadministracja.nask.pl/quickscan.zip | **wymaga .NET 10 Desktop Runtime x64**, instalowany automatycznie |
| .NET 10 Desktop Runtime x64 | aka.ms (Microsoft) | dla QuickScan |
| Firefox, Chrome, Edge | oficjalne instalatory MSI | Edge zwykle już jest w Windows |
| LibreOffice | download.documentfoundation.org, najnowsza wersja stabilna (MSI, ok. 375 MB) | skrót na pulpicie; nie przejmuje plików Microsoft Office |
| Apache OpenOffice | archive.apache.org, najnowsza wersja, polska (ok. 140 MB) | skrót na pulpicie; doinstalowuje Visual C++ 2008 |
| Adobe Acrobat Reader (64-bit) | ardownload2.adobe.com, najnowsza wersja (ok. 800 MB) | darmowy, bez licencji; bez reklam wersji płatnej i ekranu powitalnego |
| 7-Zip | github.com/ip7z/7zip, najnowsza wersja (MSI) | darmowy, licencja GNU LGPL, wolno używać w firmie |
| Madkom Sygnatura 1.2.2 (Komponent SIDAS Podpis Elektroniczny) | z paczki: `aplikacje/MadkomSygnaturaSetup-v1.2.2-x64.msi` | bez internetu; instaluje się dla wszystkich kont, z autostartem; doinstalowuje się też nowsza wersja z paczki |

Na Linuksie Madkom Sygnatura (plik `aplikacje/MadkomSygnatura-v1.2.2`) trafia do `/opt/madkom-sygnatura`, dostaje skrót w menu i uruchamia się przy logowaniu (ikona w zasobniku systemowym). Tylko 64-bit (x86_64). 7-Zip i drukarka PDF (CUPS-PDF) instalują się z repozytorium systemu. Adobe Acrobat Reader nie ma wersji dla Linuksa.

**Licencje.** Acrobat Reader jest darmowy, także w firmie. Adobe prosi firmy, które rozprowadzają Readera na wielu komputerach, o zaakceptowanie bezpłatnej umowy dystrybucyjnej na stronie Adobe. Skrypt pobiera instalator prosto od Adobe na każdym komputerze. 7-Zip jest na licencji GNU LGPL i można go używać komercyjnie bez opłat.

npm ani Node.js nie są potrzebne do żadnej z tych aplikacji.

Instalator NASK Desk 2.0 odinstalowuje najpierw stare wersje (NASK Desk 1.x i FileMonitor), bo tego wymaga NASK.

## Tryb odchudzony (mało RAM-u albo mały dysk)

Na komputerze z najwyżej 4 GB RAM albo partycją systemową do 64 GB skrypt sam przechodzi w tryb odchudzony. W logu instalacji pojawia się wtedy wpis „Tryb odchudzony”.

| | Pełna wersja | Tryb odchudzony |
|---|---|---|
| Przeglądarki | Chrome, Edge, Firefox | jedna: Edge (Linux: Firefox) |
| Pakiet biurowy | LibreOffice i OpenOffice | tylko LibreOffice |
| PDF | Adobe Acrobat Reader | przeglądarka |
| NASK Desk, QuickScan, .NET, Madkom Sygnatura, 7-Zip | tak | tak |
| Animacje i przezroczystość okien | bez zmian | wyłączone |
| Nieużywane karty Edge i Chrome | bez zmian | usypiane |
| Autostart programów z listy `OdchudzonyAutostart` (tylko Windows) | bez zmian | wyłączony |

Program wyłączony z autostartu włączysz z powrotem w Menedżerze zadań, ale najpierw usuń go z listy `OdchudzonyAutostart`. Samo oszczędzanie wyłączysz przez `OdchudzonyOszczedzanie = $false` (Linux: `ODCHUDZONY_OSZCZEDZANIE=0`).

Ustawienia Windows: `TrybOdchudzony` (`'auto'`, `$true`, `$false`), `OdchudzonyDoGB`, `OdchudzonyDyskGB`, `OdchudzonyPrzegladarka`, `OdchudzonyPomija`. Linux: `TRYB_ODCHUDZONY` (`auto`, `1`, `0`), `ODCHUDZONY_DO_GB`, `ODCHUDZONY_DYSK_GB`, `ODCHUDZONY_PRZEGLADARKA`, `ODCHUDZONY_POMIJA`. Dla jednego komputera wpisz je w pliku ustawień lokalnych.

**Odinstalowanie zbędnych programów** (`OdchudzonyOdinstaluj`, Linux: `ODCHUDZONY_ODINSTALUJ`). Na słabym komputerze skrypt usuwa też to, co było zainstalowane wcześniej:

- **Chrome i Firefox**, jeśli jest wybrana przeglądarka (Edge). Linux: Chrome i Edge, a Firefox zostaje.
- **OpenOffice**, jeśli jest LibreOffice.
- **Acrobat Reader**. PDF otwiera wtedy Edge. Płatny Acrobat zostaje.

Otwarty program usunie następnym razem. Przed usuwaniem tworzy punkt przywracania. Historia i zakładki z usuniętych przeglądarek zostają na dysku i wrócą po ponownej instalacji. Żeby na jednym komputerze niczego nie usuwać, wpisz w `ustawienia-lokalne.ps1`: `$Ustawienia.OdchudzonyOdinstaluj = $false`.

## Miejsce na dysku

Przed każdą aplikacją skrypt sprawdza wolne miejsce. Jeśli po instalacji zostałoby mniej niż 5 GB (`MinWolneGB`, Linux: `MIN_WOLNE_GB`), pomija ją i wypisuje na końcu na liście błędów. Spróbuje ponownie przy następnej kontroli.

## Wyłączanie po bezczynności

Gdy przez 120 minut nikt nie ruszy myszą ani klawiaturą (`BezczynnoscMinut`, Linux: `BEZCZYNNOSC_MINUT`):

1. Komputer pobiera nową paczkę, nowe wersje programów i aktualizacje Windows.
2. Gdy wszystko się zainstaluje, pokazuje komunikat i po 5 minutach się wyłącza.
3. Ruch myszy w dowolnym momencie anuluje wyłączenie. Rozpoczęta instalacja dokończy się w tle.

- **Niezapisane dokumenty przepadają**, tak jak przy wyłączaniu wieczorem.
- W Windows komputer nie wyłączy się podczas filmu ani pokazu slajdów.
- Nie dotyczy kont z `KontaPominiete` ani ekranu logowania, na którym nikt nie jest zalogowany.
- Komputer włączony rano i nieużywany też się wyłączy. Gdy sala ma czekać na późniejsze zajęcia, zwiększ limit albo wpisz `0`.
- Linux: działa w GNOME i na pulpitach X11. Filmu nie wykrywa.

## Nowe wersje programów

Przed wyłączeniem skrypt aktualizuje LibreOffice, OpenOffice, Firefoksa, 7-Zip i .NET (`AktualizacjeProgramow`). Otwarty program pomija do następnego razu. Chrome, Edge i Acrobat aktualizują się same. NASK Desk i QuickScan muszą pasować do wersji EZD RP, więc aktualizuje się je ręcznie (`-Aktualizuj`). Linux: programy aktualizuje system (`apt-get upgrade` / `dnf upgrade`), oprócz OpenOffice.

## Punkt przywracania: cofnięcie nieudanej aktualizacji

Przed aktualizacją skrypt tworzy punkt przywracania Windows „SalaSzkolen - przed aktualizacją”, najwyżej jeden dziennie (`PunktPrzywracania`). Pomija go, gdy na dysku jest mniej niż 10 GB wolnego miejsca. Windows trzyma punkty najwyżej do 5 GB i najstarsze kasuje.

1. Najpierw wyłącz zadanie „SalaSzkolen - kontrola aplikacji” albo cofnij złą zmianę na GitHubie. Inaczej komputer pobierze ją ponownie.
2. Win+R, wpisz `rstrui`, wybierz punkt „SalaSzkolen - przed aktualizacją”.

Punkt cofa programy i ustawienia Windows, a nie dokumenty. Linux: punkt tworzy Timeshift, jeśli jest zainstalowany i skonfigurowany.

## Skrót „Aktualizuj salę”

W prawym górnym rogu pulpitu jest skrót **Aktualizuj salę**. Pobiera paczkę z GitHuba na nowo i ją instaluje, nawet gdy wersja jest ta sama. Na koncie administratora wystarczy kliknąć **Tak** w oknie „Czy zezwolić…”. Skrypt nie ustawia żadnych haseł, więc na komputerach bez hasła niczego nie trzeba wpisywać. Uczestnik pracujący na takim koncie też może uruchomić ten skrót. Przebieg widać w oknie.

Gdy włączone jest „Autorozmieszczanie ikon”, skrót zostaje w kolumnie z innymi ikonami. Linux: skrót leży na pulpicie i w menu, bez stałego miejsca. Wyłączenie: `SkrotAktualizacji = $false` (Linux: `SKROT_AKTUALIZACJI=0`).

## Blokada zmian ustawień

W Windows uczestnik nie zmieni tapety MADKOM i nie zobaczy w Ustawieniach stron z listy `UkryteUstawienia`: tło, kolory, motywy, ekran blokady, język, klawiatura, data, zasilanie, konta, aplikacje domyślne, Windows Update i odzyskiwanie. Sieć, dźwięk, ekran, drukarki i ułatwienia dostępu zostają.

- Zasady wpisuje zadanie „SalaSzkolen - blokada ustawien” przy każdym logowaniu. Zablokowana tapeta może zadziałać dopiero od drugiego logowania.
- Konta z `KontaPominiete` nie są blokowane.
- Wyłączenie: `BlokadaUstawien = $false`. Blokada zniknie z konta przy jego następnym logowaniu.
- Uczestnik z uprawnieniami administratora może blokadę obejść, dlatego konto szkoleniowe powinno być zwykłym kontem.

Linux (`BLOKADA_USTAWIEN`): zablokowana jest tylko tapeta w GNOME, Cinnamon i MATE, na wszystkich kontach, także pominiętych. W XFCE i KDE tapeta wraca przy następnym logowaniu.

## Suma kontrolna paczki

`zbuduj-paczke.sh` tworzy `dist/SalaSzkolen.zip.sha256`. Instalacja jednym poleceniem i automatyczna aktualizacja porównują z nią pobraną paczkę i przerywają, gdy się nie zgadza. Chroni to przed uszkodzonym pobraniem, ale nie przed włamaniem na konto GitHub, bo suma leży w tym samym miejscu. Na serwer kopiuj zawsze cały folder `dist/`.

## Zawartość paczki

```
SalaSzkolen/
├── instaluj.cmd            ← instalacja z pendrive / udziału (dwuklik)
├── wersja.txt              ← wersja paczki (tworzy zbuduj-paczke.sh)
├── start.ps1, start.sh     ← pobieracze do instalacji jednym poleceniem
├── zbuduj-paczke.sh        ← składa paczkę do udostępnienia
├── wzorzec/Pliki testowe/  ← TE pliki trafią na pulpit (podmień tu, jeśli trzeba)
├── aplikacje/             ← Madkom Sygnatura: .msi (Windows) i plik bez rozszerzenia (Linux)
├── windows/
│   ├── ustawienia.ps1      ← USTAWIENIA dla Windows
│   ├── instaluj.ps1
│   └── sprzatanie.ps1
└── linux/
    ├── ustawienia.conf     ← USTAWIENIA dla Linuksa
    ├── instaluj.sh
    └── sprzatanie.sh
```

## Kosz bezpieczeństwa: odzyskiwanie skasowanych plików

Sprzątanie niczego nie kasuje od razu. Pliki z pulpitu, Pobranych, Dokumentów i Obrazów oraz zmienione pliki testowe trafiają do **kosza bezpieczeństwa** i leżą tam 7 dni (`DniWKoszu`). Kosz ma najwyżej 20 GB (`KoszMaksGB`), a najstarsze pliki znikają pierwsze. Gdy uczestnik powie „zapisałem tam swoją pracę”, da się ją odzyskać.

| | Windows | Linux |
|---|---|---|
| Gdzie | `C:\SalaSzkolen-kosz` (folder ukryty) | `/var/lib/sala-szkolen/kosz` |
| Kto widzi zawartość | tylko administrator | tylko root |
| Jak otworzyć | Eksplorator → wpisz `C:\SalaSzkolen-kosz` w pasku adresu → „Kontynuuj” (konto administratora) | `sudo ls /var/lib/sala-szkolen/kosz` |

Każde logowanie ma osobny folder, np. `2026-12-22 08-15-03 kursant x7k2m9qa`, a w nim `Pulpit`, `Pobrane`, `Dokumenty`... Uczestnik może do kosza tylko wkładać, więc nie podejrzy plików poprzednich osób. Gdy kosz jest niedostępny, sprzątanie kasuje pliki jak wcześniej i zapisuje to w dzienniku.

## Krok 0: zanim zainstalujesz (ważne)

Skrypt **kasuje wszystko z pulpitu** na każdym koncie, które nie jest wykluczone. Jeśli na komputerze jest konto prowadzącego, dopisz je w `windows/ustawienia.ps1`:

```powershell
KontaPominiete = @('Administrator', 'Prowadzacy')
```

Na Linuksie zrób to samo w `linux/ustawienia.conf`: `KONTA_POMINIETE="root prowadzacy"`.

Tam też ustawisz, czy pliki testowe mają być w folderze, czy luzem (`FolderPlikowTestowych = ''`), czy opróżniać Kosz i które foldery czyścić (`CzyscFoldery`). Każdą nową funkcję wyłączysz przełącznikiem, np. `CzyscCiasteczka`, `BezRozpraszaczy`, `WylaczOneDrive`, `DrukarkaPdf`, `AutoAktualizacja`, `BezZapisywaniaHasel`, `UstawieniaRegionalne`. Wyłączanie wieczorem wyłączysz, wpisując `GodzinaWylaczenia = ''` (Linux: `GODZINA_WYLACZENIA=""`).

### Własne ustawienia, których nie nadpisze aktualizacja

Automatyczna aktualizacja podmienia `ustawienia.ps1` na wersję z GitHuba. Zmiany dla jednego komputera zapisz w osobnym pliku `C:\Program Files\SalaSzkolen\ustawienia-lokalne.ps1`. Linux: `/opt/sala-szkolen/ustawienia-lokalne.conf`. Przykład:

```powershell
$Ustawienia.KontaPominiete = @('Administrator', 'Prowadzacy')
$Ustawienia.CzyscFoldery   = @('Pobrane')
```

```bash
KONTA_POMINIETE="root prowadzacy"
CZYSC_FOLDERY="Pobrane"
```

## Krok 1: udostępnij paczkę (raz)

### Gotowe: GitHub

Paczka leży w repozytorium https://github.com/M4ksiu3/SalkaDW (folder `dist/`). Nic nie trzeba stawiać, polecenia są takie:

```powershell
irm https://raw.githubusercontent.com/M4ksiu3/SalkaDW/main/dist/start.ps1 | iex
```

```bash
curl -fsSL https://raw.githubusercontent.com/M4ksiu3/SalkaDW/main/dist/start.sh | sudo bash
```

Po każdej zmianie (ustawienia, pliki testowe) przebuduj paczkę i wypchnij:

```bash
bash zbuduj-paczke.sh https://raw.githubusercontent.com/M4ksiu3/SalkaDW/main/dist
git add -A && git commit -m "Aktualizacja paczki" && git push
```

Komputery w sali pobiorą nową paczkę same: przy najbliższym starcie, o 7:00 albo o 20:00 przed wyłączeniem (automatyczna aktualizacja). `zbuduj-paczke.sh` zapisuje w `dist/wersja.txt` skrót zawartości paczki. Komputer aktualizuje się tylko wtedy, gdy paczka naprawdę się zmieniła, a nie po każdej zmianie README.

### Sposób A: jedno polecenie przez sieć (zalecany)

Na laptopie prowadzącego, w tej samej sieci co sala:

```bash
bash zbuduj-paczke.sh http://192.168.1.10:8000     # wpisz IP swojego laptopa
cd dist
python3 -m http.server 8000                        # serwuje pliki, Ctrl+C kończy
```

Zamiast laptopa możesz wrzucić zawartość `dist/` na dowolny serwer WWW w firmie.

### Sposób B: pendrive albo udział sieciowy

Skopiuj cały folder `SalaSzkolen` na pendrive albo do `\\serwer\udzial\`.

## Krok 2: instalacja na każdym komputerze

### Windows: jedno polecenie

Otwórz **PowerShell** (zwykły, nie musi być jako administrator) i wklej:

```powershell
irm http://192.168.1.10:8000/start.ps1 | iex
```

Potwierdź okno „Czy zezwolić…” (UAC). Pierwsza instalacja trwa kilkanaście minut, bo pobiera około 1,5 GB (sam Acrobat Reader ma 800 MB). Na końcu zobaczysz **ZAKOŃCZONO BEZ BŁĘDÓW** albo listę błędów.

Albo w **wierszu polecenia (cmd) uruchomionym jako administrator**. Wszystko dzieje się w jednym oknie:

```bat
curl -fsSLo "%TEMP%\sala.cmd" https://raw.githubusercontent.com/M4ksiu3/SalkaDW/main/dist/start.cmd && "%TEMP%\sala.cmd"
```

Z pendrive'a lub udziału: kliknij dwukrotnie **instaluj.cmd**.

### Linux: jedno polecenie

```bash
curl -fsSL http://192.168.1.10:8000/start.sh | sudo bash
```

Z pendrive'a: `sudo bash SalaSzkolen/linux/instaluj.sh`.

### Sprawdzenie

Wyloguj się i zaloguj na konto szkoleniowe. Na pulpicie powinny być: tapeta MADKOM, Kosz, Ten komputer, Eksplorator plików, przeglądarki, skróty do programów (OpenOffice, LibreOffice, Acrobat Reader...) i folder Pliki testowe. Plik albo folder utworzony na pulpicie, w Pobranych albo w Dokumentach zniknie przy następnym logowaniu. Po zalogowaniu się na stronę i ponownym zalogowaniu do Windows strona poprosi o zalogowanie, ale zostanie w historii przeglądarki.

Ustawienia przeglądarek widać pod adresem `chrome://policy` (Edge: `edge://policy`, Firefox: `about:policies`).

## Wyłączanie i włączanie

| | Windows | Linux |
|---|---|---|
| Sprzątanie pulpitu | **Menedżer zadań → Aplikacje autostartu → „Sprzątanie pulpitu” → Wyłącz** (wpis może się nazywać „Windows PowerShell”) | Ustawienia → Sesja i uruchamianie (XFCE) / Aplikacje startowe → odznacz „Sprzątanie pulpitu” |
| Kontrola aplikacji i aktualizacja (przy starcie i o 7:00) | Harmonogram zadań → „SalaSzkolen - kontrola aplikacji” → Wyłącz | `sudo systemctl disable sala-szkolen-kontrola sala-szkolen-kontrola.timer` |
| Wyłączanie wieczorem | Harmonogram zadań → „SalaSzkolen - wylaczanie wieczorem” → Wyłącz | `sudo systemctl disable --now sala-szkolen-wylaczanie.timer` |
| Wyłączanie po bezczynności | Harmonogram zadań → „SalaSzkolen - pomiar bezczynnosci” → Wyłącz | `sudo systemctl disable --now sala-szkolen-bezczynnosc.timer` |
| Sama automatyczna aktualizacja | `AutoAktualizacja = $false` | `AUTO_AKTUALIZACJA=0` |
| Aktualizacja od razu, bez czekania | skrót „Aktualizuj salę” na pulpicie | skrót „Aktualizuj salę” albo `sudo bash /opt/sala-szkolen/instaluj.sh --pobierz` |

Wpis dotyczy wszystkich kont, więc Windows może poprosić o hasło administratora.

## Typowe sytuacje

**Na pulpicie ma zostać jakiś plik (np. skrót do strony EZD).** Dopisz jego nazwę w ustawieniach: Windows `ZachowajNaPulpicie = @('EZD RP.url')`, Linux `ZACHOWAJ_NA_PULPICIE="ezd-rp.desktop"`.

**Uczestnicy mają zapisywać pliki między dniami szkolenia.** Ustaw `CzyscFoldery = @()` (Linux: `CZYSC_FOLDERY=""`). Pulpit dalej będzie czyszczony.

**Chcę dodać zakładkę do systemu szkoleniowego (np. SIDAS).** Dopisz ją w `windows/ustawienia.ps1`:

```powershell
Zakladki = [ordered]@{
    'MADKOM'            = 'https://madkom.pl'
    'SIDAS - szkolenie' = 'https://adres-systemu'
}
```

Linux (`linux/ustawienia.conf`): `"SIDAS - szkolenie|https://adres-systemu"` w `ZAKLADKI=( ... )`. Potem przebuduj paczkę i wypchnij na GitHub. Komputery pobiorą zmianę same, a zakładka pojawi się po ponownym uruchomieniu przeglądarki. Stronę startową zmienisz w `StronaStartowa`. Wpisz tam `''`, jeśli przeglądarka ma startować od nowej karty.

**Zegar dalej się rozjeżdża.** Sprawdź w PowerShell jako administrator `w32tm /query /status` (pole „Źródło” powinno wskazywać serwer czasu). Jeśli sieć blokuje serwery GUM, wpisz w `SerweryCzasu` serwer czasu z firmowej sieci.

**Zajęcia trwają po 20:00.** Ustaw późniejszą `GodzinaWylaczenia` albo anuluj wyłączenie: Win+R, `shutdown /a`.

**Klawiatura pisze Z zamiast Y (QWERTZ).** Kliknij „Aktualizuj salę”: układ przełączy się od razu. Jeśli wróci, zajrzyj do `%LOCALAPPDATA%\SalaSzkolen\sprzatanie.log`. Linia „Klawiatura” powinna mieć `0415:00000415` i `aktywny 0x04150415`. Konta z `KontaPominiete` skrypt pomija: tam układ zmień ręcznie w Ustawieniach → Czas i język → Język i region.

**Uczestnicy mają mieć angielską klawiaturę.** Ustaw `UkladKlawiatury = '0409:00000409'` (Linux: `UKLAD_KLAWIATURY="us"`) albo `UstawieniaRegionalne = $false`.

**Przeglądarka ma pamiętać zalogowanie.** Ustaw `CzyscCiasteczka = $false` (Linux: `CZYSC_CIASTECZKA=0`). Przy następnej kontroli zasady przeglądarek zostaną usunięte.

**Komputer ma jednak usypiać.** Ustaw `BezUsypiania = $false`. W Windows przywróć czasy w Ustawieniach → Zasilanie, bo skrypt nie pamięta poprzednich. Linux przywróci usypianie sam.

**Nie chcę tapety MADKOM.** Ustaw `Tapeta = $false` (Linux: `TAPETA=0`). Inną tapetę podmienisz w `wzorzec/tapeta-madkom.jpg` (ta sama nazwa).

**Chcę zmienić pliki testowe.** Podmień pliki w `wzorzec/Pliki testowe/` i zainstaluj ponownie (sposób A lub B). Albo podmień je bezpośrednio w `C:\Program Files\SalaSzkolen\wzorzec\Pliki testowe\` (Linux: `/opt/sala-szkolen/wzorzec/...`).

**Wyszła nowa wersja Madkom Sygnatura.** Usuń stare pliki z `aplikacje/`, wrzuć nowe z tym samym wzorcem nazwy (`MadkomSygnaturaSetup-vX.Y.Z-x64.msi` i `MadkomSygnatura-vX.Y.Z`), przebuduj paczkę i zainstaluj ponownie. Skrypt sam zauważy nowszą wersję i ją doinstaluje.

**Wyszła nowa wersja EZD RP, trzeba zaktualizować QuickScan i NASK Desk.** W PowerShell jako administrator:

```powershell
& "C:\Program Files\SalaSzkolen\instaluj.ps1" -Aktualizuj
```

QuickScan powinien być w tej samej wersji co EZD RP. Skrypt zawsze pobiera aktualną wersję z serwera NASK.

**Chcę to wszystko usunąć.** W PowerShell jako administrator:

```powershell
& "C:\Program Files\SalaSzkolen\instaluj.ps1" -Odinstaluj
```

Odinstalowanie usuwa też zasady przeglądarek, Windows Update, OneDrive i domyślnych programów. W Linuksie przywraca oryginalne `policies.json` Firefoksa i usypianie. Czasów zasilania Windows nie przywraca.

Linux: `sudo bash /opt/sala-szkolen/instaluj.sh --odinstaluj`. Aplikacje zostają zainstalowane (Madkom Sygnatura też: Windows - Ustawienia > Aplikacje; Linux - `sudo rm -rf /opt/madkom-sygnatura /usr/share/applications/madkom-sygnatura.desktop /etc/xdg/autostart/madkom-sygnatura.desktop`).

## Logi

| Co | Windows | Linux |
|---|---|---|
| Sprzątanie | `%LOCALAPPDATA%\SalaSzkolen\sprzatanie.log` (osobno dla każdego konta) | `~/.cache/sala-szkolen/sprzatanie.log` |
| Instalacja / kontrola / aktualizacja | `C:\Program Files\SalaSzkolen\logi\` (`aktualizacja-*.log`) | `journalctl -u sala-szkolen-kontrola` |

## Ograniczenia

- Nowsze wersje Windows 11 nie pozwalają skryptom wyłączyć widżetów. Skrypt wypisuje wtedy ostrzeżenie i ustawia pozostałe zasady. Widżety wyłączysz ręcznie: Ustawienia → Personalizacja → Pasek zadań (na koncie objętym blokadą: prawy przycisk na pasku zadań → Ustawienia paska zadań).
- **NASK Desk i QuickScan działają tylko w Windows.** NASK nie wydaje wersji na Linuksa. Na Linuksie instalują się przeglądarki i Madkom Sygnatura, a EZD RP działa w przeglądarce bez skanowania.
- NASK zaleca do NASK Desk **Windows 11 64-bit i Microsoft Office 2021**. Office trzeba zainstalować samemu, bo wymaga licencji.
- QuickScan potrzebuje skanera **TWAIN** z oryginalnym sterownikiem producenta. Sterownika skrypt nie instaluje.
- Windows nie pozwala ustalić z góry położenia ikon na pulpicie. Zostaje tylko 7 ikon, więc i tak będą ułożone porządnie.
- Plik otwarty w chwili logowania (rzadkie) nie zostanie usunięty. Zniknie przy następnym logowaniu, a w logu będzie wpis.
- Linux: obsługiwane Debian, Ubuntu, Mint, Kali (apt) i Fedora (dnf). Chrome i Edge tylko na 64-bit x86.
- Domyślne programy w Windows ustawia zasada „plik skojarzeń”. Microsoft opisuje ją jako przeznaczoną dla komputerów w domenie. Na komputerach spoza domeny zwykle też działa, a nowe konta dostają skojarzenia zawsze (`dism /Import-DefaultAppAssociations`). Jeśli PDF dalej otwiera Edge, wybierz Acrobat ręcznie: prawy przycisk na pliku → Otwórz za pomocą → Zawsze.
- LibreOffice przejmuje pliki `.docx`/`.xlsx` tylko przy pierwszej instalacji na komputerze bez Microsoft Office. Na komputerach, gdzie LibreOffice już był, zostaje po staremu.
