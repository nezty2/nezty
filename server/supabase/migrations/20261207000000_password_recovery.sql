-- Apply only after review. Credentials remain private; the client never accesses these tables directly.
begin;
alter table public.users
  add column if not exists auth_version integer not null default 0,
  add column if not exists reset_hash text,
  add column if not exists reset_kind text,
  add column if not exists reset_expires_at timestamptz;
alter table public.users add constraint users_reset_state_check check (
  (reset_kind is null and reset_hash is null and reset_expires_at is null)
  or (reset_kind is not null and reset_kind in ('code','grant') and reset_hash is not null and reset_expires_at is not null)
);
alter table public.sessions add column if not exists auth_version integer not null default 0;

create or replace function public.nezty_transition_auth(
  p_user_id uuid, p_expected_version integer, p_password_hash text,
  p_reset_hash text, p_reset_kind text, p_reset_expires_at timestamptz,
  p_require_unexpired boolean, p_require_unlocked boolean
) returns boolean language plpgsql security invoker set search_path = '' as $$
begin
  update public.users
  set password_hash = coalesce(p_password_hash, password_hash),
      reset_hash = p_reset_hash, reset_kind = p_reset_kind, reset_expires_at = p_reset_expires_at,
      auth_version = auth_version + 1, failed_logins = 0, locked_until = null
  where id = p_user_id and auth_version = p_expected_version
    and (not p_require_unexpired or reset_expires_at > clock_timestamp())
    and (not p_require_unlocked or locked_until is null or locked_until <= clock_timestamp());
  if not found then return false; end if;
  delete from public.sessions where user_id = p_user_id and auth_version <= p_expected_version;
  return true;
end;
$$;
revoke all on function public.nezty_transition_auth(uuid,integer,text,text,text,timestamptz,boolean,boolean) from public, anon, authenticated;
grant execute on function public.nezty_transition_auth(uuid,integer,text,text,text,timestamptz,boolean,boolean) to service_role;

create or replace function public.nezty_record_auth_failure(p_user_id uuid, p_expected_version integer)
returns void language sql security invoker set search_path = '' as $$
  update public.users
  set failed_logins = case when failed_logins >= 9 then 0 else failed_logins + 1 end,
      locked_until = case when failed_logins >= 9 then clock_timestamp() + interval '15 minutes' else null end
  where id = p_user_id and auth_version = p_expected_version
    and (locked_until is null or locked_until <= clock_timestamp());
$$;
revoke all on function public.nezty_record_auth_failure(uuid,integer) from public, anon, authenticated;
grant execute on function public.nezty_record_auth_failure(uuid,integer) to service_role;
commit;
