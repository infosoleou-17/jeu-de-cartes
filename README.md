# Cartes sur table (titre provisoire)

Jeu de cartes à collectionner qui explique la Belgique aux 15-25 ans.
Voir [`cahier-des-charges.md`](cahier-des-charges.md).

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

## Compiler et publier (pour les développeurs)

```bash
flutter test
flutter build web --release --no-web-resources-cdn --base-href /jeu-de-cartes/
```

Le contenu de `build/web` est publié sur la branche `gh-pages` (GitHub Pages).

## Licences

Polices sous licence SIL Open Font License (fichiers `assets/fonts/OFL-*.txt`).
