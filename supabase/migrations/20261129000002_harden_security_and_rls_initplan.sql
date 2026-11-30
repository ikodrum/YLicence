create or replace function private.handle_new_user()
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

create or replace trigger on_auth_user_created
  after insert on auth.users
  for each row execute function private.handle_new_user();

revoke execute on function public.handle_new_user() from public, anon, authenticated;
revoke execute on function public.create_organization_with_owner(text, text, integer) from public, anon;
grant execute on function public.create_organization_with_owner(text, text, integer) to authenticated;

revoke execute on function public.accept_my_invitations() from public, anon;
grant execute on function public.accept_my_invitations() to authenticated;

alter policy "org_invitations_select_admins_or_invitee" on public.organization_invitations
  using (
    (select private.has_org_role(organization_id, array['owner', 'admin']))
    or lower(email) = (select lower(auth.jwt() ->> 'email'))
  );
