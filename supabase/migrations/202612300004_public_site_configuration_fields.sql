-- Expose the approved public support/contact fields saved by the Admin Dashboard.
-- No credentials, payment provider details or private records are exposed.

begin;

create or replace function public.crystal_get_public_site_configuration()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'platform_settings',
    coalesce((
      select jsonb_build_object(
        'contactEmail',c.config_value->'contactEmail',
        'supportEmail',c.config_value->'supportEmail',
        'contactPhone',c.config_value->'contactPhone',
        'supportPhone',c.config_value->'supportPhone',
        'headquarters',c.config_value->'headquarters',
        'physicalAddress',c.config_value->'physicalAddress',
        'defaultCurrency','"KES"'::jsonb,
        'footerTagline',c.config_value->'footerTagline'
      )
      from public.crystal_site_configuration c
      where c.config_key='platform_settings'
    ),'{}'::jsonb),
    'website_content',
    coalesce((
      select jsonb_build_object(
        'homeEyebrow',c.config_value->'homeEyebrow',
        'homeDescription',c.config_value->'homeDescription',
        'aboutIntro',c.config_value->'aboutIntro',
        'opportunitiesIntro',c.config_value->'opportunitiesIntro'
      )
      from public.crystal_site_configuration c
      where c.config_key='website_content'
    ),'{}'::jsonb)
  );
$$;

commit;
