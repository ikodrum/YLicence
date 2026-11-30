create or replace function private.is_my_email(p_email text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select lower(coalesce(p_email, '')) = lower(coalesce((select auth.jwt()) ->> 'email', ''));
$$;

grant execute on function private.is_my_email(text) to authenticated;

alter policy "org_invitations_select_admins_or_invitee" on public.organization_invitations
  using (
    (select private.has_org_role(organization_id, array['owner', 'admin']))
    or (select private.is_my_email(email))
  );
