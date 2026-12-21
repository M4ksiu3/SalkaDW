# SalkaDW: sprzątanie pulpitu w sali szkoleniowej

Przy każdym logowaniu skrypt czyści pulpit i ustawia tapetę MADKOM. Znikają pliki i foldery utworzone przez uczestników (`.odt`, `.txt`, `.pdf`, pobrane pliki, nowe foldery). Zostają Kosz, Ten komputer, Eksplorator plików, przeglądarki, skróty do zainstalowanych programów i folder **Pliki testowe**, przywracany ze wzorca. Pliki testowe z logo MADKOM są w formatach: docx, xlsx, odt, ods, odp, pptx, rtf, txt, csv, pdf, png i jpg.

Przy starcie komputera skrypt doinstalowuje brakujące aplikacje: przeglądarki, **LibreOffice**, **Apache OpenOffice**, .NET 10 Desktop Runtime, NASK Desk 2.0, QuickScan (EZD RP) i **Madkom Sygnatura** (SIDAS Podpis Elektroniczny, Windows i Linux, instalowany z paczki).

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

Skrypty instalują się do `C:\Program Files\SalaSzkolen` (Linux: `/opt/sala-szkolen`). Pliki kopiuje `instaluj.cmd` przez `robocopy`, nie PowerShell, bo część antywirusów blokuje PowerShellowi zapis skryptów.

Pełny opis, ustawienia, wyłączanie i odinstalowanie: **[INSTRUKCJA.md](INSTRUKCJA.md)**.
