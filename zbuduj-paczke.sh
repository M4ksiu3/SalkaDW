#!/bin/bash
# =====================================================================
#  Składa paczkę do wrzucenia na serwer (lub do udostępnienia z laptopa).
#
#  bash zbuduj-paczke.sh http://192.168.1.10:8000
#
#  Wynik w folderze dist/:
#    SalaSzkolen.zip  - cała paczka
#    start.ps1        - pobieracz dla Windows  (irm .../start.ps1 | iex)
#    start.sh         - pobieracz dla Linuksa  (curl .../start.sh | sudo bash)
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
(cd "$TMP" && zip -qr "$DIST/SalaSzkolen.zip" SalaSzkolen)

sed "s|__ADRES_PACZKI__|$ADRES/SalaSzkolen.zip|" "$TU/start.ps1" > "$DIST/start.ps1"
sed "s|__ADRES_PACZKI__|$ADRES/SalaSzkolen.zip|" "$TU/start.sh"  > "$DIST/start.sh"

echo "Gotowe: $DIST"
ls -la "$DIST"
echo
echo "Polecenie dla Windows (PowerShell):"
echo "  irm $ADRES/start.ps1 | iex"
echo
echo "Polecenie dla Linuksa (terminal):"
echo "  curl -fsSL $ADRES/start.sh | sudo bash"
