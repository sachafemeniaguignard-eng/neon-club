-- NEON CLUB : schéma Supabase
-- À exécuter dans Supabase > SQL Editor.
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text,
  balance integer not null default 1000 check (balance >= 0),
  is_admin boolean not null default false,
  created_at timestamptz not null default now()
);
alter table public.profiles enable row level security;

create or replace function public.create_profile_for_new_user()
returns trigger language plpgsql security definer set search_path = public
as $$
begin
  insert into public.profiles(id,email,balance,is_admin)
  values(new.id,new.email,1000,false)
  on conflict (id) do nothing;
  return new;
end; $$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
for each row execute procedure public.create_profile_for_new_user();

drop policy if exists "read own profile" on public.profiles;
create policy "read own profile" on public.profiles for select to authenticated
using (auth.uid() = id or exists(select 1 from public.profiles p where p.id=auth.uid() and p.is_admin));

create or replace function public.admin_adjust_balance(target_user uuid, amount integer)
returns void language plpgsql security definer set search_path = public
as $$
begin
  if not exists(select 1 from public.profiles where id=auth.uid() and is_admin=true) then
    raise exception 'Accès administrateur requis';
  end if;
  if amount = 0 or abs(amount) > 1000000 then raise exception 'Montant invalide'; end if;
  update public.profiles set balance=balance+amount where id=target_user and balance+amount>=0;
  if not found then raise exception 'Joueur introuvable ou solde insuffisant'; end if;
end; $$;
revoke all on function public.admin_adjust_balance(uuid,integer) from public;
grant execute on function public.admin_adjust_balance(uuid,integer) to authenticated;

-- Après avoir créé ton compte via le site, récupère son UUID dans
-- Authentication > Users, puis exécute :
-- update public.profiles set is_admin = true where id = 'UUID-DU-COMPTE-ADMIN';
