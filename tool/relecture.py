"""Fabrique les documents de relecture du comité à partir de cartes.json.

Un fichier Markdown par famille, dans relecture/. On ne modifie jamais ces
fichiers à la main : on corrige cartes.json (ou relecture/notes.json) puis on
relance : python3 tool/relecture.py
"""
import json
import pathlib

RACINE = pathlib.Path(__file__).resolve().parent.parent
DONNEES = json.loads((RACINE / "assets/data/cartes.json").read_text(encoding="utf-8"))
NOTES = json.loads((RACINE / "relecture/notes.json").read_text(encoding="utf-8"))
RARETES = {"commune": "Commune", "rare": "Rare", "actu": "Actu"}
CRITERES = [
    ("Exact", "chaque chiffre et chaque date sont justes et se retrouvent dans les sources"),
    ("Neutre", "aucun camp n'est favorisé ; sur un sujet qui divise, les positions sont côte à côte"),
    ("Caricature équilibrée", "on se moque des clichés de tous les camps, jamais d'un groupe ou d'un parti"),
    ("Clair", "compréhensible par un ou une jeune de 15 ans, deux phrases maximum par idée"),
    ("Sources", "les liens s'ouvrent et sont des sources fiables, idéalement officielles"),
]


def question(q):
    if q["type"] == "vrai_faux":
        return f"Vrai ou faux : {q['texte']}  \n**Réponse :** {'Vrai' if q['reponse'] else 'Faux'}"
    lignes = [q["texte"]]
    for i, choix in enumerate(q["choix"]):
        marque = " ✅" if i == q["reponse"] else ""
        lignes.append(f"{chr(65 + i)}. {choix}{marque}")
    return "  \n".join(lignes)


def carte(c, noms):
    s = c["stats"]
    lignes = [
        f"## {c['numero']:02d}. {c['nom']}",
        "",
        f"`{c['id']}` · {RARETES[c['rarete']]} · mise à jour {c['maj']}"
        + (" · **brouillon**" if c.get("statut") == "brouillon" else " · validée"),
        "",
        f"**En gros.** {c['en_gros']}",
        "",
        f"**{c['encadre']['titre']}.** {c['encadre']['texte']}",
        "",
        f"**Question.** {question(c['question'])}",
        "",
        f"**Explication.** {c['question']['explication']}",
        "",
    ]
    if c.get("a_table"):
        lignes += [f"**Sujet À table.** {c['a_table']}", ""]
    if c.get("effet_actu"):
        lignes += [f"**Effet Actu en combat.** {c['effet_actu']}", ""]
    attaques = " ; ".join(
        f"{a['nom']} ({a['cout']} €, {a['degats']} dégâts{', ' + a['effet'] if a.get('effet') else ''})"
        for a in s["attaques"]
    )
    lignes += [f"**Combat** (provisoire). {s['type']}, {s['pv']} PV, coût {s['cout']} € : {attaques}.", ""]
    if c.get("liens"):
        lignes += ["**Liée à :** " + ", ".join(noms.get(l, l) for l in c["liens"]), ""]
    lignes += ["**Sources**", ""]
    lignes += [f"- [{src['titre']}]({src['url']})" for src in c["sources"]]
    lignes.append("")
    if NOTES.get(c["id"]):
        lignes += ["**À vérifier en priorité** (notes de la rédaction)", ""]
        lignes += [f"- {n}" for n in NOTES[c["id"]]]
        lignes.append("")
    lignes += ["**Avis du comité**", "", "| Critère | OK | À revoir | Remarque |", "| --- | :---: | :---: | --- |"]
    lignes += [f"| {nom} | ☐ | ☐ | |" for nom, _ in CRITERES]
    lignes += ["", "---", ""]
    return "\n".join(lignes)


def main():
    noms = {c["id"]: f"{c['nom']} ({c['id']})" for c in DONNEES["cartes"]}
    noms.update({f["id"]: f"famille {f['nom']}" for f in DONNEES["familles"]})
    for famille in DONNEES["familles"]:
        cartes = sorted((c for c in DONNEES["cartes"] if c["famille"] == famille["id"]), key=lambda c: c["numero"])
        if not any(c.get("statut") == "brouillon" for c in cartes):
            continue
        entete = [
            f"# Relecture : famille {famille['numero']:02d} · {famille['nom']}",
            "",
            "Document généré automatiquement à partir de `assets/data/cartes.json`. "
            "Ne pas le modifier à la main : les corrections se font dans `cartes.json`, puis on relance `python3 tool/relecture.py`.",
            "",
            "## Comment relire",
            "",
            "Pour chaque carte, coche « OK » ou « À revoir » sur chacun des critères suivants, et explique en une phrase ce qui ne va pas.",
            "",
        ]
        entete += [f"- **{nom}** : {texte}." for nom, texte in CRITERES]
        entete += [
            "",
            "Une carte passe de « brouillon » à « validée » quand tous les membres du comité ont coché « OK » partout. "
            "Les stats de combat sont provisoires et ne sont pas à relire.",
            "",
            "## Membres du comité",
            "",
            "Le comité est pluraliste : ses membres viennent d'horizons et de sensibilités différents.",
            "",
            "| Nom | Horizon ou sensibilité | Date de relecture | Signature |",
            "| --- | --- | --- | --- |",
            "| | | | |",
            "| | | | |",
            "| | | | |",
            "| | | | |",
            "",
            "---",
            "",
            "",
        ]
        texte = "\n".join(entete) + "\n".join(carte(c, noms) for c in cartes)
        chemin = RACINE / "relecture" / f"{famille['numero']:02d}-{famille['id']}.md"
        chemin.write_text(texte.rstrip() + "\n", encoding="utf-8")
        print(chemin.relative_to(RACINE))


def sommaire():
    """Page d'accueil du dossier relecture/ : une ligne par famille en brouillon."""
    lignes = [
        "# Relecture des cartes : mode d'emploi pour le comité",
        "",
        "Ce dossier contient un document par famille de cartes encore en brouillon. "
        "Chaque document reprend les textes exacts de l'appli, les sources, "
        "les points à vérifier en priorité et une grille à cocher.",
        "",
        "On peut aussi voir les cartes telles qu'elles apparaissent dans le jeu : "
        "https://infosoleou-17.github.io/jeu-de-cartes/#/apercu",
        "",
        "| Famille | Cartes | Points à vérifier | Document |",
        "| --- | :---: | :---: | --- |",
    ]
    actus = []
    for famille in DONNEES["familles"]:
        cartes = [c for c in DONNEES["cartes"] if c["famille"] == famille["id"]]
        if not any(c.get("statut") == "brouillon" for c in cartes):
            continue
        points = sum(len(NOTES.get(c["id"], [])) for c in cartes)
        nom = f"{famille['numero']:02d}-{famille['id']}.md"
        lignes.append(f"| {famille['numero']:02d} · {famille['nom']} | {len(cartes)} | {points} | [{nom}]({nom}) |")
        actus += [
            f"- **{c['nom']}** ({famille['nom']}, `{c['id']}`)"
            for c in sorted(cartes, key=lambda c: c["numero"])
            if c.get("statut") == "brouillon" and c["rarete"] == "actu"
        ]
    lignes += [
        "",
        "## Les cartes à relire en priorité",
        "",
        "Les cartes Actu changent avec l'actualité et doivent être revérifiées juste avant la publication. "
        "Certaines touchent des sujets très sensibles ; elles doivent être relues par des membres "
        "de sensibilités différentes :",
        "",
        *actus,
        "",
        "## Comment valider une carte",
        "",
        "Quand tous les membres ont coché « OK » sur les cinq critères, on retire la ligne "
        "`\"statut\": \"brouillon\"` de la carte dans `assets/data/cartes.json`. "
        "L'étiquette « Brouillon · à relire » disparaît alors de l'appli.",
    ]
    chemin = RACINE / "relecture" / "LISEZMOI.md"
    chemin.write_text("\n".join(lignes) + "\n", encoding="utf-8")
    print(chemin.relative_to(RACINE))


main()
sommaire()
