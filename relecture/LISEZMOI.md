# Relecture des cartes : mode d'emploi pour le comité

Ce dossier contient un document par famille de cartes encore en brouillon. Chaque document reprend les textes exacts de l'appli, les sources, les points à vérifier en priorité et une grille à cocher.

On peut aussi voir les cartes telles qu'elles apparaissent dans le jeu : https://infosoleou-17.github.io/jeu-de-cartes/#/apercu

| Famille | Cartes | Points à vérifier | Document |
| --- | :---: | :---: | --- |
| 02 · Santé | 6 | 12 | [02-sante.md](02-sante.md) |
| 03 · Pensions | 6 | 9 | [03-pensions.md](03-pensions.md) |
| 04 · Institutions | 6 | 5 | [04-institutions.md](04-institutions.md) |
| 05 · Démocratie et vote | 6 | 8 | [05-democratie.md](05-democratie.md) |
| 06 · Justice | 6 | 7 | [06-justice.md](06-justice.md) |
| 07 · Impôts et budget | 6 | 7 | [07-impots.md](07-impots.md) |
| 08 · Éducation | 6 | 7 | [08-education.md](08-education.md) |
| 09 · Défense et sécurité | 6 | 7 | [09-defense.md](09-defense.md) |
| 10 · Travail | 6 | 9 | [10-travail.md](10-travail.md) |
| 11 · Europe et monde | 6 | 7 | [11-europe.md](11-europe.md) |
| 12 · Droits et libertés | 6 | 8 | [12-droits.md](12-droits.md) |

## Les cartes à relire en priorité

Les cartes Actu changent avec l'actualité et doivent être revérifiées juste avant la publication. Certaines touchent des sujets très sensibles ; elles doivent être relues par des membres de sensibilités différentes :

- **Le Plafond Suspendu** (Santé, `sante-04`)
- **Le Bonus-Malus** (Pensions, `pensions-04`)
- **La Septième Réforme ?** (Institutions, `institutions-04`)
- **Le Sénat en Sursis** (Démocratie et vote, `democratie-04`)
- **Le Matelas au Sol** (Justice, `justice-04`)
- **La Taxe des Plus-Values** (Impôts et budget, `impots-04`)
- **Le Secondaire en Chantier** (Éducation, `education-04`)
- **L'Appel Volontaire** (Défense et sécurité, `defense-04`)
- **L'Index en Centimes** (Travail, `travail-04`)
- **Le Trésor Gelé** (Europe et monde, `europe-04`)
- **L'IVG dans la Constitution ?** (Droits et libertés, `droits-04`)

## Comment valider une carte

Quand tous les membres ont coché « OK » sur les cinq critères, on retire la ligne `"statut": "brouillon"` de la carte dans `assets/data/cartes.json`. L'étiquette « Brouillon · à relire » disparaît alors de l'appli.
