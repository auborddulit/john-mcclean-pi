# John McClean, le robot

Un petit programme pour Raspberry Pi qui trie le démarchage commercial reçu dans une boîte mail IMAP, et aide à le faire cesser. **Le robot propose, tu corriges, tu valides.**

*Yippee-ki-yay, démarcheur !*

- **Garder** : le mail reste dans ta boîte.
- **Ignorer** : il est rangé à part, l'expéditeur n'en sait rien.
- **Riposter** : une lettre lui demande d'arrêter, et le robot surveille.

Il ne supprime jamais un mail et n'envoie rien sans ton geste.

**En préparation : rien à installer pour l'instant.** Cahier des charges : [`CLAUDE.md`](CLAUDE.md). Avancement : [`SUIVI.md`](SUIVI.md). Maquette à ouvrir dans un navigateur : [`maquettes/index.html`](maquettes/index.html).

## Vie privée

Mails, mots de passe, règles et preuves restent sur le Raspberry Pi. Si tu choisis une IA en ligne, l'expéditeur, l'objet et le début des mails d'inconnus lui sont envoyés. Le mail entier ne part que si tu demandes un deuxième avis.

---

## English

A small Raspberry Pi program that sorts cold sales emails in an IMAP mailbox and helps make them stop. The robot suggests, you correct, you confirm. It never deletes an email and never sends anything unless you ask. Work in progress: nothing to install yet.

Licence : GPL-3.0-or-later.
