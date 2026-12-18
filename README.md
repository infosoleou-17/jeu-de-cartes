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

## Compiler et publier (pour les développeurs)

```bash
flutter test
flutter build web --release --no-web-resources-cdn --base-href /jeu-de-cartes/
```

Le contenu de `build/web` est publié sur la branche `gh-pages` (GitHub Pages).

## Licences

Polices sous licence SIL Open Font License (fichiers `assets/fonts/OFL-*.txt`).
