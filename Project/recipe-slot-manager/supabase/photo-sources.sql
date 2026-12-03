-- Recipe Slot Manager: the account's photo folder list, grants and RLS
-- policies. Run once, after photo-log.sql.
-- Dropping a folder deletes its row, so delete is granted (own rows only).
-- Photo files, Mac bookmarks and Android permissions are never stored.

create table if not exists public.photo_sources (
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  id text not null check (char_length(id) between 1 and 600),
  body jsonb not null check (octet_length(body::text) <= 16384),
  updated_at timestamptz not null,
  primary key (user_id, id)
);

comment on table public.photo_sources is 'Photo folders of the account: Google Drive folders and folders on each device.';
comment on column public.photo_sources.id is 'drive:<path in My Drive, lower case> or dev:<device id>:<source id>.';
comment on column public.photo_sources.body is 'The app''s AccountSource JSON (name, device, path with home as ~, Drive path and folder id, photo count, last indexed).';
comment on column public.photo_sources.updated_at is 'When the row was last uploaded.';

revoke all on public.photo_sources from anon, authenticated;
grant select, insert, update, delete on public.photo_sources to authenticated;

alter table public.photo_sources enable row level security;

create policy "photo_sources: select own" on public.photo_sources
  for select to authenticated
  using ((select auth.uid()) = user_id);
create policy "photo_sources: insert own" on public.photo_sources
  for insert to authenticated
  with check ((select auth.uid()) = user_id);
create policy "photo_sources: update own" on public.photo_sources
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
create policy "photo_sources: delete own" on public.photo_sources
  for delete to authenticated
  using ((select auth.uid()) = user_id);
