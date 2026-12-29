#!/bin/bash
# SalaSzkolen - pobranie i uruchomienie instalacji (Linux)
# Użycie (jedno polecenie):
#   curl -fsSL http://ADRES/start.sh | sudo bash
set -euo pipefail

ADRES_PACZKI='https://raw.githubusercontent.com/M4ksiu3/SalkaDW/main/dist/SalaSzkolen.zip'

if [ "$(id -u)" -ne 0 ]; then
    echo "Uruchom przez sudo:  curl -fsSL <adres>/start.sh | sudo bash" >&2
    exit 1
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# GitHub trzyma pliki spod .../main/... w pamięci podręcznej przez kilka minut,
# więc pobieramy paczkę spod adresu przypiętego do najnowszego commita.
if [[ "$ADRES_PACZKI" =~ ^https://raw\.githubusercontent\.com/([^/]+)/([^/]+)/main/(.+)$ ]]; then
    REPO="${BASH_REMATCH[1]}/${BASH_REMATCH[2]}"; RESZTA="${BASH_REMATCH[3]}"
    SHA="$(curl -fsSL -H 'Accept: application/vnd.github.sha' "https://api.github.com/repos/$REPO/commits/main" 2>/dev/null || true)"
    if [[ "$SHA" =~ ^[0-9a-f]{40}$ ]]; then
        ADRES_PACZKI="https://raw.githubusercontent.com/$REPO/$SHA/$RESZTA"
        echo "Wersja paczki: ${SHA:0:7}"
    fi
fi

echo "Pobieram paczkę: $ADRES_PACZKI"
curl -fsSL --retry 3 -o "$tmp/paczka.zip" "$ADRES_PACZKI"

# Suma kontrolna: uszkodzonej albo niepełnej paczki nie instalujemy
MA_BYC="$(curl -fsSL --retry 3 "$ADRES_PACZKI.sha256" | awk 'NR==1 {print $1}')"
JEST="$(sha256sum "$tmp/paczka.zip" | cut -d' ' -f1)"
if ! [[ "$MA_BYC" =~ ^[0-9a-f]{64}$ ]] || [ "$JEST" != "$MA_BYC" ]; then
    echo "Suma SHA-256 paczki się nie zgadza - paczka jest uszkodzona. Nic nie zainstalowano. Spróbuj ponownie za kilka minut." >&2
    exit 1
fi
echo "Suma kontrolna paczki: OK"

if ! command -v unzip >/dev/null 2>&1; then
    if command -v apt-get >/dev/null 2>&1; then apt-get update -qq && apt-get install -y -qq unzip
    elif command -v dnf >/dev/null 2>&1; then dnf install -y -q unzip
    fi
fi
unzip -q "$tmp/paczka.zip" -d "$tmp"

bash "$tmp/SalaSzkolen/linux/instaluj.sh" "$@"
