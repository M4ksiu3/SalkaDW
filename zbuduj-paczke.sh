#!/bin/bash
# =====================================================================
#  Składa paczkę do wrzucenia na serwer (lub do udostępnienia z laptopa).
#
#  bash zbuduj-paczke.sh http://192.168.1.10:8000
#
#  Wynik w folderze dist/:
#    SalaSzkolen.zip  - cała paczka
#    SalaSzkolen.zip.sha256 - suma kontrolna, sprawdzana przed instalacją
#    start.ps1        - pobieracz dla Windows  (irm .../start.ps1 | iex)
#    start.sh         - pobieracz dla Linuksa  (curl .../start.sh | sudo bash)
#    start.cmd        - pobieracz dla Windows  (wiersz polecenia cmd)
#    wersja.txt       - wersja paczki (dla automatycznej aktualizacji)
# =====================================================================
set -euo pipefail

ADRES="${1:-}"
if [ -z "$ADRES" ]; then
    echo "Podaj adres, pod którym będzie folder dist, np.:"
    echo "  bash zbuduj-paczke.sh http://192.168.1.10:8000"
    exit 1
fi
ADRES="${ADRES%/}"

TU="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DIST="$TU/dist"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

rm -rf "$DIST"; mkdir -p "$DIST" "$TMP/SalaSzkolen"
cp -r "$TU/windows" "$TU/linux" "$TU/wzorzec" "$TU/aplikacje" "$TU/instaluj.cmd" "$TU/INSTRUKCJA.md" "$TMP/SalaSzkolen/"
# Wersja paczki = skrót zawartości: zmienia się tylko, gdy zmieni się coś w paczce.
# Automatyczna aktualizacja porównuje dist/wersja.txt z wersja.txt na komputerze.
WERSJA="$(cd "$TMP/SalaSzkolen" && find . -type f -print0 | LC_ALL=C sort -z | xargs -0 sha256sum | sha256sum | cut -c1-12)"
echo "$WERSJA" > "$TMP/SalaSzkolen/wersja.txt"
cp "$TMP/SalaSzkolen/wersja.txt" "$DIST/wersja.txt"
# Zip budowany Pythonem: polskie nazwy plików dostają znacznik UTF-8 (inaczej Windows -
# tar, Expand-Archive - przekręca np. "Wysyłka"), a pliki zachowują uprawnienia (Linux).
python3 -I - "$TMP" "$DIST/SalaSzkolen.zip" <<'PY'
import os, sys, zipfile
zrodlo, wynik = sys.argv[1], sys.argv[2]
with zipfile.ZipFile(wynik, 'w', zipfile.ZIP_DEFLATED) as z:
    for katalog, podkatalogi, pliki in os.walk(os.path.join(zrodlo, 'SalaSzkolen')):
        podkatalogi.sort()
        wzgledny = os.path.relpath(katalog, zrodlo)
        z.write(katalog, wzgledny + '/')
        for plik in sorted(pliki):
            z.write(os.path.join(katalog, plik), os.path.join(wzgledny, plik))
PY

(cd "$DIST" && sha256sum SalaSzkolen.zip > SalaSzkolen.zip.sha256)

sed "s|__ADRES_PACZKI__|$ADRES/SalaSzkolen.zip|" "$TU/start.ps1" > "$DIST/start.ps1"
sed "s|__ADRES_PACZKI__|$ADRES/SalaSzkolen.zip|" "$TU/start.sh"  > "$DIST/start.sh"
# Repozytorium GitHub (właściciel/nazwa), żeby start.cmd mógł pobrać najnowszą wersję
REPO=""
if [[ "$ADRES" =~ ^https://raw\.githubusercontent\.com/([^/]+)/([^/]+)/main/dist$ ]]; then REPO="${BASH_REMATCH[1]}/${BASH_REMATCH[2]}"; fi
sed -e "s|__ADRES_PACZKI__|$ADRES/SalaSzkolen.zip|" -e "s|__REPO__|$REPO|" -e 's/\r$//; s/$/\r/' "$TU/start.cmd" > "$DIST/start.cmd"

echo "Gotowe: $DIST (wersja paczki $WERSJA)"
ls -la "$DIST"
echo
echo "Polecenie dla Windows (PowerShell):"
echo "  irm $ADRES/start.ps1 | iex"
echo
echo "Polecenie dla Windows (wiersz polecen cmd jako administrator):"
echo "  curl -fsSLo \"%TEMP%\\sala.cmd\" $ADRES/start.cmd && \"%TEMP%\\sala.cmd\""
echo
echo "Polecenie dla Linuksa (terminal):"
echo "  curl -fsSL $ADRES/start.sh | sudo bash"
