-- Accurova BNI gallery hub schema.
--
-- Lives in its own `accurova_bni` schema inside the shared `thebooleanjulian`
-- Supabase project (one project, one schema per app). Run this in that
-- project's SQL editor (Database -> SQL Editor -> New query), then add
-- `accurova_bni` to Project Settings -> Data API -> Exposed schemas so
-- supabase-js in the browser can reach it. assets/supabase-client.js sets
-- `db.schema` to match.
--
-- Photos are NOT stored here or in Supabase Storage. Each gallery just
-- points at the Google Drive folder its deliverables already live in.
-- LuxSync (https://github.com/TheBooleanJulian/luxsync-v3) is the shared
-- Drive-reading, image-caching layer — assets/luxsync.js calls its public
-- API to list/render a gallery's photos. This table only holds the
-- metadata LuxSync has no concept of.
--
-- Safe to re-run.

create schema if not exists accurova_bni;

create table if not exists accurova_bni.galleries (
  id text primary key,
  name text not null,
  gallery_date date not null,
  status text not null default 'processing' check (status in ('online', 'processing', 'archived')),
  -- Nullable: a "processing" gallery may not have its Drive folder set up yet.
  drive_folder_id text,
  -- Optional manual pick for the hub card's cover photo. When unset, no
  -- cover is shown (unlike xymiku-site, this hub doesn't list the Drive
  -- folder client-side to find a fallback cover, to stay under LuxSync's
  -- rate limit on the public page).
  cover_drive_file_id text,
  -- Fallback link for galleries with no drive_folder_id yet (e.g. a preview
  -- gallery hosted elsewhere). Ignored once drive_folder_id is set — the
  -- card then always links to that folder's LuxSync gallery instead.
  external_url text,
  -- Vertical crop bias for the cover photo in its fixed-aspect card box.
  cover_position text not null default 'center' check (cover_position in ('top', 'center', 'bottom')),
  -- Manual image count for galleries with no drive_folder_id — there's no
  -- API to count those automatically. Leave unset to hide the count.
  image_count_override int,
  -- Cached LuxSync image count for Drive-folder galleries, refreshed only
  -- via admin.html's "Refresh" button (not live on every page view — see
  -- README for why). Null means "never refreshed yet".
  image_count_cache int,
  image_count_updated_at timestamptz,
  created_at timestamptz not null default now()
);

-- Data API roles need explicit grants on a non-public schema. Row-level
-- security below is what actually limits what each role can do.
grant usage on schema accurova_bni to anon, authenticated, service_role;
grant all on all tables in schema accurova_bni to anon, authenticated, service_role;
alter default privileges in schema accurova_bni grant all on tables to anon, authenticated, service_role;

-- Public archive: anyone can read. Writes only from a signed-in Supabase
-- Auth user whose email matches ADMIN_EMAIL below (admin.html) — never from
-- the anon key alone. Auth users are shared by every app in the project,
-- so this email check is what keeps other apps' accounts out.
alter table accurova_bni.galleries enable row level security;

drop policy if exists "public read galleries" on accurova_bni.galleries;
create policy "public read galleries" on accurova_bni.galleries for select using (true);

-- Replace ADMIN_EMAIL with the email of the account(s) that should be able
-- to use admin.html. Create that user in Supabase Auth -> Users -> Add user
-- (keep public sign-ups disabled for the whole project). To allow more than
-- one admin, change this to: auth.jwt() ->> 'email' = ANY(array['a@x.com', 'b@x.com'])
drop policy if exists "admin write galleries" on accurova_bni.galleries;
create policy "admin write galleries" on accurova_bni.galleries for all
  using (auth.jwt() ->> 'email' = 'ADMIN_EMAIL')
  with check (auth.jwt() ->> 'email' = 'ADMIN_EMAIL');
