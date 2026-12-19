"""Scénario de bout en bout sur le vrai projet Supabase (comptes de test)."""
import json, sys, urllib.request, urllib.error
URL = "https://cqnijlqgdpytglmgeiap.supabase.co"
CLE = open(sys.argv[1]).read().strip()

def appel(methode, chemin, corps=None, jeton=None, entetes=None):
    h = {"apikey": CLE, "Content-Type": "application/json"}
    if jeton: h["Authorization"] = "Bearer " + jeton
    h.update(entetes or {})
    req = urllib.request.Request(URL + chemin, method=methode, headers=h,
                                 data=None if corps is None else json.dumps(corps).encode())
    try:
        with urllib.request.urlopen(req) as r:
            t = r.read().decode(); return r.status, (json.loads(t) if t else None)
    except urllib.error.HTTPError as e:
        t = e.read().decode(); return e.code, (json.loads(t) if t else None)

def joueur():
    s, d = appel("POST", "/auth/v1/signup", {})
    assert s == 200, (s, d); return d["access_token"]

def rpc(nom, jeton, **args): return appel("POST", "/rest/v1/rpc/" + nom, args, jeton)

ok = lambda cond, msg: print(("OK   " if cond else "ÉCHEC"), msg) or cond
a, b = joueur(), joueur()
s, pa = rpc("creer_profil", a, p_pseudo="Testeur_A"); pa = pa[0]
ok(s == 200 and len(pa["code_ami"]) == 9, f"A crée son profil, code ami {pa['code_ami']}")
s, _ = rpc("creer_profil", a, p_pseudo="Encore"); ok(s >= 400, "A ne peut pas créer un 2e profil")
s, _ = rpc("creer_profil", b, p_pseudo="x"); ok(s >= 400, "pseudo trop court refusé")
s, pb = rpc("creer_profil", b, p_pseudo="Testeur_B"); pb = pb[0]; ok(s == 200, "B crée son profil")
s, _ = rpc("ajouter_ami", b, p_code=pb["code_ami"]); ok(s >= 400, "B ne peut pas s'ajouter lui-même")
s, _ = rpc("ajouter_ami", b, p_code="ZZZZ-0000"); ok(s >= 400, "code ami inconnu refusé")
s, r = rpc("ajouter_ami", b, p_code=pa["code_ami"].lower().replace("-", " ")); ok(s == 200 and r[0]["pseudo"] == "Testeur_A", "B ajoute A (code tapé en minuscules)")
s, amis = rpc("mes_amis", a); ok(s == 200 and [x["pseudo"] for x in amis] == ["Testeur_B"], "A voit B dans ses amis")
# Collection
s, _ = rpc("enregistrer_collection", a, p_donnees={"exemplaires": {"secu-01": 2, "sante-03": 1}})
ok(s == 200, "A enregistre sa collection")
s, col = appel("GET", f"/rest/v1/collections?profil=eq.{pa['id']}", jeton=b); ok(s == 200 and col == [], "B ne peut PAS lire la collection de A")
s, _ = appel("PATCH", f"/rest/v1/collections?profil=eq.{pa['id']}", {"donnees": {}}, b, {"Prefer": "return=representation"})
s3, _ = appel("PATCH", f"/rest/v1/collections?profil=eq.{pa['id']}", {"donnees": {}}, a, {"Prefer": "return=representation"})
ok(s3 >= 400, "écriture directe interdite (même pour A) : tout passe par le serveur")
s2, col = appel("GET", f"/rest/v1/collections?profil=eq.{pa['id']}", jeton=a); ok(col[0]["donnees"]["exemplaires"]["secu-01"] == 2, "B ne peut PAS modifier la collection de A")
s, prof = appel("GET", "/rest/v1/profils?select=id,pseudo", jeton=b); ok(s == 200 and [p["pseudo"] for p in prof] == ["Testeur_B"], "B ne voit que son propre profil")
s, prof = appel("GET", "/rest/v1/profils?select=sauvegarde_empreinte", jeton=a); ok(s >= 400, "l'empreinte du code de sauvegarde est illisible")
s, amis = rpc("mes_amis", b); ok(amis[0]["cartes"] == 2, "B voit que A a 2 cartes différentes")
s, _ = appel("GET", "/rest/v1/profils", jeton=None); ok(s >= 400 or _ == [], "sans compte : rien de visible")
# Sauvegarde et restauration
s, code = rpc("generer_code_sauvegarde", a); ok(s == 200 and len(code) == 14, "A obtient un code de sauvegarde")
c = joueur()
s, _ = rpc("restaurer_compte", c, p_code="AAAA-BBBB-CCCC"); ok(s >= 400, "mauvais code de sauvegarde refusé")
s, r = rpc("restaurer_compte", c, p_code=code.lower()); ok(s == 200 and r[0]["pseudo"] == "Testeur_A", "nouvel appareil : A retrouve son compte")
s, col = appel("GET", f"/rest/v1/collections?profil=eq.{pa['id']}", jeton=c); ok(col and col[0]["donnees"]["exemplaires"]["secu-01"] == 2, "… avec sa collection")
s, amis = rpc("mes_amis", c); ok([x["pseudo"] for x in amis] == ["Testeur_B"], "… et ses amis")
s, x = rpc("mon_profil", a); ok(x is None, "l'ancien appareil n'a plus accès au compte")
s, _ = rpc("retirer_ami", b, p_id=pa["id"]); s, amis = rpc("mes_amis", b); ok(amis == [], "B retire A de ses amis")
# Effacement
for j in (b, c):
    s, _ = rpc("supprimer_mon_compte", j); ok(s in (200, 204), "compte de test supprimé")
s, x = rpc("mon_profil", c); ok(s >= 400 or x is None, "après suppression : plus aucun profil")

# ------------------------------------------------------------ échanges
print("--- échanges")
x, y, z = joueur(), joueur(), joueur()
px = rpc("creer_profil", x, p_pseudo="Echangeur_X")[1][0]
py = rpc("creer_profil", y, p_pseudo="Echangeur_Y")[1][0]
pz = rpc("creer_profil", z, p_pseudo="Intrus_Z")[1][0]
rpc("ajouter_ami", y, p_code=px["code_ami"])
rpc("enregistrer_collection", x, p_donnees={"exemplaires": {"secu-01": 2, "sante-01": 1}})
rpc("enregistrer_collection", y, p_donnees={"exemplaires": {"travail-02": 3, "secu-01": 1}})
s, d = rpc("enregistrer_collection", x, p_donnees={"exemplaires": {"secu-01": 1}, "echanges": {"faux": {"donnee": "x", "recue": "travail-02"}}})
ok(d["exemplaires"]["secu-01"] == 2 and d["echanges"] == {}, "écrire moins de cartes ou un faux échange ne change rien")
s, dbl = rpc("doubles_de", x, p_ami=py["id"]); ok([r["carte"] for r in dbl] == ["travail-02"], "X voit les doubles de son ami Y")
s, _ = rpc("doubles_de", z, p_ami=py["id"]); ok(s >= 400, "Z (pas ami) ne voit pas les doubles de Y")
s, _ = rpc("proposer_echange", z, p_ami=py["id"], p_donnee="secu-01", p_demandee="travail-02"); ok(s >= 400, "Z ne peut pas proposer d'échange à Y")
s, _ = rpc("proposer_echange", x, p_ami=py["id"], p_donnee="sante-01", p_demandee="travail-02"); ok(s >= 400, "X ne peut pas donner une carte unique")
s, _ = rpc("proposer_echange", x, p_ami=py["id"], p_donnee="secu-01", p_demandee="secu-01"); ok(s >= 400, "même carte des deux côtés refusée")
s, id1 = rpc("proposer_echange", x, p_ami=py["id"], p_donnee="secu-01", p_demandee="travail-02"); ok(s == 200, "X propose secu-01 contre travail-02")
s, _ = rpc("proposer_echange", x, p_ami=py["id"], p_donnee="secu-01", p_demandee="travail-02"); ok(s >= 400, "le même double ne peut pas être promis deux fois")
s, liste = rpc("mes_echanges", y); ok(len(liste) == 1 and liste[0]["recu"] and liste[0]["pseudo"] == "Echangeur_X", "Y voit la proposition reçue de X")
s, _ = appel("GET", "/rest/v1/echanges", jeton=z); ok(s >= 400 or _ == [], "Z ne voit aucun échange")
s, r = rpc("repondre_echange", x, p_id=id1, p_accepter=True); ok(s >= 400, "X ne peut pas accepter sa propre proposition")
s, r = rpc("repondre_echange", y, p_id=id1, p_accepter=True); ok(r == "accepte", "Y accepte")
col = lambda j: appel("GET", "/rest/v1/collections?select=donnees", jeton=j)[1][0]["donnees"]
def nombre(d, c):
    n = d.get("exemplaires", {}).get(c, 0)
    for e in d.get("echanges", {}).values():
        n += (e["recue"] == c) - (e["donnee"] == c)
    return n
cx, cy = col(x), col(y)
ok((nombre(cx, "secu-01"), nombre(cx, "travail-02")) == (1, 1), "X : 1 secu-01, 1 travail-02")
ok((nombre(cy, "secu-01"), nombre(cy, "travail-02")) == (2, 2), "Y : 2 secu-01, 2 travail-02")
s, r = rpc("repondre_echange", y, p_id=id1, p_accepter=True); ok(r == "accepte", "accepter deux fois ne fait rien de plus")
ok(nombre(col(y), "travail-02") == 2, "… aucune carte dupliquée")
s, d = rpc("enregistrer_collection", x, p_donnees={"exemplaires": {"secu-01": 2}})
ok(nombre(d, "secu-01") == 1, "un téléphone en retard ne fait pas revenir la carte donnée")
s, id2 = rpc("proposer_echange", y, p_ami=px["id"], p_donnee="travail-02", p_demandee="secu-01"); ok(s >= 400, "X n'a plus de double de secu-01 : proposition refusée")
s, id3 = rpc("proposer_echange", y, p_ami=px["id"], p_donnee="secu-01", p_demandee="travail-02"); ok(s >= 400, "X n'a pas de double de travail-02 : refusé")
rpc("enregistrer_collection", x, p_donnees={"exemplaires": {"sante-01": 3}})
s, id4 = rpc("proposer_echange", y, p_ami=px["id"], p_donnee="secu-01", p_demandee="sante-01"); ok(s == 200, "Y propose à X")
s, _ = rpc("annuler_echange", y, p_id=id4); s, liste = rpc("mes_echanges", x)
ok([e["statut"] for e in liste if e["id"] == id4] == ["annule"], "Y annule sa proposition")
s, id5 = rpc("proposer_echange", y, p_ami=px["id"], p_donnee="secu-01", p_demandee="sante-01")
s, r = rpc("repondre_echange", x, p_id=id5, p_accepter=False); ok(r == "refuse" and nombre(col(x), "sante-01") == 3, "X refuse : rien ne bouge")
s, amis = rpc("mes_amis", y); ok(amis[0]["cartes"] == 3, "le nombre de cartes des amis compte les échanges")
# ---- Duels
deck = ["secu-0%d" % i for i in range(1, 7)] + ["sante-0%d" % i for i in range(1, 7)] + ["travail-0%d" % i for i in range(1, 9)]
s, _ = rpc("defier", z, p_ami=px["id"], p_deck=deck); ok(s >= 400, "Z (pas ami) ne peut pas défier X")
s, _ = rpc("defier", x, p_ami=py["id"], p_deck=deck[:5]); ok(s >= 400, "un deck de 5 cartes est refusé")
s, idd = rpc("defier", x, p_ami=py["id"], p_deck=deck); ok(s == 200, "X défie Y")
s, _ = rpc("jouer_tour", x, p_id=idd, p_deja=0, p_actions=[{"f": 1}], p_gagnant=None); ok(s >= 400, "on ne joue pas avant que Y accepte")
s, _ = rpc("repondre_duel", x, p_id=idd, p_deck=deck); ok(s >= 400, "X ne peut pas accepter son propre défi")
s, r = rpc("repondre_duel", y, p_id=idd, p_deck=deck); ok(r == "en_cours", "Y accepte")
s, l = rpc("mes_duels", x); ok(l[0]["mon_tour"] and l[0]["role"] == "a", "c'est à X (qui a défié) de commencer")
s, _ = rpc("jouer_tour", y, p_id=idd, p_deja=0, p_actions=[{"f": 1}], p_gagnant=None); ok(s >= 400, "Y ne peut pas jouer à la place de X")
s, _ = rpc("jouer_tour", x, p_id=idd, p_deja=0, p_actions=[{"p": 0}, {"f": 1}], p_gagnant=None); ok(s == 204 or s == 200, "X joue son tour")
s, _ = rpc("jouer_tour", x, p_id=idd, p_deja=2, p_actions=[{"f": 1}], p_gagnant=None); ok(s >= 400, "X ne rejoue pas tout de suite")
s, _ = rpc("jouer_tour", y, p_id=idd, p_deja=0, p_actions=[{"f": 1}], p_gagnant=None); ok(s >= 400, "un envoi basé sur une vieille version est refusé")
s, d = rpc("duel", y, p_id=idd); ok(d[0]["actions"] == [{"p": 0}, {"f": 1}] and d[0]["role"] == "b" and d[0]["pseudo"] == "Echangeur_X", "Y relit les actions de X")
s, d = rpc("duel", z, p_id=idd); ok(d == [], "Z ne voit pas le duel")
s, _ = rpc("quitter_duel", y, p_id=idd); s, l = rpc("mes_duels", x)
ok(l[0]["statut"] == "fini" and l[0]["gagne"] and l[0]["abandon"], "Y abandonne : X gagne")
s, idd2 = rpc("defier", y, p_ami=px["id"], p_deck=deck); s, _ = rpc("repondre_duel", x, p_id=idd2, p_deck=None)
s, l = rpc("mes_duels", y); ok([e["statut"] for e in l if e["id"] == idd2] == ["refuse"], "X refuse un défi")
for j in (x, y, z): rpc("supprimer_mon_compte", j)
print("comptes de test supprimés")
