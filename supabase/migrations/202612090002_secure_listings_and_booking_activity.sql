revoke update on public.properties from public, anon, authenticated;
revoke insert on public.properties from public, anon, authenticated;
grant insert (
  id,
  owner_id,
  title,
  neighborhood,
  property_type,
  description,
  nightly_rate,
  cleaning_fee,
  tax_rate,
  latitude,
  longitude,
  images,
  amenities,
  house_rules,
  host_name,
  host_phone_e164,
  affiliate_booking_url
) on public.properties to authenticated;
grant update (
  title,
  neighborhood,
  property_type,
  description,
  nightly_rate,
  cleaning_fee,
  tax_rate,
  latitude,
  longitude,
  images,
  amenities,
  house_rules,
  host_name,
  host_phone_e164,
  affiliate_booking_url
) on public.properties to authenticated;

drop policy if exists "Moderators review listings" on public.properties;
drop policy if exists "Hosts update pending listings" on public.properties;
create policy "Hosts update pending listings"
  on public.properties for update
  to authenticated
  using (owner_id = auth.uid() and status = 'pending_review')
  with check (owner_id = auth.uid() and status = 'pending_review');

create or replace function public.is_listing_moderator()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select auth.uid() is not null and private.is_listing_moderator();
$$;

revoke all on function public.is_listing_moderator() from public, anon;
grant execute on function public.is_listing_moderator() to authenticated;

create table if not exists public.listing_review_events (
  id uuid primary key default gen_random_uuid(),
  listing_id uuid not null references public.properties (id) on delete cascade,
  reviewer_id uuid not null references auth.users (id) on delete restrict,
  decision text not null check (decision in ('approved', 'rejected', 'suspended')),
  created_at timestamptz not null default now()
);

alter table public.listing_review_events enable row level security;
revoke all on public.listing_review_events from public, anon, authenticated;
grant select on public.listing_review_events to authenticated;
create policy "Moderators read listing review history"
  on public.listing_review_events for select
  to authenticated
  using (private.is_listing_moderator());

create or replace function public.review_listing(
  p_listing_id uuid,
  p_decision text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not private.is_listing_moderator() then
    raise exception 'Only an authorized listing reviewer can review listings'
      using errcode = '42501';
  end if;

  if p_decision not in ('approved', 'rejected', 'suspended') then
    raise exception 'Invalid listing review decision'
      using errcode = '22023';
  end if;

  if p_decision = 'approved' and not exists (
    select 1
    from public.properties p
    cross join lateral unnest(p.images) as image_path(path)
    where p.id = p_listing_id
      and (
        image_path.path ~ '^https://[^[:space:]]+$'
        or exists (
          select 1
          from storage.objects o
          where o.bucket_id = 'staywise-property-photos'
            and o.name = image_path.path
            and (storage.foldername(o.name))[1] = p.owner_id::text
            and (storage.foldername(o.name))[2] = p.id::text
        )
      )
  ) then
    raise exception 'An approved listing must include a valid HTTPS photo or stored listing photo'
      using errcode = '22023';
  end if;

  update public.properties
  set status = p_decision
  where id = p_listing_id
    and (
      (status = 'pending_review' and p_decision in ('approved', 'rejected'))
      or (status = 'approved' and p_decision = 'suspended')
    );

  if not found then
    raise exception 'Listing does not exist or is no longer pending review'
      using errcode = 'P0002';
  end if;

  insert into public.listing_review_events (listing_id, reviewer_id, decision)
  values (p_listing_id, auth.uid(), p_decision);
end;
$$;

revoke all on function public.review_listing(uuid, text) from public, anon;
grant execute on function public.review_listing(uuid, text) to authenticated;

alter table public.properties
  add constraint properties_host_phone_e164_check
  check (host_phone_e164 is null or host_phone_e164 ~ '^\+[1-9][0-9]{7,14}$')
  not valid;
alter table public.properties
  validate constraint properties_host_phone_e164_check;

alter table public.properties
  add constraint properties_affiliate_https_url_check
  check (affiliate_booking_url is null or affiliate_booking_url ~ '^https://[^[:space:]]+$')
  not valid;
alter table public.properties
  validate constraint properties_affiliate_https_url_check;

alter table public.properties
  add constraint properties_have_at_least_one_photo_check
  check (cardinality(images) > 0)
  not valid;
alter table public.properties
  validate constraint properties_have_at_least_one_photo_check;

insert into storage.buckets (
  id,
  name,
  public,
  file_size_limit,
  allowed_mime_types
)
values (
  'staywise-property-photos',
  'staywise-property-photos',
  false,
  10485760,
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do update
set public = false,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "Guests read approved listing photos"
  on storage.objects;
create policy "Guests read approved listing photos"
  on storage.objects for select
  to anon, authenticated
  using (
    bucket_id = 'staywise-property-photos'
    and exists (
      select 1
      from public.properties p
      where p.id::text = (storage.foldername(name))[2]
        and (
          p.status = 'approved'
          or p.owner_id = auth.uid()
          or private.is_listing_moderator()
        )
    )
  );

drop policy if exists "Hosts upload listing photos to their folder"
  on storage.objects;
create policy "Hosts upload listing photos to their folder"
  on storage.objects for insert
  to authenticated
  with check (
    bucket_id = 'staywise-property-photos'
    and (storage.foldername(name))[1] = auth.uid()::text
    and exists (
      select 1
      from public.properties p
      where p.id::text = (storage.foldername(name))[2]
        and p.owner_id = auth.uid()
        and p.status = 'pending_review'
    )
  );

drop policy if exists "Hosts update listing photos in their folder"
  on storage.objects;
create policy "Hosts update listing photos in their folder"
  on storage.objects for update
  to authenticated
  using (
    bucket_id = 'staywise-property-photos'
    and (storage.foldername(name))[1] = auth.uid()::text
    and exists (
      select 1
      from public.properties p
      where p.id::text = (storage.foldername(name))[2]
        and p.owner_id = auth.uid()
        and p.status = 'pending_review'
    )
  )
  with check (
    bucket_id = 'staywise-property-photos'
    and (storage.foldername(name))[1] = auth.uid()::text
    and exists (
      select 1
      from public.properties p
      where p.id::text = (storage.foldername(name))[2]
        and p.owner_id = auth.uid()
        and p.status = 'pending_review'
    )
  );

drop policy if exists "Hosts delete listing photos in their folder"
  on storage.objects;
create policy "Hosts delete listing photos in their folder"
  on storage.objects for delete
  to authenticated
  using (
    bucket_id = 'staywise-property-photos'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

create table if not exists public.booking_handoffs (
  id uuid primary key default gen_random_uuid(),
  property_id uuid not null references public.properties (id) on delete cascade,
  guest_id uuid not null references auth.users (id) on delete cascade,
  channel text not null check (channel in ('host_whatsapp', 'host_call', 'affiliate')),
  check_in date not null,
  check_out date not null,
  guest_count integer not null check (guest_count between 1 and 20),
  estimated_total numeric(10, 2) not null check (estimated_total >= 0),
  created_at timestamptz not null default now(),
  check (check_out > check_in)
);

create index if not exists booking_handoffs_guest_created_idx
  on public.booking_handoffs (guest_id, created_at desc);
create index if not exists booking_handoffs_property_created_idx
  on public.booking_handoffs (property_id, created_at desc);

alter table public.booking_handoffs enable row level security;
revoke all on public.booking_handoffs from public, anon, authenticated;
grant select on public.booking_handoffs to authenticated;

drop policy if exists "Guests record handoffs for approved listings"
  on public.booking_handoffs;
create policy "Guests and hosts read their handoff activity"
  on public.booking_handoffs for select
  to authenticated
  using (
    guest_id = auth.uid()
    or exists (
      select 1
      from public.properties p
      where p.id = property_id
        and p.owner_id = auth.uid()
    )
  );

create table if not exists public.host_confirmed_bookings (
  id uuid primary key default gen_random_uuid(),
  handoff_id uuid not null unique
    references public.booking_handoffs (id) on delete restrict,
  property_id uuid not null references public.properties (id) on delete restrict,
  guest_id uuid not null references auth.users (id) on delete restrict,
  host_id uuid not null references auth.users (id) on delete restrict,
  check_in date not null,
  check_out date not null,
  guest_count integer not null,
  estimated_total numeric(10, 2) not null,
  confirmation_code text not null unique
    default ('SW-' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 10))),
  confirmed_at timestamptz not null default now(),
  check (check_out > check_in)
);

create index if not exists host_confirmed_bookings_guest_idx
  on public.host_confirmed_bookings (guest_id, check_in);

alter table public.host_confirmed_bookings enable row level security;
revoke all on public.host_confirmed_bookings from public, anon, authenticated;
grant select on public.host_confirmed_bookings to authenticated;
create policy "Guests and hosts read host-confirmed bookings"
  on public.host_confirmed_bookings for select
  to authenticated
  using (guest_id = auth.uid() or host_id = auth.uid());

create or replace function public.create_booking_handoff(
  p_property_id uuid,
  p_channel text,
  p_check_in date,
  p_check_out date,
  p_guest_count integer
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_property public.properties%rowtype;
  v_handoff_id uuid;
  v_estimated_total numeric(10, 2);
begin
  if auth.uid() is null then
    raise exception 'Sign in before recording a booking handoff'
      using errcode = '42501';
  end if;
  if p_channel not in ('host_whatsapp', 'host_call', 'affiliate') then
    raise exception 'Invalid booking handoff channel'
      using errcode = '22023';
  end if;
  if p_check_in < current_date
      or p_check_out <= p_check_in
      or p_guest_count not between 1 and 20 then
    raise exception 'Invalid requested dates or guest count'
      using errcode = '22023';
  end if;

  select *
  into v_property
  from public.properties
  where id = p_property_id
    and status = 'approved';

  if not found then
    raise exception 'This listing is not available for booking inquiries'
      using errcode = 'P0002';
  end if;

  v_estimated_total := round(
    (
      v_property.nightly_rate * (p_check_out - p_check_in)
      + v_property.cleaning_fee
    ) * (1 + v_property.tax_rate),
    2
  );

  insert into public.booking_handoffs (
    property_id,
    guest_id,
    channel,
    check_in,
    check_out,
    guest_count,
    estimated_total
  )
  values (
    p_property_id,
    auth.uid(),
    p_channel,
    p_check_in,
    p_check_out,
    p_guest_count,
    v_estimated_total
  )
  returning id into v_handoff_id;

  return v_handoff_id;
end;
$$;

revoke all on function public.create_booking_handoff(uuid, text, date, date, integer)
  from public, anon;
grant execute on function public.create_booking_handoff(uuid, text, date, date, integer)
  to authenticated;

create or replace function public.confirm_host_handoff(p_handoff_id uuid)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_handoff public.booking_handoffs%rowtype;
  v_host_id uuid;
  v_booking_id uuid;
begin
  if auth.uid() is null then
    raise exception 'Sign in as the listing host to confirm an inquiry'
      using errcode = '42501';
  end if;

  select p.owner_id
  into v_host_id
  from public.booking_handoffs h
  join public.properties p on p.id = h.property_id
  where h.id = p_handoff_id
  for update of h;

  if not found or v_host_id <> auth.uid() then
    raise exception 'Only the listing host can confirm this inquiry'
      using errcode = '42501';
  end if;

  select *
  into v_handoff
  from public.booking_handoffs
  where id = p_handoff_id;

  if v_handoff.channel = 'affiliate' then
    raise exception 'Affiliate bookings require confirmation from the booking partner'
      using errcode = '22023';
  end if;

  insert into public.host_confirmed_bookings (
    handoff_id,
    property_id,
    guest_id,
    host_id,
    check_in,
    check_out,
    guest_count,
    estimated_total
  )
  values (
    v_handoff.id,
    v_handoff.property_id,
    v_handoff.guest_id,
    v_host_id,
    v_handoff.check_in,
    v_handoff.check_out,
    v_handoff.guest_count,
    v_handoff.estimated_total
  )
  returning id into v_booking_id;

  return v_booking_id;
end;
$$;

revoke all on function public.confirm_host_handoff(uuid) from public, anon;
grant execute on function public.confirm_host_handoff(uuid) to authenticated;
