-- REMOVE TEST DATA BEFORE GOING LIVE (version 2)
-- Test-mode payments are saved in the same database as real ones, so until they are removed they
-- count toward "verified revenue" and "paid students" in your admin. Run this ONCE, before your
-- first real payment.
--
-- HOW TO RUN: run each step on its own. Paste ONE step into a new query tab (or highlight it and
-- click Run), so the editor does not run the other steps with it.

-- ===========================================================================
-- STEP 1: look at what exists. Decide which registrations are tests.
-- ===========================================================================
select r.registration_reference, r.full_name, r.email, r.payment_status, r.registration_status,
       r.registered_at, c.title as cohort
from public.cohort_registrations r
join public.cohorts c on c.id = r.cohort_id
order by r.registered_at;


-- ===========================================================================
-- STEP 2: delete ONLY the test registrations you list.
-- Replace the two example references below with the CPT-XXXXXXXX values from step 1.
-- Add more as 'CPT-XXXXXXXX' separated by commas. Leave out any you are unsure about.
-- This is one all-or-nothing block: if anything looks wrong it stops and deletes nothing.
-- ===========================================================================
do $$
declare
  refs text[] := array[
    'CPT-REPLACE-1',
    'CPT-REPLACE-2'
  ];
  n_found integer;
begin
  if exists (select 1 from unnest(refs) r where r like 'CPT-REPLACE%') then
    raise exception 'Replace the example references with real ones from step 1. Nothing was deleted.';
  end if;

  select count(*) into n_found
  from public.cohort_registrations where registration_reference = any (refs);

  if n_found = 0 then
    raise exception 'None of the references you listed exist. Nothing was deleted.';
  end if;

  -- The leads created from these registrations (their notes and contact logs go with them).
  delete from public.course_applications
  where id in (
    select application_id from public.cohort_registrations
    where registration_reference = any (refs) and application_id is not null
  );

  -- Payment attempts must go before the registrations they belong to.
  delete from public.paystack_payments
  where registration_id in (
    select id from public.cohort_registrations where registration_reference = any (refs)
  );

  -- Verified payments and queued emails are removed with the registration.
  delete from public.cohort_registrations where registration_reference = any (refs);

  raise notice 'Deleted % test registration(s).', n_found;
end $$;


-- ===========================================================================
-- STEP 3: confirm the totals are clean.
-- ===========================================================================
select coalesce(sum(amount), 0) as verified_revenue_now
from public.cohort_payments where verification_status = 'verified';

select count(*) as registrations_left from public.cohort_registrations;
select count(*) as payment_attempts_left from public.paystack_payments;
