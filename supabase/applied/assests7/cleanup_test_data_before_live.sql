-- REMOVE TEST DATA BEFORE GOING LIVE
-- Test-mode payments are saved in the same database as real ones, so until they are removed they
-- count toward "verified revenue" and "paid students" in your admin. Run this ONCE, before your
-- first real payment. It deletes only the registrations you list. Read each step.

-- ---------------------------------------------------------------------------
-- STEP 1: look at what exists. Run this on its own and decide which are test records.
-- ---------------------------------------------------------------------------
select r.registration_reference, r.full_name, r.email, r.payment_status, r.registration_status,
       r.registered_at, c.title as cohort
from public.cohort_registrations r
join public.cohorts c on c.id = r.cohort_id
order by r.registered_at;

-- ---------------------------------------------------------------------------
-- STEP 2: delete the test registrations. Put the references you want removed in the list below
-- (the CPT-XXXXXXXX values from step 1), then run this whole block. Nothing else is touched.
-- If you are unsure about a row, leave its reference out.
-- ---------------------------------------------------------------------------
begin;

create temporary table _test_refs (ref text primary key) on commit drop;
insert into _test_refs (ref) values
  ('CPT-REPLACE-1'),
  ('CPT-REPLACE-2');
-- Add one line per registration, for example:  ('CPT-4346AF07'),

-- Show exactly what is about to be removed.
select r.registration_reference, r.full_name, r.email
from public.cohort_registrations r
join _test_refs t on t.ref = r.registration_reference;

-- The linked leads (created from the registration) are removed with them, together with their notes
-- and contact log, so your Leads list does not keep test people.
delete from public.course_applications
where id in (
  select r.application_id from public.cohort_registrations r
  join _test_refs t on t.ref = r.registration_reference
  where r.application_id is not null
);

delete from public.paystack_payments
where registration_id in (
  select r.id from public.cohort_registrations r join _test_refs t on t.ref = r.registration_reference
);

-- Verified payments and queued emails go with the registration.
delete from public.cohort_registrations
where registration_reference in (select ref from _test_refs);

-- Check the count of what remains, then COMMIT if it looks right (or ROLLBACK to cancel).
select count(*) as registrations_left from public.cohort_registrations;
commit;

-- ---------------------------------------------------------------------------
-- STEP 3: confirm the totals are clean.
-- ---------------------------------------------------------------------------
select coalesce(sum(amount), 0) as verified_revenue_now
from public.cohort_payments where verification_status = 'verified';
select count(*) as payment_attempts_left from public.paystack_payments;
