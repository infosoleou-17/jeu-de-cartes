-- Étape 5, lot 2 : échanges de doubles entre amis.
--
-- Une collection (champ `donnees`) contient :
-- - `exemplaires` : cartes gagnées, carte -> nombre (ne fait qu'augmenter) ;
-- - `echanges` : registre des échanges acceptés, id -> {donnee, recue}.
-- Le nombre réel d'une carte = gagnées + reçues - données.
--
-- Pourquoi un registre plutôt que modifier les nombres ? Parce qu'un même
-- compte peut jouer sur deux téléphones : les gains se fusionnent en gardant
-- le maximum, et les échanges en faisant l'union des registres. Ainsi aucune
-- carte n'est perdue ni dupliquée, quel que soit l'ordre des envois.

-- ---------------------------------------------------------- outils internes

-- Nombre réel d'exemplaires d'une carte dans une collection.
create function public._nombre(donnees jsonb, carte text)
returns int
language sql
immutable
set search_path = ''
as $$
  select coalesce((donnees -> 'exemplaires' ->> carte)::int, 0)
       + coalesce((select count(*)::int
                   from jsonb_each(coalesce(donnees -> 'echanges', '{}'::jsonb)) e
                   where e.value ->> 'recue' = carte), 0)
       - coalesce((select count(*)::int
                   from jsonb_each(coalesce(donnees -> 'echanges', '{}'::jsonb)) e
                   where e.value ->> 'donnee' = carte), 0)
$$;

-- Toutes les cartes d'une collection avec leur nombre réel (> 0).
create function public._cartes(donnees jsonb)
returns table (carte text, nombre int)
language sql
immutable
set search_path = ''
as $$
  with ids as (
    select jsonb_object_keys(coalesce(donnees -> 'exemplaires', '{}'::jsonb)) as carte
    union
    select e.value ->> 'recue'
    from jsonb_each(coalesce(donnees -> 'echanges', '{}'::jsonb)) e
  )
  select ids.carte, public._nombre(donnees, ids.carte)
  from ids
  where public._nombre(donnees, ids.carte) > 0
$$;

create function public._sont_amis(x uuid, y uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.amities
    where (a, b) = (least(x, y), greatest(x, y))
  )
$$;

-- ------------------------------------------- écriture fusionnée des collections

-- Le joueur n'écrase plus sa collection : le serveur fusionne (maximum des
-- gains, union des échanges). Les échanges ne peuvent être ajoutés que par le
-- serveur : ceux envoyés par l'appareil sont ignorés s'ils sont inconnus.
create function public.enregistrer_collection(p_donnees jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  moi uuid := public.mon_profil();
  actuelles jsonb;
  gains jsonb := '{}'::jsonb;
  cle text;
  valeur int;
begin
  if moi is null then
    raise exception 'profil requis' using errcode = '28000';
  end if;
  select donnees into actuelles from public.collections where profil = moi
  for update;
  actuelles := coalesce(actuelles, '{}'::jsonb);
  gains := coalesce(actuelles -> 'exemplaires', '{}'::jsonb);
  for cle, valeur in
    select key, greatest(0, least(99, value::int))
    from jsonb_each_text(coalesce(p_donnees -> 'exemplaires', '{}'::jsonb))
    where value ~ '^[0-9]+$'
  loop
    if valeur > coalesce((gains ->> cle)::int, 0) then
      gains := gains || jsonb_build_object(cle, valeur);
    end if;
  end loop;
  actuelles := (p_donnees - 'echanges')
            || jsonb_build_object(
                 'exemplaires', gains,
                 'echanges', coalesce(actuelles -> 'echanges', '{}'::jsonb));
  update public.collections
  set donnees = actuelles, maj = now()
  where profil = moi;
  return actuelles;
end
$$;

-- L'écriture directe n'est plus permise : tout passe par la fonction.
revoke insert, update on public.collections from authenticated;
drop policy "j'ajoute ma collection" on public.collections;
drop policy "je modifie ma collection" on public.collections;

-- Nombre de cartes différentes des amis : on compte le nombre réel.
create or replace function public.mes_amis()
returns table (id uuid, pseudo text, code_ami text, cartes int)
language sql
stable
security definer
set search_path = ''
as $$
  select p.id, p.pseudo, p.code_ami,
         coalesce((select count(*)::int from public._cartes(c.donnees)), 0)
  from public.amities am
  join public.profils p
    on p.id = case when am.a = public.mon_profil() then am.b else am.a end
  left join public.collections c on c.profil = p.id
  where public.mon_profil() in (am.a, am.b)
  order by lower(p.pseudo)
$$;

-- -------------------------------------------------------------- échanges

create table public.echanges (
  id uuid primary key default gen_random_uuid(),
  proposeur uuid not null references public.profils (id) on delete cascade,
  destinataire uuid not null references public.profils (id) on delete cascade,
  carte_donnee text not null check (char_length(carte_donnee) between 1 and 40),
  carte_demandee text not null check (char_length(carte_demandee) between 1 and 40),
  statut text not null default 'en_attente'
    check (statut in ('en_attente', 'accepte', 'refuse', 'annule', 'impossible')),
  cree_le timestamptz not null default now(),
  repondu_le timestamptz,
  check (proposeur <> destinataire),
  check (carte_donnee <> carte_demandee)
);

create index echanges_proposeur on public.echanges (proposeur, statut);
create index echanges_destinataire on public.echanges (destinataire, statut);

alter table public.echanges enable row level security;
revoke all on public.echanges from anon, authenticated;

-- Nombre maximum de propositions en attente par joueur (anti-spam).
create function public._max_propositions()
returns int language sql immutable set search_path = '' as $$ select 5 $$;

-- Doubles d'un ami (cartes qu'il possède en 2 exemplaires ou plus).
create function public.doubles_de(p_ami uuid)
returns table (carte text, nombre int)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public._sont_amis(public.mon_profil(), p_ami) then
    raise exception 'pas ami' using errcode = '42501';
  end if;
  return query
    select c.carte, c.nombre
    from public.collections col, public._cartes(col.donnees) c
    where col.profil = p_ami and c.nombre >= 2
    order by c.carte;
end
$$;

-- Propose un échange : un de mes doubles contre un double de mon ami.
create function public.proposer_echange(
  p_ami uuid, p_donnee text, p_demandee text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  moi uuid := public.mon_profil();
  reserve int;
  nouvel uuid;
begin
  if moi is null then
    raise exception 'profil requis' using errcode = '28000';
  end if;
  if not public._sont_amis(moi, p_ami) then
    raise exception 'pas ami' using errcode = '42501';
  end if;
  if (select count(*) from public.echanges
      where proposeur = moi and statut = 'en_attente')
     >= public._max_propositions() then
    raise exception 'trop de propositions' using errcode = '54000';
  end if;
  -- Un double déjà promis dans une autre proposition ne compte plus.
  select count(*) into reserve from public.echanges
  where proposeur = moi and statut = 'en_attente' and carte_donnee = p_donnee;
  if (select public._nombre(donnees, p_donnee) from public.collections
      where profil = moi) - reserve < 2 then
    raise exception 'pas un double' using errcode = '22023';
  end if;
  if (select public._nombre(donnees, p_demandee) from public.collections
      where profil = p_ami) < 2 then
    raise exception 'pas un double' using errcode = '22023';
  end if;
  insert into public.echanges (proposeur, destinataire, carte_donnee, carte_demandee)
  values (moi, p_ami, p_donnee, p_demandee)
  returning id into nouvel;
  return nouvel;
end
$$;

-- Le destinataire accepte ou refuse. À l'acceptation, le serveur vérifie de
-- nouveau les deux doubles, puis inscrit l'échange dans les deux collections.
create function public.repondre_echange(p_id uuid, p_accepter boolean)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  moi uuid := public.mon_profil();
  e public.echanges;
  col_p jsonb;
  col_d jsonb;
  cle text;
begin
  select * into e from public.echanges where id = p_id for update;
  if e.id is null or e.destinataire is distinct from moi then
    raise exception 'echange introuvable' using errcode = 'P0002';
  end if;
  if e.statut <> 'en_attente' then
    return e.statut;
  end if;
  if not p_accepter then
    update public.echanges set statut = 'refuse', repondu_le = now()
    where id = p_id;
    return 'refuse';
  end if;
  -- Verrouille les deux collections dans un ordre fixe (pas d'interblocage).
  perform 1 from public.collections
  where profil in (e.proposeur, e.destinataire)
  order by profil for update;
  select donnees into col_p from public.collections where profil = e.proposeur;
  select donnees into col_d from public.collections where profil = e.destinataire;
  if public._nombre(col_p, e.carte_donnee) < 2
     or public._nombre(col_d, e.carte_demandee) < 2 then
    update public.echanges set statut = 'impossible', repondu_le = now()
    where id = p_id;
    return 'impossible';
  end if;
  cle := e.id::text;
  update public.collections
  set donnees = jsonb_set(
        coalesce(donnees, '{}'::jsonb) || jsonb_build_object(
          'echanges', coalesce(donnees -> 'echanges', '{}'::jsonb)),
        array['echanges', cle],
        jsonb_build_object('donnee', e.carte_donnee, 'recue', e.carte_demandee)),
      maj = now()
  where profil = e.proposeur;
  update public.collections
  set donnees = jsonb_set(
        coalesce(donnees, '{}'::jsonb) || jsonb_build_object(
          'echanges', coalesce(donnees -> 'echanges', '{}'::jsonb)),
        array['echanges', cle],
        jsonb_build_object('donnee', e.carte_demandee, 'recue', e.carte_donnee)),
      maj = now()
  where profil = e.destinataire;
  update public.echanges set statut = 'accepte', repondu_le = now()
  where id = p_id;
  return 'accepte';
end
$$;

-- Le proposeur retire sa proposition tant qu'elle est en attente.
create function public.annuler_echange(p_id uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  update public.echanges set statut = 'annule', repondu_le = now()
  where id = p_id and proposeur = public.mon_profil() and statut = 'en_attente'
$$;

-- Mes échanges : en attente, et les 20 derniers terminés.
create function public.mes_echanges()
returns table (
  id uuid, recu boolean, ami uuid, pseudo text,
  carte_donnee text, carte_demandee text, statut text, cree_le timestamptz)
language sql
stable
security definer
set search_path = ''
as $$
  with miens as (
    select e.*, (e.destinataire = public.mon_profil()) as recu
    from public.echanges e
    where public.mon_profil() in (e.proposeur, e.destinataire)
  )
  select m.id, m.recu,
         case when m.recu then m.proposeur else m.destinataire end,
         p.pseudo, m.carte_donnee, m.carte_demandee, m.statut, m.cree_le
  from miens m
  join public.profils p
    on p.id = case when m.recu then m.proposeur else m.destinataire end
  where m.statut = 'en_attente'
     or m.id in (select id from miens where statut <> 'en_attente'
                 order by coalesce(repondu_le, cree_le) desc limit 20)
  order by (m.statut = 'en_attente') desc, m.cree_le desc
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
  public.mes_echanges()
to authenticated;
