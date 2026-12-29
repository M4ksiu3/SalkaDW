#!/bin/bash
# =====================================================================
#  SalaSzkolen - SPRZĄTANIE PULPITU (Linux)
#  Uruchamia się przy każdym logowaniu do środowiska graficznego
#  (/etc/xdg/autostart/sala-szkolen-sprzatanie.desktop).
#
#  Pulpit (pliki użytkowników, pliki testowe, skróty, ikony, tapeta), Kosz,
#  foldery Pobrane/Dokumenty/Obrazy, ciasteczka i zapisane hasła przeglądarek,
#  wygaszanie ekranu, domyślne programy (LibreOffice), drukarka PDF, polska klawiatura,
#  listy ostatnio używanych plików. Usuwane pliki trafiają do kosza bezpieczeństwa
#  /var/lib/sala-szkolen/kosz (przegląda go tylko root).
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

# --- Kosz bezpieczeństwa ------------------------------------------------
# Zamiast kasować, przenosimy do <kosz>/<data> <konto> <losowe>/<skąd>. Uczestnik może tam
# tylko wkładać - nie widzi zawartości. Gdy się nie da - kasujemy jak dawniej.
KOSZ_GLOWNY="${SALA_KOSZ:-/var/lib/sala-szkolen/kosz}"
KOSZ_SESJI=""
do_kosza() {   # $1 = co, $2 = skąd (np. Pulpit)
    [ -e "$1" ] || [ -L "$1" ] || return 0
    if [ "${KOSZ_BEZPIECZENSTWA:-0}" = 1 ] && [ -d "$KOSZ_GLOWNY" ] && [ -w "$KOSZ_GLOWNY" ]; then
        if [ -z "$KOSZ_SESJI" ]; then
            KOSZ_SESJI="$KOSZ_GLOWNY/$(date '+%F %H-%M-%S') $UZYTKOWNIK $(od -An -N4 -tx1 /dev/urandom | tr -d ' \n')"
            mkdir -m 700 "$KOSZ_SESJI" 2>/dev/null || KOSZ_SESJI=""
        fi
        if [ -n "$KOSZ_SESJI" ] && mkdir -p "$KOSZ_SESJI/$2" 2>/dev/null && mv -- "$1" "$KOSZ_SESJI/$2/" 2>/dev/null; then
            return 0
        fi
        zapisz "Kosz bezpieczeństwa niedostępny - usuwam: $1"
    fi
    rm -rf -- "$1"
}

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
[ "${SKROT_AKTUALIZACJI:-0}" = 1 ] && [ -f /usr/share/applications/sala-szkolen-aktualizuj.desktop ] \
    && SKROTY["sala-szkolen-aktualizuj.desktop"]=/usr/share/applications/sala-szkolen-aktualizuj.desktop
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
    if do_kosza "$el" Pulpit; then zapisz "Usunięto: $nazwa"; else zapisz "NIE udało się usunąć: $nazwa"; fi
done < <(find "$PULPIT" -mindepth 1 -maxdepth 1 -print0)

# --- 1b. Foldery użytkownika (Pobrane, Dokumenty, Obrazy...) ---------------
for nazwa in ${CZYSC_FOLDERY:-}; do
    case "$nazwa" in
        Pobrane)   klucz=DOWNLOAD;  zapasowy=Downloads ;;
        Dokumenty) klucz=DOCUMENTS; zapasowy=Documents ;;
        Obrazy)    klucz=PICTURES;  zapasowy=Pictures ;;
        Muzyka)    klucz=MUSIC;     zapasowy=Music ;;
        Wideo)     klucz=VIDEOS;    zapasowy=Videos ;;
        *) zapisz "CZYSC_FOLDERY: nieznana nazwa '$nazwa' - pomijam."; continue ;;
    esac
    if command -v xdg-user-dir >/dev/null 2>&1; then folder="$(xdg-user-dir "$klucz" 2>/dev/null)"
    elif [ -d "$HOME/$nazwa" ]; then folder="$HOME/$nazwa"
    else folder="$HOME/$zapasowy"; fi
    folder="${folder%/}"
    # Bezpiecznik: tylko podfolder katalogu domowego - nie sam katalog domowy i nie pulpit
    case "$folder" in
        "$HOME"/?*) ;;
        *) zapisz "Pomijam folder $nazwa (${folder:-nieustawiony}) - to nie podfolder katalogu domowego."; continue ;;
    esac
    [ "$folder" = "${PULPIT%/}" ] && continue
    [ -d "$folder" ] || continue
    while IFS= read -r -d '' el; do
        if do_kosza "$el" "$nazwa"; then zapisz "Usunięto ($nazwa): $(basename "$el")"; else zapisz "NIE udało się usunąć ($nazwa): $el"; fi
    done < <(find "$folder" -mindepth 1 -maxdepth 1 -print0)
done

# --- 2. Przywracanie plików testowych ------------------------------------
if [ -n "$FOLDER_PLIKOW_TESTOWYCH" ]; then
    CEL="$PULPIT/$FOLDER_PLIKOW_TESTOWYCH"
    if ! diff -rq "$ZRODLO_PLIKOW" "$CEL" >/dev/null 2>&1; then
        do_kosza "$CEL" Pulpit   # zmienione pliki testowe (np. praca uczestnika)
        cp -r --no-preserve=mode,ownership "$ZRODLO_PLIKOW" "$CEL"
        chmod -R u+rwX "$CEL"
        zapisz "Przywrócono folder: $CEL"
    fi
else
    while IFS= read -r -d '' f; do
        nazwa="$(basename "$f")"
        if ! diff -rq "$f" "$PULPIT/$nazwa" >/dev/null 2>&1; then
            do_kosza "${PULPIT:?}/$nazwa" Pulpit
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

# --- 6b. Tryb odchudzony: bez animacji -------------------------------------
# Znacznik tworzy instaluj.sh. Gdy zniknie, animacje wracają.
MOJ_ZNACZNIK="$FOLDER_DZIENNIKA/tryb-odchudzony"
if [ -f "$FOLDER/tryb-odchudzony" ] || [ -f "$MOJ_ZNACZNIK" ]; then
    if [ -f "$FOLDER/tryb-odchudzony" ]; then EFEKTY=false; touch "$MOJ_ZNACZNIK"; else EFEKTY=true; rm -f "$MOJ_ZNACZNIK"; fi
    case "$PULPIT_SRODOWISKO" in
        *xfce*)     command -v xfconf-query >/dev/null 2>&1 \
                        && xfconf-query -c xfwm4 -p /general/use_compositing -n -t bool -s "$EFEKTY" 2>/dev/null ;;
        *cinnamon*) gset org.cinnamon desktop-effects "$EFEKTY" ;;
        *mate*)     gset org.mate.Marco.general compositing-manager "$EFEKTY" ;;
        *)          gset org.gnome.desktop.interface enable-animations "$EFEKTY" ;;
    esac
    zapisz "Animacje: $EFEKTY (tryb odchudzony)."
fi

# --- 7. Ciasteczka i zapisane hasła w przeglądarkach ------------------------
# Ciasteczka i dane stron (zalogowania) oraz zapisane hasła. Historia i zakładki zostają.
# Działającej przeglądarki nie ruszamy - jej ciasteczka skasuje zasada przy zamknięciu.
dziala() { pgrep -u "$UZYTKOWNIK" -x "$1" >/dev/null 2>&1; }
usun_dane() {   # $1 = folder profilu, dalej: co usunąć
    local profil="${1%/}" c; shift
    for c in "$@"; do
        if [ -e "$profil/$c" ]; then
            rm -rf -- "${profil:?}/$c" && zapisz "Usunięto: $profil/$c"
        fi
    done
    return 0
}
CO_CHROME=(); CO_FIREFOX=()
if [ "${CZYSC_CIASTECZKA:-0}" = 1 ]; then
    CO_CHROME+=(Cookies Cookies-journal Network/Cookies Network/Cookies-journal "Local Storage" "Session Storage" IndexedDB)
    CO_FIREFOX+=(cookies.sqlite cookies.sqlite-wal cookies.sqlite-shm webappsstore.sqlite webappsstore.sqlite-wal
                 webappsstore.sqlite-shm sessionstore.jsonlz4 sessionstore-backups storage/default)
fi
if [ "${BEZ_ZAPISYWANIA_HASEL:-0}" = 1 ]; then
    CO_CHROME+=("Login Data" "Login Data-journal" "Login Data For Account" "Login Data For Account-journal")
    CO_FIREFOX+=(logins.json logins-backup.json)
fi
KONFIG="${XDG_CONFIG_HOME:-$HOME/.config}"
if [ ${#CO_CHROME[@]} -gt 0 ]; then
    for para in google-chrome:chrome chromium:chromium microsoft-edge:msedge; do
        katalog="$KONFIG/${para%%:*}"; proces="${para#*:}"
        [ -d "$katalog" ] || continue
        if dziala "$proces"; then zapisz "$proces działa - ciasteczek i haseł nie ruszam."; continue; fi
        for profil in "$katalog/Default" "$katalog"/Profile\ *; do
            [ -d "$profil" ] || continue
            usun_dane "$profil" "${CO_CHROME[@]}"
        done
    done
fi
if [ ${#CO_FIREFOX[@]} -gt 0 ]; then
    if dziala firefox || dziala firefox-esr || dziala firefox-bin; then
        zapisz "Firefox działa - ciasteczek i haseł nie ruszam."
    else
        for baza in "$HOME/.mozilla/firefox" "$HOME/snap/firefox/common/.mozilla/firefox" "$KONFIG/mozilla/firefox"; do
            for profil in "$baza"/*/; do
                [ -f "$profil/prefs.js" ] || [ -f "$profil/times.json" ] || continue
                usun_dane "$profil" "${CO_FIREFOX[@]}"
            done
        done
    fi
fi

# --- 8. Ekran nie gaśnie, wygaszacz wyłączony ---------------------------
if [ "${BEZ_USYPIANIA:-0}" = 1 ]; then
    case "$PULPIT_SRODOWISKO" in
        *xfce*)
            if command -v xfconf-query >/dev/null 2>&1; then
                xp() { xfconf-query -c "$1" -p "$2" -n -t "$3" -s "$4" 2>/dev/null || xfconf-query -c "$1" -p "$2" -s "$4" 2>/dev/null; }
                xp xfce4-power-manager /xfce4-power-manager/dpms-enabled bool false
                xp xfce4-power-manager /xfce4-power-manager/blank-on-ac int 0
                xp xfce4-screensaver /saver/enabled bool false
            fi ;;
        *cinnamon*)
            gset org.cinnamon.desktop.session idle-delay 0
            gset org.cinnamon.settings-daemon.plugins.power sleep-display-ac 0
            gset org.cinnamon.settings-daemon.plugins.power sleep-inactive-ac-timeout 0 ;;
        *mate*)
            gset org.mate.screensaver idle-activation-enabled false
            gset org.mate.power-manager sleep-display-ac 0
            gset org.mate.power-manager sleep-computer-ac 0 ;;
        *kde*|*plasma*)
            for kw in kwriteconfig6 kwriteconfig5; do
                command -v "$kw" >/dev/null 2>&1 || continue
                "$kw" --file kscreenlockerrc --group Daemon --key Autolock false
                "$kw" --file powerdevilrc --group AC --group Display --key TurnOffDisplayWhenIdle false
                "$kw" --file powerdevilrc --group AC --group SuspendAndShutdown --key AutoSuspendAction 0
                break
            done ;;
        *)
            gset org.gnome.desktop.session idle-delay 0
            gset org.gnome.settings-daemon.plugins.power sleep-inactive-ac-type nothing ;;
    esac
    # Wygaszacz i oszczędzanie energii samego serwera X
    if [ -n "${DISPLAY:-}" ] && command -v xset >/dev/null 2>&1; then xset s off -dpms 2>/dev/null; fi
    zapisz "Wygaszanie ekranu wyłączone."
fi

# --- 9. Domyślne programy: dokumenty -> LibreOffice ------------------------
if [ "${DOMYSLNE_PROGRAMY:-0}" = 1 ] && command -v xdg-mime >/dev/null 2>&1; then
    domyslny() {   # $1 = plik .desktop, dalej typy MIME
        local program="$1"; shift
        znajdz_desktop "$program" >/dev/null && xdg-mime default "$program" "$@" 2>/dev/null
        return 0
    }
    domyslny libreoffice-writer.desktop application/vnd.oasis.opendocument.text \
        application/vnd.oasis.opendocument.text-template application/msword application/rtf \
        application/vnd.openxmlformats-officedocument.wordprocessingml.document
    domyslny libreoffice-calc.desktop application/vnd.oasis.opendocument.spreadsheet \
        application/vnd.oasis.opendocument.spreadsheet-template application/vnd.ms-excel \
        application/vnd.openxmlformats-officedocument.spreadsheetml.sheet
    domyslny libreoffice-impress.desktop application/vnd.oasis.opendocument.presentation \
        application/vnd.oasis.opendocument.presentation-template application/vnd.ms-powerpoint \
        application/vnd.openxmlformats-officedocument.presentationml.presentation
    domyslny libreoffice-draw.desktop application/vnd.oasis.opendocument.graphics
fi

# --- 10. Domyślna drukarka PDF ---------------------------------------------
if [ "${DRUKARKA_PDF:-0}" = 1 ] && command -v lpstat >/dev/null 2>&1 && command -v lpoptions >/dev/null 2>&1; then
    KOLEJKA_PDF="$(LC_ALL=C lpstat -v 2>/dev/null | awk '/cups-pdf:/ { sub(":", "", $3); print $3; exit }')"
    DOMYSLNA="$(LC_ALL=C lpstat -d 2>/dev/null | awk -F': ' '{ print $2 }')"
    if [ -n "$KOLEJKA_PDF" ] && [ "$DOMYSLNA" != "$KOLEJKA_PDF" ]; then
        lpoptions -d "$KOLEJKA_PDF" >/dev/null 2>&1 && zapisz "Domyślna drukarka: $KOLEJKA_PDF"
    fi
fi

# --- 11. Polska klawiatura -------------------------------------------------
# Jedyny układ: polski (programisty). Znika przełączanie na inne układy.
if [ "${USTAWIENIA_REGIONALNE:-0}" = 1 ]; then
    UKLAD="${UKLAD_KLAWIATURY:-pl}"
    case "$PULPIT_SRODOWISKO" in
        *xfce*)
            if command -v xfconf-query >/dev/null 2>&1; then
                xk() { xfconf-query -c keyboard-layout -p "$1" -n -t "$2" -s "$3" 2>/dev/null || xfconf-query -c keyboard-layout -p "$1" -s "$3" 2>/dev/null; }
                xk /Default/XkbDisable bool false
                xk /Default/XkbLayout string "$UKLAD"
                xk /Default/XkbVariant string ""
            fi ;;
        *cinnamon*) gset org.gnome.libgnomekbd.keyboard layouts "['$UKLAD']" ;;
        *mate*)     gset org.mate.peripherals-keyboard-xkb.kbd layouts "['$UKLAD']" ;;
        *kde*|*plasma*)
            for kw in kwriteconfig6 kwriteconfig5; do
                command -v "$kw" >/dev/null 2>&1 || continue
                "$kw" --file kxkbrc --group Layout --key Use true
                "$kw" --file kxkbrc --group Layout --key LayoutList "$UKLAD"
                break
            done ;;
        *)          gset org.gnome.desktop.input-sources sources "[('xkb', '$UKLAD')]" ;;
    esac
    # Bieżąca sesja X11 od razu (Wayland bierze układ z ustawień środowiska)
    if [ -n "${DISPLAY:-}" ] && [ "${XDG_SESSION_TYPE:-}" != wayland ] && command -v setxkbmap >/dev/null 2>&1; then
        setxkbmap "$UKLAD" 2>/dev/null
    fi
    zapisz "Klawiatura: $UKLAD."
fi

# --- 12. Raz na kilka dni: pamięć podręczna przeglądarek i miniatury ----------
# Historia, zakładki i ustawienia przeglądarek zostają - znika tylko pamięć podręczna stron.
if [ "${CZYSZCZENIE_CO_DNI:-0}" -gt 0 ] 2>/dev/null; then
    ZNACZNIK="$FOLDER_DZIENNIKA/ostatnie-czyszczenie"
    OSTATNIO="$(cat "$ZNACZNIK" 2>/dev/null || echo 0)"
    if [ $(( $(date +%s) - ${OSTATNIO:-0} )) -ge $(( CZYSZCZENIE_CO_DNI * 86400 )) ] 2>/dev/null; then
        CACHE="${XDG_CACHE_HOME:-$HOME/.cache}"
        DO_USUNIECIA=("$CACHE/thumbnails")
        for para in google-chrome:chrome chromium:chromium microsoft-edge:msedge; do
            dziala "${para#*:}" || DO_USUNIECIA+=("$CACHE/${para%%:*}")
        done
        if ! dziala firefox && ! dziala firefox-esr && ! dziala firefox-bin; then
            for f in "$CACHE"/mozilla/firefox/*/cache2 "$HOME"/snap/firefox/common/.cache/mozilla/firefox/*/cache2; do
                [ -d "$f" ] && DO_USUNIECIA+=("$f")
            done
        fi
        KB=0
        for f in "${DO_USUNIECIA[@]}"; do
            [ -e "$f" ] || continue
            KB=$(( KB + $(du -sk -- "$f" 2>/dev/null | cut -f1) ))
            rm -rf -- "$f"
        done
        date +%s > "$ZNACZNIK"
        zapisz "Czyszczenie pamięci podręcznej przeglądarek: zwolniono $(( KB / 1024 )) MB."
    fi
fi

# --- 13. Ślady po poprzednim uczestniku: ostatnio używane pliki ------------------
if [ "${CZYSC_OSTATNIO_UZYWANE:-0}" = 1 ]; then
    DANE="${XDG_DATA_HOME:-$HOME/.local/share}"
    rm -f -- "$DANE/recently-used.xbel"                    # GNOME, XFCE, Cinnamon, MATE, okna otwierania
    rm -rf -- "$DANE/RecentDocuments"                       # KDE
    if ! dziala soffice.bin; then                           # LibreOffice / OpenOffice: lista ostatnich dokumentów
        for xcu in "$KONFIG/libreoffice/4/user/registrymodifications.xcu" "$HOME/.openoffice/4/user/registrymodifications.xcu"; do
            [ -f "$xcu" ] || continue
            if grep -qE 'org\.openoffice\.Office\.Histories/Histories|org\.openoffice\.Office\.Common/History/(PickList|HistoryList)' "$xcu"; then
                grep -vE 'org\.openoffice\.Office\.Histories/Histories|org\.openoffice\.Office\.Common/History/(PickList|HistoryList)' "$xcu" > "$xcu.sala" \
                    && mv -f -- "$xcu.sala" "$xcu" && zapisz "Wyczyszczono ostatnie dokumenty: $xcu"
            fi
        done
    fi
    for h in .bash_history .zsh_history; do [ -s "$HOME/$h" ] && : > "$HOME/$h"; done   # historia terminala
    zapisz "Wyczyszczono listy ostatnio używanych plików."
fi

# Odświeżenie pulpitu XFCE
case "$PULPIT_SRODOWISKO" in *xfce*) command -v xfdesktop >/dev/null 2>&1 && pgrep -u "$UZYTKOWNIK" xfdesktop >/dev/null && xfdesktop --reload 2>/dev/null ;; esac

zapisz "=== Koniec sprzątania."
exit 0
