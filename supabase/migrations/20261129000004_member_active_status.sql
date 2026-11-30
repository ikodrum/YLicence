-- Add per-organization member active/disabled status and admin member edit RPC

alter table public.organization_members
  add column if not exists is_active boolean not null default true;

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
      and m.is_active = true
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
      and m.is_active = true
      and m.role = any (p_roles)
  );
$$;

create or replace function public.admin_update_org_member(
  p_member_id uuid,
  p_full_name text,
  p_role text,
  p_is_active boolean
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_caller_id uuid;
  v_org_id uuid;
  v_target_user_id uuid;
  v_current_role text;
  v_caller_is_owner boolean;
begin
  v_caller_id := (select auth.uid());
  if v_caller_id is null then
    raise exception 'Authentication required';
  end if;

  if p_role not in ('owner', 'admin', 'editor', 'viewer') then
    raise exception 'Invalid role';
  end if;

  select m.organization_id, m.user_id, m.role
    into v_org_id, v_target_user_id, v_current_role
  from public.organization_members m
  where m.id = p_member_id;

  if v_org_id is null then
    raise exception 'Member not found';
  end if;

  if not (select private.has_org_role(v_org_id, array['owner', 'admin'])) then
    raise exception 'Admin role required';
  end if;

  v_caller_is_owner := (select private.has_org_role(v_org_id, array['owner']));

  if not v_caller_is_owner and (v_current_role = 'owner' or p_role = 'owner') then
    raise exception 'Only owner can modify owner role';
  end if;

  if v_target_user_id = v_caller_id then
    -- Self edit: only allow updating display name, never demoting or disabling self
    update public.profiles
    set full_name = coalesce(nullif(trim(p_full_name), ''), full_name)
    where id = v_target_user_id;
    return;
  end if;

  update public.organization_members
  set role = p_role,
      is_active = p_is_active
  where id = p_member_id;

  update public.profiles
  set full_name = trim(coalesce(p_full_name, ''))
  where id = v_target_user_id;
end;
$$;

revoke execute on function public.admin_update_org_member(uuid, text, text, boolean) from public, anon;
grant execute on function public.admin_update_org_member(uuid, text, text, boolean) to authenticated;
