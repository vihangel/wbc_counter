-- wbc_counter: credit/subscription schema.
-- Tables are prefixed `wbc_` to avoid colliding with anything already in
-- this shared project. Nothing here touches existing tables.

-- One row per Supabase Auth user (anonymous or not). Holds the one-time
-- free-trial balance and a pointer to the active entitlement, if any.
create table if not exists wbc_user_credits (
  user_id uuid primary key references auth.users (id) on delete cascade,
  free_credits_remaining int not null default 3,
  entitlement_id text,
  created_at timestamptz not null default now()
);

-- Subscription entitlement, keyed by store transaction id (not by user)
-- so "restore purchases" reattaches the same credit balance after a
-- reinstall / device change. See supabase/functions/_shared/entitlements.ts.
create table if not exists wbc_entitlements (
  id text primary key, -- e.g. `ios_<originalTransactionId>` / `android_<purchaseToken>`
  status text not null check (status in ('active', 'expired', 'canceled')),
  product_id text not null,
  expires_at timestamptz not null,
  credits_remaining int not null default 0,
  credits_reset_at timestamptz not null,
  last_validated_at timestamptz not null default now()
);

-- wbc_user_credits references wbc_entitlements, so it must be created
-- after it — recreate the FK now that both tables exist (Postgres doesn't
-- support forward references across two `create table if not exists`).
alter table wbc_user_credits
  drop constraint if exists wbc_user_credits_entitlement_id_fkey;
alter table wbc_user_credits
  add constraint wbc_user_credits_entitlement_id_fkey
  foreign key (entitlement_id) references wbc_entitlements (id);

create index if not exists wbc_entitlements_reset_due_idx
  on wbc_entitlements (credits_reset_at)
  where status = 'active';

alter table wbc_user_credits enable row level security;
alter table wbc_entitlements enable row level security;

-- Client reads only its own row; every write happens through Edge
-- Functions using the service role key (which bypasses RLS), never
-- directly from the app.
drop policy if exists wbc_user_credits_select_own on wbc_user_credits;
create policy wbc_user_credits_select_own on wbc_user_credits
  for select using (auth.uid() = user_id);

drop policy if exists wbc_entitlements_select_own on wbc_entitlements;
create policy wbc_entitlements_select_own on wbc_entitlements
  for select using (
    id in (
      select entitlement_id from wbc_user_credits
      where user_id = auth.uid()
    )
  );
