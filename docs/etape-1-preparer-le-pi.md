# Étape 1 : préparer le Raspberry Pi

À la fin de cette étape, le Pi tourne sans écran ni clavier, tu t'y connectes
depuis ton ordinateur avec une clé, et il se protège seul. Aucun mail n'est
encore lu : ce sera l'étape 2.

Compte une petite heure, dont une bonne moitié d'attente.

Les libellés ci-dessous sont ceux de Raspberry Pi Imager 2.0.12 en français et
de Raspberry Pi OS Lite 64 bits (Debian Trixie), vérifiés en décembre 2026.

## Ce qu'il te faut

- le Raspberry Pi 4 B et son bloc d'alimentation d'origine (USB-C, 3 A) ;
- une carte mémoire microSD de 16 Go ou plus, et de quoi la brancher sur
  l'ordinateur ;
- un câble réseau et une prise libre sur ta box ;
- ton ordinateur sous Linux, relié à la même box.

Deux noms reviennent partout. Ils sont inventés, garde-les tels quels :

| Quoi | Nom |
|---|---|
| Nom du Pi sur le réseau | `john-mcclean` |
| Compte sur le Pi | `pilote` |

Les mots de passe se tapent sur ton ordinateur ou sur le Pi. Jamais dans
Claude Code, jamais dans un mail.

## 1. Créer ta clé de connexion

La clé remplace le mot de passe pour entrer sur le Pi. Elle reste sur ton
ordinateur. Dans un terminal :

```bash
ssh-keygen -t ed25519 -f ~/.ssh/john-mcclean -C john-mcclean
```

La commande demande une phrase secrète, deux fois : choisis-en une et
retiens-la. Rien ne s'affiche pendant que tu tapes, c'est normal.

Puis, pour que ton ordinateur sache où trouver le Pi :

```bash
printf '\nHost john-mcclean\n  HostName john-mcclean.local\n  User pilote\n  IdentityFile ~/.ssh/john-mcclean\n  IdentitiesOnly yes\n' >> ~/.ssh/config
```

## 2. Installer Raspberry Pi Imager

C'est l'outil officiel qui écrit le système sur la carte.

```bash
wget -P ~ https://downloads.raspberrypi.com/imager/imager_latest_amd64.AppImage
```

```bash
chmod +x ~/imager_latest_amd64.AppImage
```

## 3. Vérifier que c'est la bonne carte

La carte va être entièrement effacée. Avant de la brancher :

```bash
lsblk -d -o NAME,SIZE,MODEL,TRAN
```

Branche la carte, attends cinq secondes, relance la même commande. **La ligne
en plus, c'est ta carte.** Note sa taille (colonne `SIZE`) : elle doit
correspondre à ce qui est imprimé sur la carte. 32 Go s'affichent « 29,7G ».

Ouvre ensuite la carte dans ton gestionnaire de fichiers. Si elle contient
quelque chose que tu veux garder, copie-le ailleurs maintenant.

Aucune ligne en plus, ou une taille qui ne correspond pas : arrête-toi là.

## 4. Écrire la carte

```bash
~/imager_latest_amd64.AppImage
```

Au premier lancement, une fenêtre « Permissions insuffisantes » s'ouvre :
clique **Autorisation d'installation** et tape le mot de passe de ton
ordinateur. L'outil redémarre seul.

Puis, écran par écran, bouton **Suivant** à chaque fois :

1. **Appareil** : `Raspberry Pi 4`.
2. **OS** : `Raspberry Pi OS (other)`, puis `Raspberry Pi OS Lite (64-bit)`.
3. **Stockage** : laisse « Exclure les disques système » coché. Choisis la
   ligne dont la taille est celle notée au point 3.
4. **Nom d'hôte** : `john-mcclean`.
5. **Localisation** : la capitale de ton pays. Vérifie le fuseau horaire et le
   type de clavier proposés.
6. **Utilisateur** : nom d'utilisateur `pilote`, et un mot de passe nouveau,
   à retenir : le Pi te le demandera pour les commandes d'administration.
   Laisse « Enable passwordless sudo » décoché.
7. **Wi-Fi** : vide le champ « SSID : » s'il est rempli, et laisse tout vide.
   Le Pi est relié par câble.
8. **Accès à distance** : active « Activer SSH », choisis « Utiliser
   l'authentification par clé publique ». Dans le terminal, affiche ta clé
   publique :

   ```bash
   cat ~/.ssh/john-mcclean.pub
   ```

   Copie la ligne entière (elle commence par `ssh-ed25519`), colle-la dans le
   champ « Coller une clé ou cliquer Parcourir pour sélectionner un fichier »,
   clique **Ajouter**. L'écran doit indiquer « 1 clé SSH configurée ».
   Cette ligne n'est pas un secret, contrairement au fichier sans `.pub`.
9. **Raspberry Pi Connect** : laisse désactivé.
10. **Écriture** : relis le résumé, clique **Écrire**. Un dernier écran
    annonce « Vous êtes sur le point d'EFFACER toutes les données sur : … ».
    **Relis le nom et la taille.** Si c'est bien ta carte : **Je comprends,
    effacer et écrire**.

Attends « Écriture terminée ! », clique **Terminer**, retire la carte.

## 5. Démarrer le Pi

Dans cet ordre : la carte dans le Pi, le câble réseau entre le Pi et la box,
puis l'alimentation. Il n'y a pas de bouton : il démarre seul.

Attends cinq minutes sans y toucher. Le premier démarrage est le plus long.

## 6. Se connecter

```bash
ssh john-mcclean
```

- À la question « Are you sure you want to continue connecting », réponds
  `yes`.
- Tape la phrase secrète de ta clé.

Tu es sur le Pi quand la ligne commence par `pilote@john-mcclean`.

## 7. Préparer le Pi

Sur le Pi, donc dans le terminal où la ligne commence par
`pilote@john-mcclean` :

```bash
curl -fsSLo preparer-pi.sh https://raw.githubusercontent.com/auborddulit/john-mcclean-pi/c84ceac14e1dc1b66dcc546eb3662a818943b1ea/installation/preparer-pi.sh && sudo bash preparer-pi.sh
```

Le Pi demande le mot de passe du compte `pilote`, celui choisi au point 4.
Laisse faire dix à vingt minutes, sans fermer la fenêtre.

Ce que fait cette commande :

- le mot de passe n'ouvre plus la connexion à distance, seule la clé le fait ;
- un pare-feu refuse tout ce qui ne vient pas du réseau local ;
- les corrections de sécurité s'installent seules, la nuit, et le Pi
  redémarre seul à 4 h 30 quand l'une d'elles le demande ;
- le Pi redémarre seul s'il se fige.

Elle refuse de tourner ailleurs que sur un Raspberry Pi, et s'arrête sans rien
modifier si ta clé n'est pas installée. Tu peux la relancer sans risque.

À la fin :

```bash
sudo reboot
```

## 8. Tester

Attends deux minutes, puis depuis ton ordinateur.

**Le Pi a redémarré seul, et tout est en ordre :**

```bash
ssh -t john-mcclean sudo mcclean-pi verifier
```

Attendu : aucune ligne `[ÉCHEC ]`, et « 0 en échec » dans le bilan. Ce rapport
ne contient ni adresse, ni nom, ni mot de passe : tu peux le copier dans
Claude Code.

**Le mot de passe seul ne suffit plus pour entrer :**

```bash
ssh -o PubkeyAuthentication=no john-mcclean
```

Attendu : `Permission denied (publickey).`

**Il repart seul après une coupure de courant :** éteins-le proprement,

```bash
ssh -t john-mcclean sudo poweroff
```

attends que le voyant vert reste éteint, débranche l'alimentation, rebranche.
Deux minutes plus tard, `ssh john-mcclean` doit fonctionner.

Ne débranche jamais le Pi sans l'avoir éteint : la carte pourrait s'abîmer.

## Si ça coince

| Ce que tu vois | Ce que ça veut dire |
|---|---|
| `Could not resolve hostname john-mcclean.local` | L'ordinateur ne trouve pas le Pi. Attends encore trois minutes. Vérifie que le voyant de la prise réseau du Pi clignote. |
| `Connection timed out` | L'ordinateur et le Pi ne sont pas sur la même box, ou le Pi n'a pas fini de démarrer. |
| `Permission denied (publickey)` à la première connexion | La clé collée dans Imager n'est pas la bonne : refaire la carte, point 4. |
| `REMOTE HOST IDENTIFICATION HAS CHANGED` | Tu as refait la carte. Lance `ssh-keygen -R john-mcclean.local`, puis reconnecte-toi. |
| `ARRÊT : …` pendant la préparation | Rien n'a été modifié. Le message dit pourquoi. |

Dans tous les cas, copie le message dans Claude Code. Au pire, on refait la
carte : rien d'irréparable ne peut arriver à cette étape.

## Pour les curieux

- Programme : [`installation/preparer-pi.sh`](../installation/preparer-pi.sh).
- Tests, sans Raspberry Pi : `bash tests/test_preparer_pi.sh`.
- Le pare-feu accepte la connexion à distance depuis les adresses privées
  seulement. Il ne dépend pas d'une box en particulier : le Pi peut changer de
  réseau sans rien régler.
