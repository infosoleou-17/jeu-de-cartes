# Cartes sur table (titre provisoire)

Jeu de cartes à collectionner qui explique la Belgique aux 15-25 ans.
Voir [`cahier-des-charges.md`](cahier-des-charges.md).

© 2026 Thomas Dewel. Tous droits réservés (voir [LICENSE](LICENSE)).

**Étape 1 — prototype web (PWA)** : accueil, ouverture de booster avec question,
album par famille, détail d'une carte (recto et verso avec sources).

**Étape 2 — mode Repas de famille** : un téléphone sur la table, une famille,
un sujet tiré au hasard, un minuteur réglable, un joker, puis on révèle le fait.

## Où est quoi

```
assets/
  data/cartes.json          ← TOUS les textes des cartes (à corriger ici, jamais dans le code)
  illustrations/*.svg       ← une image par carte, à remplacer par celles de l'illustrateur
  fonts/                    ← Bricolage Grotesque (titres) et Inter (textes)
lib/
  main.dart                 ← démarrage de l'appli
  app.dart                  ← thème, langue, navigation
  l10n/app_fr.arb           ← textes de l'interface (boutons, titres), prêts pour NL et DE
  theme/                    ← couleurs et style fanzine (contours, ombre décalée)
  data/                     ← lecture de cartes.json et modèle d'une carte
  routing/                  ← adresses des écrans
  widgets/                  ← éléments réutilisés : bouton, trame, carte (recto, verso, dos)
  features/
    accueil/                ← écran d'accueil
    album/                  ← album par famille
    carte/                  ← détail d'une carte
    booster/                ← ouverture de booster (animation Flame) et questions
    collection/             ← ta collection, sauvegardée sur le téléphone
    repas/                  ← mode Repas de famille (sujet, minuteur, joker)
web/                        ← page web, icônes, installation sur téléphone, mode hors ligne
test/                       ← vérifications automatiques
```

## Changer un texte de carte

Modifie `assets/data/cartes.json`, puis recompile. Aucun texte de carte n'est écrit
dans le code.

**Sujet « À table » dédié (facultatif)** : ajoute à une carte un champ
`"a_table": "Ta question de débat"`. Le mode Repas de famille l'utilisera en priorité.

### Brouillons et relecture du comité

Une nouvelle carte porte `"statut": "brouillon"` : elle est jouable, mais
affiche l'étiquette « Brouillon · à relire ». Quand le comité l'a validée, on
retire simplement cette ligne.

Le dossier `relecture/` contient un document par famille, avec chaque carte,
ses sources, les points à vérifier et une grille de relecture. Après une
correction dans `cartes.json`, on le régénère :

```bash
python3 tool/relecture.py
```

Les points à vérifier se notent dans `relecture/notes.json`. Pour remettre
`cartes.json` en forme après une modification : `python3 tool/formater_cartes.py`.
Sans ce champ, il reprend l'encadré À table, Cliché vs cliché ou Question piège,
et sinon la question de la carte.

### Corriger une carte sans nouvelle version de l'appli

Quand une loi change (cartes Actu) ou que le comité demande une correction :

1. corrige la carte dans `assets/data/cartes.json` **et avance sa date `maj`** ;
2. lance `flutter test` (il vérifie notamment les espaces insécables) ;
3. publie-la : `python3 tool/publier_carte.py secu-04`.

Les joueurs la reçoivent à leur prochain démarrage et la gardent pour jouer
hors connexion. Ceux qui possèdent une carte Actu modifiée sont prévenus sur
l'accueil. `--liste` montre les cartes publiées, `--retirer ID` en retire une.
Une carte publiée n'est utilisée que si sa date est plus récente que celle de
l'appli : la version suivante de l'appli la remplace donc naturellement.

## Le combat « Cliché Battle »

Le moteur du combat est dans `lib/features/combat/moteur/` : il ne dépend pas
de l'écran et il est testé seul (`test/combat_test.dart`), y compris sur des
centaines de parties jouées par l'ordinateur contre lui-même.

Les réglages (taille du deck, budget, nombre de KO pour gagner, bonus du
second joueur…) sont regroupés dans `ReglesCombat`, dans
`lib/features/combat/moteur/etat_combat.dart`.

Dans `cartes.json`, chaque attaque avec un effet a deux champs :

- `effet` : le texte affiché au joueur ;
- `jeu` : ce que le moteur applique, par exemple
  `{ "action": "soin", "valeur": 20, "cible": "une" }`.

Si tu changes le texte d'un effet, vérifie que `jeu` dit la même chose. Les
actions possibles sont : `soin`, `bouclier`, `etourdir`, `budget`, `bonus`,
`cumul`, `double`, `hasard`, `renvoi`, `zone`, `annule_actu`, `rappel`,
`infaillible` (voir `lib/data/modeles/effet_jeu.dart`). Une carte Actu a aussi
une `regle_actu`, par exemple `{ "type": "Budget", "cout": 1 }`.

## Le compte en ligne (Supabase)

Le compte est facultatif : sans lui, tout le jeu marche hors ligne.

- **Connexion** : par pseudo, sans e-mail ni nom (connexion « anonyme » de
  Supabase). Un code de sauvegarde permet de retrouver son compte sur un autre
  téléphone ; le serveur n'en garde que l'empreinte.
- **Amis** : uniquement par code ami (ex. « BAKO-4821 »). Pas de recherche de
  joueurs, pas de messagerie.
- **Données gardées** : le pseudo, la collection et la liste d'amis, sur un
  serveur en Europe. « Supprimer mon compte » efface tout.

- **Duels** : on défie un ami depuis « Mon compte » (bouton éclair). Chacun
  joue son tour quand il veut ; l'accueil prévient quand c'est à soi.

### Comment marchent les duels

Le serveur ne garde qu'une graine (le hasard de la partie), les deux decks et
la liste des actions jouées (`supabase/migrations/20261219160000_duels.sql`).
Chaque téléphone rejoue ces actions avec le moteur du combat pour reconstruire
la partie (`lib/features/duel/rejeu_duel.dart`) ; un test vérifie sur des
dizaines de parties que les deux joueurs voient exactement la même chose. Le
serveur vérifie qui a le droit de jouer et à quel moment. Aucune récompense
n'est attachée à un duel : tricher ne rapporterait rien.

Si une carte corrigée à distance change ses PV ou ses attaques, une partie en
cours entre deux applis de versions différentes peut ne plus se rejouer : un
message demande alors de mettre l'appli à jour. Mieux vaut donc réserver les
corrections à distance aux textes, et changer les chiffres avec une nouvelle
version de l'appli.

La base est décrite dans `supabase/migrations/`. Chaque joueur ne peut lire et
modifier que ses propres données : les règles de sécurité de la base le
garantissent, et `supabase/tests_scenario.py` le vérifie sur le vrai serveur
avec des comptes de test (`python3 supabase/tests_scenario.py fichier_cle`,
où le fichier contient la clé publique du projet).

La clé écrite dans `lib/data/en_ligne/compte_supabase.dart` est la clé
**publique** du projet, faite pour être livrée dans l'appli. Les clés secrètes
ne doivent jamais être écrites dans le dépôt.

## Compiler et publier (pour les développeurs)

```bash
flutter test
flutter build web --release --no-web-resources-cdn --base-href /jeu-de-cartes/
```

Le contenu de `build/web` est publié sur la branche `gh-pages` (GitHub Pages).

## Droits d'auteur

© 2026 Thomas Dewel. Tous droits réservés.

Ce dépôt est public pour pouvoir être consulté, mais **il n'est pas sous
licence libre** : toute reproduction ou réutilisation, même partielle, demande
une autorisation écrite (contact : cartessurtable.be@proton.me). Voir le
fichier [LICENSE](LICENSE).

Éléments de tiers : polices sous licence SIL Open Font License (fichiers
`assets/fonts/OFL-*.txt`) ; les bibliothèques logicielles gardent leur propre
licence.
