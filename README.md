# SalkaDW: sprzątanie pulpitu w sali szkoleniowej

Przy każdym logowaniu skrypt czyści pulpit i ustawia tapetę MADKOM. Znikają pliki i foldery utworzone przez uczestników (`.odt`, `.txt`, `.pdf`, pobrane pliki, nowe foldery). Zostają Kosz, Ten komputer, Eksplorator plików, przeglądarki, skróty do zainstalowanych programów i folder **Pliki testowe**, przywracany ze wzorca. Pliki testowe z logo MADKOM są w formatach: docx, xlsx, odt, ods, odp, pptx, rtf, txt, csv, pdf, png i jpg.

Przy logowaniu skrypt czyści też (usunięte pliki trafiają na 7 dni do **kosza bezpieczeństwa**, który przegląda tylko administrator):
- **listy ostatnio używanych plików** (Windows, Office, LibreOffice, OpenOffice, Acrobat, Notatnik);
- foldery **Pobrane, Dokumenty i Obrazy**;
- **ciasteczka i zapisane hasła w przeglądarkach**, więc nikt nie zostaje zalogowany ani nie zaloguje się cudzym hasłem; historia zostaje.

Przy logowaniu ustawia też:
- wyłączony wygaszacz;
- bez porad i reklam Windows, Copilota, widżetów, Teams i OneDrive;
- domyślną drukarkę **Microsoft Print to PDF**;
- **tylko polską klawiaturę** (Polski programisty) i polski format daty.

Przy starcie komputera i codziennie o 7:00 skrypt:
- **sam się aktualizuje** z GitHuba;
- doinstalowuje brakujące aplikacje: przeglądarki, **LibreOffice**, **Apache OpenOffice**, **Adobe Acrobat Reader**, **7-Zip**, .NET 10 Desktop Runtime, NASK Desk 2.0, QuickScan (EZD RP) i **Madkom Sygnatura** (SIDAS Podpis Elektroniczny, Windows i Linux, instalowany z paczki);
- pilnuje, żeby Windows Update nie restartował komputera w godzinach szkolenia, a komputer nie usypiał;
- **synchronizuje zegar** (serwery Głównego Urzędu Miar), bo bez tego nie działa podpis elektroniczny;
- **co 7 dni czyści pliki tymczasowe** i pamięć podręczną przeglądarek;
- ustawia w przeglądarkach **stronę startową** (madkom.pl) i **zakładki „Sala szkoleniowa”**: MADKOM, ePUAP, EZD RP. Uczestnik nie może ich usunąć;
- ustawia domyślne programy: `.odt` otwiera LibreOffice, a PDF Acrobat Reader.

**Tryb odchudzony.** Na komputerach z najwyżej 4 GB RAM albo dyskiem do 64 GB skrypt sam instaluje mniej: jedną przeglądarkę (Windows: Edge, Linux: Firefox) i LibreOffice, bez OpenOffice i Acrobat Readera. Jeśli zbędne programy już tam są, odinstalowuje je. Narzędzia EZD RP, Madkom Sygnatura i 7-Zip zostają. Wyłącza też animacje i zbędny autostart oraz usypia nieużywane karty przeglądarki.

**Po 120 minutach bezczynności** komputer najpierw pobiera i instaluje aktualizacje, a dopiero potem się wyłącza. Ruch myszy anuluje wyłączenie.

**Aktualizacje programów.** Przed wyłączeniem (wieczorem albo po bezczynności) skrypt instaluje też nowe wersje LibreOffice, OpenOffice, Firefoksa, 7-Zip i .NET. Przed aktualizacją tworzy punkt przywracania Windows.

**Aktualizacja ręczna.** Skrót **Aktualizuj salę** w prawym górnym rogu pulpitu pobiera paczkę z GitHuba na nowo i ją instaluje (na koncie administratora wystarczy kliknąć „Tak”, bez hasła).

**Zabezpieczenia:**
- aplikacja nie instaluje się, gdy na dysku zostałoby mniej niż 5 GB;
- paczka z błędną sumą SHA-256 nie zostanie zainstalowana;
- uczestnik nie zmieni tapety MADKOM ani wybranych ustawień Windows.

**Wieczorem o 20:00** komputer:
- pobiera nową paczkę;
- instaluje aktualizacje Windows (Linux: systemu);
- **wyłącza się**. Gdy ktoś jeszcze pracuje, dostaje 10 minut ostrzeżenia.

> **Uwaga:** skrypt kasuje wszystko z pulpitu na każdym koncie poza wykluczonymi w ustawieniach (`KontaPominiete`). Nie instaluj go na komputerze z ważnymi plikami na pulpicie.

## Instalacja jednym poleceniem

**Windows** (PowerShell, potem potwierdź okno UAC):

```powershell
irm https://raw.githubusercontent.com/M4ksiu3/SalkaDW/main/dist/start.ps1 | iex
```

**Windows, wiersz polecenia (cmd)**. Zalecane, gdy wersja z PowerShella zgłasza „Odmowa dostępu”:

1. Start, wpisz `cmd`, kliknij prawym przyciskiem **Wiersz polecenia** i wybierz **Uruchom jako administrator**.
2. Wklej:

```bat
curl -fsSLo "%TEMP%\sala.cmd" https://raw.githubusercontent.com/M4ksiu3/SalkaDW/main/dist/start.cmd && "%TEMP%\sala.cmd"
```

Wszystko dzieje się w jednym oknie. Polecenie pobiera najnowszą wersję paczki (pokazuje „Wersja paczki: …”) i uruchamia instalację. Na końcu okno czeka na naciśnięcie klawisza.

**Linux** (Debian/Ubuntu/Mint/Kali/Fedora):

```bash
curl -fsSL https://raw.githubusercontent.com/M4ksiu3/SalkaDW/main/dist/start.sh | sudo bash
```

Z pendrive'a: pobierz [dist/SalaSzkolen.zip](dist/SalaSzkolen.zip), rozpakuj i kliknij dwukrotnie `instaluj.cmd` (Windows) albo uruchom `sudo bash SalaSzkolen/linux/instaluj.sh` (Linux).

Wystarczy zainstalować raz. Kolejne wersje z GitHuba komputery pobiorą same (automatyczna aktualizacja).

Skrypty instalują się do `C:\Program Files\SalaSzkolen` (Linux: `/opt/sala-szkolen`). Pliki kopiuje `instaluj.cmd` przez `robocopy`, nie PowerShell, bo część antywirusów blokuje PowerShellowi zapis skryptów.

Pełny opis, ustawienia, wyłączanie i odinstalowanie: **[INSTRUKCJA.md](INSTRUKCJA.md)**.
