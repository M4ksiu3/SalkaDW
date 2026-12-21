# SalkaDW: sprzątanie pulpitu w sali szkoleniowej

Przy każdym logowaniu skrypt czyści pulpit. Zostają tylko Kosz, Ten komputer, Eksplorator plików, Firefox, Chrome, Edge i folder **Pliki testowe**, przywracany ze wzorca. Przy starcie komputera skrypt doinstalowuje brakujące aplikacje: przeglądarki, .NET 10 Desktop Runtime, NASK Desk 2.0, QuickScan (EZD RP) i **Madkom Sygnatura** (SIDAS Podpis Elektroniczny, Windows i Linux, instalowany z paczki).

> **Uwaga:** skrypt kasuje wszystko z pulpitu na każdym koncie poza wykluczonymi w ustawieniach (`KontaPominiete`). Nie instaluj go na komputerze z ważnymi plikami na pulpicie.

## Instalacja jednym poleceniem

**Windows** (PowerShell, potem potwierdź okno UAC):

```powershell
irm https://raw.githubusercontent.com/M4ksiu3/SalkaDW/main/dist/start.ps1 | iex
```

**Windows, wiersz polecenia (cmd)** jako administrator, bez PowerShella przy pobieraniu:

```bat
curl -fsSLo "%TEMP%\sala.cmd" https://raw.githubusercontent.com/M4ksiu3/SalkaDW/main/dist/start.cmd && "%TEMP%\sala.cmd"
```

**Linux** (Debian/Ubuntu/Mint/Kali/Fedora):

```bash
curl -fsSL https://raw.githubusercontent.com/M4ksiu3/SalkaDW/main/dist/start.sh | sudo bash
```

Z pendrive'a: pobierz [dist/SalaSzkolen.zip](dist/SalaSzkolen.zip), rozpakuj i kliknij dwukrotnie `instaluj.cmd` (Windows) albo uruchom `sudo bash SalaSzkolen/linux/instaluj.sh` (Linux).

Pełny opis, ustawienia, wyłączanie i odinstalowanie: **[INSTRUKCJA.md](INSTRUKCJA.md)**.
