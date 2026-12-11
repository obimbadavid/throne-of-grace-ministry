-- Throne of Grace Ministry TV: initial backend schema.
-- Apply only to a dedicated Supabase project after owner approval.
create extension if not exists pgcrypto;
create schema if not exists private;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text,
  role text not null default 'member'
    check (role in ('owner','admin','editor','staff','member')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create or replace function private.has_ministry_role(allowed_roles text[])
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and p.role = any(allowed_roles)
  );
$$;

revoke all on function private.has_ministry_role(text[]) from public;
grant usage on schema private to authenticated;
grant execute on function private.has_ministry_role(text[]) to authenticated;

create or replace function public.handle_new_ministry_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, display_name)
  values (new.id, coalesce(new.raw_user_meta_data ->> 'full_name', new.email))
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created_ministry on auth.users;
create trigger on_auth_user_created_ministry
after insert on auth.users
for each row execute function public.handle_new_ministry_user();

create table if not exists public.prayer_requests (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references auth.users(id) on delete set null,
  requester_name text,
  requester_email text,
  request_text text not null check (char_length(request_text) between 5 and 10000),
  status text not null default 'new'
    check (status in ('new','assigned','praying','answered','archived')),
  assigned_to uuid references public.profiles(id) on delete set null,
  is_confidential boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.testimonies (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references auth.users(id) on delete set null,
  display_name text,
  testimony_text text not null check (char_length(testimony_text) between 20 and 12000),
  publication_status text not null default 'pending'
    check (publication_status in ('pending','approved','rejected','published')),
  consent_to_publish boolean not null default false,
  reviewed_by uuid references public.profiles(id) on delete set null,
  reviewed_at timestamptz,
  created_at timestamptz not null default now()
);

create table if not exists public.sermons (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  slug text not null unique,
  description text,
  scripture_reference text,
  media_url text,
  speaker text,
  published boolean not null default false,
  published_at timestamptz,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.events (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  description text,
  starts_at timestamptz not null,
  ends_at timestamptz,
  location text,
  livestream_url text,
  published boolean not null default false,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now()
);

create table if not exists public.newsletter_subscribers (
  id uuid primary key default gen_random_uuid(),
  email text not null unique,
  consent_at timestamptz not null,
  unsubscribed_at timestamptz,
  created_at timestamptz not null default now()
);

-- OAuth tokens must live in a server-side secret store (for example Supabase Vault),
-- never in this table or browser-readable rows.
create table if not exists public.social_connections (
  id uuid primary key default gen_random_uuid(),
  platform text not null check (platform in ('youtube','facebook','instagram','tiktok','linkedin','x','whatsapp')),
  account_label text not null,
  external_account_id text,
  token_secret_ref uuid,
  scopes text[] not null default '{}',
  connection_status text not null default 'pending'
    check (connection_status in ('pending','connected','expired','revoked','error')),
  connected_by uuid references public.profiles(id) on delete set null,
  token_expires_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(platform, external_account_id)
);

create table if not exists public.social_posts (
  id uuid primary key default gen_random_uuid(),
  connection_id uuid references public.social_connections(id) on delete set null,
  platform text not null check (platform in ('youtube','facebook','instagram','tiktok','linkedin','x','whatsapp')),
  content text not null,
  media_urls text[] not null default '{}',
  status text not null default 'draft'
    check (status in ('draft','pending_approval','approved','scheduled','published','failed','cancelled')),
  scheduled_at timestamptz,
  published_at timestamptz,
  external_post_id text,
  last_error text,
  created_by uuid references public.profiles(id) on delete set null,
  approved_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists prayer_requests_user_created_idx on public.prayer_requests(user_id, created_at desc);
create index if not exists testimonies_status_created_idx on public.testimonies(publication_status, created_at desc);
create index if not exists sermons_published_idx on public.sermons(published, published_at desc);
create index if not exists events_starts_published_idx on public.events(starts_at, published);
create index if not exists social_posts_status_schedule_idx on public.social_posts(status, scheduled_at);

alter table public.profiles enable row level security;
alter table public.prayer_requests enable row level security;
alter table public.testimonies enable row level security;
alter table public.sermons enable row level security;
alter table public.events enable row level security;
alter table public.newsletter_subscribers enable row level security;
alter table public.social_connections enable row level security;
alter table public.social_posts enable row level security;

revoke all on public.profiles, public.prayer_requests, public.testimonies,
  public.sermons, public.events, public.newsletter_subscribers,
  public.social_connections, public.social_posts from anon, authenticated;

grant select on public.profiles to authenticated;
grant update(display_name) on public.profiles to authenticated;
grant select, insert on public.prayer_requests to authenticated;
grant select, insert on public.testimonies to authenticated;
grant select on public.sermons, public.events to anon, authenticated;
grant select, insert, update, delete on public.sermons, public.events to authenticated;
grant select, insert, update, delete on public.testimonies to authenticated;
grant select, insert, update, delete on public.prayer_requests to authenticated;
grant select, insert, update, delete on public.newsletter_subscribers to authenticated;
grant select, insert, update, delete on public.social_connections, public.social_posts to authenticated;

create policy "profile owner reads own profile" on public.profiles
for select to authenticated using (id = (select auth.uid()));
create policy "admins read all profiles" on public.profiles
for select to authenticated using (private.has_ministry_role(array['owner','admin']));
create policy "profile owner updates display name" on public.profiles
for update to authenticated using (id = (select auth.uid()))
with check (id = (select auth.uid()));
create policy "admins manage profiles" on public.profiles
for all to authenticated using (private.has_ministry_role(array['owner','admin']))
with check (private.has_ministry_role(array['owner','admin']));

create policy "members read own prayer requests" on public.prayer_requests
for select to authenticated using (user_id = (select auth.uid()));
create policy "members submit own prayer requests" on public.prayer_requests
for insert to authenticated with check (user_id = (select auth.uid()));
create policy "ministry team manage prayer requests" on public.prayer_requests
for all to authenticated using (private.has_ministry_role(array['owner','admin','staff']))
with check (private.has_ministry_role(array['owner','admin','staff']));

create policy "authors read own testimonies" on public.testimonies
for select to authenticated using (user_id = (select auth.uid()));
create policy "public reads approved published testimonies" on public.testimonies
for select to anon, authenticated using (
  publication_status = 'published' and consent_to_publish = true
);
create policy "members submit testimonies" on public.testimonies
for insert to authenticated with check (user_id = (select auth.uid()));
create policy "editors review testimonies" on public.testimonies
for all to authenticated using (private.has_ministry_role(array['owner','admin','editor']))
with check (private.has_ministry_role(array['owner','admin','editor']));

create policy "public reads published sermons" on public.sermons
for select to anon, authenticated using (published = true);
create policy "editors manage sermons" on public.sermons
for all to authenticated using (private.has_ministry_role(array['owner','admin','editor']))
with check (private.has_ministry_role(array['owner','admin','editor']));

create policy "public reads published events" on public.events
for select to anon, authenticated using (published = true);
create policy "editors manage events" on public.events
for all to authenticated using (private.has_ministry_role(array['owner','admin','editor']))
with check (private.has_ministry_role(array['owner','admin','editor']));

create policy "admins manage newsletter subscribers" on public.newsletter_subscribers
for all to authenticated using (private.has_ministry_role(array['owner','admin']))
with check (private.has_ministry_role(array['owner','admin']));
create policy "admins manage social connections" on public.social_connections
for all to authenticated using (private.has_ministry_role(array['owner','admin']))
with check (private.has_ministry_role(array['owner','admin']));
create policy "editors manage social posts" on public.social_posts
for all to authenticated using (private.has_ministry_role(array['owner','admin','editor']))
with check (private.has_ministry_role(array['owner','admin','editor']));

-- Anonymous prayer/testimony/newsletter submissions must go through a validated
-- server-side Edge Function. Do not grant direct anon table writes.
