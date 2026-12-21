#!/bin/bash
# =====================================================================
#  SalaSzkolen - SPRZĄTANIE PULPITU (Linux)
#  Uruchamia się przy każdym logowaniu do środowiska graficznego
#  (/etc/xdg/autostart/sala-szkolen-sprzatanie.desktop).
#
#  Wyłączenie: Ustawienia > Sesja i uruchamianie (XFCE) albo
#  Aplikacje startowe (GNOME/Cinnamon/MATE) > odznacz "Sprzątanie pulpitu".
# =====================================================================

FOLDER="${SALA_FOLDER:-/opt/sala-szkolen}"
WZORZEC="$FOLDER/wzorzec"

[ -f "$FOLDER/ustawienia.conf" ] || exit 1
# shellcheck source=ustawienia.conf
. "$FOLDER/ustawienia.conf"

FOLDER_DZIENNIKA="${XDG_CACHE_HOME:-$HOME/.cache}/sala-szkolen"
mkdir -p "$FOLDER_DZIENNIKA"
DZIENNIK="$FOLDER_DZIENNIKA/sprzatanie.log"
if [ -f "$DZIENNIK" ] && [ "$(stat -c %s "$DZIENNIK")" -gt 1048576 ]; then rm -f "$DZIENNIK"; fi
zapisz() { echo "$(date '+%F %T')  $*" >> "$DZIENNIK"; }

UZYTKOWNIK="$(id -un)"
for k in $KONTA_POMINIETE; do
    if [ "$k" = "$UZYTKOWNIK" ]; then zapisz "Konto $UZYTKOWNIK jest pominięte."; exit 0; fi
done

if [ ! -d "$WZORZEC/Pliki testowe" ]; then
    zapisz "Brak wzorca $WZORZEC - przerywam, żeby niczego nie skasować przez pomyłkę."
    exit 1
fi

# --- Gdzie jest pulpit? -----------------------------------------------
PULPIT=""
command -v xdg-user-dir >/dev/null 2>&1 && PULPIT="$(xdg-user-dir DESKTOP 2>/dev/null)"
if [ -z "$PULPIT" ] || [ "$PULPIT" = "$HOME" ]; then
    # xdg-user-dir zwraca katalog domowy, gdy pulpit nie jest ustawiony
    if   [ -d "$HOME/Pulpit" ];  then PULPIT="$HOME/Pulpit"
    else PULPIT="$HOME/Desktop"; fi
fi
if [ "$PULPIT" = "$HOME" ] || [ "$PULPIT" = "/" ] || [ -z "$PULPIT" ]; then
    zapisz "Pulpit wskazuje na katalog domowy - przerywam dla bezpieczeństwa."
    exit 1
fi
mkdir -p "$PULPIT"
zapisz "=== Start sprzątania: $UZYTKOWNIK, pulpit $PULPIT"

PULPIT_SRODOWISKO="$(echo "${XDG_CURRENT_DESKTOP:-}" | tr '[:upper:]' '[:lower:]')"

# --- Skróty do przeglądarek i menedżera plików --------------------------
znajdz_desktop() {   # znajduje plik .desktop zainstalowanego programu
    local nazwa
    for nazwa in "$@"; do
        for katalog in /usr/share/applications /usr/local/share/applications \
                       /var/lib/snapd/desktop/applications /var/lib/flatpak/exports/share/applications; do
            [ -f "$katalog/$nazwa" ] && { echo "$katalog/$nazwa"; return 0; }
        done
    done
    return 1
}

declare -A SKROTY=()   # nazwa pliku na pulpicie -> źródłowy plik .desktop
[ "$SKROT_FIREFOX" = 1 ] && z=$(znajdz_desktop firefox.desktop firefox-esr.desktop firefox_firefox.desktop org.mozilla.firefox.desktop) && SKROTY["firefox.desktop"]="$z"
[ "$SKROT_CHROME" = 1 ]  && z=$(znajdz_desktop google-chrome.desktop) && SKROTY["google-chrome.desktop"]="$z"
[ "$SKROT_EDGE" = 1 ]    && z=$(znajdz_desktop microsoft-edge.desktop) && SKROTY["microsoft-edge.desktop"]="$z"
[ "${SKROT_LIBREOFFICE:-0}" = 1 ] && z=$(znajdz_desktop libreoffice-startcenter.desktop org.libreoffice.LibreOffice.desktop) && SKROTY["libreoffice.desktop"]="$z"
if [ "${SKROT_OPENOFFICE:-0}" = 1 ]; then
    if z=$(znajdz_desktop openoffice4-startcenter.desktop); then SKROTY["openoffice.desktop"]="$z"
    elif [ -f /opt/openoffice4/share/xdg/startcenter.desktop ]; then SKROTY["openoffice.desktop"]=/opt/openoffice4/share/xdg/startcenter.desktop; fi
fi

MENEDZER_PLIKOW=""
for p in thunar nautilus nemo caja dolphin pcmanfm-qt pcmanfm; do
    command -v "$p" >/dev/null 2>&1 && { MENEDZER_PLIKOW="$p"; break; }
done

# Kosz i "Ten komputer": XFCE / GNOME / Cinnamon / MATE mają własne ikony systemowe.
# W innych środowiskach (np. KDE) tworzymy zwykłe skróty.
IKONY_SYSTEMOWE=0
case "$PULPIT_SRODOWISKO" in *xfce*|*gnome*|*unity*|*cinnamon*|*mate*) IKONY_SYSTEMOWE=1 ;; esac

DOZWOLONE=()
for n in "${!SKROTY[@]}"; do DOZWOLONE+=("$n"); done
[ "$SKROT_EKSPLORATOR" = 1 ] && [ -n "$MENEDZER_PLIKOW" ] && DOZWOLONE+=("eksplorator-plikow.desktop")
if [ "$IKONY_SYSTEMOWE" = 0 ]; then
    [ "$IKONA_KOSZ" = 1 ] && DOZWOLONE+=("kosz.desktop")
    [ "$IKONA_TEN_KOMPUTER" = 1 ] && DOZWOLONE+=("ten-komputer.desktop")
fi
ZRODLO_PLIKOW="$WZORZEC/Pliki testowe"
if [ -n "$FOLDER_PLIKOW_TESTOWYCH" ]; then
    DOZWOLONE+=("$FOLDER_PLIKOW_TESTOWYCH")
else
    while IFS= read -r -d '' f; do DOZWOLONE+=("$(basename "$f")"); done \
        < <(find "$ZRODLO_PLIKOW" -mindepth 1 -maxdepth 1 -print0)
fi

for n in ${ZACHOWAJ_NA_PULPICIE:-}; do DOZWOLONE+=("$n"); done

dozwolony() {
    local x
    for x in "${DOZWOLONE[@]}"; do [ "$x" = "$1" ] && return 0; done
    return 1
}

# Skrót do programu: plik .desktop typu Application (nie Link do strony czy dokumentu)
skrot_programu() {
    [ "${ZACHOWAJ_SKROTY_PROGRAMOW:-1}" = 1 ] || return 1
    case "$1" in *.desktop) ;; *) return 1 ;; esac
    [ -f "$1" ] && grep -q '^Type=Application' "$1"
}

# --- 1. Usuwanie wszystkiego spoza listy ---------------------------------
while IFS= read -r -d '' el; do
    nazwa="$(basename "$el")"
    dozwolony "$nazwa" && continue
    skrot_programu "$el" && continue
    if rm -rf -- "$el"; then zapisz "Usunięto: $nazwa"; else zapisz "NIE udało się usunąć: $nazwa"; fi
done < <(find "$PULPIT" -mindepth 1 -maxdepth 1 -print0)

# --- 2. Przywracanie plików testowych ------------------------------------
if [ -n "$FOLDER_PLIKOW_TESTOWYCH" ]; then
    CEL="$PULPIT/$FOLDER_PLIKOW_TESTOWYCH"
    if ! diff -rq "$ZRODLO_PLIKOW" "$CEL" >/dev/null 2>&1; then
        rm -rf -- "$CEL"
        cp -r --no-preserve=mode,ownership "$ZRODLO_PLIKOW" "$CEL"
        chmod -R u+rwX "$CEL"
        zapisz "Przywrócono folder: $CEL"
    fi
else
    while IFS= read -r -d '' f; do
        nazwa="$(basename "$f")"
        if ! diff -rq "$f" "$PULPIT/$nazwa" >/dev/null 2>&1; then
            rm -rf -- "${PULPIT:?}/$nazwa"
            cp -r --no-preserve=mode,ownership "$f" "$PULPIT/$nazwa"
            chmod -R u+rwX "$PULPIT/$nazwa"
            zapisz "Przywrócono: $nazwa"
        fi
    done < <(find "$ZRODLO_PLIKOW" -mindepth 1 -maxdepth 1 -print0)
fi

# --- 3. Skróty ---------------------------------------------------------
zaufaj() {   # oznacza skrót jako zaufany, żeby dało się go uruchomić
    chmod +x "$1"
    command -v gio >/dev/null 2>&1 && gio set "$1" metadata::trusted true 2>/dev/null
    # XFCE >= 4.18 sprawdza sumę kontrolną
    command -v gio >/dev/null 2>&1 && command -v sha256sum >/dev/null 2>&1 && \
        gio set -t string "$1" metadata::xfce-exe-checksum "$(sha256sum "$1" | cut -d' ' -f1)" 2>/dev/null
    return 0
}

for n in "${!SKROTY[@]}"; do
    cp -f "${SKROTY[$n]}" "$PULPIT/$n" && zaufaj "$PULPIT/$n"
done

if [ "$SKROT_EKSPLORATOR" = 1 ] && [ -n "$MENEDZER_PLIKOW" ]; then
    cat > "$PULPIT/eksplorator-plikow.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Eksplorator plików
Exec=$MENEDZER_PLIKOW
Icon=system-file-manager
Terminal=false
EOF
    zaufaj "$PULPIT/eksplorator-plikow.desktop"
fi

# --- 4. Kosz i Ten komputer ------------------------------------------
gset() { command -v gsettings >/dev/null 2>&1 && gsettings set "$@" 2>/dev/null; return 0; }
case "$PULPIT_SRODOWISKO" in
    *xfce*)
        if command -v xfconf-query >/dev/null 2>&1; then
            xq() { xfconf-query -c xfce4-desktop -p "/desktop-icons/$1" -n -t "$2" -s "$3" 2>/dev/null \
                   || xfconf-query -c xfce4-desktop -p "/desktop-icons/$1" -s "$3" 2>/dev/null; }
            xq style int 2                                   # 2 = ikony plików na pulpicie
            xq file-icons/show-trash      bool "$([ "$IKONA_KOSZ" = 1 ] && echo true || echo false)"
            xq file-icons/show-filesystem bool "$([ "$IKONA_TEN_KOMPUTER" = 1 ] && echo true || echo false)"
            xq file-icons/show-home       bool false
            xq file-icons/show-removable  bool true
        fi ;;
    *cinnamon*)
        gset org.nemo.desktop trash-icon-visible    "$([ "$IKONA_KOSZ" = 1 ] && echo true || echo false)"
        gset org.nemo.desktop computer-icon-visible "$([ "$IKONA_TEN_KOMPUTER" = 1 ] && echo true || echo false)"
        gset org.nemo.desktop home-icon-visible false ;;
    *mate*)
        gset org.mate.caja.desktop trash-icon-visible    "$([ "$IKONA_KOSZ" = 1 ] && echo true || echo false)"
        gset org.mate.caja.desktop computer-icon-visible "$([ "$IKONA_TEN_KOMPUTER" = 1 ] && echo true || echo false)"
        gset org.mate.caja.desktop home-icon-visible false ;;
    *gnome*|*unity*)
        # GNOME (rozszerzenie Desktop Icons NG) nie ma ikony "Ten komputer" - pokazujemy Folder domowy
        gset org.gnome.shell.extensions.ding show-trash "$([ "$IKONA_KOSZ" = 1 ] && echo true || echo false)"
        gset org.gnome.shell.extensions.ding show-home  "$([ "$IKONA_TEN_KOMPUTER" = 1 ] && echo true || echo false)" ;;
    *)
        if [ "$IKONA_KOSZ" = 1 ]; then
            cat > "$PULPIT/kosz.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Kosz
Exec=xdg-open trash:/
Icon=user-trash
Terminal=false
EOF
            zaufaj "$PULPIT/kosz.desktop"
        fi
        if [ "$IKONA_TEN_KOMPUTER" = 1 ]; then
            cat > "$PULPIT/ten-komputer.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Ten komputer
Exec=${MENEDZER_PLIKOW:-xdg-open} /
Icon=computer
Terminal=false
EOF
            zaufaj "$PULPIT/ten-komputer.desktop"
        fi ;;
esac

# --- 5. Kosz ------------------------------------------------------------
if [ "$OPROZNIJ_KOSZ" = 1 ]; then
    KOSZ="${XDG_DATA_HOME:-$HOME/.local/share}/Trash"
    rm -rf -- "$KOSZ/files" "$KOSZ/info" "$KOSZ/expunged" 2>/dev/null
    mkdir -p "$KOSZ/files" "$KOSZ/info"
    zapisz "Kosz opróżniony."
fi

# --- 6. Tapeta -----------------------------------------------------------
TAPETA_PLIK="$WZORZEC/tapeta-madkom.jpg"
if [ "${TAPETA:-1}" = 1 ] && [ -f "$TAPETA_PLIK" ]; then
    case "$PULPIT_SRODOWISKO" in
        *xfce*)
            if command -v xfconf-query >/dev/null 2>&1; then
                WLASCIWOSCI="$(xfconf-query -c xfce4-desktop -l 2>/dev/null | grep '/last-image$')"
                [ -z "$WLASCIWOSCI" ] && WLASCIWOSCI="/backdrop/screen0/monitor0/workspace0/last-image"
                for w in $WLASCIWOSCI; do
                    xfconf-query -c xfce4-desktop -p "$w" -n -t string -s "$TAPETA_PLIK" 2>/dev/null \
                        || xfconf-query -c xfce4-desktop -p "$w" -s "$TAPETA_PLIK" 2>/dev/null
                    xfconf-query -c xfce4-desktop -p "${w%last-image}image-style" -n -t int -s 5 2>/dev/null \
                        || xfconf-query -c xfce4-desktop -p "${w%last-image}image-style" -s 5 2>/dev/null
                done
            fi ;;
        *cinnamon*)
            gset org.cinnamon.desktop.background picture-uri "file://$TAPETA_PLIK"
            gset org.cinnamon.desktop.background picture-options zoom ;;
        *mate*)
            gset org.mate.background picture-filename "$TAPETA_PLIK"
            gset org.mate.background picture-options zoom ;;
        *kde*|*plasma*)
            command -v plasma-apply-wallpaperimage >/dev/null 2>&1 && plasma-apply-wallpaperimage "$TAPETA_PLIK" >/dev/null 2>&1 ;;
        *)
            gset org.gnome.desktop.background picture-uri "file://$TAPETA_PLIK"
            gset org.gnome.desktop.background picture-uri-dark "file://$TAPETA_PLIK"
            gset org.gnome.desktop.background picture-options zoom ;;
    esac
    zapisz "Ustawiono tapetę MADKOM."
fi

# Odświeżenie pulpitu XFCE
case "$PULPIT_SRODOWISKO" in *xfce*) command -v xfdesktop >/dev/null 2>&1 && pgrep -u "$UZYTKOWNIK" xfdesktop >/dev/null && xfdesktop --reload 2>/dev/null ;; esac

zapisz "=== Koniec sprzątania."
exit 0
