"""Remet en forme assets/data/cartes.json dans le style du dépôt.

Les petits objets (types, familles, attaques) tiennent sur une ligne, le reste
est indenté de 2 espaces. Usage : python3 tool/formater_cartes.py
"""
import json
import pathlib

CHEMIN = pathlib.Path(__file__).resolve().parent.parent / "assets/data/cartes.json"


def en_ligne(valeur):
    if isinstance(valeur, dict):
        if not valeur:
            return "{}"
        return "{ " + ", ".join(f"{json.dumps(k, ensure_ascii=False)}: {en_ligne(v)}" for k, v in valeur.items()) + " }"
    if isinstance(valeur, list):
        return "[" + ", ".join(en_ligne(v) for v in valeur) + "]"
    return json.dumps(valeur, ensure_ascii=False)


def simple(valeur):
    if isinstance(valeur, dict):
        return all(not isinstance(v, (dict, list)) for v in valeur.values())
    if isinstance(valeur, list):
        return all(not isinstance(v, (dict, list)) for v in valeur)
    return True


def formater(valeur, retrait=0, cle=None, dans_liste=False):
    espaces = " " * retrait
    tete = espaces + (f"{json.dumps(cle, ensure_ascii=False)}: " if cle is not None else "")
    attaque = dans_liste and isinstance(valeur, dict) and "degats" in valeur
    sur_une_ligne = attaque or not isinstance(valeur, (dict, list)) or (
        simple(valeur)
        and (isinstance(valeur, list) or dans_liste or cle in ("combo", "jeu", "regle_actu") or retrait == 4 and cle in TYPES)
    )
    if sur_une_ligne:
        return tete + en_ligne(valeur)
    if isinstance(valeur, dict):
        lignes = [formater(v, retrait + 2, k) for k, v in valeur.items()]
        ouvre, ferme = "{", "}"
    else:
        lignes = [formater(v, retrait + 2, dans_liste=True) for v in valeur]
        ouvre, ferme = "[", "]"
    return tete + ouvre + "\n" + ",\n".join(lignes) + "\n" + espaces + ferme


TYPES = ("Solidarité", "Budget", "Institution", "Droits")


donnees = json.loads(CHEMIN.read_text(encoding="utf-8"))
CHEMIN.write_text(formater(donnees) + "\n", encoding="utf-8")
