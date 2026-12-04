alter table public.wbc_user_credits
  add column bonus_credits_remaining int not null default 0
    check (bonus_credits_remaining >= 0),
  add column rewarded_day date,
  add column rewarded_count int not null default 0
    check (rewarded_count between 0 and 2);

create table public.wbc_reward_attempts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.wbc_user_credits(user_id) on delete cascade,
  ad_unit text not null,
  created_at timestamptz not null default now(),
  transaction_id text unique,
  rewarded boolean not null default false
);
create index wbc_reward_attempts_user_created_idx
  on public.wbc_reward_attempts (user_id, created_at);
create index wbc_reward_attempts_created_idx
  on public.wbc_reward_attempts (created_at);
alter table public.wbc_reward_attempts enable row level security;
revoke all on public.wbc_reward_attempts from public, anon, authenticated;
grant select, insert, update, delete on public.wbc_reward_attempts to service_role;

create function public.wbc_begin_reward(p_user_id uuid, p_ad_unit text)
returns uuid
language plpgsql
set search_path = ''
as $$
declare
  v_id uuid;
begin
  perform public.wbc_ensure_user(p_user_id);
  perform 1 from public.wbc_user_credits
    where user_id = p_user_id for update;
  if exists (
    select 1 from public.wbc_user_credits
    where user_id = p_user_id
      and rewarded_day = (now() at time zone 'UTC')::date
      and rewarded_count >= 2
  ) or (
    select count(*) from public.wbc_reward_attempts
    where user_id = p_user_id and created_at > now() - interval '1 hour'
  ) >= 10 then
    return null;
  end if;
  insert into public.wbc_reward_attempts (user_id, ad_unit)
    values (p_user_id, p_ad_unit) returning id into v_id;
  return v_id;
end;
$$;

create function public.wbc_grant_ad_reward(
  p_attempt_id uuid, p_ad_unit text, p_transaction_id text
)
returns boolean
language plpgsql
set search_path = ''
as $$
declare
  v_user uuid;
  v_day date := (now() at time zone 'UTC')::date;
begin
  update public.wbc_reward_attempts
    set transaction_id = p_transaction_id
    where id = p_attempt_id and ad_unit = p_ad_unit and transaction_id is null
      and created_at > now() - interval '1 day'
    returning user_id into v_user;
  if not found then return false; end if;

  update public.wbc_user_credits
    set bonus_credits_remaining = bonus_credits_remaining + 1,
        rewarded_count = case when rewarded_day = v_day then rewarded_count + 1 else 1 end,
        rewarded_day = v_day
    where user_id = v_user
      and (rewarded_day is distinct from v_day or rewarded_count < 2);
  if not found then return false; end if;
  update public.wbc_reward_attempts set rewarded = true where id = p_attempt_id;
  return true;
exception when unique_violation then
  return false;
end;
$$;

revoke all on function public.wbc_begin_reward(uuid, text) from public, anon, authenticated;
revoke all on function public.wbc_grant_ad_reward(uuid, text, text) from public, anon, authenticated;
grant execute on function public.wbc_begin_reward(uuid, text) to service_role;
grant execute on function public.wbc_grant_ad_reward(uuid, text, text) to service_role;

select cron.schedule('wbc-reward-attempt-cleanup', '27 4 * * *',
  $$delete from public.wbc_reward_attempts where created_at < now() - interval '7 days'$$);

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
  if p_cost <= 0 then return false; end if;

  select entitlement_id, free_credits_remaining + bonus_credits_remaining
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
  if p_cost <= 0 then return false; end if;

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
  if v_updated > 0 then
    return true;
  end if;

  update public.wbc_user_credits
    set bonus_credits_remaining = bonus_credits_remaining - greatest(p_cost - free_credits_remaining, 0),
        free_credits_remaining = greatest(free_credits_remaining - p_cost, 0)
    where user_id = p_user_id
      and free_credits_remaining + bonus_credits_remaining >= p_cost;
  return found;
end;
$$;
