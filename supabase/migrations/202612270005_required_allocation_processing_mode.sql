-- Keep the required automatic equal-allocation workflow enabled while all
-- payment and financial operations remain disabled pending legal clearance.
begin;
update public.crystal_transaction_processing_settings
set automatic_enabled=(category='allocations'),
    manual_enabled=true,
    updated_at=now();
commit;
