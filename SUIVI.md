# Suivi

À lire en premier à chaque session, et à tenir à jour.

## Étapes
- [ ] 1. Préparer le Pi — écrite, à tester sur le Pi (guide : `docs/etape-1-preparer-le-pi.md`)
- [ ] 2. Connexion à une boîte de test, lecture seule
- [ ] 3. Tri du démarchage en mode test
- [ ] 4. Page web : Feuille, Historique et Maintenance
- [ ] 5. Dossiers = instructions, déplacements et annulation
- [ ] 6. Rapport deux fois par semaine
- [ ] 7. Vraie boîte, en mode test, pendant une semaine
- [ ] 8. Riposte : lettres, suivi, relance, preuves
- [ ] 9. Désinscription
- [ ] 10. Rangement du reste du courrier
- [ ] 11. Tri local entraîné sur les choix de l'utilisateur
- [ ] 12. Accès à la page de partout (facultatif)
- [ ] 13. Assistant d'installation graphique

## Décisions prises
- Robot sur mesure. Mailpilot a été évalué et écarté : pas d'envoi, pas
  d'apprentissage, page sans mot de passe en mode test, projet à l'arrêt.
- Trois choix : Garder, Ignorer, Riposter. Maquette dans `maquettes/`.
- IA pour démarrer : Claude. Moteur interchangeable dès l'étape 3.
- Deuxième avis seulement quand l'utilisateur clique.
- Jamais d'envoi à un noreply.
- Accès à distance : WireGuard de préférence.
- Tests sans GitHub Actions.

- Étape 1 : Pi relié par câble pendant la préparation. Redémarrage seul à
  4 h 30 quand une correction de sécurité le demande.
- Étape 1, choix techniques : Raspberry Pi OS Lite 64 bits ; nom du Pi
  `john-mcclean`, compte `pilote` ; connexion à distance par clé, depuis le
  réseau local seulement ; mises à jour entre 2 h et 4 h.
- Sessions Claude Code : espace de travail `john-mcclean-pi`, qui autorise en
  plus le site de téléchargement du Raspberry Pi.

## Contradictions à trancher, à l'étape indiquée
- Étapes 3 à 5 : un mail est-il rangé dès 90 % de certitude (cahier), ou
  seulement après validation de la feuille (maquette) ?
- Étape 3 : la maquette propose d'ignorer les arnaques ; le cahier ne range
  au départ que démarchage et newsletters.
- Étape 5 : un dossier « Démarchage » et un dossier « À ignorer » (maquette),
  ou un seul ?
- Étape 2 : protéger les secrets en cas de vol empêche-t-il le Pi de repartir
  seul après une coupure ? À expliquer puis faire choisir.
- Étape 12 : page « jamais sur Internet » et « accès de partout » ne sont
  compatibles que par un tunnel privé.
- Étape 13 : la maquette dit que les mots de passe ne se saisissent jamais
  dans la page, mais l'assistant le fait ; et le code affiché pendant
  l'installation n'y figure pas.
- Étape 4 : la maquette charge ses polices chez Google ; le cahier veut tout
  servi par le Pi. Le cahier l'emporte.

## Questions en attente
- Relecture des modèles de lettres par un juriste, avant l'étape 8.
- À qui signaler un démarcheur quand l'adresse est générique : à vérifier avant
  l'étape 8.
