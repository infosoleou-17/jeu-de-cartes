# Cahier des charges – jeu de cartes civique

Dec 18, 2026 · @Lou Soleouthomas On S’est Deja Parler

## Vision

Une application mobile gratuite de cartes à collectionner, façon jeu de cartes virtuel, qui explique aux 15-25 ans comment fonctionne la Belgique : sécurité sociale, institutions, impôts, éducation, défense. Le but n’est pas d’éduquer mais d’éveiller : donner de quoi tenir une discussion, au repas de famille comme entre amis.

**Public cible** : 15-25 ans, en Belgique francophone d’abord (version néerlandaise et allemande ensuite).

**Principes non négociables**

1. **Neutralité** : des faits sourcés, datés et vérifiables. Sur un sujet qui divise, le jeu présente les positions côte à côte et ne tranche jamais.
2. **Caricature équilibrée** : le ton est mordant et décalé, mais il vise les clichés de tous les camps, jamais un groupe ou un parti.
3. **Jouer, pas réviser** : on gagne ses cartes en jouant, pas en payant. Aucun achat ne donne un avantage en combat.
4. **Vulgarisation** : deux phrases maximum par idée, des images du quotidien, le tutoiement.
5. **À jour** : les cartes Actu affichent leur date de mise à jour et changent quand la loi change.

## Contenu

Le jeu compte 12 familles de 6 cartes, soit 72 cartes au lancement. La famille Sécurité sociale est entièrement rédigée et sert de modèle ; ses données sont dans le fichier `cartes.json` joint.

**Familles**

| N° | Famille | Exemples de cartes |
| --- | --- | --- |
| 01 | Sécurité sociale | Cotisations, mutuelle, chômage, allocations familiales, CPAS |
| 02 | Santé | Coût d’une consultation, remboursements, hôpitaux, médicaments |
| 03 | Pensions | Répartition, 3 piliers, âge de la pension, vieillissement |
| 04 | Institutions | Fédéral, Régions, Communautés, provinces, communes |
| 05 | Démocratie et vote | Élections, partis, Parlement, naissance d’une loi |
| 06 | Justice | Tribunaux, police, prison, Cour constitutionnelle |
| 07 | Impôts et budget | Impôt sur le revenu, TVA, dette publique, où vont 100 € |
| 08 | Éducation | Réseaux, obligation scolaire, financement, supérieur |
| 09 | Défense et sécurité | Armée, OTAN, protection civile, cybersécurité |
| 10 | Travail | Brut et net, syndicats, concertation sociale, indexation |
| 11 | Europe et monde | UE, Commission, euro, ONU |
| 12 | Droits et libertés | Constitution, expression, vie privée, non-discrimination |

**Anatomie d’une carte**

- Bandeau : famille et numéro (01/06).
- Illustration caricaturale.
- Rareté : Commune, Rare ou Actu.
- Nom décalé, par exemple « La Cagnotte Géante ».
- « En gros » : deux phrases maximum.
- Un encadré de jeu, d’un de ces types : Le chiffre, Vrai ou faux, À table, Question piège, Cliché vs cliché, Combo.
- Stats de combat : type, points de résistance, coût, deux attaques.
- Sources et date de mise à jour (verso de la carte, consultable en un tap).

**Raretés**

- **Commune** : les bases. Environ 60 % des cartes.
- **Rare** : un fait surprenant ou un lien entre familles. Environ 30 %.
- **Actu** : un sujet qui change avec la loi ou l’actualité. Date de mise à jour visible, contenu modifiable à distance sans nouvelle version de l’appli. Environ 10 %.
- **Versions spéciales** d’une même carte (brillante, illustrateur invité) : purement cosmétiques.

## Mécaniques de jeu

Le joueur gagne ses cartes en ouvrant des boosters gratuits, remplit son album, puis les utilise en combat. Le jeu ne vend jamais d’avantage en combat.

**Boosters et collection**

- 2 boosters gratuits par jour, de 3 cartes chacun, avec une animation d’ouverture : les cartes se retournent une par une, la rare brille.
- Pour garder une carte, le joueur répond à sa question. Bonne réponse : la carte rejoint l’album. Mauvaise réponse : il lit l’explication et la carte repart dans la pioche.
- Une famille complète débloque un badge et une carte secrète.
- Les doubles s’échangent entre amis ou se recyclent en « poussière » pour fabriquer une carte manquante.
- Une notification signale quand une carte Actu possédée change.

**Combat (« Cliché Battle »)**

- Deck de 20 cartes. Chaque tour, le joueur reçoit un budget en euros fictifs pour poser ses cartes.
- Chaque carte a un type, des points de résistance, un coût et deux attaques, qui sont des arguments.
- Les types fonctionnent comme pierre-feuille-ciseaux : chacun est fort contre un autre et faible contre un troisième. Types de départ : Solidarité, Budget, Institution, Droits.
- Les cartes Actu modifient les règles d’une partie, par exemple « les cartes Chômage perdent 20 PV ».
- Une question rapide peut apparaître : une bonne réponse donne un coup critique.
- Victoire : mettre KO 3 cartes adverses. Durée cible : 3 à 5 minutes.
- Combos entre cartes liées, par exemple Compte à Rebours + Filet de Sécurité.

**Mode Repas de famille**

- Un seul téléphone posé sur la table. On choisit une famille, l’appli tire une carte et affiche sa question « À table ».
- Chacun donne son avis, puis on révèle le fait. Pas de score obligatoire.
- Minuteur réglable et bouton « Joker : on change de sujet ».

## Direction artistique

Le style est celui d’un fanzine ou d’un dessin de presse : caricatural, flashy, adulte, jamais enfantin. La maquette de référence est le canevas [Cartes Sécurité sociale](https://claude.ai/artifact/5UgsupWBYQLywjCvtmYog3).

| Élément | Choix |
| --- | --- |
| Fond papier | #F3EFE6 |
| Encre (contours, textes) | #111111 |
| Jaune acide | #D7FF3A |
| Rose fluo | #FF4FA0 |
| Bleu électrique | #2D3BFF |
| Rouge Actu | #FF3B1F |
| Titres | Bricolage Grotesque 800, en capitales |
| Textes | Inter 400 à 800 |

- Contours noirs épais (3 px), ombre décalée pleine (7 px), coins presque carrés.
- Trame de points façon impression ancienne dans les illustrations, léger décalage de couleur rose.
- Bandeau noir pour les communes, jaune acide pour les rares, rouge « ACTU · ACTU » pour les cartes Actu.
- Illustrations vectorielles, personnages caricaturaux aux traits exagérés, onomatopées (TIC TAC, AAAH).
- Dos de carte : noir à trame rose, mégaphone, nom du jeu sur un autocollant.
- Contraste du texte d’au moins 4,5:1 ; cibles tactiles d’au moins 44 px.
- Nom du jeu : à définir.

## Technique

Une seule base de code Flutter pour iPhone et Android, avec le moteur de jeu Flame pour les animations de boosters et de combat.

| Sujet | Choix |
| --- | --- |
| Framework | Flutter (Dart) : d’abord une version web pour téléphone (PWA), puis iOS 15+ et Android 8+ avec le même code |
| Animations de jeu | Flame |
| État | Riverpod |
| Navigation | go\_router |
| Données des cartes | Fichier `cartes.json` embarqué dans l’appli, mis à jour à distance pour les cartes Actu |
| Sauvegarde locale | Collection et progression stockées sur le téléphone, jeu possible hors ligne |
| Comptes et échanges | Phase 2 : connexion et serveur (par exemple Supabase ou Firebase) |
| Langues | Français d’abord ; textes prêts pour le néerlandais et l’allemand |

**Écrans du prototype**

1. Accueil : boosters du jour, notifications Actu.
2. Ouverture de booster : animation, question, résultat.
3. Album : familles, cartes possédées et silhouettes des manquantes.
4. Détail d’une carte : recto, verso avec sources et date de mise à jour.
5. Mode Repas de famille.

**Modèle de données d’une carte** : `id`, `famille`, `numero`, `nom`, `rarete`, `en_gros`, `encadre` (type + texte + réponse), `explication`, `stats` (type, pv, cout, attaques), `liens` (combos), `sources` (titre + URL), `maj` (date), `illustration` (nom du fichier).

**Données personnelles** : aucune au prototype. Le public inclut des mineurs : pas de publicité ciblée, pas de collecte inutile, conformité RGPD.

## Feuille de route et consignes pour Claude Code

On construit par étapes, chacune testable sur un téléphone avant de passer à la suivante.

1. **Prototype** : version web (PWA) qu’on ouvre sur un téléphone depuis un lien, avec l’album, l’ouverture de booster et le détail des 6 cartes Sécurité sociale.
2. **Repas de famille** : le mode table, sur les mêmes cartes.
3. **Contenu** : rédaction et vérification des 11 autres familles, par un comité de relecture pluraliste.
4. **Combat** : stats, decks, Cliché Battle contre l’ordinateur.
5. **En ligne** : comptes, échanges, duels entre amis, mise à jour à distance des cartes Actu.
6. **Publication** : compilation iPhone et Android (Mac récent avec Xcode, ou service de compilation en ligne), App Store et Google Play, tests avec des classes et des mouvements de jeunesse.

**Premier message à donner à Claude Code**, avec ce document et `cartes.json` dans le dépôt GitHub du projet, ouvert dans Claude Code version web (bouton \</> de claude.ai) :

```
Lis cahier-des-charges.md et cartes.json. Je travaille uniquement depuis un
navigateur : pas de simulateur iPhone ni Android.

Crée une appli Flutter (Flame, Riverpod, go_router) et commence par sa version
web, installable sur téléphone (PWA), pour l'étape 1 de la feuille de route :
accueil, ouverture d'un booster de 3 cartes avec question, album par famille et
détail d'une carte (recto et verso avec sources). Respecte la direction
artistique (couleurs, polices, contours noirs, ombre décalée). Tous les textes
viennent de cartes.json. Pense mobile d'abord : écran vertical, gros boutons.

Commence par me proposer l'arborescence du projet. Construis ensuite écran par
écran : après chaque écran, compile la version web, vérifie qu'elle fonctionne
et enregistre ton travail dans le dépôt. Mets en place GitHub Pages pour que je
puisse ouvrir l'appli sur mon téléphone avec un simple lien, et donne-moi ce
lien. Explique-moi chaque étape simplement : je ne suis pas développeur.
```

**Bonnes pratiques**

- Un écran à la fois, testé sur le simulateur avant de continuer.
- Les illustrations finales seront dessinées par un illustrateur ; en attendant, des formes simples les remplacent.
- Tout texte de carte vient de `cartes.json`, jamais écrit en dur dans le code, pour pouvoir corriger un fait sans toucher à l’appli.

## Sources

- [ONSS : cotisations de sécurité sociale](https://www.socialsecurity.be/site_fr/employer/infos/employers_nsso/which-contributions.htm)
- [ONEM : réforme de l’assurance chômage](https://www.onem.be/page/reforme-de-lassurance-chomage)
- [ONEM : conséquences de l’arrêt de la Cour constitutionnelle du 10 septembre 2026](https://www.onem.be/index.php/actualites/2026/09/11/consequences-de-larret-de-la-cour-constitutionnelle-du-10-septembre-2026)
- [INAMI : financement de la sécurité sociale](https://www.inami.fgov.be/fr/themes/financement/Pages/default.aspx)
