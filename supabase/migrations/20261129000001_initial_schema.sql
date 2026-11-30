-- YLicence Initial Schema, RLS Policies, Triggers, RPCs & Storage
-- Project: YLicence (com.fouassi.ylicence)

create schema if not exists private;

-- ============================================================================
-- 1. PROFILES
-- ============================================================================
create table if not exists public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  email text not null default '',
  full_name text not null default '',
  avatar_url text,
  preferred_locale text not null default 'fr' check (preferred_locale in ('fr', 'en')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- ============================================================================
-- 2. ORGANIZATIONS & MEMBERSHIPS
-- ============================================================================
create table if not exists public.organizations (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(trim(name)) >= 2),
  default_currency text not null default 'EUR',
  alert_days_before integer not null default 30 check (alert_days_before between 1 and 365),
  created_by uuid references auth.users (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists organizations_created_by_idx on public.organizations (created_by);

create table if not exists public.organization_members (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  role text not null default 'viewer' check (role in ('owner', 'admin', 'editor', 'viewer')),
  invited_by uuid references auth.users (id) on delete set null,
  created_at timestamptz not null default now(),
  unique (organization_id, user_id)
);

create index if not exists organization_members_org_idx on public.organization_members (organization_id);
create index if not exists organization_members_user_idx on public.organization_members (user_id);
create index if not exists organization_members_invited_by_idx on public.organization_members (invited_by);

create table if not exists public.organization_invitations (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations (id) on delete cascade,
  email text not null,
  role text not null default 'viewer' check (role in ('admin', 'editor', 'viewer')),
  invited_by uuid references auth.users (id) on delete set null,
  status text not null default 'pending' check (status in ('pending', 'accepted', 'revoked')),
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default (now() + interval '14 days')
);

create index if not exists organization_invitations_org_idx on public.organization_invitations (organization_id);
create index if not exists organization_invitations_email_idx on public.organization_invitations (lower(email));
create index if not exists organization_invitations_invited_by_idx on public.organization_invitations (invited_by);

-- ============================================================================
-- 3. CLIENTS
-- ============================================================================
create table if not exists public.clients (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations (id) on delete cascade,
  name text not null check (char_length(trim(name)) >= 1),
  company_code text not null default '',
  contact_name text not null default '',
  email text not null default '',
  phone text not null default '',
  address text not null default '',
  notes text not null default '',
  created_by uuid references auth.users (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists clients_org_idx on public.clients (organization_id);
create index if not exists clients_created_by_idx on public.clients (created_by);

-- ============================================================================
-- 4. SOFTWARE LICENSES
-- ============================================================================
create table if not exists public.software_licenses (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations (id) on delete cascade,
  client_id uuid references public.clients (id) on delete set null,
  software_name text not null check (char_length(trim(software_name)) >= 1),
  publisher text not null default '',
  license_key text not null default '',
  license_type text not null default 'subscription'
    check (license_type in ('perpetual', 'subscription', 'volume', 'oem', 'trial', 'open_source')),
  status text not null default 'active'
    check (status in ('active', 'expiring_soon', 'expired', 'suspended', 'revoked')),
  seats_total integer not null default 1 check (seats_total >= 1),
  seats_used integer not null default 0 check (seats_used >= 0),
  activation_date date,
  purchase_date date,
  renewal_date date,
  expiration_date date,
  auto_renew boolean not null default false,
  billing_cycle text not null default 'yearly'
    check (billing_cycle in ('one_time', 'monthly', 'yearly', 'custom')),
  cost numeric(12, 2),
  currency text not null default 'EUR',
  vendor text not null default '',
  notes text not null default '',
  created_by uuid references auth.users (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists software_licenses_org_idx on public.software_licenses (organization_id);
create index if not exists software_licenses_client_idx on public.software_licenses (client_id);
create index if not exists software_licenses_exp_idx on public.software_licenses (organization_id, expiration_date);
create index if not exists software_licenses_created_by_idx on public.software_licenses (created_by);

-- ============================================================================
-- 5. HARDWARE ASSETS
-- ============================================================================
create table if not exists public.hardware_assets (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations (id) on delete cascade,
  client_id uuid references public.clients (id) on delete set null,
  device_name text not null check (char_length(trim(device_name)) >= 1),
  device_type text not null default 'workstation'
    check (device_type in ('workstation', 'laptop', 'server', 'mobile', 'tablet', 'network', 'peripheral', 'other')),
  manufacturer text not null default '',
  model text not null default '',
  serial_number text not null default '',
  asset_tag text not null default '',
  assigned_to text not null default '',
  status text not null default 'active'
    check (status in ('active', 'in_stock', 'maintenance', 'retired')),
  purchase_date date,
  purchase_price numeric(12, 2),
  currency text not null default 'EUR',
  supplier text not null default '',
  warranty_expiration date,
  notes text not null default '',
  created_by uuid references auth.users (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists hardware_assets_org_idx on public.hardware_assets (organization_id);
create index if not exists hardware_assets_client_idx on public.hardware_assets (client_id);
create index if not exists hardware_assets_warranty_idx on public.hardware_assets (organization_id, warranty_expiration);
create index if not exists hardware_assets_created_by_idx on public.hardware_assets (created_by);

-- ============================================================================
-- 6. ASSOCIATIONS: LICENSE <-> HARDWARE
-- ============================================================================
create table if not exists public.license_hardware_links (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations (id) on delete cascade,
  license_id uuid not null references public.software_licenses (id) on delete cascade,
  hardware_id uuid not null references public.hardware_assets (id) on delete cascade,
  seats_allocated integer not null default 1 check (seats_allocated >= 1),
  assigned_at timestamptz not null default now(),
  notes text not null default '',
  created_by uuid references auth.users (id) on delete set null,
  unique (license_id, hardware_id)
);

create index if not exists license_hardware_links_org_idx on public.license_hardware_links (organization_id);
create index if not exists license_hardware_links_lic_idx on public.license_hardware_links (license_id);
create index if not exists license_hardware_links_hw_idx on public.license_hardware_links (hardware_id);
create index if not exists license_hardware_links_created_by_idx on public.license_hardware_links (created_by);

-- ============================================================================
-- 7. DOCUMENTS (Invoices, Contracts, Proof of Purchase)
-- ============================================================================
create table if not exists public.documents (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations (id) on delete cascade,
  title text not null check (char_length(trim(title)) >= 1),
  doc_type text not null default 'invoice'
    check (doc_type in ('invoice', 'contract', 'receipt', 'certificate', 'other')),
  client_id uuid references public.clients (id) on delete set null,
  license_id uuid references public.software_licenses (id) on delete set null,
  hardware_id uuid references public.hardware_assets (id) on delete set null,
  file_name text not null,
  storage_path text not null,
  mime_type text not null default 'application/octet-stream',
  file_size bigint not null default 0,
  document_date date,
  amount numeric(12, 2),
  currency text not null default 'EUR',
  notes text not null default '',
  uploaded_by uuid references auth.users (id) on delete set null,
  created_at timestamptz not null default now()
);

create index if not exists documents_org_idx on public.documents (organization_id);
create index if not exists documents_client_idx on public.documents (client_id);
create index if not exists documents_license_idx on public.documents (license_id);
create index if not exists documents_hardware_idx on public.documents (hardware_id);
create index if not exists documents_uploaded_by_idx on public.documents (uploaded_by);

-- ============================================================================
-- 8. ALERT ACKNOWLEDGEMENTS & BACKUP LOGS
-- ============================================================================
create table if not exists public.alert_acknowledgements (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations (id) on delete cascade,
  entity_type text not null check (entity_type in ('license', 'hardware')),
  entity_id uuid not null,
  alert_kind text not null check (alert_kind in ('expiration', 'renewal', 'warranty')),
  acknowledged_until date,
  note text not null default '',
  acknowledged_by uuid references auth.users (id) on delete set null,
  acknowledged_at timestamptz not null default now(),
  unique (organization_id, entity_type, entity_id, alert_kind)
);

create index if not exists alert_ack_org_idx on public.alert_acknowledgements (organization_id);
create index if not exists alert_ack_by_idx on public.alert_acknowledgements (acknowledged_by);

create table if not exists public.backup_logs (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations (id) on delete cascade,
  exported_by uuid references auth.users (id) on delete set null,
  backup_type text not null check (backup_type in ('json_full', 'csv_licenses', 'csv_hardware', 'csv_clients', 'json_restore')),
  record_counts jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create index if not exists backup_logs_org_idx on public.backup_logs (organization_id, created_at desc);
create index if not exists backup_logs_exported_by_idx on public.backup_logs (exported_by);

-- ============================================================================
-- 9. TRIGGERS & HELPER FUNCTIONS
-- ============================================================================
create or replace function public.set_updated_at()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists trg_profiles_updated_at on public.profiles;
create trigger trg_profiles_updated_at
  before update on public.profiles
  for each row execute function public.set_updated_at();

drop trigger if exists trg_organizations_updated_at on public.organizations;
create trigger trg_organizations_updated_at
  before update on public.organizations
  for each row execute function public.set_updated_at();

drop trigger if exists trg_clients_updated_at on public.clients;
create trigger trg_clients_updated_at
  before update on public.clients
  for each row execute function public.set_updated_at();

drop trigger if exists trg_software_licenses_updated_at on public.software_licenses;
create trigger trg_software_licenses_updated_at
  before update on public.software_licenses
  for each row execute function public.set_updated_at();

drop trigger if exists trg_hardware_assets_updated_at on public.hardware_assets;
create trigger trg_hardware_assets_updated_at
  before update on public.hardware_assets
  for each row execute function public.set_updated_at();

create or replace function private.sync_license_seats_used()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_license_id uuid;
begin
  if (tg_op = 'DELETE') then
    v_license_id := old.license_id;
  else
    v_license_id := new.license_id;
  end if;

  update public.software_licenses
  set seats_used = coalesce((
    select sum(seats_allocated)::integer
    from public.license_hardware_links
    where license_id = v_license_id
  ), 0)
  where id = v_license_id;

  if (tg_op = 'UPDATE' and old.license_id is distinct from new.license_id) then
    update public.software_licenses
    set seats_used = coalesce((
      select sum(seats_allocated)::integer
      from public.license_hardware_links
      where license_id = old.license_id
    ), 0)
    where id = old.license_id;
  end if;

  return null;
end;
$$;

drop trigger if exists trg_sync_license_seats_used on public.license_hardware_links;
create trigger trg_sync_license_seats_used
  after insert or update or delete on public.license_hardware_links
  for each row execute function private.sync_license_seats_used();

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, email, full_name)
  values (
    new.id,
    coalesce(new.email, ''),
    coalesce(new.raw_user_meta_data ->> 'full_name', split_part(coalesce(new.email, ''), '@', 1))
  )
  on conflict (id) do update
    set email = excluded.email;

  if new.email is not null then
    insert into public.organization_members (organization_id, user_id, role, invited_by)
    select i.organization_id, new.id, i.role, i.invited_by
    from public.organization_invitations i
    where lower(i.email) = lower(new.email)
      and i.status = 'pending'
      and i.expires_at > now()
    on conflict (organization_id, user_id) do nothing;

    update public.organization_invitations
    set status = 'accepted'
    where lower(email) = lower(new.email)
      and status = 'pending'
      and expires_at > now();
  end if;

  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ============================================================================
-- 10. PRIVATE RLS HELPER FUNCTIONS
-- ============================================================================
create or replace function private.is_org_member(p_org_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.organization_members m
    where m.organization_id = p_org_id
      and m.user_id = (select auth.uid())
  );
$$;

create or replace function private.has_org_role(p_org_id uuid, p_roles text[])
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.organization_members m
    where m.organization_id = p_org_id
      and m.user_id = (select auth.uid())
      and m.role = any (p_roles)
  );
$$;

grant usage on schema private to authenticated;
grant execute on function private.is_org_member(uuid) to authenticated;
grant execute on function private.has_org_role(uuid, text[]) to authenticated;

-- ============================================================================
-- 11. PUBLIC RPCs
-- ============================================================================
create or replace function public.create_organization_with_owner(
  p_name text,
  p_currency text default 'EUR',
  p_alert_days integer default 30
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid;
  v_org_id uuid;
begin
  v_user_id := (select auth.uid());
  if v_user_id is null then
    raise exception 'Authentication required';
  end if;

  insert into public.profiles (id, email, full_name)
  select u.id, coalesce(u.email, ''), coalesce(u.raw_user_meta_data ->> 'full_name', split_part(coalesce(u.email, ''), '@', 1))
  from auth.users u
  where u.id = v_user_id
  on conflict (id) do nothing;

  insert into public.organizations (name, default_currency, alert_days_before, created_by)
  values (trim(p_name), coalesce(nullif(trim(p_currency), ''), 'EUR'), coalesce(p_alert_days, 30), v_user_id)
  returning id into v_org_id;

  insert into public.organization_members (organization_id, user_id, role, invited_by)
  values (v_org_id, v_user_id, 'owner', v_user_id);

  return v_org_id;
end;
$$;

create or replace function public.accept_my_invitations()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid;
  v_email text;
  v_count integer := 0;
begin
  v_user_id := (select auth.uid());
  v_email := (select auth.jwt() ->> 'email');
  if v_user_id is null or v_email is null then
    return 0;
  end if;

  insert into public.profiles (id, email, full_name)
  select u.id, coalesce(u.email, ''), coalesce(u.raw_user_meta_data ->> 'full_name', split_part(coalesce(u.email, ''), '@', 1))
  from auth.users u
  where u.id = v_user_id
  on conflict (id) do nothing;

  with accepted as (
    update public.organization_invitations i
    set status = 'accepted'
    where lower(i.email) = lower(v_email)
      and i.status = 'pending'
      and i.expires_at > now()
    returning i.organization_id, i.role, i.invited_by
  )
  insert into public.organization_members (organization_id, user_id, role, invited_by)
  select a.organization_id, v_user_id, a.role, a.invited_by
  from accepted a
  on conflict (organization_id, user_id) do nothing;

  get diagnostics v_count = row_count;
  return v_count;
end;
$$;

grant execute on function public.create_organization_with_owner(text, text, integer) to authenticated;
grant execute on function public.accept_my_invitations() to authenticated;

-- ============================================================================
-- 12. GRANTS & ROW LEVEL SECURITY (RLS)
-- ============================================================================
grant select, insert, update, delete on
  public.profiles,
  public.organizations,
  public.organization_members,
  public.organization_invitations,
  public.clients,
  public.software_licenses,
  public.hardware_assets,
  public.license_hardware_links,
  public.documents,
  public.alert_acknowledgements,
  public.backup_logs
to authenticated;

alter table public.profiles enable row level security;
alter table public.organizations enable row level security;
alter table public.organization_members enable row level security;
alter table public.organization_invitations enable row level security;
alter table public.clients enable row level security;
alter table public.software_licenses enable row level security;
alter table public.hardware_assets enable row level security;
alter table public.license_hardware_links enable row level security;
alter table public.documents enable row level security;
alter table public.alert_acknowledgements enable row level security;
alter table public.backup_logs enable row level security;

-- PROFILES
create policy "profiles_select_self_or_coworkers" on public.profiles
  for select to authenticated
  using (
    id = (select auth.uid())
    or exists (
      select 1
      from public.organization_members m1
      join public.organization_members m2 on m1.organization_id = m2.organization_id
      where m1.user_id = (select auth.uid())
        and m2.user_id = profiles.id
    )
  );

create policy "profiles_insert_self" on public.profiles
  for insert to authenticated
  with check (id = (select auth.uid()));

create policy "profiles_update_self" on public.profiles
  for update to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

-- ORGANIZATIONS
create policy "organizations_select_members" on public.organizations
  for select to authenticated
  using ((select private.is_org_member(id)));

create policy "organizations_insert_authenticated" on public.organizations
  for insert to authenticated
  with check (created_by = (select auth.uid()));

create policy "organizations_update_admins" on public.organizations
  for update to authenticated
  using ((select private.has_org_role(id, array['owner', 'admin'])))
  with check ((select private.has_org_role(id, array['owner', 'admin'])));

create policy "organizations_delete_owner" on public.organizations
  for delete to authenticated
  using ((select private.has_org_role(id, array['owner'])));

-- ORGANIZATION MEMBERS
create policy "org_members_select_members" on public.organization_members
  for select to authenticated
  using ((select private.is_org_member(organization_id)));

create policy "org_members_insert_admins" on public.organization_members
  for insert to authenticated
  with check (
    (select private.has_org_role(organization_id, array['owner']))
    or (role <> 'owner' and (select private.has_org_role(organization_id, array['admin'])))
  );

create policy "org_members_update_admins" on public.organization_members
  for update to authenticated
  using (
    (select private.has_org_role(organization_id, array['owner']))
    or (role <> 'owner' and (select private.has_org_role(organization_id, array['admin'])))
  )
  with check (
    (select private.has_org_role(organization_id, array['owner']))
    or (role <> 'owner' and (select private.has_org_role(organization_id, array['admin'])))
  );

create policy "org_members_delete_admins_or_self" on public.organization_members
  for delete to authenticated
  using (
    (user_id = (select auth.uid()) and role <> 'owner')
    or (select private.has_org_role(organization_id, array['owner']))
    or (role <> 'owner' and (select private.has_org_role(organization_id, array['admin'])))
  );

-- ORGANIZATION INVITATIONS
create policy "org_invitations_select_admins_or_invitee" on public.organization_invitations
  for select to authenticated
  using (
    (select private.has_org_role(organization_id, array['owner', 'admin']))
    or lower(email) = lower((select auth.jwt() ->> 'email'))
  );

create policy "org_invitations_insert_admins" on public.organization_invitations
  for insert to authenticated
  with check ((select private.has_org_role(organization_id, array['owner', 'admin'])));

create policy "org_invitations_update_admins" on public.organization_invitations
  for update to authenticated
  using ((select private.has_org_role(organization_id, array['owner', 'admin'])))
  with check ((select private.has_org_role(organization_id, array['owner', 'admin'])));

create policy "org_invitations_delete_admins" on public.organization_invitations
  for delete to authenticated
  using ((select private.has_org_role(organization_id, array['owner', 'admin'])));

-- CLIENTS
create policy "clients_select_members" on public.clients
  for select to authenticated
  using ((select private.is_org_member(organization_id)));

create policy "clients_insert_editors" on public.clients
  for insert to authenticated
  with check ((select private.has_org_role(organization_id, array['owner', 'admin', 'editor'])));

create policy "clients_update_editors" on public.clients
  for update to authenticated
  using ((select private.has_org_role(organization_id, array['owner', 'admin', 'editor'])))
  with check ((select private.has_org_role(organization_id, array['owner', 'admin', 'editor'])));

create policy "clients_delete_editors" on public.clients
  for delete to authenticated
  using ((select private.has_org_role(organization_id, array['owner', 'admin', 'editor'])));

-- SOFTWARE LICENSES
create policy "licenses_select_members" on public.software_licenses
  for select to authenticated
  using ((select private.is_org_member(organization_id)));

create policy "licenses_insert_editors" on public.software_licenses
  for insert to authenticated
  with check ((select private.has_org_role(organization_id, array['owner', 'admin', 'editor'])));

create policy "licenses_update_editors" on public.software_licenses
  for update to authenticated
  using ((select private.has_org_role(organization_id, array['owner', 'admin', 'editor'])))
  with check ((select private.has_org_role(organization_id, array['owner', 'admin', 'editor'])));

create policy "licenses_delete_editors" on public.software_licenses
  for delete to authenticated
  using ((select private.has_org_role(organization_id, array['owner', 'admin', 'editor'])));

-- HARDWARE ASSETS
create policy "hardware_select_members" on public.hardware_assets
  for select to authenticated
  using ((select private.is_org_member(organization_id)));

create policy "hardware_insert_editors" on public.hardware_assets
  for insert to authenticated
  with check ((select private.has_org_role(organization_id, array['owner', 'admin', 'editor'])));

create policy "hardware_update_editors" on public.hardware_assets
  for update to authenticated
  using ((select private.has_org_role(organization_id, array['owner', 'admin', 'editor'])))
  with check ((select private.has_org_role(organization_id, array['owner', 'admin', 'editor'])));

create policy "hardware_delete_editors" on public.hardware_assets
  for delete to authenticated
  using ((select private.has_org_role(organization_id, array['owner', 'admin', 'editor'])));

-- LICENSE HARDWARE LINKS
create policy "links_select_members" on public.license_hardware_links
  for select to authenticated
  using ((select private.is_org_member(organization_id)));

create policy "links_insert_editors" on public.license_hardware_links
  for insert to authenticated
  with check ((select private.has_org_role(organization_id, array['owner', 'admin', 'editor'])));

create policy "links_update_editors" on public.license_hardware_links
  for update to authenticated
  using ((select private.has_org_role(organization_id, array['owner', 'admin', 'editor'])))
  with check ((select private.has_org_role(organization_id, array['owner', 'admin', 'editor'])));

create policy "links_delete_editors" on public.license_hardware_links
  for delete to authenticated
  using ((select private.has_org_role(organization_id, array['owner', 'admin', 'editor'])));

-- DOCUMENTS
create policy "documents_select_members" on public.documents
  for select to authenticated
  using ((select private.is_org_member(organization_id)));

create policy "documents_insert_editors" on public.documents
  for insert to authenticated
  with check ((select private.has_org_role(organization_id, array['owner', 'admin', 'editor'])));

create policy "documents_update_editors" on public.documents
  for update to authenticated
  using ((select private.has_org_role(organization_id, array['owner', 'admin', 'editor'])))
  with check ((select private.has_org_role(organization_id, array['owner', 'admin', 'editor'])));

create policy "documents_delete_editors" on public.documents
  for delete to authenticated
  using ((select private.has_org_role(organization_id, array['owner', 'admin', 'editor'])));

-- ALERT ACKNOWLEDGEMENTS
create policy "alert_ack_select_members" on public.alert_acknowledgements
  for select to authenticated
  using ((select private.is_org_member(organization_id)));

create policy "alert_ack_insert_editors" on public.alert_acknowledgements
  for insert to authenticated
  with check ((select private.has_org_role(organization_id, array['owner', 'admin', 'editor'])));

create policy "alert_ack_update_editors" on public.alert_acknowledgements
  for update to authenticated
  using ((select private.has_org_role(organization_id, array['owner', 'admin', 'editor'])))
  with check ((select private.has_org_role(organization_id, array['owner', 'admin', 'editor'])));

create policy "alert_ack_delete_editors" on public.alert_acknowledgements
  for delete to authenticated
  using ((select private.has_org_role(organization_id, array['owner', 'admin', 'editor'])));

-- BACKUP LOGS
create policy "backup_logs_select_members" on public.backup_logs
  for select to authenticated
  using ((select private.is_org_member(organization_id)));

create policy "backup_logs_insert_members" on public.backup_logs
  for insert to authenticated
  with check ((select private.is_org_member(organization_id)));

-- ============================================================================
-- 13. STORAGE BUCKET & OBJECT POLICIES
-- ============================================================================
insert into storage.buckets (id, name, public)
values ('documents', 'documents', false)
on conflict (id) do nothing;

create policy "documents_storage_select" on storage.objects
  for select to authenticated
  using (
    bucket_id = 'documents'
    and (storage.foldername(name))[1] ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    and (select private.is_org_member(((storage.foldername(name))[1])::uuid))
  );

create policy "documents_storage_insert" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'documents'
    and (storage.foldername(name))[1] ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    and (select private.has_org_role(((storage.foldername(name))[1])::uuid, array['owner', 'admin', 'editor']))
  );

create policy "documents_storage_update" on storage.objects
  for update to authenticated
  using (
    bucket_id = 'documents'
    and (storage.foldername(name))[1] ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    and (select private.has_org_role(((storage.foldername(name))[1])::uuid, array['owner', 'admin', 'editor']))
  )
  with check (
    bucket_id = 'documents'
    and (storage.foldername(name))[1] ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    and (select private.has_org_role(((storage.foldername(name))[1])::uuid, array['owner', 'admin', 'editor']))
  );

create policy "documents_storage_delete" on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'documents'
    and (storage.foldername(name))[1] ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    and (select private.has_org_role(((storage.foldername(name))[1])::uuid, array['owner', 'admin', 'editor']))
  );
