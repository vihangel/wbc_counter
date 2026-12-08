-- Free credits renew on first use in each UTC calendar month.
alter table public.wbc_user_credits
  add column free_credits_month date not null
  default (date_trunc('month', now() at time zone 'UTC')::date);

create or replace function wbc_ensure_user(p_user_id uuid)
returns void
language sql
security definer
set search_path = public, pg_temp
as $$
  insert into wbc_user_credits (user_id) values (p_user_id)
  on conflict (user_id) do update
  set free_credits_remaining = 3,
      free_credits_month = excluded.free_credits_month
  where wbc_user_credits.free_credits_month < excluded.free_credits_month;
$$;

create or replace function wbc_has_credit(p_user_id uuid, p_cost int)
returns boolean
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_entitlement_id text;
  v_ent_credits int;
  v_ent_status text;
  v_free_credits int;
begin
  select entitlement_id, free_credits_remaining
    into v_entitlement_id, v_free_credits
    from wbc_user_credits where user_id = p_user_id;

  if v_entitlement_id is not null then
    select status, credits_remaining into v_ent_status, v_ent_credits
      from wbc_entitlements where id = v_entitlement_id and expires_at > now();
    if v_ent_status = 'active' and v_ent_credits >= p_cost then
      return true;
    end if;
  end if;

  return coalesce(v_free_credits, 0) >= p_cost;
end;
$$;

-- Deducts p_cost, preferring the active entitlement's balance over the
-- free-trial balance. Returns true if it actually deducted, false if the
-- caller didn't have enough (fails closed — never goes negative).
create or replace function wbc_spend_credit(p_user_id uuid, p_cost int)
returns boolean
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_entitlement_id text;
  v_updated int;
begin
  select entitlement_id into v_entitlement_id
    from wbc_user_credits where user_id = p_user_id;

  if v_entitlement_id is not null then
    update wbc_entitlements
      set credits_remaining = credits_remaining - p_cost
      where id = v_entitlement_id
        and status = 'active'
        and expires_at > now()
        and credits_remaining >= p_cost;
    get diagnostics v_updated = row_count;
    if v_updated > 0 then
      return true;
    end if;
  end if;

  update wbc_user_credits
    set free_credits_remaining = free_credits_remaining - p_cost
    where user_id = p_user_id
      and free_credits_remaining >= p_cost;
  get diagnostics v_updated = row_count;
  return v_updated > 0;
end;
$$;

revoke all on function wbc_ensure_user(uuid) from public, anon, authenticated;
revoke all on function wbc_has_credit(uuid, int) from public, anon, authenticated;
revoke all on function wbc_spend_credit(uuid, int) from public, anon, authenticated;

grant execute on function public.wbc_ensure_user(uuid) to service_role;
grant execute on function public.wbc_has_credit(uuid, int) to service_role;
grant execute on function public.wbc_spend_credit(uuid, int) to service_role;

grant select on public.wbc_user_credits, public.wbc_entitlements to authenticated;
grant select, insert, update on public.wbc_user_credits, public.wbc_entitlements to service_role;

do $$
begin
  if not exists (
    select from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public'
      and tablename = 'wbc_user_credits'
  ) then
    alter publication supabase_realtime add table public.wbc_user_credits;
  end if;
  if not exists (
    select from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public'
      and tablename = 'wbc_entitlements'
  ) then
    alter publication supabase_realtime add table public.wbc_entitlements;
  end if;
end $$;
