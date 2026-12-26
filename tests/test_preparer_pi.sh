#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Tests de installation/preparer-pi.sh, sans Raspberry Pi.
#
# Le programme écrit dans un dossier d'essai (MCCLEAN_RACINE) et les commandes
# du système sont remplacées par des doublures qui notent ce qu'on leur
# demande. Tout est inventé : compte « pilote », clé factice.
#
# Lancer :  bash tests/test_preparer_pi.sh

set -uo pipefail

ICI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROGRAMME="$ICI/../installation/preparer-pi.sh"
export PROGRAMME
VRAI_NFT="$(command -v nft || true)"
VRAI_SSHD="$(command -v sshd || true)"

REUSSIS=0
RATES=0
T=""

reussi() { REUSSIS=$((REUSSIS + 1)); printf '  ok     %s\n' "$1"; }
manque() { RATES=$((RATES + 1)); printf '  ÉCHEC  %s\n' "$1"; [ -z "${2:-}" ] || printf '         %s\n' "$2"; }
verifie() { # description commande...
    local description="$1"
    shift
    if "$@" >/dev/null 2>&1; then reussi "$description"; else manque "$description" "commande : $*"; fi
}
refuse() { # description commande...
    local description="$1"
    shift
    if "$@" >/dev/null 2>&1; then manque "$description" "commande : $*"; else reussi "$description"; fi
}

# --------------------------------------------------------------------------
# Faux Raspberry Pi
# --------------------------------------------------------------------------

doublure() { # nom, corps sur l'entrée standard
    # shellcheck disable=SC2016
    { printf '#!/usr/bin/env bash\nprintf "%%s\\n" "%s $*" >> "$T/journal"\n' "$1"; cat; } > "$T/bin/$1"
    chmod +x "$T/bin/$1"
}

faux_pi() {
    T="$(mktemp -d)"
    export T
    export MCCLEAN_RACINE="$T/racine"
    mkdir -p "$T/bin" "$T/etat" "$MCCLEAN_RACINE"/{etc/ssh/sshd_config.d,etc/apt/apt.conf.d,proc/device-tree,home/pilote/.ssh,sys/class/thermal/thermal_zone0,run,etc/sudoers.d}
    : > "$T/journal"

    printf 'Raspberry Pi 4 Model B Rev 1.4\0' > "$MCCLEAN_RACINE/proc/device-tree/model"
    printf 'ID=debian\nVERSION_CODENAME=trixie\n' > "$MCCLEAN_RACINE/etc/os-release"
    printf 'ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIClefInventeePourLesTestsSeulement00000000000 exemple\n' \
        > "$MCCLEAN_RACINE/home/pilote/.ssh/authorized_keys"
    printf '47200\n' > "$MCCLEAN_RACINE/sys/class/thermal/thermal_zone0/temp"
    printf '# réglage d origine\n' > "$MCCLEAN_RACINE/etc/nftables.conf"

    doublure getent <<'EOF'
[ "$1 $2" = "passwd pilote" ] && echo "pilote:x:1000:1000::/home/pilote:/bin/bash"
EOF
    doublure dpkg <<'EOF'
[ "$1" = "--print-architecture" ] && cat "$T/etat/architecture" 2>/dev/null || true
EOF
    echo arm64 > "$T/etat/architecture"
    doublure apt-get <<'EOF'
exit 0
EOF
    doublure sshd <<'EOF'
f="$MCCLEAN_RACINE/etc/ssh/sshd_config.d/00-john-mcclean.conf"
case "$1" in
    -t) [ ! -e "$T/etat/sshd_refuse" ] ;;
    -T) if [ -e "$f" ]; then grep -v '^#' "$f" | tr '[:upper:]' '[:lower:]'
        else printf 'passwordauthentication yes\nkbdinteractiveauthentication yes\npubkeyauthentication yes\npermitrootlogin prohibit-password\n'; fi ;;
esac
EOF
    doublure nft <<'EOF'
case "$1" in
    -c) [ ! -e "$T/etat/nft_refuse" ] ;;
    -f) cp "$2" "$T/etat/nft_charge" ;;
    list) [ -e "$T/etat/nft_charge" ] && echo "type filter hook input priority filter; policy drop;" ;;
esac
EOF
    doublure systemctl <<'EOF'
case "$1" in
    enable) for u in "$@"; do touch "$T/etat/actif_${u%.*}"; done ;;
    is-enabled|is-active) [ -e "$T/etat/actif_${3%.*}" ] ;;
    show) cat "$T/etat/chien_de_garde" 2>/dev/null || echo 0 ;;
esac
EOF
    doublure apt-config <<'EOF'
cat "$MCCLEAN_RACINE"/etc/apt/apt.conf.d/20auto-upgrades "$MCCLEAN_RACINE"/etc/apt/apt.conf.d/52john-mcclean 2>/dev/null | grep -v '^//' || true
EOF
    doublure timedatectl <<'EOF'
echo yes
EOF
    doublure vcgencmd <<'EOF'
echo "throttled=$(cat "$T/etat/alimentation" 2>/dev/null || echo 0x0)"
EOF
    doublure ip <<'EOF'
echo "default via 192.0.2.1 dev $(cat "$T/etat/interface" 2>/dev/null || echo eth0) proto dhcp"
EOF
    doublure df <<'EOF'
printf 'Filesystem 1073741824-blocks Used Available Capacity Mounted on\n/dev/root 29G 3G 25G 11%% /\n'
EOF
}

range() { [ -z "$T" ] || rm -rf "$T"; T=""; }

# shellcheck disable=SC2120
lance() { # arguments du programme ; sortie dans $T/sortie
    SUDO_USER="${COMPTE_TEST-pilote}" PATH="$T/bin:$PATH" bash "$PROGRAMME" "$@" > "$T/sortie" 2>&1
}

empreinte() { ( cd "$MCCLEAN_RACINE" && find . -type f -print0 | sort -z | xargs -0 sha256sum ); }

# --------------------------------------------------------------------------
echo "Refus : rien ne doit être modifié"
# --------------------------------------------------------------------------

faux_pi
rm "$MCCLEAN_RACINE/home/pilote/.ssh/authorized_keys"
avant="$(empreinte)"
refuse "sans clé de connexion, la préparation s'arrête" lance
verifie "  et explique pourquoi" grep -q "aucune clé de connexion" "$T/sortie"
verifie "  et ne touche à rien" test "$avant" = "$(empreinte)"
refuse "  et n'installe rien" grep -q "^apt-get" "$T/journal"
range

faux_pi
printf 'Ordinateur de bureau\0' > "$MCCLEAN_RACINE/proc/device-tree/model"
avant="$(empreinte)"
refuse "sur un appareil qui n'est pas un Raspberry Pi, la préparation s'arrête" lance
verifie "  et ne touche à rien" test "$avant" = "$(empreinte)"
refuse "  et n'installe rien" grep -q "^apt-get" "$T/journal"
range

faux_pi
rm "$MCCLEAN_RACINE/proc/device-tree/model"
refuse "sans modèle lisible (ordinateur), la préparation s'arrête" lance
range

faux_pi
echo armhf > "$T/etat/architecture"
refuse "sur un système 32 bits, la préparation s'arrête" lance
range

faux_pi
refuse "lancée directement en « root », la préparation s'arrête" env COMPTE_TEST=root bash -c "$(declare -f lance); lance"
COMPTE_TEST="" refuse "lancée sans « sudo », la préparation s'arrête" lance
range

if command -v setpriv >/dev/null 2>&1 && [ "$(id -u)" -eq 0 ]; then
    faux_pi
    chmod -R a+rX "$T"
    chmod a+rwx "$T" "$T/journal"
    if SUDO_USER=pilote PATH="$T/bin:$PATH" setpriv --reuid=65534 --regid=65534 --clear-groups \
        bash "$PROGRAMME" > "$T/sortie" 2>&1; then
        manque "sans droits d'administration, la préparation s'arrête"
    else
        reussi "sans droits d'administration, la préparation s'arrête"
    fi
    verifie "  et demande « sudo »" grep -q "sudo" "$T/sortie"
    range
fi

faux_pi
touch "$T/etat/sshd_refuse"
refuse "si le système refuse le réglage de connexion, la préparation s'arrête" lance
refuse "  et retire le réglage" test -e "$MCCLEAN_RACINE/etc/ssh/sshd_config.d/00-john-mcclean.conf"
refuse "  et ne recharge pas la connexion" grep -q "^systemctl reload ssh" "$T/journal"
range

faux_pi
touch "$T/etat/nft_refuse"
refuse "si le système refuse les règles du pare-feu, la préparation s'arrête" lance
verifie "  et garde le pare-feu d'origine" grep -q "réglage d origine" "$MCCLEAN_RACINE/etc/nftables.conf"
refuse "  et ne charge aucune règle" test -e "$T/etat/nft_charge"
range

# --------------------------------------------------------------------------
echo "Préparation complète"
# --------------------------------------------------------------------------

faux_pi
verifie "la préparation va au bout" lance
S="$MCCLEAN_RACINE/etc/ssh/sshd_config.d/00-john-mcclean.conf"
verifie "connexion : mot de passe refusé" grep -qx "PasswordAuthentication no" "$S"
verifie "connexion : saisie au clavier refusée" grep -qx "KbdInteractiveAuthentication no" "$S"
verifie "connexion : compte root fermé" grep -qx "PermitRootLogin no" "$S"
verifie "connexion : réservée au compte qui prépare" grep -qx "AllowUsers pilote" "$S"
verifie "connexion : réglage contrôlé avant d'être appliqué" grep -q "^sshd -t" "$T/journal"

P="$MCCLEAN_RACINE/etc/nftables.conf"
verifie "pare-feu : tout ce qui entre est refusé par défaut" grep -q "hook input priority filter; policy drop;" "$P"
verifie "pare-feu : rien n'est relayé" grep -q "hook forward priority filter; policy drop;" "$P"
verifie "pare-feu : connexion à distance depuis le réseau local seulement" \
    grep -q "ip saddr @local_v4 tcp dport 22 accept" "$P"
refuse "pare-feu : aucune ouverture sans condition sur l'origine" \
    grep -Eq "^\s*(tcp|udp) dport [0-9]+ accept" "$P"
verifie "pare-feu : une seule porte d'entrée, la connexion à distance" \
    test "$(grep -c "tcp dport" "$P")" = "2"
verifie "pare-feu : l'original est gardé" grep -q "réglage d origine" "$P.avant-john-mcclean"
verifie "pare-feu : relancé au démarrage" grep -q "^systemctl enable nftables" "$T/journal"
verifie "pare-feu : règles contrôlées avant d'être chargées" \
    test "$(grep -n "^nft -c" "$T/journal" | cut -d: -f1)" -lt "$(grep -n "^nft -f" "$T/journal" | cut -d: -f1)"
if [ -n "$VRAI_NFT" ]; then
    verifie "pare-feu : règles acceptées par le vrai outil nft" "$VRAI_NFT" -c -f "$P"
else
    echo "  passé  pare-feu : vrai outil nft absent de cette machine"
fi

A="$MCCLEAN_RACINE/etc/apt/apt.conf.d"
verifie "mises à jour : automatiques" grep -q 'APT::Periodic::Unattended-Upgrade "1";' "$A/20auto-upgrades"
verifie "mises à jour : redémarrage seul" grep -q 'Automatic-Reboot "true";' "$A/52john-mcclean"
verifie "mises à jour : redémarrage à 4 h 30" grep -q 'Automatic-Reboot-Time "04:30";' "$A/52john-mcclean"
# shellcheck disable=SC2016
verifie "mises à jour : dépôt du Raspberry Pi compris" \
    grep -qF '"origin=Raspberry Pi Foundation,codename=${distro_codename}";' "$A/52john-mcclean"
M="$MCCLEAN_RACINE/etc/systemd/system"
verifie "mises à jour : téléchargement à 2 h" grep -q "OnCalendar=\*-\*-\* 02:00" "$M/apt-daily.timer.d/john-mcclean.conf"
verifie "mises à jour : installation à 3 h 30" grep -q "OnCalendar=\*-\*-\* 03:30" "$M/apt-daily-upgrade.timer.d/john-mcclean.conf"
verifie "mises à jour : jamais rattrapées en journée" grep -q "Persistent=false" "$M/apt-daily.timer.d/john-mcclean.conf"

verifie "blocage : redémarrage seul réglé" grep -q "RuntimeWatchdogSec=15s" "$MCCLEAN_RACINE/etc/systemd/system.conf.d/10-john-mcclean.conf"
verifie "journaux limités" grep -q "SystemMaxUse=200M" "$MCCLEAN_RACINE/etc/systemd/journald.conf.d/10-john-mcclean.conf"
verifie "commande de vérification installée" test -x "$MCCLEAN_RACINE/usr/local/sbin/mcclean-pi"
verifie "  identique au programme" cmp "$PROGRAMME" "$MCCLEAN_RACINE/usr/local/sbin/mcclean-pi"

verifie "ordre : la grosse mise à jour vient après le pare-feu" \
    test "$(grep -n "^nft -f" "$T/journal" | cut -d: -f1)" -lt "$(grep -n "full-upgrade" "$T/journal" | cut -d: -f1)"
verifie "ordre : la connexion est réglée avant le pare-feu" \
    test "$(grep -n "^systemctl reload ssh" "$T/journal" | cut -d: -f1)" -lt "$(grep -n "^nft -f" "$T/journal" | cut -d: -f1)"
verifie "la fin demande de redémarrer" grep -q "sudo reboot" "$T/sortie"
refuse "aucun fichier provisoire oublié" bash -c "find '$MCCLEAN_RACINE' -type f -name '*.??????' | grep -q ."

echo "Relance : mêmes réglages, rien de cassé"
une="$(empreinte)"
verifie "une deuxième préparation va au bout" lance
verifie "  et laisse exactement les mêmes fichiers" test "$une" = "$(empreinte)"
verifie "  et l'original du pare-feu est toujours celui du début" grep -q "réglage d origine" "$P.avant-john-mcclean"

# --------------------------------------------------------------------------
echo "Vérification seule"
# --------------------------------------------------------------------------

echo 15s > "$T/etat/chien_de_garde"
avant="$(empreinte)"
: > "$T/journal"
verifie "sur un Pi préparé, la vérification est bonne" lance verifier
verifie "  sans aucun échec" grep -q ", 0 en échec" "$T/sortie"
verifie "  sans rien modifier" test "$avant" = "$(empreinte)"
refuse "  sans rien installer ni régler" grep -Eq "^(apt-get|nft -f|systemctl (enable|restart|reload|daemon-reload))" "$T/journal"
refuse "le rapport ne contient pas le nom du compte" grep -q "pilote" "$T/sortie"
refuse "le rapport ne contient aucune adresse" grep -Eq "[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+|@" "$T/sortie"
verifie "le rapport donne la température" grep -q "47 °C" "$T/sortie"
verifie "le rapport donne la carte mémoire" grep -q "11 % utilisés sur 29 Go" "$T/sortie"

echo 0x50005 > "$T/etat/alimentation"
refuse "alimentation trop faible : la vérification échoue" lance verifier
verifie "  et le dit" grep -q "Alimentation trop faible en ce moment" "$T/sortie"
echo 0x50000 > "$T/etat/alimentation"
verifie "alimentation faible par le passé : simple avertissement" lance verifier
verifie "  et le dit" grep -q "depuis le démarrage" "$T/sortie"
echo 0x0 > "$T/etat/alimentation"

echo wlan0 > "$T/etat/interface"
verifie "en Wi-Fi : simple avertissement" lance verifier
verifie "  et le dit" grep -q "relié en Wi-Fi" "$T/sortie"
rm "$T/etat/interface"

touch "$MCCLEAN_RACINE/run/reboot-required"
verifie "redémarrage attendu : signalé" bash -c "$(declare -f lance); lance verifier; grep -q 'Un redémarrage est attendu' '$T/sortie'"
rm "$MCCLEAN_RACINE/run/reboot-required"

echo 'pilote ALL=(ALL) NOPASSWD: ALL' > "$MCCLEAN_RACINE/etc/sudoers.d/90-exemple"
verifie "administration sans mot de passe : signalée" bash -c "$(declare -f lance); lance verifier; grep -q 'ne demandent pas de mot de passe' '$T/sortie'"
range

faux_pi
avant="$(empreinte)"
refuse "sur un Pi tout neuf, la vérification échoue" lance verifier
verifie "  voit le mot de passe encore accepté" grep -q "le mot de passe est encore accepté" "$T/sortie"
verifie "  voit le pare-feu arrêté" grep -q "Pare-feu arrêté" "$T/sortie"
verifie "  voit les mises à jour arrêtées" grep -q "Corrections de sécurité automatiques arrêtées" "$T/sortie"
verifie "  sans rien modifier" test "$avant" = "$(empreinte)"
range

# --------------------------------------------------------------------------
echo "Contrôles avec les vrais outils, quand ils sont là"
# --------------------------------------------------------------------------

# sshd refuse de contrôler quoi que ce soit sans ce dossier vide.
if [ -n "$VRAI_SSHD" ] && [ ! -d /run/sshd ] && [ "$(id -u)" -eq 0 ]; then mkdir -p /run/sshd; fi
if [ -n "$VRAI_SSHD" ] && [ -d /run/sshd ]; then
    faux_pi
    # shellcheck disable=SC2119
    lance
    clef="$T/hote"
    ssh-keygen -q -t ed25519 -N '' -f "$clef"
    verifie "connexion : réglage accepté par le vrai outil sshd" \
        "$VRAI_SSHD" -t -h "$clef" -f "$MCCLEAN_RACINE/etc/ssh/sshd_config.d/00-john-mcclean.conf"
    range
else
    echo "  passé  vrai outil sshd absent ou inutilisable sur cette machine"
fi

if command -v shellcheck >/dev/null 2>&1; then
    verifie "programme sans remarque de shellcheck" shellcheck "$PROGRAMME"
    verifie "tests sans remarque de shellcheck" shellcheck "${BASH_SOURCE[0]}"
else
    echo "  passé  shellcheck absent de cette machine"
fi

echo
echo "Bilan : $REUSSIS réussis, $RATES ratés."
[ "$RATES" -eq 0 ]
