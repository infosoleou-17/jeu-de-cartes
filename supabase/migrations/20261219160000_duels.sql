-- Étape 5, lot 3 : duels « Cliché Battle » entre amis, chacun son tour.
--
-- Un duel = une graine (le hasard de la partie), les deux decks et la liste
-- des actions jouées. Chaque téléphone rejoue ces actions avec le moteur du
-- jeu pour reconstruire la partie : le serveur ne garde que l'essentiel et
-- vérifie qui a le droit de jouer.
--
-- Rôles : « a » lance le défi et commence, « b » est l'ami défié.
-- Aucune récompense n'est attachée à un duel : tricher ne rapporte rien.

create table public.duels (
  id uuid primary key default gen_random_uuid(),
  joueur_a uuid not null references public.profils (id) on delete cascade,
  joueur_b uuid not null references public.profils (id) on delete cascade,
  graine int not null,
  deck_a jsonb not null,
  deck_b jsonb,
  actions jsonb not null default '[]'::jsonb
    check (jsonb_typeof(actions) = 'array' and pg_column_size(actions) < 64000),
  statut text not null default 'propose'
    check (statut in ('propose', 'en_cours', 'fini', 'refuse', 'annule')),
  a_qui text not null default 'a' check (a_qui in ('a', 'b')),
  gagnant text check (gagnant in ('a', 'b')),
  abandon boolean not null default false,
  cree_le timestamptz not null default now(),
  maj timestamptz not null default now(),
  check (joueur_a <> joueur_b)
);

create index duels_a on public.duels (joueur_a);
create index duels_b on public.duels (joueur_b);

alter table public.duels enable row level security;
revoke all on public.duels from anon, authenticated;

-- Duels ouverts (proposés ou en cours) au plus, par paire d'amis et en tout.
create function public._max_duels_paire() returns int
language sql immutable set search_path = '' as $$ select 3 $$;
create function public._max_duels() returns int
language sql immutable set search_path = '' as $$ select 10 $$;

-- Un deck valide : 20 identifiants de cartes.
create function public._deck_valide(p_deck jsonb)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select jsonb_typeof(p_deck) = 'array'
     and jsonb_array_length(p_deck) = 20
     and not exists (
       select 1 from jsonb_array_elements(p_deck) e
       where jsonb_typeof(e) <> 'string' or e #>> '{}' !~ '^[a-z]+-[0-9]{2}$'
     )
$$;

-- Mon rôle dans un duel (null si je n'y suis pas).
create function public._mon_role(d public.duels)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select case public.mon_profil()
    when d.joueur_a then 'a'
    when d.joueur_b then 'b'
  end
$$;

create function public.defier(p_ami uuid, p_deck jsonb)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  moi uuid := public.mon_profil();
  nouveau uuid;
begin
  if moi is null or not public._sont_amis(moi, p_ami) then
    raise exception 'pas ami' using errcode = '42501';
  end if;
  if not public._deck_valide(p_deck) then
    raise exception 'deck invalide' using errcode = '22023';
  end if;
  if (select count(*) from public.duels
      where statut in ('propose', 'en_cours')
        and least(joueur_a, joueur_b) = least(moi, p_ami)
        and greatest(joueur_a, joueur_b) = greatest(moi, p_ami))
     >= public._max_duels_paire()
  or (select count(*) from public.duels
      where statut in ('propose', 'en_cours') and moi in (joueur_a, joueur_b))
     >= public._max_duels() then
    raise exception 'trop de duels' using errcode = '54000';
  end if;
  insert into public.duels (joueur_a, joueur_b, graine, deck_a)
  values (moi, p_ami, floor(random() * 2147483646)::int + 1, p_deck)
  returning id into nouveau;
  return nouveau;
end
$$;

-- L'ami défié accepte (avec son deck) ou refuse.
create function public.repondre_duel(p_id uuid, p_deck jsonb)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  d public.duels;
begin
  select * into d from public.duels where id = p_id for update;
  if not found or d.joueur_b is distinct from public.mon_profil()
     or d.statut <> 'propose' then
    raise exception 'duel introuvable' using errcode = 'P0002';
  end if;
  if p_deck is null then
    update public.duels set statut = 'refuse', maj = now() where id = p_id;
    return 'refuse';
  end if;
  if not public._deck_valide(p_deck) then
    raise exception 'deck invalide' using errcode = '22023';
  end if;
  update public.duels set deck_b = p_deck, statut = 'en_cours', maj = now()
  where id = p_id;
  return 'en_cours';
end
$$;

-- Envoie les actions d'un tour. [p_deja] = nombre d'actions déjà connues :
-- si l'autre a joué entre-temps, l'envoi est refusé.
create function public.jouer_tour(
  p_id uuid, p_deja int, p_actions jsonb, p_gagnant text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  d public.duels;
  role text;
begin
  select * into d from public.duels where id = p_id for update;
  role := case when found then public._mon_role(d) end;
  if role is null or d.statut <> 'en_cours' then
    raise exception 'duel introuvable' using errcode = 'P0002';
  end if;
  if d.a_qui <> role or jsonb_array_length(d.actions) <> p_deja then
    raise exception 'pas ton tour' using errcode = '40001';
  end if;
  if jsonb_typeof(p_actions) <> 'array'
     or jsonb_array_length(p_actions) not between 1 and 100
     or exists (select 1 from jsonb_array_elements(p_actions) e
                where jsonb_typeof(e) <> 'object')
     or (p_gagnant is not null and p_gagnant not in ('a', 'b')) then
    raise exception 'actions invalides' using errcode = '22023';
  end if;
  update public.duels set
    actions = d.actions || p_actions,
    a_qui = case when p_gagnant is null
                 then case role when 'a' then 'b' else 'a' end
                 else d.a_qui end,
    statut = case when p_gagnant is null then 'en_cours' else 'fini' end,
    gagnant = p_gagnant,
    maj = now()
  where id = p_id;
end
$$;

-- Annuler un défi pas encore accepté, ou abandonner une partie en cours.
create function public.quitter_duel(p_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  d public.duels;
  role text;
begin
  select * into d from public.duels where id = p_id for update;
  role := case when found then public._mon_role(d) end;
  if role is null or d.statut not in ('propose', 'en_cours') then
    raise exception 'duel introuvable' using errcode = 'P0002';
  end if;
  if d.statut = 'propose' then
    update public.duels set
      statut = case role when 'a' then 'annule' else 'refuse' end, maj = now()
    where id = p_id;
  else
    update public.duels set
      statut = 'fini', abandon = true, maj = now(),
      gagnant = case role when 'a' then 'b' else 'a' end
    where id = p_id;
  end if;
end
$$;

-- Mes duels : ceux en cours, puis les 10 derniers terminés.
create function public.mes_duels()
returns table (
  id uuid, ami uuid, pseudo text, role text, statut text,
  mon_tour boolean, gagne boolean, abandon boolean, maj timestamptz)
language sql
stable
security definer
set search_path = ''
as $$
  with miens as (
    select d.*, case public.mon_profil()
                  when d.joueur_a then 'a' else 'b' end as role
    from public.duels d
    where public.mon_profil() in (d.joueur_a, d.joueur_b)
  )
  select m.id,
         case m.role when 'a' then m.joueur_b else m.joueur_a end,
         p.pseudo, m.role, m.statut,
         (m.statut = 'en_cours' and m.a_qui = m.role)
           or (m.statut = 'propose' and m.role = 'b'),
         case when m.gagnant is null then null else m.gagnant = m.role end,
         m.abandon, m.maj
  from miens m
  join public.profils p
    on p.id = case m.role when 'a' then m.joueur_b else m.joueur_a end
  where m.statut in ('propose', 'en_cours')
     or m.id in (select x.id from miens x
                 where x.statut not in ('propose', 'en_cours')
                 order by x.maj desc limit 10)
  order by (m.statut in ('propose', 'en_cours')) desc, m.maj desc
$$;

-- Tout ce qu'il faut pour rejouer un duel.
create function public.duel(p_id uuid)
returns table (
  role text, pseudo text, graine int, deck_a jsonb, deck_b jsonb,
  actions jsonb, statut text, a_qui text, gagnant text, abandon boolean)
language sql
stable
security definer
set search_path = ''
as $$
  select r.role, p.pseudo, d.graine, d.deck_a, d.deck_b, d.actions,
         d.statut, d.a_qui, d.gagnant, d.abandon
  from public.duels d
  cross join lateral (select public._mon_role(d) as role) r
  join public.profils p
    on p.id = case r.role when 'a' then d.joueur_b else d.joueur_a end
  where d.id = p_id and r.role is not null
$$;

revoke execute on all functions in schema public from public, anon, authenticated;
grant execute on function
  public.mon_profil(),
  public.creer_profil(text),
  public.changer_pseudo(text),
  public.generer_code_sauvegarde(),
  public.restaurer_compte(text),
  public.ajouter_ami(text),
  public.mes_amis(),
  public.retirer_ami(uuid),
  public.supprimer_mon_compte(),
  public.enregistrer_collection(jsonb),
  public.doubles_de(uuid),
  public.proposer_echange(uuid, text, text),
  public.repondre_echange(uuid, boolean),
  public.annuler_echange(uuid),
  public.mes_echanges(),
  public.defier(uuid, jsonb),
  public.repondre_duel(uuid, jsonb),
  public.jouer_tour(uuid, int, jsonb, text),
  public.quitter_duel(uuid),
  public.mes_duels(),
  public.duel(uuid)
to authenticated;
