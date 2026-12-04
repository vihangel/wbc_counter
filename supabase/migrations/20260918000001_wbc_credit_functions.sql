-- Atomic credit check/spend as Postgres functions (SECURITY DEFINER, only
-- callable by the service role from Edge Functions — never exposed to the
-- client directly) so a single statement does the check-and-decrement
-- instead of a race-prone read-then-write from application code.

create or replace function wbc_ensure_user(p_user_id uuid)
returns void
language sql
security definer
set search_path = public
as $$
  insert into wbc_user_credits (user_id) values (p_user_id)
  on conflict (user_id) do nothing;
$$;

create or replace function wbc_has_credit(p_user_id uuid, p_cost int)
returns boolean
language plpgsql
security definer
set search_path = public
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
      from wbc_entitlements where id = v_entitlement_id;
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
set search_path = public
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
