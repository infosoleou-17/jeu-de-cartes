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
s, _ = appel("PATCH", f"/rest/v1/collections?profil=eq.{pa['id']}", {"donnees": {"exemplaires": {"secu-01": 2, "sante-03": 1}}}, a, {"Prefer": "return=minimal"})
ok(s == 204, "A enregistre sa collection")
s, col = appel("GET", f"/rest/v1/collections?profil=eq.{pa['id']}", jeton=b); ok(s == 200 and col == [], "B ne peut PAS lire la collection de A")
s, _ = appel("PATCH", f"/rest/v1/collections?profil=eq.{pa['id']}", {"donnees": {}}, b, {"Prefer": "return=representation"})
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
