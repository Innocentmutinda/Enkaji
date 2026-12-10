create schema if not exists private;

create table if not exists public.listing_moderators (
  user_id uuid primary key references auth.users (id) on delete cascade,
  created_at timestamptz not null default now()
);

alter table public.listing_moderators enable row level security;
revoke all on public.listing_moderators from public, anon, authenticated;

create or replace function private.is_listing_moderator()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.listing_moderators
    where user_id = auth.uid()
  );
$$;

revoke all on function private.is_listing_moderator() from public;
grant usage on schema private to anon, authenticated;
grant execute on function private.is_listing_moderator() to anon, authenticated;

create table if not exists public.properties (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users (id) on delete cascade,
  title text not null check (length(trim(title)) between 4 and 100),
  neighborhood text not null check (length(trim(neighborhood)) between 2 and 100),
  property_type text not null,
  description text not null check (length(trim(description)) between 20 and 4000),
  nightly_rate numeric(10, 2) not null check (nightly_rate > 0),
  cleaning_fee numeric(10, 2) not null default 0 check (cleaning_fee >= 0),
  tax_rate numeric(5, 4) not null default 0.12 check (tax_rate >= 0 and tax_rate <= 1),
  neighborhood_median_nightly_rate numeric(10, 2),
  rating numeric(3, 2) not null default 0 check (rating >= 0 and rating <= 5),
  review_count integer not null default 0 check (review_count >= 0),
  latitude double precision not null check (latitude between -90 and 90),
  longitude double precision not null check (longitude between -180 and 180),
  images text[] not null default '{}',
  amenities text[] not null default '{}',
  house_rules text[] not null default '{}',
  host_name text not null check (length(trim(host_name)) between 2 and 100),
  host_phone_e164 text,
  affiliate_booking_url text,
  status text not null default 'pending_review'
    check (status in ('pending_review', 'approved', 'rejected', 'suspended')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists properties_approved_created_idx
  on public.properties (created_at desc)
  where status = 'approved';

create index if not exists properties_owner_created_idx
  on public.properties (owner_id, created_at desc);

alter table public.properties enable row level security;

drop policy if exists "Guests and hosts read visible listings"
  on public.properties;
create policy "Guests and hosts read visible listings"
  on public.properties for select
  to anon, authenticated
  using (
    status = 'approved'
    or owner_id = auth.uid()
    or private.is_listing_moderator()
  );

drop policy if exists "Hosts submit pending listings"
  on public.properties;
create policy "Hosts submit pending listings"
  on public.properties for insert
  to authenticated
  with check (
    owner_id = auth.uid()
    and status = 'pending_review'
  );

drop policy if exists "Moderators review listings"
  on public.properties;
create policy "Moderators review listings"
  on public.properties for update
  to authenticated
  using (private.is_listing_moderator())
  with check (private.is_listing_moderator());

grant select on public.properties to anon, authenticated;
grant insert on public.properties to authenticated;
grant update on public.properties to authenticated;

create or replace function private.set_listing_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists set_properties_updated_at on public.properties;
create trigger set_properties_updated_at
before update on public.properties
for each row execute function private.set_listing_updated_at();
