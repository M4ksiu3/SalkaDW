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

echo "Pobieram paczkę: $ADRES_PACZKI"
curl -fsSL --retry 3 -o "$tmp/paczka.zip" "$ADRES_PACZKI"

if ! command -v unzip >/dev/null 2>&1; then
    if command -v apt-get >/dev/null 2>&1; then apt-get update -qq && apt-get install -y -qq unzip
    elif command -v dnf >/dev/null 2>&1; then dnf install -y -q unzip
    fi
fi
unzip -q "$tmp/paczka.zip" -d "$tmp"

bash "$tmp/SalaSzkolen/linux/instaluj.sh" "$@"
