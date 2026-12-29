#!/bin/bash
# =====================================================================
#  SalaSzkolen - INSTALACJA (Linux: Debian/Ubuntu/Mint/Kali albo Fedora)
#  Uruchamiać jako root (sudo).
#
#  sudo bash instaluj.sh              pełna instalacja
#  sudo bash instaluj.sh --kontrola   tylko doinstalowanie brakujących aplikacji
#                                     (uruchamia to usługa przy starcie)
#  sudo bash instaluj.sh --wylacz     kontrola + aktualizacje systemu + wyłączenie komputera
#                                     (uruchamia to timer sala-szkolen-wylaczanie wieczorem)
#  sudo bash instaluj.sh --bezczynnosc  jak --wylacz, ale tylko gdy nikt nie używa komputera
#                                     (co 5 minut sprawdza to timer sala-szkolen-bezczynnosc)
#  sudo bash instaluj.sh --pobierz    pobiera paczkę na nowo i ją instaluje (skrót "Aktualizuj salę")
#  sudo bash instaluj.sh --odinstaluj usuwa sprzątanie, usługi i ustawione zasady
#
#  Usługa sala-szkolen-kontrola (przy starcie i codziennie, timer) uruchamia --kontrola:
#  najpierw sprawdza, czy pod ADRES_AKTUALIZACJI jest nowa paczka (automatyczna
#  aktualizacja), potem doinstalowuje brakujące aplikacje i przywraca ustawienia systemu.
#
#  Uwaga: NASK Desk i QuickScan istnieją tylko dla Windows - tu się nie instalują.
#  Madkom Sygnatura instaluje się z folderu aplikacje/ paczki (bez internetu).
# =====================================================================
set -uo pipefail

DOCELOWY=/opt/sala-szkolen
AUTOSTART=/etc/xdg/autostart/sala-szkolen-sprzatanie.desktop
USLUGA=/etc/systemd/system/sala-szkolen-kontrola.service
TIMER=/etc/systemd/system/sala-szkolen-kontrola.timer
USLUGA_WYLACZANIA=/etc/systemd/system/sala-szkolen-wylaczanie.service
TIMER_WYLACZANIA=/etc/systemd/system/sala-szkolen-wylaczanie.timer
POLITYKI_CHROMOWE=(/etc/opt/chrome/policies/managed /etc/chromium/policies/managed /etc/opt/edge/policies/managed)
PLIK_POLITYK=sala-szkolen.json
APT_BEZ_RESTARTU=/etc/apt/apt.conf.d/52sala-szkolen
TIMESYNCD_SERWERY=/etc/systemd/timesyncd.conf.d/sala-szkolen.conf
KOSZ_GLOWNY=/var/lib/sala-szkolen/kosz
DCONF_WARTOSCI=/etc/dconf/db/local.d/90-sala-szkolen
DCONF_BLOKADY=/etc/dconf/db/local.d/locks/90-sala-szkolen
DCONF_PROFIL=/etc/dconf/profile/user
USLUGA_BEZCZYNNOSCI=/etc/systemd/system/sala-szkolen-bezczynnosc.service
TIMER_BEZCZYNNOSCI=/etc/systemd/system/sala-szkolen-bezczynnosc.timer
SKROT_AKTUALIZUJ=/usr/share/applications/sala-szkolen-aktualizuj.desktop
ODCHUDZONY=0   # ustawia ustaw_tryb_odchudzony
CELE_USYPIANIA=(sleep.target suspend.target hibernate.target hybrid-sleep.target)
SYGNATURA_FOLDER=/opt/madkom-sygnatura
SYGNATURA_MENU=/usr/share/applications/madkom-sygnatura.desktop
SYGNATURA_AUTOSTART=/etc/xdg/autostart/madkom-sygnatura.desktop
FOLDER_SKRYPTU="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FOLDER_PACZKI="$(dirname "$FOLDER_SKRYPTU")"

TRYB=pelny
WYLACZ=0
POBIERZ=0
BEZCZYNNOSC=0
case "${1:-}" in
    --kontrola)   TRYB=kontrola ;;
    --wylacz)     TRYB=kontrola; WYLACZ=1 ;;
    --bezczynnosc) TRYB=kontrola; WYLACZ=1; BEZCZYNNOSC=1 ;;
    --pobierz)    TRYB=kontrola; POBIERZ=1 ;;
    --odinstaluj) TRYB=odinstaluj ;;
    "") ;;
    *) echo "Nieznany parametr: $1"; exit 1 ;;
esac

if [ "$(id -u)" -ne 0 ]; then echo "Uruchom jako root: sudo bash $0" >&2; exit 1; fi

napisz() { echo "$(date +%T)  $*"; }
BLEDY=()

czekaj_na_internet() {   # $1 = serwer do sprawdzenia
    for _ in $(seq 1 30); do
        getent hosts "${1:-dl.google.com}" >/dev/null 2>&1 && return 0
        sleep 10
    done
    return 1
}

# --- Strona startowa i zakładki ----------------------------------------------
json_tekst() { local t="${1//\\/\\\\}"; t="${t//\"/\\\"}"; printf '"%s"' "$t"; }
zakladki_json() {   # zakładki z ustawień jako JSON (format Chrome/Edge/Firefox); kod 1 = brak
    local wpis json
    declare -p ZAKLADKI >/dev/null 2>&1 && [ ${#ZAKLADKI[@]} -gt 0 ] || return 1
    json="[{\"toplevel_name\": $(json_tekst "${FOLDER_ZAKLADEK:-Sala szkoleniowa}")}"
    for wpis in "${ZAKLADKI[@]}"; do
        json+=", {\"name\": $(json_tekst "${wpis%%|*}"), \"url\": $(json_tekst "${wpis#*|}")}"
    done
    printf '%s]' "$json"
}

# --- Zasady przeglądarek Chrome / Chromium / Edge (pliki JSON) -------------------
polityki_przegladarek() {   # $1 = 1 ustaw wg ustawień, 0 usuń
    local wpisy=() k tekst strona="${STRONA_STARTOWA:-}" zakladki=""
    if [ "$1" = 1 ]; then
        zakladki="$(zakladki_json)" || zakladki=""
        # Start: strona startowa (4) albo nowa karta (5) - nigdy przywracanie poprzedniej
        # sesji, bo przywróciłoby też zalogowania
        if [ "${CZYSC_CIASTECZKA:-0}" = 1 ] || [ -n "$strona" ]; then
            wpisy+=("\"RestoreOnStartup\": $([ -n "$strona" ] && echo 4 || echo 5)")
        fi
        if [ -n "$strona" ]; then
            wpisy+=("\"RestoreOnStartupURLs\": [$(json_tekst "$strona")]" "\"HomepageLocation\": $(json_tekst "$strona")"
                    '"HomepageIsNewTabPage": false' '"ShowHomeButton": true')
        fi
        if [ -n "$zakladki" ]; then
            wpisy+=("\"ManagedBookmarks\": $zakladki" "\"ManagedFavorites\": $zakladki"
                    '"BookmarkBarEnabled": true' '"FavoritesBarEnabled": true')
        fi
        # ciasteczka tylko na czas pracy przeglądarki, bez pracy w tle
        [ "${CZYSC_CIASTECZKA:-0}" = 1 ] && wpisy+=('"DefaultCookiesSetting": 4' '"BackgroundModeEnabled": false')
        [ "${BEZ_ROZPRASZACZY:-0}" = 1 ] && wpisy+=('"DefaultBrowserSettingEnabled": false' '"PromotionalTabsEnabled": false' '"HideFirstRunExperience": true')
        # tryb odchudzony: nieużywane karty zwalniają pamięć
        [ "$ODCHUDZONY" = 1 ] && [ "${ODCHUDZONY_OSZCZEDZANIE:-0}" = 1 ] \
            && wpisy+=('"HighEfficiencyModeEnabled": true' '"SleepingTabsEnabled": true' '"SleepingTabsTimeout": 300')
        [ "${BEZ_ZAPISYWANIA_HASEL:-0}" = 1 ] && wpisy+=('"PasswordManagerEnabled": false')
    fi
    for k in "${POLITYKI_CHROMOWE[@]}"; do
        if [ ${#wpisy[@]} -gt 0 ]; then
            tekst="$(printf '  %s,\n' "${wpisy[@]}")"
            mkdir -p "$k" && printf '{\n%s\n}\n' "${tekst%,}" > "$k/$PLIK_POLITYK" && chmod 0644 "$k/$PLIK_POLITYK" \
                || BLEDY+=("Zasady przeglądarki - $k/$PLIK_POLITYK")
        else
            rm -f "$k/$PLIK_POLITYK"
        fi
    done
}

# --- Zasady Firefoksa (policies.json) ---------------------------------------
# Dopisujemy nasze zasady do pliku dystrybucji (np. Kali ma tam własne). Oryginał zostaje
# w policies.json.sala-szkolen-kopia i wraca przy odinstalowaniu albo wyłączeniu ustawień.
polityki_firefox() {   # $1 = 1 ustaw wg ustawień, 0 przywróć oryginał
    local cele=() d plik
    for d in /usr/lib/firefox /usr/lib/firefox-esr /usr/lib64/firefox /usr/lib64/firefox-esr /opt/firefox; do
        [ -d "$d" ] && cele+=("$d/distribution/policies.json")
    done
    if [ -e /snap/bin/firefox ] || [ -f /etc/firefox/policies/policies.json ]; then cele+=(/etc/firefox/policies/policies.json); fi
    [ ${#cele[@]} -eq 0 ] && return 0
    if ! command -v python3 >/dev/null 2>&1; then
        [ "$1" = 1 ] && BLEDY+=("Firefox - brak python3, zasady nie ustawione")
        return 0
    fi
    for plik in "${cele[@]}"; do
        python3 -I - "$plik" "$1" "${CZYSC_CIASTECZKA:-0}" "${BEZ_ROZPRASZACZY:-0}" "${BEZ_ZAPISYWANIA_HASEL:-0}" \
                "${STRONA_STARTOWA:-}" "$(zakladki_json || true)" <<'PY' || BLEDY+=("Firefox - zasady w $plik")
import json, os, sys
plik, ustaw = sys.argv[1], sys.argv[2] == '1'
ciasteczka, rozpraszacze, bez_hasel = sys.argv[3] == '1', sys.argv[4] == '1', sys.argv[5] == '1'
strona, zakladki = sys.argv[6].strip(), sys.argv[7].strip()
kopia = plik + '.sala-szkolen-kopia'
if not os.path.exists(kopia):
    if not ustaw:
        sys.exit(0)
    os.makedirs(os.path.dirname(plik), exist_ok=True)
    with open(kopia, 'w', encoding='utf-8') as f:   # pusta kopia = pliku wcześniej nie było
        f.write(open(plik, encoding='utf-8').read() if os.path.exists(plik) else '')
oryginal = open(kopia, encoding='utf-8').read()
dodatki = {}
if ustaw and ciasteczka:
    dodatki['SanitizeOnShutdown'] = {'Cookies': True, 'Sessions': True}
if ustaw and rozpraszacze:
    dodatki.update({'DontCheckDefaultBrowser': True, 'OverrideFirstRunPage': '', 'OverridePostUpdatePage': ''})
if ustaw and strona:
    dodatki['Homepage'] = {'URL': strona, 'StartPage': 'homepage', 'Locked': False}
if ustaw and zakladki:
    dodatki.update({'ManagedBookmarks': json.loads(zakladki), 'DisplayBookmarksToolbar': True})
if ustaw and bez_hasel:
    dodatki.update({'PasswordManagerEnabled': False, 'OfferToSaveLogins': False})
if not dodatki:
    if oryginal:
        open(plik, 'w', encoding='utf-8').write(oryginal)
    elif os.path.exists(plik):
        os.remove(plik)
    os.remove(kopia)
    sys.exit(0)
dane = json.loads(oryginal) if oryginal.strip() else {}
dane.setdefault('policies', {}).update(dodatki)
with open(plik, 'w', encoding='utf-8') as f:
    f.write(json.dumps(dane, indent=2, ensure_ascii=False) + '\n')
os.chmod(plik, 0o644)
PY
    done
}

# --- Blokada tapety (dconf: GNOME, Cinnamon, MATE) -----------------------------
blokada_tapety() {   # $1 = 1 zablokuj, 0 odblokuj
    local tapeta="$DOCELOWY/wzorzec/tapeta-madkom.jpg"
    if [ "$1" != 1 ] || [ ! -f "$tapeta" ]; then
        [ -f "$DCONF_WARTOSCI" ] || [ -f "$DCONF_BLOKADY" ] || return 0
        rm -f "$DCONF_WARTOSCI" "$DCONF_BLOKADY"
        grep -q '^# SalaSzkolen' "$DCONF_PROFIL" 2>/dev/null && rm -f "$DCONF_PROFIL"
        dconf update 2>/dev/null
        napisz "Blokada tapety zdjęta."
        return 0
    fi
    if ! command -v dconf >/dev/null 2>&1; then
        [ "${MP:-}" = apt ] && command -v gsettings >/dev/null 2>&1 && apt-get install -y -qq dconf-cli >/dev/null 2>&1
        command -v dconf >/dev/null 2>&1 || { napisz "Blokada tapety: brak programu dconf - pomijam."; return 0; }
    fi
    if [ ! -f "$DCONF_PROFIL" ]; then
        mkdir -p "$(dirname "$DCONF_PROFIL")"
        printf '%s\n' '# SalaSzkolen' 'user-db:user' 'system-db:local' > "$DCONF_PROFIL"
    elif ! grep -q '^system-db:local' "$DCONF_PROFIL"; then
        napisz "Blokada tapety: $DCONF_PROFIL nie używa bazy local - pomijam."; return 0
    fi
    mkdir -p "$(dirname "$DCONF_BLOKADY")"
    cat > "$DCONF_WARTOSCI" <<KONIEC
[org/gnome/desktop/background]
picture-uri='file://$tapeta'
picture-uri-dark='file://$tapeta'
picture-options='zoom'

[org/cinnamon/desktop/background]
picture-uri='file://$tapeta'
picture-options='zoom'

[org/mate/desktop/background]
picture-filename='$tapeta'
picture-options='zoom'
KONIEC
    printf '%s\n' /org/gnome/desktop/background/picture-{uri,uri-dark,options} \
        /org/cinnamon/desktop/background/picture-{uri,options} \
        /org/mate/desktop/background/picture-{filename,options} > "$DCONF_BLOKADY"
    chmod 0644 "$DCONF_WARTOSCI" "$DCONF_BLOKADY" "$DCONF_PROFIL"
    dconf update || BLEDY+=("Blokada tapety - dconf update")
}

usypianie() {   # $1 = 1 zablokuj usypianie, 0 przywróć (tylko jeśli my blokowaliśmy)
    command -v systemctl >/dev/null 2>&1 || return 0
    local znacznik="$DOCELOWY/.usypianie-zablokowane"
    if [ "$1" = 1 ]; then
        if [ ! -f "$znacznik" ]; then
            systemctl mask "${CELE_USYPIANIA[@]}" >/dev/null 2>&1 && touch "$znacznik" && napisz "Usypianie komputera wyłączone."
        fi
    elif [ -f "$znacznik" ]; then
        systemctl unmask "${CELE_USYPIANIA[@]}" >/dev/null 2>&1
        rm -f "$znacznik"
        napisz "Usypianie komputera przywrócone."
    fi
}

# =====================================================================
if [ "$TRYB" = odinstaluj ]; then
    systemctl disable --now sala-szkolen-kontrola.timer sala-szkolen-wylaczanie.timer sala-szkolen-bezczynnosc.timer 2>/dev/null
    systemctl disable --now sala-szkolen-kontrola.service 2>/dev/null
    rm -f "$USLUGA_BEZCZYNNOSCI" "$TIMER_BEZCZYNNOSCI" "$SKROT_AKTUALIZUJ" "$AUTOSTART" "$USLUGA" "$TIMER" "$USLUGA_WYLACZANIA" "$TIMER_WYLACZANIA" "$APT_BEZ_RESTARTU" "$TIMESYNCD_SERWERY"
    systemctl daemon-reload 2>/dev/null
    polityki_przegladarek 0
    polityki_firefox 0
    usypianie 0
    blokada_tapety 0
    rm -rf "$DOCELOWY"
    [ -d "$KOSZ_GLOWNY" ] && napisz "Kosz bezpieczeństwa $KOSZ_GLOWNY zostaje (są w nim pliki uczestników) - usuń go ręcznie, gdy nie będzie potrzebny."
    napisz "Usunięto sprzątanie i usługę. Aplikacje zostały zainstalowane."
    exit 0
fi

# =====================================================================
#  1. Kopiowanie plików do /opt/sala-szkolen
# =====================================================================
if [ "$TRYB" = pelny ]; then
    if [ ! -d "$FOLDER_PACZKI/wzorzec/Pliki testowe" ]; then
        echo "Nie widzę $FOLDER_PACZKI/wzorzec/Pliki testowe - uruchamiasz z pełnej paczki?" >&2
        exit 1
    fi
    napisz "Kopiuję pliki do $DOCELOWY"
    mkdir -p "$DOCELOWY"
    install -m 0755 "$FOLDER_SKRYPTU/instaluj.sh"   "$DOCELOWY/instaluj.sh"
    install -m 0755 "$FOLDER_SKRYPTU/sprzatanie.sh" "$DOCELOWY/sprzatanie.sh"
    install -m 0644 "$FOLDER_SKRYPTU/ustawienia.conf" "$DOCELOWY/ustawienia.conf"
    # Wersja paczki - porównywana przez automatyczną aktualizację
    if [ -f "$FOLDER_PACZKI/wersja.txt" ]; then install -m 0644 "$FOLDER_PACZKI/wersja.txt" "$DOCELOWY/wersja.txt"; fi
    rm -rf "$DOCELOWY/wzorzec"
    cp -r "$FOLDER_PACZKI/wzorzec" "$DOCELOWY/wzorzec"
    chown -R root:root "$DOCELOWY"
    find "$DOCELOWY/wzorzec" -type d -exec chmod 0755 {} +
    find "$DOCELOWY/wzorzec" -type f -exec chmod 0644 {} +

    # Instalator Madkom Sygnatura z paczki - kopia zostaje, żeby kontrola przy starcie
    # mogła doinstalować aplikację bez pendrive'a i bez internetu
    rm -rf "$DOCELOWY/aplikacje"
    mkdir -p "$DOCELOWY/aplikacje"
    for f in "$FOLDER_PACZKI"/aplikacje/MadkomSygnatura-v*; do
        [ -f "$f" ] && [[ "$f" != *.msi ]] && install -m 0755 "$f" "$DOCELOWY/aplikacje/"
    done
fi

# shellcheck source=ustawienia.conf
. "$DOCELOWY/ustawienia.conf"
[ "$TRYB" = kontrola ] && [ "$WYLACZ" != 1 ] && [ "$POBIERZ" != 1 ] && [ "$KONTROLA_PRZY_STARCIE" != 1 ] && exit 0

# --- Bezczynność ------------------------------------------------------------
sekundy_bezczynnosci() {   # wypisuje, ile sekund nikt nie używa komputera; kod 1 = nie wiadomo
    local sesja konto uid ms pid xauth ekran k
    sesja="$(loginctl show-seat seat0 -p ActiveSession --value 2>/dev/null)"
    [ -n "$sesja" ] && [ "$(loginctl show-session "$sesja" -p Class --value 2>/dev/null)" = user ] || return 1
    konto="$(loginctl show-session "$sesja" -p Name --value)"
    uid="$(loginctl show-session "$sesja" -p User --value)"
    for k in $KONTA_POMINIETE; do [ "$k" = "$konto" ] && return 1; done
    # GNOME (X11 i Wayland)
    ms="$(runuser -u "$konto" -- env DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$uid/bus" \
          gdbus call --session --timeout 5 --dest org.gnome.Mutter.IdleMonitor --object-path /org/gnome/Mutter/IdleMonitor/Core \
          --method org.gnome.Mutter.IdleMonitor.GetIdletime 2>/dev/null | sed -n 's/^(uint64 \([0-9]*\),)$/\1/p')"
    # inne pulpity X11
    if [ -z "$ms" ] && command -v xprintidle >/dev/null 2>&1; then
        ekran="$(loginctl show-session "$sesja" -p Display --value 2>/dev/null)"
        for pid in $(pgrep -u "$uid" 2>/dev/null); do
            xauth="$(tr '\0' '\n' < "/proc/$pid/environ" 2>/dev/null | sed -n 's/^XAUTHORITY=//p' | head -n 1)"
            [ -n "$xauth" ] && break
        done
        ms="$(runuser -u "$konto" -- env DISPLAY="${ekran:-:0}" ${xauth:+XAUTHORITY="$xauth"} xprintidle 2>/dev/null | grep -oE '^[0-9]+$')"
    fi
    [ -n "$ms" ] || return 1
    echo $(( ms / 1000 ))
}
ktos_wrocil() {   # przerwa krótsza niż limit = ktoś ruszył myszą, odkąd zaczęliśmy
    local s; s="$(sekundy_bezczynnosci)" || return 0
    [ "$s" -lt $(( BEZCZYNNOSC_MINUT * 60 )) ]
}
if [ "$BEZCZYNNOSC" = 1 ]; then
    [ "${BEZCZYNNOSC_MINUT:-0}" -gt 0 ] || exit 0
    ktos_wrocil && exit 0
    systemctl is-active sala-szkolen-kontrola.service sala-szkolen-wylaczanie.service 2>/dev/null | grep -qE '^activ' && exit 0
    napisz "Nikt nie używa komputera od ponad $BEZCZYNNOSC_MINUT min - aktualizacje i wyłączenie."
fi

# --- Punkt przywracania (Timeshift, raz dziennie) ---------------------------------
punkt_przywracania() {
    [ "${PUNKT_PRZYWRACANIA:-0}" = 1 ] && command -v timeshift >/dev/null 2>&1 || return 0
    [ "$(cat "$DOCELOWY/.punkt-przywracania" 2>/dev/null)" = "$(date +%F)" ] && return 0
    if timeshift --create --scripted --comments "SalaSzkolen - przed aktualizacja" >/dev/null 2>&1; then
        date +%F > "$DOCELOWY/.punkt-przywracania"; napisz "Punkt przywracania (Timeshift): utworzony."
    else
        napisz "Punkt przywracania (Timeshift): nie udało się utworzyć."
    fi
}

if command -v apt-get >/dev/null 2>&1; then MP=apt
elif command -v dnf >/dev/null 2>&1; then MP=dnf
else MP=""; BLEDY+=("Nieznany menedżer pakietów - zainstaluj przeglądarki ręcznie."); fi

# --- Wieczorem: aktualizacje systemu i wyłączenie (tylko --wylacz) --------------
wylacz_komputer() {
    if [ "$BEZCZYNNOSC" = 1 ] && ktos_wrocil; then napisz "Ktoś wrócił do komputera - nie wyłączam."; return; fi
    if [ "${AKTUALIZACJE_SYSTEMU:-0}" = 1 ]; then
        punkt_przywracania
        napisz "Aktualizacje systemu..."
        if [ "$MP" = apt ]; then
            apt-get update -qq && apt-get -y -qq -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold upgrade \
                && napisz "Aktualizacje systemu: zainstalowane." || napisz "Aktualizacje systemu: BŁĄD."
        elif [ "$MP" = dnf ]; then
            dnf -y -q upgrade && napisz "Aktualizacje systemu: zainstalowane." || napisz "Aktualizacje systemu: BŁĄD."
        fi
    fi
    if [ "$BEZCZYNNOSC" = 1 ]; then
        if ktos_wrocil; then napisz "Ktoś wrócił do komputera - nie wyłączam."; return; fi
        napisz "Aktualizacje gotowe, nikt nie używa komputera - wyłączam za 5 minut."
        shutdown -h +5 "Nikt nie używa komputera: wyłączy się za 5 minut. Aby anulować, rusz myszą." 2>&1
        for _ in $(seq 1 100); do
            sleep 3
            if ktos_wrocil; then shutdown -c 2>/dev/null; napisz "Ktoś wrócił do komputera - wyłączenie anulowane."; return; fi
        done
        return
    fi
    if [ -n "$(who 2>/dev/null)" ]; then
        napisz "Ktoś jest zalogowany - wyłączam za 10 minut."
        shutdown -h +10 "Sala szkoleniowa: komputer wyłączy się za 10 minut. Anulowanie: sudo shutdown -c" 2>&1
    else
        napisz "Wyłączam komputer za minutę."
        shutdown -h +1 2>&1
    fi
}

# =====================================================================
#  Automatyczna aktualizacja (tylko --kontrola)
# =====================================================================
sprawdz_aktualizacje() {   # kod 0 = zainstalowano nową paczkę
    local adres="${ADRES_AKTUALIZACJI%/}" serwer sha nowa obecna tmp kod suma
    [ -n "$adres" ] || return 1
    serwer="${adres#*://}"; serwer="${serwer%%/*}"
    if ! czekaj_na_internet "$serwer"; then napisz "Aktualizacja: brak internetu - sprawdzę przy następnej kontroli."; return 1; fi
    # GitHub trzyma pliki spod .../main/... w pamięci podręcznej - przypinamy adres do najnowszego commita
    if [[ "$adres" =~ ^https://raw\.githubusercontent\.com/([^/]+)/([^/]+)/main/(.+)$ ]]; then
        local repo="${BASH_REMATCH[1]}/${BASH_REMATCH[2]}" reszta="${BASH_REMATCH[3]}"
        sha="$(curl -fsSL -H 'Accept: application/vnd.github.sha' "https://api.github.com/repos/$repo/commits/main" 2>/dev/null || true)"
        [[ "$sha" =~ ^[0-9a-f]{40}$ ]] && adres="https://raw.githubusercontent.com/$repo/$sha/$reszta"
    fi
    nowa="$(curl -fsSL --retry 3 "$adres/wersja.txt" 2>/dev/null | head -n 1 | tr -d '[:space:]')"
    obecna="$(head -n 1 "$DOCELOWY/wersja.txt" 2>/dev/null | tr -d '[:space:]')"
    if [ -z "$nowa" ]; then napisz "Aktualizacja: BŁĄD - nie udało się odczytać wersji paczki."; return 1; fi
    if [ "$nowa" = "$obecna" ] && [ "$POBIERZ" != 1 ]; then
        napisz "Aktualizacja: paczka jest aktualna (${obecna:-wersja nieznana})."
        return 1
    fi
    napisz "Aktualizacja: nowa paczka $nowa (zainstalowana: ${obecna:-nieznana})"
    tmp="$(mktemp -d)"
    if ! curl -fsSL --retry 3 -o "$tmp/paczka.zip" "$adres/SalaSzkolen.zip"; then
        napisz "Aktualizacja: BŁĄD pobierania $adres/SalaSzkolen.zip"; rm -rf "$tmp"; return 1
    fi
    # Suma kontrolna: uszkodzonej albo niepełnej paczki nie instalujemy
    suma="$(curl -fsSL --retry 3 "$adres/SalaSzkolen.zip.sha256" 2>/dev/null | awk 'NR==1 {print $1}')"
    if ! [[ "$suma" =~ ^[0-9a-f]{64}$ ]] || [ "$(sha256sum "$tmp/paczka.zip" | cut -d' ' -f1)" != "$suma" ]; then
        napisz "Aktualizacja: BŁĄD - suma SHA-256 paczki się nie zgadza, nie instaluję."; rm -rf "$tmp"; return 1
    fi
    if command -v unzip >/dev/null 2>&1; then unzip -q "$tmp/paczka.zip" -d "$tmp"
    else python3 -I -m zipfile -e "$tmp/paczka.zip" "$tmp"; fi
    if [ ! -f "$tmp/SalaSzkolen/linux/instaluj.sh" ]; then
        napisz "Aktualizacja: BŁĄD - w paczce nie ma linux/instaluj.sh"; rm -rf "$tmp"; return 1
    fi
    punkt_przywracania
    bash "$tmp/SalaSzkolen/linux/instaluj.sh"; kod=$?
    rm -rf "$tmp"
    napisz "Aktualizacja: zakończona (kod $kod)."
    return 0
}
if [ "$POBIERZ" = 1 ]; then
    if systemctl is-active sala-szkolen-kontrola.service sala-szkolen-wylaczanie.service sala-szkolen-bezczynnosc.service 2>/dev/null | grep -qE '^activ'; then
        napisz "Komputer właśnie sam sprawdza aplikacje i aktualizacje. Spróbuj ponownie za kilkanaście minut."; exit 1
    fi
    sprawdz_aktualizacje || { napisz "Paczka nie została zainstalowana - powód jest wyżej."; exit 1; }
    exit 0
fi
if [ "$TRYB" = kontrola ] && [ "${AUTO_AKTUALIZACJA:-0}" = 1 ]; then
    # nowa paczka zainstalowała się w całości (z brakującymi aplikacjami) - kontrola zrobiona
    if sprawdz_aktualizacje; then
        [ "$WYLACZ" = 1 ] && wylacz_komputer
        exit 0
    fi
fi

# =====================================================================
#  2. Aplikacje
# =====================================================================
ARCH="$(uname -m)"

# --- Tryb odchudzony: mało pamięci RAM albo mały dysk = jedna przeglądarka i mniej aplikacji ---
ustaw_tryb_odchudzony() {
    local ram_mb dysk_gb p a wybrana="${ODCHUDZONY_PRZEGLADARKA:-FIREFOX}"
    ram_mb="$(awk '/^MemTotal:/ {print int($2 / 1024)}' /proc/meminfo 2>/dev/null)"
    dysk_gb="$(df -k --output=size / 2>/dev/null | tail -n 1 | tr -d ' ')"; dysk_gb=$(( ${dysk_gb:-0} / 1048576 ))
    case "${TRYB_ODCHUDZONY:-0}" in
        1) ;;
        auto)
            # +512 MB zapasu, bo system nie podaje dokładnie tyle, ile jest w kościach
            if { [ "${ram_mb:-0}" -gt 0 ] && [ "$ram_mb" -le $(( ${ODCHUDZONY_DO_GB:-4} * 1024 + 512 )) ]; } \
               || { [ "$dysk_gb" -gt 0 ] && [ "$dysk_gb" -le "${ODCHUDZONY_DYSK_GB:-0}" ]; }; then :; else return 0; fi ;;
        *) return 0 ;;
    esac
    ODCHUDZONY=1
    case "$wybrana" in FIREFOX|CHROME|EDGE) ;; *) wybrana=FIREFOX ;; esac
    for p in FIREFOX CHROME EDGE; do printf -v "INSTALUJ_$p" 0; done
    printf -v "INSTALUJ_$wybrana" 1
    for a in ${ODCHUDZONY_POMIJA:-}; do printf -v "INSTALUJ_$a" 0; done
    napisz "Tryb odchudzony (RAM: ${ram_mb:-?} MB, dysk: $dysk_gb GB): przeglądarka $wybrana, bez: ${ODCHUDZONY_POMIJA:-}"
}
ustaw_tryb_odchudzony

# --- Madkom Sygnatura (z paczki, bez internetu) -------------------------
# Plik np. MadkomSygnatura-v1.2.2; instalujemy, gdy go nie ma albo w paczce jest inna wersja.
if [ "${INSTALUJ_SYGNATURA:-0}" = 1 ]; then
    PLIK_SYGNATURY="$(ls -1 "$DOCELOWY"/aplikacje/MadkomSygnatura-v* 2>/dev/null | grep -v '\.msi$' | sort -V | tail -n 1)"
    if [ -z "$PLIK_SYGNATURY" ]; then
        BLEDY+=("Madkom Sygnatura - brak pliku MadkomSygnatura-v* w folderze aplikacje paczki")
    elif [ "$ARCH" != x86_64 ]; then
        BLEDY+=("Madkom Sygnatura - tylko komputery 64-bit (x86_64)")
    else
        WERSJA_SYGNATURY="${PLIK_SYGNATURY##*-v}"
        if [ -x "$SYGNATURA_FOLDER/MadkomSygnatura" ] && [ -f "$SYGNATURA_MENU" ] \
           && [ "$(cat "$SYGNATURA_FOLDER/wersja" 2>/dev/null)" = "$WERSJA_SYGNATURY" ]; then
            napisz "Madkom Sygnatura $WERSJA_SYGNATURY jest już zainstalowana."
        else
            napisz "Instaluję: Madkom Sygnatura $WERSJA_SYGNATURY"
            skrot_sygnatury() {   # $1 = plik .desktop; menu i autostart (przy logowaniu, jak w Windows)
                mkdir -p "$(dirname "$1")" && cat > "$1" <<KONIEC && chmod 0644 "$1"
[Desktop Entry]
Type=Application
Name=Madkom Sygnatura
Comment=SIDAS Podpis Elektroniczny - komponent podpisu (Madkom SA)
Exec=$SYGNATURA_FOLDER/MadkomSygnatura
Icon=application-certificate
Terminal=false
Categories=Office;
X-GNOME-Autostart-enabled=true
KONIEC
            }
            if mkdir -p "$SYGNATURA_FOLDER" \
               && install -m 0755 "$PLIK_SYGNATURY" "$SYGNATURA_FOLDER/MadkomSygnatura" \
               && skrot_sygnatury "$SYGNATURA_MENU" && skrot_sygnatury "$SYGNATURA_AUTOSTART" \
               && echo "$WERSJA_SYGNATURY" > "$SYGNATURA_FOLDER/wersja"; then
                napisz "Madkom Sygnatura - zainstalowano ($SYGNATURA_FOLDER), uruchomi się przy następnym logowaniu."
            else
                BLEDY+=("Madkom Sygnatura - nie udało się zainstalować w $SYGNATURA_FOLDER")
            fi
        fi
    fi
fi

POBRANE="$(mktemp -d)"
trap 'rm -rf "$POBRANE"' EXIT
export DEBIAN_FRONTEND=noninteractive

DO_ZROBIENIA=()
[ "$INSTALUJ_FIREFOX" = 1 ] && ! command -v firefox >/dev/null 2>&1 && ! command -v firefox-esr >/dev/null 2>&1 && DO_ZROBIENIA+=(firefox)
[ "$INSTALUJ_CHROME" = 1 ]  && ! command -v google-chrome >/dev/null 2>&1 && DO_ZROBIENIA+=(chrome)
[ "$INSTALUJ_EDGE" = 1 ]    && ! command -v microsoft-edge >/dev/null 2>&1 && DO_ZROBIENIA+=(edge)
[ "${INSTALUJ_LIBREOFFICE:-0}" = 1 ] && ! command -v libreoffice >/dev/null 2>&1 && DO_ZROBIENIA+=(libreoffice)
[ "${INSTALUJ_OPENOFFICE:-0}" = 1 ]  && [ ! -x /opt/openoffice4/program/soffice ] && DO_ZROBIENIA+=(openoffice)
[ "${INSTALUJ_7ZIP:-0}" = 1 ] && ! command -v 7z >/dev/null 2>&1 && ! command -v 7zz >/dev/null 2>&1 \
    && ! command -v 7za >/dev/null 2>&1 && DO_ZROBIENIA+=(7zip)
[ "${DRUKARKA_PDF:-0}" = 1 ] && [ ! -e /usr/lib/cups/backend/cups-pdf ] && DO_ZROBIENIA+=(drukarka-pdf)
# Synchronizacja zegara potrzebuje programu NTP (chrony albo systemd-timesyncd)
jest_ntp() {
    command -v chronyc >/dev/null 2>&1 || [ -x /lib/systemd/systemd-timesyncd ] \
        || [ -x /usr/lib/systemd/systemd-timesyncd ] || command -v ntpd >/dev/null 2>&1
}
[ "${SYNCHRONIZUJ_ZEGAR:-0}" = 1 ] && ! jest_ntp && DO_ZROBIENIA+=(zegar)
[ "${BEZCZYNNOSC_MINUT:-0}" -gt 0 ] && ! command -v xprintidle >/dev/null 2>&1 && DO_ZROBIENIA+=(pomiar-bezczynnosci)

if [ ${#DO_ZROBIENIA[@]} -eq 0 ]; then
    napisz "Wszystkie aplikacje są już zainstalowane."
elif [ -n "$MP" ]; then
    napisz "Do zainstalowania: ${DO_ZROBIENIA[*]}"
    if [ "$TRYB" = kontrola ] && ! czekaj_na_internet; then
        napisz "Brak internetu - spróbuję przy następnym uruchomieniu."
        DO_ZROBIENIA=()
    fi
    if [ ${#DO_ZROBIENIA[@]} -gt 0 ]; then
        if [ "$MP" = apt ]; then
            apt-get update -qq
            apt-get install -y -qq curl ca-certificates gnupg >/dev/null
        else
            dnf install -y -q curl ca-certificates gnupg2 >/dev/null
        fi
    fi

    for co in "${DO_ZROBIENIA[@]}"; do
        # Miejsce na pobranie i instalację (GB, z zapasem)
        if [ "${MIN_WOLNE_GB:-0}" -gt 0 ]; then
            case "$co" in libreoffice) trzeba=3 ;; chrome|edge|openoffice) trzeba=2 ;; *) trzeba=1 ;; esac
            trzeba=$(( trzeba + MIN_WOLNE_GB ))
            wolne="$(df -k --output=avail / 2>/dev/null | tail -n 1 | tr -d ' ')"
            if [ -n "$wolne" ] && [ "$wolne" -lt $(( trzeba * 1048576 )) ]; then
                BLEDY+=("$co - za mało miejsca na dysku (wolne $(( wolne / 1048576 )) GB, potrzeba $trzeba GB)"); continue
            fi
        fi
        napisz "Instaluję: $co"
        case "$MP:$co" in
            apt:firefox)
                apt-get install -y -qq firefox || apt-get install -y -qq firefox-esr || BLEDY+=("Firefox") ;;
            dnf:firefox)
                dnf install -y -q firefox || BLEDY+=("Firefox") ;;
            apt:chrome)
                if [ "$ARCH" != x86_64 ]; then BLEDY+=("Chrome - tylko komputery 64-bit (x86_64)"); continue; fi
                curl -fsSL --retry 3 -o "$POBRANE/chrome.deb" https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb \
                  && apt-get install -y -qq "$POBRANE/chrome.deb" || BLEDY+=("Chrome") ;;
            dnf:chrome)
                if [ "$ARCH" != x86_64 ]; then BLEDY+=("Chrome - tylko komputery 64-bit (x86_64)"); continue; fi
                dnf install -y -q https://dl.google.com/linux/direct/google-chrome-stable_current_x86_64.rpm || BLEDY+=("Chrome") ;;
            apt:edge)
                if [ "$ARCH" != x86_64 ]; then BLEDY+=("Edge - tylko komputery 64-bit (x86_64)"); continue; fi
                install -d -m 0755 /usr/share/keyrings
                curl -fsSL https://packages.microsoft.com/keys/microsoft.asc | gpg --dearmor --yes -o /usr/share/keyrings/microsoft-edge.gpg
                echo "deb [arch=amd64 signed-by=/usr/share/keyrings/microsoft-edge.gpg] https://packages.microsoft.com/repos/edge stable main" \
                    > /etc/apt/sources.list.d/microsoft-edge.list
                apt-get update -qq && apt-get install -y -qq microsoft-edge-stable || BLEDY+=("Edge") ;;
            apt:libreoffice)
                apt-get install -y -qq libreoffice || BLEDY+=("LibreOffice")
                apt-get install -y -qq libreoffice-l10n-pl >/dev/null 2>&1 || true ;;
            dnf:libreoffice)
                dnf install -y -q libreoffice || BLEDY+=("LibreOffice")
                dnf install -y -q libreoffice-langpack-pl >/dev/null 2>&1 || true ;;
            *:openoffice)
                if [ "$ARCH" != x86_64 ]; then BLEDY+=("OpenOffice - tylko komputery 64-bit (x86_64)"); continue; fi
                # Najnowsza wersja z archiwum Apache (np. 4.1.17), paczki deb albo rpm po polsku
                WERSJA_OO="$(curl -fsSL https://archive.apache.org/dist/openoffice/ | grep -oE 'href="4\.[0-9]+\.[0-9]+/"' \
                             | grep -oE '4\.[0-9]+\.[0-9]+' | sort -V | tail -n 1)"
                if [ -z "$WERSJA_OO" ]; then BLEDY+=("OpenOffice - nie znalazłem wersji na archive.apache.org"); continue; fi
                TYP=deb; [ "$MP" = dnf ] && TYP=rpm
                ADRES_OO="https://archive.apache.org/dist/openoffice/$WERSJA_OO/binaries/pl/Apache_OpenOffice_${WERSJA_OO}_Linux_x86-64_install-${TYP}_pl.tar.gz"
                mkdir -p "$POBRANE/oo"
                if ! curl -fsSL --retry 3 -o "$POBRANE/oo.tar.gz" "$ADRES_OO" || ! tar -xzf "$POBRANE/oo.tar.gz" -C "$POBRANE/oo"; then
                    BLEDY+=("OpenOffice - pobieranie $ADRES_OO"); continue
                fi
                if [ "$TYP" = deb ]; then
                    mapfile -t PAKIETY < <(find "$POBRANE/oo" -path '*DEBS*' -name '*.deb' | grep -v 'desktop-integration')
                    mapfile -t MENU < <(find "$POBRANE/oo" -path '*desktop-integration*' -name '*debian-menus*.deb')
                    dpkg -i "${PAKIETY[@]}" "${MENU[@]}" >/dev/null || BLEDY+=("OpenOffice $WERSJA_OO")
                else
                    mapfile -t PAKIETY < <(find "$POBRANE/oo" -path '*RPMS*' -name '*.rpm' | grep -v 'desktop-integration')
                    mapfile -t MENU < <(find "$POBRANE/oo" -path '*desktop-integration*' -name '*redhat-menus*.rpm')
                    dnf install -y -q "${PAKIETY[@]}" "${MENU[@]}" || BLEDY+=("OpenOffice $WERSJA_OO")
                fi ;;
            apt:7zip)
                apt-get install -y -qq 7zip || apt-get install -y -qq p7zip-full || BLEDY+=("7-Zip") ;;
            dnf:7zip)
                dnf install -y -q 7zip || dnf install -y -q p7zip p7zip-plugins || BLEDY+=("7-Zip") ;;
            *:pomiar-bezczynnosci)   # brak nie jest błędem: GNOME go nie potrzebuje
                if [ "$MP" = apt ]; then apt-get install -y -qq xprintidle; else dnf install -y -q xprintidle; fi >/dev/null 2>&1 \
                    || napisz "  brak programu xprintidle - wyłączanie po bezczynności zadziała tylko w GNOME" ;;
            apt:zegar)
                apt-get install -y -qq systemd-timesyncd || BLEDY+=("Synchronizacja zegara (systemd-timesyncd)") ;;
            dnf:zegar)
                dnf install -y -q chrony || BLEDY+=("Synchronizacja zegara (chrony)") ;;
            apt:drukarka-pdf)
                apt-get install -y -qq printer-driver-cups-pdf || BLEDY+=("Drukarka PDF (printer-driver-cups-pdf)") ;;
            dnf:drukarka-pdf)
                dnf install -y -q cups-pdf || BLEDY+=("Drukarka PDF (cups-pdf)") ;;
            dnf:edge)
                if [ "$ARCH" != x86_64 ]; then BLEDY+=("Edge - tylko komputery 64-bit (x86_64)"); continue; fi
                rpm --import https://packages.microsoft.com/keys/microsoft.asc
                cat > /etc/yum.repos.d/microsoft-edge.repo <<'EOF'
[microsoft-edge]
name=Microsoft Edge
baseurl=https://packages.microsoft.com/yumrepos/edge
enabled=1
gpgcheck=1
gpgkey=https://packages.microsoft.com/keys/microsoft.asc
EOF
                dnf install -y -q microsoft-edge-stable || BLEDY+=("Edge") ;;
        esac
    done
fi

# --- Tryb odchudzony: odinstalowanie zbędnych programów -------------------------
# Po instalacji, żeby zamienniki (LibreOffice, wybrana przeglądarka) były już na miejscu
usun_zbedne() {
    [ "$ODCHUDZONY" = 1 ] && [ "${ODCHUDZONY_ODINSTALUJ:-0}" = 1 ] && [ -n "$MP" ] || return 0
    local usun=() pakiety=() p jest=0
    { [ "$INSTALUJ_FIREFOX" = 1 ] && { command -v firefox || command -v firefox-esr; } >/dev/null 2>&1; } && jest=1
    { [ "$INSTALUJ_CHROME" = 1 ] && command -v google-chrome >/dev/null 2>&1; } && jest=1
    { [ "$INSTALUJ_EDGE" = 1 ] && command -v microsoft-edge >/dev/null 2>&1; } && jest=1
    if [ "$jest" = 1 ]; then
        [ "$INSTALUJ_CHROME" != 1 ] && command -v google-chrome >/dev/null 2>&1 && ! pgrep -x chrome >/dev/null && usun+=(google-chrome-stable)
        [ "$INSTALUJ_EDGE" != 1 ] && command -v microsoft-edge >/dev/null 2>&1 && ! pgrep -x msedge >/dev/null && usun+=(microsoft-edge-stable)
    fi
    if [[ " ${ODCHUDZONY_POMIJA:-} " == *" OPENOFFICE "* ]] && [ -d /opt/openoffice4 ] && command -v libreoffice >/dev/null 2>&1 \
       && ! pgrep -f '^/opt/openoffice4/' >/dev/null; then
        if [ "$MP" = apt ]; then mapfile -t pakiety < <(dpkg-query -W -f '${db:Status-Status} ${Package}\n' 'openoffice*' 2>/dev/null | sed -n 's/^installed //p')
        else mapfile -t pakiety < <(rpm -qa --qf '%{NAME}\n' 'openoffice*'); fi
        usun+=("${pakiety[@]}")
    fi
    [ ${#usun[@]} -gt 0 ] || return 0
    punkt_przywracania
    napisz "Odinstalowuję zbędne programy: ${usun[*]}"
    if [ "$MP" = apt ]; then apt-get remove -y -qq "${usun[@]}" >/dev/null; else dnf remove -y -q "${usun[@]}" >/dev/null; fi \
        || BLEDY+=("Odinstalowanie zbędnych programów: ${usun[*]}")
}
usun_zbedne

# =====================================================================
#  3. Ustawienia systemu (przy instalacji i każdej kontroli)
# =====================================================================
polityki_przegladarek 1
polityki_firefox 1
usypianie "${BEZ_USYPIANIA:-0}"
if [ "${BLOKADA_USTAWIEN:-0}" = 1 ] && [ "${TAPETA:-1}" = 1 ]; then blokada_tapety 1; else blokada_tapety 0; fi
# Skrót "Aktualizuj salę" (menu i pulpit)
if [ "${SKROT_AKTUALIZACJI:-0}" = 1 ]; then
    mkdir -p "$(dirname "$SKROT_AKTUALIZUJ")"
    cat > "$SKROT_AKTUALIZUJ" <<KONIEC
[Desktop Entry]
Type=Application
Name=Aktualizuj salę
Comment=Pobiera paczkę sali szkoleniowej z GitHuba i instaluje ją na nowo (hasło administratora)
Exec=bash -c "sudo bash $DOCELOWY/instaluj.sh --pobierz; read -p 'Enter zamyka okno'"
Icon=$DOCELOWY/wzorzec/ikona-madkom.png
Terminal=true
Categories=System;
KONIEC
    chmod 0644 "$SKROT_AKTUALIZUJ"
else
    rm -f "$SKROT_AKTUALIZUJ"
fi
# Znacznik dla sprzątania: na tym komputerze wyłącz animacje
if [ "$ODCHUDZONY" = 1 ] && [ "${ODCHUDZONY_OSZCZEDZANIE:-0}" = 1 ]; then touch "$DOCELOWY/tryb-odchudzony"
else rm -f "$DOCELOWY/tryb-odchudzony"; fi

# Strefa czasowa i domyślny układ klawiatury systemu (ekran logowania, nowe konta)
if [ "${USTAWIENIA_REGIONALNE:-0}" = 1 ]; then
    if [ -n "${STREFA_CZASOWA:-}" ] && command -v timedatectl >/dev/null 2>&1 \
       && [ "$(timedatectl show -p Timezone --value 2>/dev/null)" != "$STREFA_CZASOWA" ]; then
        timedatectl set-timezone "$STREFA_CZASOWA" 2>/dev/null && napisz "Strefa czasowa: $STREFA_CZASOWA"
    fi
    if command -v localectl >/dev/null 2>&1 \
       && ! localectl status 2>/dev/null | grep -q "X11 Layout: ${UKLAD_KLAWIATURY:-pl}$"; then
        localectl set-x11-keymap "${UKLAD_KLAWIATURY:-pl}" 2>/dev/null && napisz "Układ klawiatury systemu: ${UKLAD_KLAWIATURY:-pl}"
    fi
fi

# Zegar: włączona synchronizacja i natychmiastowa korekta
if [ "${SYNCHRONIZUJ_ZEGAR:-0}" = 1 ] && command -v timedatectl >/dev/null 2>&1; then
    timedatectl set-ntp true >/dev/null 2>&1
    if command -v chronyc >/dev/null 2>&1; then
        systemctl enable --now chronyd >/dev/null 2>&1 || systemctl enable --now chrony >/dev/null 2>&1
        chronyc -a 'burst 4/4' >/dev/null 2>&1; sleep 5
        chronyc -a makestep >/dev/null 2>&1 && napisz "Zegar zsynchronizowany (chrony): $(date '+%F %T')"
    elif [ -x /lib/systemd/systemd-timesyncd ] || [ -x /usr/lib/systemd/systemd-timesyncd ]; then
        if [ -n "${SERWERY_CZASU:-}" ]; then
            mkdir -p "$(dirname "$TIMESYNCD_SERWERY")"
            printf '[Time]\nNTP=%s\n' "$SERWERY_CZASU" > "$TIMESYNCD_SERWERY"
        else
            rm -f "$TIMESYNCD_SERWERY"
        fi
        systemctl restart systemd-timesyncd >/dev/null 2>&1 && napisz "Zegar: synchronizacja włączona (systemd-timesyncd)."
    fi
else
    rm -f "$TIMESYNCD_SERWERY"
fi

# Kosz bezpieczeństwa: 1733 = każdy może włożyć, nikt poza rootem nie przegląda
if [ "${KOSZ_BEZPIECZENSTWA:-0}" = 1 ]; then
    mkdir -p "$(dirname "$KOSZ_GLOWNY")"
    install -d -m 1733 "$KOSZ_GLOWNY"
    # starsze niż DNI_W_KOSZU dni
    find "$KOSZ_GLOWNY" -mindepth 1 -maxdepth 1 -mmin +$(( ${DNI_W_KOSZU:-7} * 1440 )) -exec rm -rf {} + 2>/dev/null
    # ponad limit KOSZ_MAKS_GB - od najstarszych
    LIMIT_KB=$(( ${KOSZ_MAKS_GB:-20} * 1024 * 1024 ))
    while [ "$LIMIT_KB" -gt 0 ] && [ "$(du -sk "$KOSZ_GLOWNY" 2>/dev/null | cut -f1)" -gt "$LIMIT_KB" ]; do
        NAJSTARSZY="$(find "$KOSZ_GLOWNY" -mindepth 1 -maxdepth 1 -printf '%T@ %p\n' | sort -n | head -n 1 | cut -d' ' -f2-)"
        [ -n "$NAJSTARSZY" ] || break
        rm -rf -- "$NAJSTARSZY"
    done
fi

# Raz na kilka dni: pamięć pakietów i stare dzienniki systemu
if [ "${CZYSZCZENIE_CO_DNI:-0}" -gt 0 ] 2>/dev/null; then
    ZNACZNIK_CZYSZCZENIA="$DOCELOWY/.ostatnie-czyszczenie"
    OSTATNIO="$(cat "$ZNACZNIK_CZYSZCZENIA" 2>/dev/null || echo 0)"
    if [ $(( $(date +%s) - ${OSTATNIO:-0} )) -ge $(( CZYSZCZENIE_CO_DNI * 86400 )) ] 2>/dev/null; then
        WOLNE_PRZED="$(df -k --output=avail / 2>/dev/null | tail -n 1)"
        if [ "$MP" = apt ]; then apt-get clean >/dev/null 2>&1; elif [ "$MP" = dnf ]; then dnf clean packages >/dev/null 2>&1; fi
        command -v journalctl >/dev/null 2>&1 && journalctl --vacuum-time=4weeks >/dev/null 2>&1
        WOLNE_PO="$(df -k --output=avail / 2>/dev/null | tail -n 1)"
        date +%s > "$ZNACZNIK_CZYSZCZENIA"
        napisz "Czyszczenie pamięci pakietów i dzienników: zwolniono $(( (${WOLNE_PO:-0} - ${WOLNE_PRZED:-0}) / 1024 )) MB."
    fi
fi

if [ "$MP" = apt ] && [ "${BEZ_RESTARTOW:-0}" = 1 ]; then
    mkdir -p "$(dirname "$APT_BEZ_RESTARTU")"
    printf '%s\n' '// SalaSzkolen: bez automatycznego restartu po aktualizacjach' \
        'Unattended-Upgrade::Automatic-Reboot "false";' > "$APT_BEZ_RESTARTU"
else
    rm -f "$APT_BEZ_RESTARTU"
fi

# Drukarka PDF: Debian tworzy kolejkę "PDF" sam; gdy jej nie ma - dodajemy
if [ "${DRUKARKA_PDF:-0}" = 1 ] && [ -e /usr/lib/cups/backend/cups-pdf ] && command -v lpadmin >/dev/null 2>&1; then
    command -v systemctl >/dev/null 2>&1 && systemctl enable --now cups >/dev/null 2>&1
    if ! lpstat -v 2>/dev/null | grep -q 'cups-pdf:'; then
        PPD_PDF="$(find /usr/share/ppd /usr/share/cups/model -iname 'CUPS-PDF*.ppd*' 2>/dev/null | head -n 1)"
        if [ -n "$PPD_PDF" ] && lpadmin -p PDF -E -v cups-pdf:/ -P "$PPD_PDF" 2>/dev/null; then
            napisz "Dodano drukarkę PDF."
        else
            BLEDY+=("Drukarka PDF - dodaj ją ręcznie (Ustawienia > Drukarki, urządzenie cups-pdf:/)")
        fi
    fi
fi

# =====================================================================
#  4. Autostart sprzątania i usługa kontrolna (tylko pełna instalacja)
# =====================================================================
if [ "$TRYB" = pelny ]; then
    napisz "Dodaję sprzątanie pulpitu do autostartu (wszystkie konta)"
    mkdir -p "$(dirname "$AUTOSTART")"
    cat > "$AUTOSTART" <<EOF
[Desktop Entry]
Type=Application
Name=Sprzątanie pulpitu
Comment=Sprzątanie pulpitu po szkoleniu (SalaSzkolen)
Exec=/bin/bash $DOCELOWY/sprzatanie.sh
Icon=$DOCELOWY/wzorzec/ikona-madkom.png
Terminal=false
X-GNOME-Autostart-enabled=true
X-GNOME-Autostart-Delay=3
EOF

    if command -v systemctl >/dev/null 2>&1; then
        if [ "$KONTROLA_PRZY_STARCIE" = 1 ]; then
            napisz "Tworzę usługę sala-szkolen-kontrola (sprawdza aplikacje przy starcie)"
            cat > "$USLUGA" <<EOF
[Unit]
Description=SalaSzkolen - kontrola aplikacji
Wants=network-online.target
After=network-online.target

[Service]
Type=oneshot
ExecStart=/bin/bash $DOCELOWY/instaluj.sh --kontrola
TimeoutStartSec=2h

[Install]
WantedBy=multi-user.target
EOF
            if [ -n "${GODZINA_KONTROLI:-}" ]; then
                napisz "Tworzę timer sala-szkolen-kontrola (codziennie o $GODZINA_KONTROLI)"
                cat > "$TIMER" <<EOF
[Unit]
Description=SalaSzkolen - codzienna kontrola aplikacji i aktualizacja

[Timer]
OnCalendar=*-*-* ${GODZINA_KONTROLI}:00
Unit=sala-szkolen-kontrola.service

[Install]
WantedBy=timers.target
EOF
            else
                systemctl disable --now sala-szkolen-kontrola.timer 2>/dev/null
                rm -f "$TIMER"
            fi
            systemctl daemon-reload
            systemctl enable sala-szkolen-kontrola.service >/dev/null 2>&1
            [ -f "$TIMER" ] && systemctl enable --now sala-szkolen-kontrola.timer >/dev/null 2>&1
        else
            systemctl disable --now sala-szkolen-kontrola.timer 2>/dev/null
            systemctl disable sala-szkolen-kontrola.service 2>/dev/null
            rm -f "$USLUGA" "$TIMER"
        fi

        if [ "${BEZCZYNNOSC_MINUT:-0}" -gt 0 ]; then
            napisz "Tworzę timer sala-szkolen-bezczynnosc (wyłączenie po $BEZCZYNNOSC_MINUT min bezczynności)"
            cat > "$USLUGA_BEZCZYNNOSCI" <<EOF
[Unit]
Description=SalaSzkolen - aktualizacje i wyłączenie nieużywanego komputera

[Service]
Type=oneshot
ExecStart=/bin/bash $DOCELOWY/instaluj.sh --bezczynnosc
TimeoutStartSec=4h
EOF
            cat > "$TIMER_BEZCZYNNOSCI" <<EOF
[Unit]
Description=SalaSzkolen - pomiar bezczynności co 5 minut

[Timer]
OnActiveSec=5min
OnUnitInactiveSec=5min
Unit=sala-szkolen-bezczynnosc.service

[Install]
WantedBy=timers.target
EOF
            systemctl daemon-reload
            systemctl enable --now sala-szkolen-bezczynnosc.timer >/dev/null 2>&1
        else
            systemctl disable --now sala-szkolen-bezczynnosc.timer 2>/dev/null
            rm -f "$USLUGA_BEZCZYNNOSCI" "$TIMER_BEZCZYNNOSCI"
        fi

        if [ -n "${GODZINA_WYLACZENIA:-}" ]; then
            napisz "Tworzę timer sala-szkolen-wylaczanie (codziennie o $GODZINA_WYLACZENIA: aktualizacje i wyłączenie)"
            cat > "$USLUGA_WYLACZANIA" <<EOF
[Unit]
Description=SalaSzkolen - aktualizacje i wyłączenie komputera wieczorem
Wants=network-online.target
After=network-online.target

[Service]
Type=oneshot
ExecStart=/bin/bash $DOCELOWY/instaluj.sh --wylacz
TimeoutStartSec=4h
EOF
            # Persistent=false - komputer włączony rano nie nadrabia wyłączenia
            cat > "$TIMER_WYLACZANIA" <<EOF
[Unit]
Description=SalaSzkolen - wyłączanie wieczorem

[Timer]
OnCalendar=*-*-* ${GODZINA_WYLACZENIA}:00
Persistent=false
Unit=sala-szkolen-wylaczanie.service

[Install]
WantedBy=timers.target
EOF
            systemctl daemon-reload
            systemctl enable --now sala-szkolen-wylaczanie.timer >/dev/null 2>&1
        else
            systemctl disable --now sala-szkolen-wylaczanie.timer 2>/dev/null
            rm -f "$USLUGA_WYLACZANIA" "$TIMER_WYLACZANIA"
            systemctl daemon-reload
        fi
    fi
fi

# =====================================================================
echo
if [ ${#BLEDY[@]} -gt 0 ]; then
    napisz "ZAKOŃCZONO Z BŁĘDAMI:"
    for b in "${BLEDY[@]}"; do napisz " - $b"; done
else
    napisz "ZAKOŃCZONO BEZ BŁĘDÓW."
fi
if [ "$TRYB" = pelny ]; then
    napisz "Pulpit zostanie wyczyszczony przy następnym logowaniu (oprócz kont: $KONTA_POMINIETE)."
    napisz "NASK Desk i QuickScan działają tylko w Windows - na Linuksie pominięte."
fi
[ "$WYLACZ" = 1 ] && wylacz_komputer
[ ${#BLEDY[@]} -gt 0 ] && exit 2
exit 0
