-- Production-only compatibility bridge for the existing November 2026
-- allocation table. The live project was manually bootstrapped from a later
-- legacy schema and has no recorded migration history. Add only missing
-- compatibility columns required by the checked migration chain.
--
-- Existing allocation amounts, project names, statuses, terms and ledger rows
-- are preserved. opportunity_id intentionally remains NULL for legacy rows
-- whose historical project label cannot be mapped with certainty.

ALTER TABLE public.investment_allocations
  ADD COLUMN IF NOT EXISTS opportunity_id uuid
    REFERENCES public.investment_opportunities(id) ON DELETE RESTRICT,
  ADD COLUMN IF NOT EXISTS contribution_amount numeric(20,6),
  ADD COLUMN IF NOT EXISTS economic_interest numeric(20,8),
  ADD COLUMN IF NOT EXISTS approved_by uuid
    REFERENCES auth.users(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS terms_version text,
  ADD COLUMN IF NOT EXISTS updated_at timestamptz NOT NULL DEFAULT now();

UPDATE public.investment_allocations
SET contribution_amount = COALESCE(contribution_amount, amount),
    terms_version = COALESCE(terms_version, terms_reference),
    updated_at = COALESCE(updated_at, created_at)
WHERE contribution_amount IS NULL
   OR terms_version IS NULL
   OR updated_at IS NULL;

ALTER TABLE public.investment_allocations
  ALTER COLUMN contribution_amount SET NOT NULL;

DO $migration$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conrelid='public.investment_allocations'::regclass
      AND conname='investment_allocations_contribution_amount_positive'
  ) THEN
    ALTER TABLE public.investment_allocations
      ADD CONSTRAINT investment_allocations_contribution_amount_positive
      CHECK (contribution_amount > 0);
  END IF;
END;
$migration$;
