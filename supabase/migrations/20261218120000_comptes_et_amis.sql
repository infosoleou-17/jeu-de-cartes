-- Étape 5, lot 1 : comptes par pseudo (sans e-mail), sauvegarde de la
-- collection, code de sauvegarde et amis par code ami.
--
-- Principes :
-- - aucune donnée personnelle : un pseudo, une collection de cartes, des amis ;
-- - la connexion est « anonyme » (Supabase) : le compte est lié à l'appareil ;
--   un code de sauvegarde permet de le retrouver sur un autre appareil ;
-- - les joueurs n'écrivent jamais directement dans les tables partagées :
--   tout passe par des fonctions qui vérifient les règles ;
-- - chacun ne voit que sa ligne ; le pseudo d'un ami n'est visible que par
--   ses amis.

create extension if not exists pgcrypto with schema extensions;

-- ------------------------------------------------------------------ tables

create table public.profils (
  id uuid primary key default gen_random_uuid(),
  -- Utilisateur Supabase qui possède ce profil (change si on restaure le
  -- compte sur un autre appareil).
  proprietaire uuid not null unique references auth.users (id) on delete cascade,
  pseudo text not null
    check (char_length(pseudo) between 3 and 16
           and pseudo ~ '^[A-Za-z0-9ÀÂÄÇÉÈÊËÎÏÔÖÙÛÜàâäçéèêëîïôöùûü_-]+$'),
  code_ami text not null unique,
  -- Code de sauvegarde : seul son empreinte est gardée, jamais le code.
  sauvegarde_prefixe text,
  sauvegarde_empreinte text,
  cree_le timestamptz not null default now()
);

create index profils_sauvegarde_prefixe on public.profils (sauvegarde_prefixe);

create table public.collections (
  profil uuid primary key references public.profils (id) on delete cascade,
  donnees jsonb not null default '{}'::jsonb
    check (pg_column_size(donnees) < 32000),
  maj timestamptz not null default now()
);

create table public.amities (
  a uuid not null references public.profils (id) on delete cascade,
  b uuid not null references public.profils (id) on delete cascade,
  cree_le timestamptz not null default now(),
  primary key (a, b),
  check (a < b)
);

create index amities_b on public.amities (b);

-- --------------------------------------------------------------- sécurité

alter table public.profils enable row level security;
alter table public.collections enable row level security;
alter table public.amities enable row level security;

-- Le profil de l'utilisateur connecté.
create function public.mon_profil()
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select id from public.profils where proprietaire = auth.uid()
$$;

revoke all on public.profils from anon, authenticated;
grant select (id, pseudo, code_ami, cree_le) on public.profils to authenticated;
create policy "je vois mon profil" on public.profils
  for select to authenticated using (proprietaire = auth.uid());

revoke all on public.collections from anon, authenticated;
grant select, insert, update on public.collections to authenticated;
create policy "je lis ma collection" on public.collections
  for select to authenticated using (profil = public.mon_profil());
create policy "j'ajoute ma collection" on public.collections
  for insert to authenticated with check (profil = public.mon_profil());
create policy "je modifie ma collection" on public.collections
  for update to authenticated
  using (profil = public.mon_profil())
  with check (profil = public.mon_profil());

revoke all on public.amities from anon, authenticated;
grant select on public.amities to authenticated;
create policy "je vois mes amitiés" on public.amities
  for select to authenticated using (public.mon_profil() in (a, b));

-- ---------------------------------------------------------- outils internes

-- Lettres et chiffres faciles à lire (sans O/0, I/1, L).
create function public._code_aleatoire(longueur int)
returns text
language sql
volatile
set search_path = ''
as $$
  select string_agg(
    substr('ABCDEFGHJKMNPQRSTUVWXYZ23456789',
           1 + (get_byte(extensions.gen_random_bytes(1), 0) % 31), 1), '')
  from generate_series(1, longueur)
$$;

-- Code ami lisible : 4 lettres en syllabes + 4 chiffres, ex. « BAKO-4821 ».
create function public._nouveau_code_ami()
returns text
language plpgsql
volatile
set search_path = ''
as $$
declare
  consonnes constant text := 'BDFGJKLMNPRSTVZ';
  voyelles constant text := 'AEIOU';
  code text;
begin
  loop
    code := substr(consonnes, 1 + floor(random() * 15)::int, 1)
         || substr(voyelles, 1 + floor(random() * 5)::int, 1)
         || substr(consonnes, 1 + floor(random() * 15)::int, 1)
         || substr(voyelles, 1 + floor(random() * 5)::int, 1)
         || '-' || lpad(floor(random() * 10000)::int::text, 4, '0');
    exit when not exists (select 1 from public.profils where code_ami = code);
  end loop;
  return code;
end
$$;

create function public._normaliser(code text)
returns text
language sql
immutable
set search_path = ''
as $$
  select upper(regexp_replace(coalesce(code, ''), '[^A-Za-z0-9]', '', 'g'))
$$;

-- ------------------------------------------------------- fonctions du jeu

-- Crée le profil de l'utilisateur connecté, avec sa collection vide.
create function public.creer_profil(p_pseudo text)
returns table (id uuid, pseudo text, code_ami text)
language plpgsql
security definer
set search_path = ''
as $$
declare
  nouveau public.profils;
begin
  if auth.uid() is null then
    raise exception 'connexion requise' using errcode = '28000';
  end if;
  if exists (select 1 from public.profils p where p.proprietaire = auth.uid()) then
    raise exception 'profil deja cree' using errcode = '23505';
  end if;
  insert into public.profils (proprietaire, pseudo, code_ami)
  values (auth.uid(), trim(p_pseudo), public._nouveau_code_ami())
  returning * into nouveau;
  insert into public.collections (profil) values (nouveau.id);
  return query select nouveau.id, nouveau.pseudo, nouveau.code_ami;
end
$$;

create function public.changer_pseudo(p_pseudo text)
returns void
language sql
security definer
set search_path = ''
as $$
  update public.profils set pseudo = trim(p_pseudo)
  where proprietaire = auth.uid()
$$;

-- Nouveau code de sauvegarde (12 caractères) ; l'ancien ne marche plus.
-- Le code n'est montré qu'une fois : seule son empreinte est gardée.
create function public.generer_code_sauvegarde()
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  code text := public._code_aleatoire(12);
begin
  if public.mon_profil() is null then
    raise exception 'profil requis' using errcode = '28000';
  end if;
  update public.profils
  set sauvegarde_prefixe = substr(code, 1, 4),
      sauvegarde_empreinte = extensions.crypt(code, extensions.gen_salt('bf'))
  where proprietaire = auth.uid();
  return substr(code, 1, 4) || '-' || substr(code, 5, 4) || '-' || substr(code, 9, 4);
end
$$;

-- Retrouve un compte sur cet appareil grâce au code de sauvegarde. Le profil
-- éventuellement créé sur cet appareil est remplacé.
create function public.restaurer_compte(p_code text)
returns table (id uuid, pseudo text, code_ami text)
language plpgsql
security definer
set search_path = ''
as $$
declare
  code text := public._normaliser(p_code);
  trouve public.profils;
begin
  if auth.uid() is null then
    raise exception 'connexion requise' using errcode = '28000';
  end if;
  select * into trouve from public.profils p
  where p.sauvegarde_prefixe = substr(code, 1, 4)
    and p.sauvegarde_empreinte = extensions.crypt(code, p.sauvegarde_empreinte)
  limit 1;
  if trouve.id is null then
    raise exception 'code inconnu' using errcode = 'P0002';
  end if;
  if trouve.proprietaire <> auth.uid() then
    delete from public.profils p where p.proprietaire = auth.uid();
    update public.profils p set proprietaire = auth.uid() where p.id = trouve.id;
    -- L'ancien compte anonyme ne sert plus à rien.
    delete from auth.users u where u.id = trouve.proprietaire;
  end if;
  return query select trouve.id, trouve.pseudo, trouve.code_ami;
end
$$;

-- Ajoute un ami grâce à son code ami.
create function public.ajouter_ami(p_code text)
returns table (id uuid, pseudo text, code_ami text)
language plpgsql
security definer
set search_path = ''
as $$
declare
  moi uuid := public.mon_profil();
  ami public.profils;
  code text := public._normaliser(p_code);
begin
  if moi is null then
    raise exception 'profil requis' using errcode = '28000';
  end if;
  select * into ami from public.profils p
  where public._normaliser(p.code_ami) = code;
  if ami.id is null then
    raise exception 'code ami inconnu' using errcode = 'P0002';
  end if;
  if ami.id = moi then
    raise exception 'c''est ton propre code' using errcode = '22023';
  end if;
  insert into public.amities (a, b)
  values (least(moi, ami.id), greatest(moi, ami.id))
  on conflict do nothing;
  return query select ami.id, ami.pseudo, ami.code_ami;
end
$$;

-- Mes amis, avec le nombre de cartes différentes de leur collection.
create function public.mes_amis()
returns table (id uuid, pseudo text, code_ami text, cartes int)
language sql
stable
security definer
set search_path = ''
as $$
  select p.id, p.pseudo, p.code_ami,
         coalesce((select count(*)::int
                   from jsonb_object_keys(c.donnees -> 'exemplaires')), 0)
  from public.amities am
  join public.profils p
    on p.id = case when am.a = public.mon_profil() then am.b else am.a end
  left join public.collections c on c.profil = p.id
  where public.mon_profil() in (am.a, am.b)
  order by lower(p.pseudo)
$$;

create function public.retirer_ami(p_id uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  delete from public.amities
  where (a, b) = (least(public.mon_profil(), p_id), greatest(public.mon_profil(), p_id))
$$;

-- Droit à l'effacement (RGPD) : supprime le compte et toutes ses données.
create function public.supprimer_mon_compte()
returns void
language sql
security definer
set search_path = ''
as $$
  delete from auth.users where id = auth.uid()
$$;

-- Seuls les joueurs connectés peuvent appeler les fonctions du jeu ; les
-- outils internes ne sont accessibles à personne.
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
  public.supprimer_mon_compte()
to authenticated;
