-- Migration: Online Level Update System for The Tiger, Kid, and Elephant
-- PostgreSQL 17 + Supabase Auth + Storage + Row-Level Security (RLS)

-- 1. Non-exposed private schema for internal authorization helpers
create schema if not exists private;
revoke all on schema private from public, anon;
grant usage on schema private to authenticated;

-- 2. Admin allowlist linked to Supabase Auth users
create table if not exists public.admin_profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  email text not null unique,
  role text not null default 'admin' check (role in ('admin', 'editor')),
  created_at timestamptz not null default now()
);

-- Security-definer helper kept in non-exposed `private` schema with pinned search_path
create or replace function private.is_admin()
returns boolean
language sql
security definer
stable
set search_path = ''
as $$
  select exists (
    select 1
    from public.admin_profiles
    where user_id = (select auth.uid())
  );
$$;

revoke execute on function private.is_admin() from public, anon;
grant execute on function private.is_admin() to authenticated;

-- 3. Master level catalog (supports level_01..level_999)
create table if not exists public.levels (
  level_id text primary key check (level_id ~ '^level_[0-9]{2,3}$'),
  sort_order int not null unique check (sort_order > 0),
  title_en text not null,
  title_km text not null,
  status text not null default 'draft'
    check (status in ('draft', 'published', 'unpublished', 'archived')),
  latest_version int not null default 0 check (latest_version >= 0),
  published_version int check (published_version is null or published_version > 0),
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users(id) on delete set null
);

create index if not exists levels_status_sort_idx
  on public.levels (status, sort_order);
create index if not exists levels_updated_by_idx
  on public.levels (updated_by);

-- 4. Immutable version history and saved drafts
create table if not exists public.level_versions (
  id uuid primary key default gen_random_uuid(),
  level_id text not null references public.levels(level_id) on delete cascade,
  version int not null check (version > 0),
  lifecycle_state text not null default 'draft'
    check (lifecycle_state in ('draft', 'published', 'unpublished', 'archived')),
  package_json jsonb not null,
  sha256_checksum text not null check (sha256_checksum ~ '^[0-9a-f]{64}$'),
  storage_path text,
  release_notes text not null default '',
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  published_at timestamptz,
  unique (level_id, version)
);

create index if not exists level_versions_lookup_idx
  on public.level_versions (level_id, lifecycle_state, version desc);
create index if not exists level_versions_created_by_idx
  on public.level_versions (created_by);

-- 5. Audit log of all draft, publish, unpublish, archive, and rollback events
create table if not exists public.publish_audit_log (
  id uuid primary key default gen_random_uuid(),
  level_id text not null references public.levels(level_id) on delete cascade,
  version int,
  action text not null
    check (action in ('save_draft', 'publish', 'unpublish', 'archive', 'rollback')),
  notes text not null default '',
  actor_id uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now()
);

create index if not exists publish_audit_log_level_idx
  on public.publish_audit_log (level_id, created_at desc);
create index if not exists publish_audit_log_actor_idx
  on public.publish_audit_log (actor_id);

-- 6. Lightweight public manifest view (security_invoker = true so RLS always applies!)
create or replace view public.published_levels_manifest
with (security_invoker = true)
as
select
  l.level_id,
  l.sort_order,
  l.title_en,
  l.title_km,
  v.version,
  v.sha256_checksum,
  v.storage_path,
  v.release_notes,
  v.published_at,
  coalesce(v.package_json -> 'metadata' ->> 'difficulty', 'easy') as difficulty,
  jsonb_array_length(coalesce(v.package_json -> 'gateAssignments', '[]'::jsonb)) as gate_count
from public.levels l
join public.level_versions v
  on v.level_id = l.level_id
 and v.version = l.published_version
where l.status = 'published'
  and v.lifecycle_state = 'published'
order by l.sort_order asc;

-- 7. Explicit Data API privilege grants (paired with strict RLS below)
grant usage on schema public to anon, authenticated;
grant select on public.levels, public.level_versions, public.published_levels_manifest to anon, authenticated;
grant select on public.admin_profiles, public.publish_audit_log to authenticated;
grant insert, update, delete on public.levels, public.level_versions to authenticated;
grant insert on public.publish_audit_log to authenticated;

-- 8. Row-Level Security (RLS) on every table in public
alter table public.admin_profiles enable row level security;
alter table public.levels enable row level security;
alter table public.level_versions enable row level security;
alter table public.publish_audit_log enable row level security;

-- admin_profiles policies
create policy "admin_profiles_select_self_or_admin"
  on public.admin_profiles
  for select
  to authenticated
  using ((select auth.uid()) = user_id or (select private.is_admin()));

-- levels policies (single SELECT policy per role avoids multiple_permissive_policies)
create policy "levels_anon_read_published"
  on public.levels
  for select
  to anon
  using (status = 'published');

create policy "levels_authenticated_select"
  on public.levels
  for select
  to authenticated
  using (status = 'published' or (select private.is_admin()));

create policy "levels_admin_insert"
  on public.levels
  for insert
  to authenticated
  with check ((select private.is_admin()));

create policy "levels_admin_update"
  on public.levels
  for update
  to authenticated
  using ((select private.is_admin()))
  with check ((select private.is_admin()));

create policy "levels_admin_delete"
  on public.levels
  for delete
  to authenticated
  using ((select private.is_admin()));

-- level_versions policies (single SELECT policy per role)
create policy "level_versions_anon_read_active_published"
  on public.level_versions
  for select
  to anon
  using (
    lifecycle_state = 'published'
    and exists (
      select 1
      from public.levels l
      where l.level_id = level_versions.level_id
        and l.status = 'published'
        and l.published_version = level_versions.version
    )
  );

create policy "level_versions_authenticated_select"
  on public.level_versions
  for select
  to authenticated
  using (
    (select private.is_admin())
    or (
      lifecycle_state = 'published'
      and exists (
        select 1
        from public.levels l
        where l.level_id = level_versions.level_id
          and l.status = 'published'
          and l.published_version = level_versions.version
      )
    )
  );

create policy "level_versions_admin_insert"
  on public.level_versions
  for insert
  to authenticated
  with check ((select private.is_admin()));

create policy "level_versions_admin_update"
  on public.level_versions
  for update
  to authenticated
  using ((select private.is_admin()))
  with check ((select private.is_admin()));

create policy "level_versions_admin_delete"
  on public.level_versions
  for delete
  to authenticated
  using ((select private.is_admin()));

-- publish_audit_log policies
create policy "publish_audit_log_admin_select"
  on public.publish_audit_log
  for select
  to authenticated
  using ((select private.is_admin()));

create policy "publish_audit_log_admin_insert"
  on public.publish_audit_log
  for insert
  to authenticated
  with check ((select private.is_admin()));

-- 9. Atomic Admin RPC functions (SECURITY INVOKER — RLS remains active!)
create or replace function public.save_level_draft(
  p_level_id text,
  p_sort_order int,
  p_title_en text,
  p_title_km text,
  p_version int,
  p_package_json jsonb,
  p_sha256 text,
  p_release_notes text default ''
)
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_actor uuid := (select auth.uid());
begin
  if not (select private.is_admin()) then
    raise exception 'Unauthorized: administrator privileges required.';
  end if;

  insert into public.levels (
    level_id, sort_order, title_en, title_km, status, latest_version, updated_at, updated_by
  )
  values (
    p_level_id, p_sort_order, p_title_en, p_title_km, 'draft', p_version, now(), v_actor
  )
  on conflict (level_id) do update
    set sort_order = excluded.sort_order,
        title_en = excluded.title_en,
        title_km = excluded.title_km,
        latest_version = greatest(public.levels.latest_version, excluded.latest_version),
        updated_at = now(),
        updated_by = v_actor;

  insert into public.level_versions (
    level_id, version, lifecycle_state, package_json, sha256_checksum, release_notes, created_by
  )
  values (
    p_level_id, p_version, 'draft', p_package_json, p_sha256, coalesce(p_release_notes, ''), v_actor
  )
  on conflict (level_id, version) do update
    set package_json = excluded.package_json,
        sha256_checksum = excluded.sha256_checksum,
        release_notes = excluded.release_notes,
        created_by = v_actor
    where public.level_versions.lifecycle_state = 'draft';

  if not found then
    raise exception 'Version % of % is already published or archived; allocate a newer version.',
      p_version, p_level_id;
  end if;

  insert into public.publish_audit_log (level_id, version, action, notes, actor_id)
  values (p_level_id, p_version, 'save_draft', coalesce(p_release_notes, ''), v_actor);

  return jsonb_build_object(
    'level_id', p_level_id,
    'version', p_version,
    'status', 'draft'
  );
end;
$$;

create or replace function public.publish_level_package(
  p_level_id text,
  p_sort_order int,
  p_title_en text,
  p_title_km text,
  p_version int,
  p_package_json jsonb,
  p_sha256 text,
  p_storage_path text default null,
  p_release_notes text default ''
)
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_actor uuid := (select auth.uid());
  v_now timestamptz := now();
begin
  if not (select private.is_admin()) then
    raise exception 'Unauthorized: administrator privileges required.';
  end if;

  if (p_package_json ->> 'status') <> 'published' then
    raise exception 'Package JSON status must be "published" before publishing.';
  end if;

  if (p_package_json ->> 'levelId') <> p_level_id then
    raise exception 'Package levelId mismatch.';
  end if;

  if (p_package_json ->> 'version')::int <> p_version then
    raise exception 'Package version (%) does not match target version (%).',
      (p_package_json ->> 'version'), p_version;
  end if;

  -- Archive any prior published snapshot for clean rollback history
  update public.level_versions
     set lifecycle_state = 'archived'
   where level_id = p_level_id
     and lifecycle_state = 'published'
     and version <> p_version;

  insert into public.levels (
    level_id, sort_order, title_en, title_km, status,
    latest_version, published_version, updated_at, updated_by
  )
  values (
    p_level_id, p_sort_order, p_title_en, p_title_km, 'published',
    p_version, p_version, v_now, v_actor
  )
  on conflict (level_id) do update
    set sort_order = excluded.sort_order,
        title_en = excluded.title_en,
        title_km = excluded.title_km,
        status = 'published',
        latest_version = greatest(public.levels.latest_version, p_version),
        published_version = p_version,
        updated_at = v_now,
        updated_by = v_actor;

  insert into public.level_versions (
    level_id, version, lifecycle_state, package_json, sha256_checksum,
    storage_path, release_notes, created_by, published_at
  )
  values (
    p_level_id, p_version, 'published', p_package_json, p_sha256,
    p_storage_path, coalesce(p_release_notes, ''), v_actor, v_now
  )
  on conflict (level_id, version) do update
    set lifecycle_state = 'published',
        package_json = excluded.package_json,
        sha256_checksum = excluded.sha256_checksum,
        storage_path = excluded.storage_path,
        release_notes = excluded.release_notes,
        published_at = v_now;

  insert into public.publish_audit_log (level_id, version, action, notes, actor_id)
  values (p_level_id, p_version, 'publish', coalesce(p_release_notes, ''), v_actor);

  return jsonb_build_object(
    'level_id', p_level_id,
    'published_version', p_version,
    'sha256', p_sha256,
    'published_at', v_now
  );
end;
$$;

create or replace function public.set_level_publication_status(
  p_level_id text,
  p_status text,
  p_notes text default ''
)
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_actor uuid := (select auth.uid());
begin
  if not (select private.is_admin()) then
    raise exception 'Unauthorized: administrator privileges required.';
  end if;

  if p_status not in ('unpublished', 'archived', 'published') then
    raise exception 'Unsupported status transition: %', p_status;
  end if;

  update public.levels
     set status = p_status,
         updated_at = now(),
         updated_by = v_actor
   where level_id = p_level_id;

  if not found then
    raise exception 'Unknown level_id: %', p_level_id;
  end if;

  insert into public.publish_audit_log (
    level_id,
    version,
    action,
    notes,
    actor_id
  )
  values (
    p_level_id,
    null,
    case p_status
      when 'unpublished' then 'unpublish'
      when 'archived' then 'archive'
      else 'publish'
    end,
    coalesce(p_notes, ''),
    v_actor
  );

  return jsonb_build_object('level_id', p_level_id, 'status', p_status);
end;
$$;

revoke execute on function public.save_level_draft(text, int, text, text, int, jsonb, text, text) from public, anon;
grant execute on function public.save_level_draft(text, int, text, text, int, jsonb, text, text) to authenticated;

revoke execute on function public.publish_level_package(text, int, text, text, int, jsonb, text, text, text) from public, anon;
grant execute on function public.publish_level_package(text, int, text, text, int, jsonb, text, text, text) to authenticated;

revoke execute on function public.set_level_publication_status(text, text, text) from public, anon;
grant execute on function public.set_level_publication_status(text, text, text) to authenticated;

-- 10. Storage Bucket `published-levels` + RLS Policies (SELECT + INSERT + UPDATE + DELETE)
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'published-levels',
  'published-levels',
  true,
  2097152,
  array['application/json', 'image/png', 'image/webp', 'image/jpeg']
)
on conflict (id) do update
  set public = excluded.public,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

create policy "published_levels_storage_public_read"
  on storage.objects
  for select
  to anon, authenticated
  using (bucket_id = 'published-levels');

create policy "published_levels_storage_admin_insert"
  on storage.objects
  for insert
  to authenticated
  with check (bucket_id = 'published-levels' and (select private.is_admin()));

create policy "published_levels_storage_admin_update"
  on storage.objects
  for update
  to authenticated
  using (bucket_id = 'published-levels' and (select private.is_admin()))
  with check (bucket_id = 'published-levels' and (select private.is_admin()));

create policy "published_levels_storage_admin_delete"
  on storage.objects
  for delete
  to authenticated
  using (bucket_id = 'published-levels' and (select private.is_admin()));
