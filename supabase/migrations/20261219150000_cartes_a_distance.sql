-- Étape 5, lot 3 : cartes mises à jour à distance.
--
-- Une ligne = la nouvelle version complète d'une carte existante (même format
-- que dans cartes.json). L'appli la lit au démarrage et remplace la carte
-- embarquée si la date « maj » est plus récente. Sert aux cartes Actu quand la
-- loi change, et aux corrections demandées par le comité de relecture.
--
-- Tout le monde peut lire (même sans compte) ; aucun joueur ne peut écrire :
-- seul l'éditeur publie, avec tool/publier_carte.py.

create table public.cartes_distantes (
  id text primary key check (id ~ '^[a-z]+-[0-9]{2}$'),
  carte jsonb not null check (carte ->> 'id' = id and carte ? 'maj'),
  publie_le timestamptz not null default now()
);

alter table public.cartes_distantes enable row level security;
revoke all on public.cartes_distantes from anon, authenticated;
grant select on public.cartes_distantes to anon, authenticated;
create policy "tout le monde lit les cartes publiées" on public.cartes_distantes
  for select to anon, authenticated using (true);
