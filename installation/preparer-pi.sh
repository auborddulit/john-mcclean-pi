#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
#
# John McClean, le robot — étape 1 : préparer le Raspberry Pi.
#
# À lancer sur le Pi, jamais sur l'ordinateur :
#   sudo bash preparer-pi.sh      prépare le Pi, puis vérifie
#   sudo mcclean-pi verifier      vérifie seulement, sans rien modifier
#
# Ce que fait la préparation :
#   - connexion à distance par clé seulement, jamais par mot de passe ;
#   - pare-feu : le Pi n'accepte que le réseau local ;
#   - corrections de sécurité installées seules, la nuit ;
#   - redémarrage seul si le système se fige.
# Elle peut être relancée sans risque : elle refait les mêmes réglages.
#
# Elle ne lit et n'écrit aucun mail, aucun mot de passe, aucune clé privée.

set -euo pipefail

VERSION_PREPARATION="1"
MARQUE="john-mcclean"
COMMANDE_INSTALLEE="/usr/local/sbin/mcclean-pi"

# Pour les tests uniquement : écrire dans un dossier d'essai plutôt que dans
# le vrai système. Vide sur le Pi.
R="${MCCLEAN_RACINE:-}"

F_SSH="/etc/ssh/sshd_config.d/00-${MARQUE}.conf"
F_PAREFEU="/etc/nftables.conf"
F_MAJ_ACTIVER="/etc/apt/apt.conf.d/20auto-upgrades"
F_MAJ_REGLAGES="/etc/apt/apt.conf.d/52${MARQUE}"
F_MINUTEUR_TELECHARGEMENT="/etc/systemd/system/apt-daily.timer.d/${MARQUE}.conf"
F_MINUTEUR_INSTALLATION="/etc/systemd/system/apt-daily-upgrade.timer.d/${MARQUE}.conf"
F_CHIEN_DE_GARDE="/etc/systemd/system.conf.d/10-${MARQUE}.conf"
F_JOURNAL="/etc/systemd/journald.conf.d/10-${MARQUE}.conf"

HEURE_REDEMARRAGE="04:30"

# --------------------------------------------------------------------------
# Affichage
# --------------------------------------------------------------------------

dire()    { printf '%s\n' "$*"; }
titre()   { printf '\n== %s ==\n' "$*"; }
arreter() {
    printf '\nARRÊT : %s\n' "$1" >&2
    shift
    local ligne
    for ligne in "$@"; do printf '        %s\n' "$ligne" >&2; done
    exit 1
}

# --------------------------------------------------------------------------
# Outils
# --------------------------------------------------------------------------

# Écrit l'entrée standard dans un fichier, d'un seul coup (jamais à moitié).
ecrire() { # chemin mode
    local cible="$R$1" mode="$2" provisoire
    mkdir -p "$(dirname "$cible")"
    provisoire="$(mktemp "${cible}.XXXXXX")"
    cat > "$provisoire"
    chmod "$mode" "$provisoire"
    mv -f "$provisoire" "$cible"
}

# Garde une copie du fichier d'origine, une seule fois.
garder_origine() { # chemin
    local cible="$R$1"
    [ -e "$cible" ] || return 0
    [ ! -e "${cible}.avant-${MARQUE}" ] || return 0
    # Un fichier déjà posé par ce programme n'est pas un original.
    if ! grep -qs "Posé par John McClean" "$cible"; then
        cp -p "$cible" "${cible}.avant-${MARQUE}"
    fi
}

dossier_perso() { # compte
    getent passwd "$1" | cut -d: -f6
}

cle_presente() { # compte
    local dossier
    dossier="$(dossier_perso "$1")" || return 1
    [ -n "$dossier" ] || return 1
    grep -Eqs '^(ssh-(ed25519|rsa)|ecdsa-sha2-[a-z0-9-]+|sk-(ssh-ed25519|ecdsa-sha2-nistp256)@openssh\.com) [A-Za-z0-9+/=]{40,}' \
        "$R$dossier/.ssh/authorized_keys"
}

modele() {
    tr -d '\0' < "$R/proc/device-tree/model" 2>/dev/null || true
}

nom_de_code() {
    # shellcheck disable=SC1090,SC1091
    ( . "$R/etc/os-release" 2>/dev/null && printf '%s' "${VERSION_CODENAME:-}" ) || true
}

# Le compte qui a servi à préparer le Pi, relu dans le réglage posé.
compte_prepare() {
    awk '$1 == "AllowUsers" { print $2; exit }' "$R$F_SSH" 2>/dev/null || true
}

# --------------------------------------------------------------------------
# Contenu des fichiers posés sur le Pi
# --------------------------------------------------------------------------

contenu_ssh() { # compte
    cat <<EOF
# Posé par John McClean (installation/preparer-pi.sh). Ne pas modifier à la main.
# Connexion à distance : par clé seulement, pour un seul compte.
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitEmptyPasswords no
PubkeyAuthentication yes
PermitRootLogin no
AllowUsers $1
X11Forwarding no
MaxAuthTries 4
LoginGraceTime 30
EOF
}

contenu_parefeu() {
    cat <<'EOF'
#!/usr/sbin/nft -f
# Posé par John McClean (installation/preparer-pi.sh). Ne pas modifier à la main.
#
# Tout ce qui entre est refusé, sauf :
#   - les réponses à ce que le Pi a lui-même demandé ;
#   - la connexion à distance (SSH), depuis le réseau local seulement ;
#   - le nom « .local » et le ping, depuis le réseau local seulement.
# Le Pi ne relaie rien. Tout ce qui sort du Pi est permis.
# La box n'est pas considérée comme une protection.

flush ruleset

table inet john_mcclean {
    set local_v4 {
        type ipv4_addr
        flags interval
        elements = { 10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16, 169.254.0.0/16 }
    }

    set local_v6 {
        type ipv6_addr
        flags interval
        elements = { fe80::/10, fc00::/7 }
    }

    chain entree {
        type filter hook input priority filter; policy drop;

        iifname "lo" accept
        ct state established,related accept
        ct state invalid drop

        # Fonctionnement normal du réseau
        udp sport 67 udp dport 68 accept
        ip6 saddr fe80::/10 udp dport 546 accept
        ip protocol igmp accept
        icmpv6 type { destination-unreachable, packet-too-big, time-exceeded, parameter-problem, nd-router-solicit, nd-router-advert, nd-neighbor-solicit, nd-neighbor-advert, mld-listener-query, mld-listener-report, mld-listener-done, mld2-listener-report } accept

        # Réseau local seulement : ping, nom « .local », connexion à distance
        ip saddr @local_v4 icmp type echo-request accept
        ip6 saddr @local_v6 icmpv6 type echo-request accept
        ip saddr @local_v4 udp dport 5353 accept
        ip6 saddr @local_v6 udp dport 5353 accept
        ip saddr @local_v4 tcp dport 22 accept
        ip6 saddr @local_v6 tcp dport 22 accept
    }

    chain transit {
        type filter hook forward priority filter; policy drop;
    }
}
EOF
}

contenu_maj_activer() {
    cat <<'EOF'
// Posé par John McClean (installation/preparer-pi.sh).
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
APT::Periodic::AutocleanInterval "7";
EOF
}

contenu_maj_reglages() {
    cat <<EOF
// Posé par John McClean (installation/preparer-pi.sh).
// Corrections de sécurité de Debian (réglage d'origine) et du Raspberry Pi.
Unattended-Upgrade::Origins-Pattern {
    "origin=Raspberry Pi Foundation,codename=\${distro_codename}";
};
// Choix de l'utilisateur : le Pi redémarre seul, la nuit, quand il le faut.
Unattended-Upgrade::Automatic-Reboot "true";
Unattended-Upgrade::Automatic-Reboot-Time "${HEURE_REDEMARRAGE}";
Unattended-Upgrade::Remove-Unused-Kernel-Packages "true";
EOF
}

contenu_minuteur() { # heure délai
    cat <<EOF
# Posé par John McClean (installation/preparer-pi.sh).
# Mises à jour la nuit seulement, pour économiser la connexion mobile.
[Timer]
OnCalendar=
OnCalendar=*-*-* $1
RandomizedDelaySec=$2
Persistent=false
EOF
}

contenu_chien_de_garde() {
    cat <<'EOF'
# Posé par John McClean (installation/preparer-pi.sh).
# Si le système se fige plus de 15 secondes, le Pi redémarre seul.
[Manager]
RuntimeWatchdogSec=15s
RebootWatchdogSec=5min
EOF
}

contenu_journal() {
    cat <<'EOF'
# Posé par John McClean (installation/preparer-pi.sh).
# Journaux limités, pour ménager la carte mémoire.
[Journal]
SystemMaxUse=200M
EOF
}

# --------------------------------------------------------------------------
# Préparation
# --------------------------------------------------------------------------

controles_avant() {
    [ "$(id -u)" -eq 0 ] || arreter "cette commande doit commencer par « sudo »." \
        "Rien n'a été modifié."

    case "$(modele)" in
        *"Raspberry Pi"*) ;;
        *) arreter "cet appareil n'est pas un Raspberry Pi." \
               "Cette commande se lance sur le Pi, pas sur ton ordinateur." \
               "Rien n'a été modifié." ;;
    esac

    case "$(nom_de_code)" in
        bookworm|trixie) ;;
        *) arreter "ce système n'est pas celui attendu (Raspberry Pi OS Lite, 64 bits)." \
               "Rien n'a été modifié." ;;
    esac

    [ "$(dpkg --print-architecture)" = "arm64" ] || arreter \
        "ce système n'est pas en 64 bits." \
        "Il faut refaire la carte avec « Raspberry Pi OS Lite (64-bit) »." \
        "Rien n'a été modifié."

    COMPTE="${SUDO_USER:-}"
    if [ -z "$COMPTE" ] || [ "$COMPTE" = "root" ]; then
        arreter "lance cette commande depuis ton compte, avec « sudo »." \
            "Rien n'a été modifié."
    fi
    grep -Eq '^[a-z_][a-z0-9_-]*$' <<< "$COMPTE" || arreter \
        "le nom du compte contient des caractères inattendus." \
        "Rien n'a été modifié."

    # Sans clé, fermer l'accès par mot de passe enfermerait l'utilisateur dehors.
    cle_presente "$COMPTE" || arreter \
        "aucune clé de connexion n'est installée pour ce compte." \
        "Fermer l'accès par mot de passe maintenant t'empêcherait de revenir." \
        "Il faut refaire la carte en choisissant la connexion par clé." \
        "Rien n'a été modifié."
}

etape_paquets() {
    titre "1 sur 7 : outils nécessaires"
    export DEBIAN_FRONTEND=noninteractive
    dpkg --configure -a
    apt-get -o DPkg::Lock::Timeout=300 update
    apt-get -o DPkg::Lock::Timeout=300 -y install \
        nftables unattended-upgrades avahi-daemon ca-certificates curl
}

etape_ssh() {
    titre "2 sur 7 : connexion à distance par clé seulement"
    contenu_ssh "$COMPTE" | ecrire "$F_SSH" 0644
    if ! sshd -t; then
        rm -f "$R$F_SSH"
        arreter "le réglage de la connexion à distance est refusé par le système." \
            "Il a été retiré : la connexion fonctionne comme avant."
    fi
    systemctl reload ssh || systemctl restart ssh
    dire "Fait."
}

etape_parefeu() {
    titre "3 sur 7 : pare-feu"
    local essai
    essai="$(mktemp)"
    contenu_parefeu > "$essai"
    if ! nft -c -f "$essai"; then
        rm -f "$essai"
        arreter "les règles du pare-feu sont refusées par le système." \
            "Le pare-feu n'a pas été modifié."
    fi
    rm -f "$essai"
    garder_origine "$F_PAREFEU"
    contenu_parefeu | ecrire "$F_PAREFEU" 0755
    nft -f "$R$F_PAREFEU"
    systemctl enable nftables
    dire "Fait."
}

etape_mises_a_jour() {
    titre "4 sur 7 : corrections de sécurité automatiques, la nuit"
    garder_origine "$F_MAJ_ACTIVER"
    contenu_maj_activer | ecrire "$F_MAJ_ACTIVER" 0644
    contenu_maj_reglages | ecrire "$F_MAJ_REGLAGES" 0644
    contenu_minuteur "02:00" "30min" | ecrire "$F_MINUTEUR_TELECHARGEMENT" 0644
    contenu_minuteur "03:30" "20min" | ecrire "$F_MINUTEUR_INSTALLATION" 0644
    systemctl daemon-reload
    systemctl enable --now apt-daily.timer apt-daily-upgrade.timer
    systemctl restart apt-daily.timer apt-daily-upgrade.timer
    dire "Fait. Redémarrage seul à ${HEURE_REDEMARRAGE} quand une correction le demande."
}

etape_robustesse() {
    titre "5 sur 7 : redémarrage seul en cas de blocage"
    contenu_chien_de_garde | ecrire "$F_CHIEN_DE_GARDE" 0644
    contenu_journal | ecrire "$F_JOURNAL" 0644
    systemctl restart systemd-journald
    systemctl enable --now avahi-daemon
    dire "Fait. Actif au prochain redémarrage."
}

etape_commande() {
    titre "6 sur 7 : commande de vérification"
    local source="${BASH_SOURCE[0]}"
    if [ "$(readlink -f "$source")" != "$(readlink -f "$R$COMMANDE_INSTALLEE")" ]; then
        mkdir -p "$(dirname "$R$COMMANDE_INSTALLEE")"
        install -m 0755 "$source" "$R$COMMANDE_INSTALLEE"
    fi
    dire "Fait : « sudo mcclean-pi verifier »."
}

etape_mise_a_niveau() {
    titre "7 sur 7 : mise à jour complète du système (quelques minutes)"
    apt-get -o DPkg::Lock::Timeout=300 -y \
        -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold \
        full-upgrade
    apt-get -o DPkg::Lock::Timeout=300 -y autoremove --purge
    dire "Fait."
}

preparer() {
    controles_avant
    dire "John McClean : préparation du Raspberry Pi (version ${VERSION_PREPARATION})."
    dire "Tu peux laisser faire. Ne ferme pas cette fenêtre."
    etape_paquets
    etape_ssh
    etape_parefeu
    etape_mises_a_jour
    etape_robustesse
    etape_commande
    etape_mise_a_niveau
    verifier || true
    dire ""
    dire "Préparation terminée. Dernier geste : redémarre le Pi avec"
    dire "    sudo reboot"
}

# --------------------------------------------------------------------------
# Vérification : ne modifie rien, n'affiche ni adresse, ni nom, ni secret
# --------------------------------------------------------------------------

N_OK=0
N_VOIR=0
N_ECHEC=0

bon()  { printf '  [  OK  ] %s\n' "$1"; N_OK=$((N_OK + 1)); }
voir() { printf '  [À VOIR] %s\n           %s\n' "$1" "$2"; N_VOIR=$((N_VOIR + 1)); }
rate() { printf '  [ÉCHEC ] %s\n           %s\n' "$1" "$2"; N_ECHEC=$((N_ECHEC + 1)); }

verifier_appareil() {
    local m code
    m="$(modele)"
    case "$m" in
        *"Raspberry Pi 4"*) bon "Appareil : ${m}" ;;
        *"Raspberry Pi"*)   voir "Appareil : ${m}" "Le robot est prévu pour un Raspberry Pi 4." ;;
        *)                  rate "Appareil inconnu" "Cette commande se lance sur le Raspberry Pi." ;;
    esac
    code="$(nom_de_code)"
    if [ "$(dpkg --print-architecture 2>/dev/null || true)" = "arm64" ]; then
        bon "Système en 64 bits (${code:-version inconnue})"
    else
        rate "Système pas en 64 bits" "Refaire la carte avec « Raspberry Pi OS Lite (64-bit) »."
    fi
}

verifier_ssh() {
    local conf compte
    conf="$(sshd -T 2>/dev/null || true)"
    valeur() { awk -v cle="$1" '$1 == cle { print $2 }' <<< "$conf" | sed -n 1p; }

    if [ "$(valeur passwordauthentication)" = "no" ] \
        && [ "$(valeur kbdinteractiveauthentication)" = "no" ]; then
        bon "Connexion à distance : mot de passe refusé"
    else
        rate "Connexion à distance : le mot de passe est encore accepté" \
            "Relancer la préparation."
    fi
    if [ "$(valeur pubkeyauthentication)" = "yes" ]; then
        bon "Connexion à distance : par clé"
    else
        rate "Connexion à distance : la clé n'est pas acceptée" "Relancer la préparation."
    fi
    if [ "$(valeur permitrootlogin)" = "no" ]; then
        bon "Connexion à distance : compte « root » fermé"
    else
        rate "Connexion à distance : le compte « root » est ouvert" "Relancer la préparation."
    fi

    compte="$(compte_prepare)"
    if [ -n "$compte" ] && cle_presente "$compte"; then
        bon "Clé de connexion installée"
    else
        rate "Aucune clé de connexion trouvée" "Relancer la préparation."
    fi

    if grep -Erqs '^[^#]*NOPASSWD' "$R/etc/sudoers.d"; then
        voir "Les commandes d'administration ne demandent pas de mot de passe" \
            "Sans gravité pour l'instant. À signaler à Claude Code."
    else
        bon "Les commandes d'administration demandent le mot de passe"
    fi
}

verifier_parefeu() {
    local regles
    regles="$(nft list chain inet john_mcclean entree 2>/dev/null || true)"
    if grep -q 'policy drop' <<< "$regles"; then
        bon "Pare-feu en marche : seul le réseau local peut entrer"
    else
        rate "Pare-feu arrêté" "Relancer la préparation."
    fi
    if systemctl is-enabled --quiet nftables 2>/dev/null; then
        bon "Pare-feu relancé à chaque démarrage"
    else
        rate "Le pare-feu ne se relancera pas au démarrage" "Relancer la préparation."
    fi
}

verifier_mises_a_jour() {
    local reglages
    reglages="$(apt-config dump 2>/dev/null || true)"
    if grep -q '^APT::Periodic::Unattended-Upgrade "1";' <<< "$reglages" \
        && systemctl is-active --quiet apt-daily-upgrade.timer 2>/dev/null; then
        bon "Corrections de sécurité automatiques, la nuit"
    else
        rate "Corrections de sécurité automatiques arrêtées" "Relancer la préparation."
    fi
    if grep -q '^Unattended-Upgrade::Automatic-Reboot "true";' <<< "$reglages"; then
        bon "Redémarrage seul à ${HEURE_REDEMARRAGE} quand une correction le demande"
    else
        rate "Le redémarrage automatique de nuit n'est pas réglé" "Relancer la préparation."
    fi
    if [ -e "$R/run/reboot-required" ]; then
        voir "Un redémarrage est attendu" \
            "Lancer « sudo reboot », ou attendre cette nuit."
    fi
}

verifier_reseau() {
    local route interface
    route="$(ip -o route show default 2>/dev/null || true)"
    interface="$(sed -n '1s/.* dev \([^ ]*\).*/\1/p' <<< "$route")"
    case "$interface" in
        e*) bon "Réseau : relié par câble" ;;
        w*) voir "Réseau : relié en Wi-Fi" "Le robot est prévu pour un branchement par câble." ;;
        "") rate "Réseau : aucune connexion" "Vérifier le câble et la box." ;;
        *)  voir "Réseau : connexion d'un type inattendu" "À signaler à Claude Code." ;;
    esac
    if [ "$(timedatectl show -p NTPSynchronized --value 2>/dev/null || true)" = "yes" ]; then
        bon "Horloge à l'heure"
    else
        voir "Horloge pas encore réglée" \
            "Normal juste après le démarrage. Revérifier dans 5 minutes."
    fi
    if systemctl is-active --quiet avahi-daemon 2>/dev/null; then
        bon "Nom du Pi annoncé sur le réseau local"
    else
        voir "Nom du Pi non annoncé sur le réseau local" "Relancer la préparation."
    fi
}

verifier_materiel() {
    local brut etat milli degres usage taille garde

    brut="$(vcgencmd get_throttled 2>/dev/null | sed -n 's/^throttled=0x//p' || true)"
    if [ -z "$brut" ]; then
        voir "Alimentation : état illisible" "À signaler à Claude Code."
    else
        etat=$((16#$brut))
        if (( etat & 0x1 )); then
            rate "Alimentation trop faible en ce moment" \
                "Changer le bloc d'alimentation ou le câble : risque de panne de la carte."
        elif (( etat & 0x10000 )); then
            voir "Alimentation trop faible depuis le démarrage, au moins une fois" \
                "Si cela revient, changer le bloc d'alimentation ou le câble."
        else
            bon "Alimentation suffisante"
        fi
    fi

    milli="$(cat "$R/sys/class/thermal/thermal_zone0/temp" 2>/dev/null || true)"
    if [ -n "$milli" ]; then
        degres=$((milli / 1000))
        if [ "$degres" -lt 70 ]; then
            bon "Température normale : ${degres} °C"
        else
            voir "Température élevée : ${degres} °C" "Aérer le Pi ou lui ajouter un boîtier ventilé."
        fi
    fi

    read -r taille usage < <(df -P -BG / 2>/dev/null | awk 'NR == 2 { gsub(/[G%]/, ""); print $2, $5 }') || true
    if [ -n "${usage:-}" ]; then
        if [ "$usage" -lt 80 ]; then
            bon "Carte mémoire : ${usage} % utilisés sur ${taille} Go"
        else
            voir "Carte mémoire presque pleine : ${usage} % sur ${taille} Go" "À signaler à Claude Code."
        fi
    fi

    garde="$(systemctl show -p RuntimeWatchdogUSec --value 2>/dev/null || true)"
    case "$garde" in
        ""|0|infinity)
            if [ -e "$R$F_CHIEN_DE_GARDE" ]; then
                voir "Redémarrage seul en cas de blocage : pas encore actif" \
                    "Il le sera après un redémarrage : « sudo reboot »."
            else
                rate "Redémarrage seul en cas de blocage : non réglé" "Relancer la préparation."
            fi ;;
        *) bon "Redémarrage seul en cas de blocage" ;;
    esac
}

verifier() {
    N_OK=0
    N_VOIR=0
    N_ECHEC=0
    titre "Vérification du Raspberry Pi (préparation version ${VERSION_PREPARATION})"
    verifier_appareil
    verifier_ssh
    verifier_parefeu
    verifier_mises_a_jour
    verifier_reseau
    verifier_materiel
    dire ""
    dire "Bilan : ${N_OK} bons, ${N_VOIR} à voir, ${N_ECHEC} en échec."
    dire "Ce rapport ne contient ni adresse, ni nom, ni mot de passe :"
    dire "tu peux le copier tel quel dans Claude Code."
    [ "$N_ECHEC" -eq 0 ]
}

# --------------------------------------------------------------------------

aide() {
    dire "John McClean : préparation du Raspberry Pi."
    dire "  sudo bash preparer-pi.sh     prépare le Pi, puis vérifie"
    dire "  sudo mcclean-pi verifier     vérifie seulement, sans rien modifier"
}

principal() {
    case "${1:-preparer}" in
        preparer) preparer ;;
        verifier)
            [ "$(id -u)" -eq 0 ] || arreter "cette commande doit commencer par « sudo »."
            verifier ;;
        aide|-h|--help) aide ;;
        *) aide; exit 2 ;;
    esac
}

principal "$@"
