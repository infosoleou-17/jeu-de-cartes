#!/usr/bin/env python3
"""Publie des cartes corrigées sur le serveur, sans nouvelle version de l'appli.

Usage :
    python3 tool/publier_carte.py ID [ID…]      publie ces cartes de cartes.json
    python3 tool/publier_carte.py --retirer ID  retire une carte publiée
    python3 tool/publier_carte.py --liste       montre les cartes publiées

Marche à suivre : corriger la carte dans assets/data/cartes.json en avançant
sa date « maj », lancer `flutter test` (qui vérifie le texte), puis publier.
Les joueurs la reçoivent à leur prochain démarrage ; ceux qui possèdent une
carte Actu modifiée sont prévenus sur l'accueil.

Accès : jeton d'accès Supabase (sbp_…) dans la variable SUPABASE_ACCESS_TOKEN,
ou ajouté automatiquement par l'environnement de Claude. Ne jamais l'écrire
dans le dépôt.
"""

import json
import os
import pathlib
import sys
import urllib.request

PROJET = "cqnijlqgdpytglmgeiap"
URL = f"https://api.supabase.com/v1/projects/{PROJET}/database/query"
CARTES = pathlib.Path(__file__).resolve().parent.parent / "assets/data/cartes.json"


def sql(requete: str):
    entetes = {"Content-Type": "application/json", "User-Agent": "publier-carte"}
    jeton = os.environ.get("SUPABASE_ACCESS_TOKEN")
    if jeton:
        entetes["Authorization"] = f"Bearer {jeton}"
    demande = urllib.request.Request(
        URL, json.dumps({"query": requete}).encode(), entetes, method="POST"
    )
    with urllib.request.urlopen(demande) as reponse:
        return json.loads(reponse.read() or b"[]")


def litteral(texte: str) -> str:
    """Chaîne SQL sûre (dollar-quoting avec une balise absente du texte)."""
    balise = "carte"
    while f"${balise}$" in texte:
        balise += "x"
    return f"${balise}${texte}${balise}$"


def main(arguments: list[str]) -> int:
    if not arguments or arguments[0] in ("-h", "--help"):
        print(__doc__)
        return 0
    if arguments[0] == "--liste":
        for ligne in sql(
            "select id, carte->>'maj' as maj, publie_le "
            "from public.cartes_distantes order by id"
        ):
            print(f"{ligne['id']}  maj {ligne['maj']}  publiée le {ligne['publie_le']}")
        return 0
    if arguments[0] == "--retirer":
        for identifiant in arguments[1:]:
            sql(f"delete from public.cartes_distantes where id = {litteral(identifiant)}")
            print(f"{identifiant} retirée.")
        return 0

    cartes = {c["id"]: c for c in json.loads(CARTES.read_text("utf-8"))["cartes"]}
    for identifiant in arguments:
        carte = cartes.get(identifiant)
        if carte is None:
            print(f"Carte inconnue : {identifiant}", file=sys.stderr)
            return 1
        texte = json.dumps(carte, ensure_ascii=False)
        sql(
            "insert into public.cartes_distantes (id, carte) values "
            f"({litteral(identifiant)}, {litteral(texte)}::jsonb) "
            "on conflict (id) do update set carte = excluded.carte, publie_le = now()"
        )
        print(f"{identifiant} publiée (maj {carte['maj']}).")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
