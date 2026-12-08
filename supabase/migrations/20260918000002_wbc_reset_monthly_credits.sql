-- Tops up every active entitlement whose credits_reset_at has passed back
-- up to its plan's monthly allotment (NOT additive — unused balance
-- doesn't roll over) and pushes credits_reset_at one month out. This is
-- what makes both monthly AND yearly plans refill monthly, anchored to
-- each subscriber's own purchase date instead of the calendar month.
-- Lapsed entitlements (status != 'active') are left alone.
-- NOTE: the credit amounts below must be kept in sync with
-- supabase/functions/_shared/products.ts (PRODUCT_MONTHLY_CREDITS).
create or replace function wbc_reset_monthly_credits()
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  update wbc_entitlements
    set credits_remaining = case product_id
          when 'wbc_plus_monthly' then 40
          when 'wbc_plus_yearly' then 40
          when 'wbc_pro_monthly' then 120
          when 'wbc_pro_yearly' then 120
          else 0
        end,
        credits_reset_at = credits_reset_at + interval '1 month'
    where status = 'active'
      and credits_reset_at <= now();
end;
$$;

revoke all on function wbc_reset_monthly_credits() from public, anon, authenticated;

select cron.schedule(
  'wbc-reset-monthly-credits',
  '0 3 * * *', -- daily at 03:00 UTC; the function itself only touches rows actually due
  $$ select wbc_reset_monthly_credits(); $$
);
