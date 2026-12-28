-- KAB — admins change fuel prices, the commission and the chat word list in the app.
--   1. setting_changes: a history of every change, written by triggers, so it can't be skipped.
--   2. change_setting(): the only way to change a setting from the app (range and conflict checks).
--   3. add_blocked_word(), remove_blocked_word().
-- Rides already posted keep their cost; a new commission percentage counts for trips that end later.

-- 1. The history ----------------------------------------------------------------------------
create table public.setting_changes (
  id         bigint generated always as identity primary key,
  item       text not null,          -- the settings column, or 'blocked_word'
  old_value  text,                   -- null: a word was added
  new_value  text,                   -- null: a word was removed
  changed_by uuid references public.profiles (id) on delete set null,  -- null: changed outside the app
  changed_at timestamptz not null default now()
);
create index setting_changes_by on public.setting_changes (changed_by);
alter table public.setting_changes enable row level security;
revoke all on public.setting_changes from anon, authenticated;
grant select on public.setting_changes to authenticated;
create policy setting_changes_admin_read on public.setting_changes for select to authenticated
  using (public.is_admin());

create function public.record_setting_changes() returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  insert into public.setting_changes (item, old_value, new_value, changed_by)
  select n.key, o.value, n.value, auth.uid()
    from jsonb_each_text(to_jsonb(new)) n
    join jsonb_each_text(to_jsonb(old)) o on o.key = n.key
   where n.key not in ('id', 'updated_at') and n.value is distinct from o.value;
  return null;
end;
$$;
create trigger settings_history after update on public.settings
  for each row execute function public.record_setting_changes();

create function public.record_word_changes() returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  insert into public.setting_changes (item, old_value, new_value, changed_by)
  values ('blocked_word',
          case when tg_op = 'DELETE' then old.word end,
          case when tg_op = 'INSERT' then new.word end,
          auth.uid());
  return null;
end;
$$;
create trigger blocked_words_history after insert or delete on public.blocked_words
  for each row execute function public.record_word_changes();

revoke execute on function public.record_setting_changes(), public.record_word_changes()
  from public, anon, authenticated;

-- 2. Changing a setting -----------------------------------------------------------------------
-- From now on the app can't write to the table directly, not even as an admin.
drop policy settings_admin on public.settings;
revoke insert, update, delete on public.settings from anon, authenticated;
do $$
declare cols text;
begin
  select string_agg(quote_ident(attname), ', ') into cols from pg_catalog.pg_attribute
   where attrelid = 'public.settings'::regclass and attnum > 0 and not attisdropped;
  execute format('revoke update (%s) on public.settings from anon, authenticated', cols);
end;
$$;

-- expected: the value the admin was looking at. If someone changed it meanwhile: KB006.
create function public.change_setting(item text, expected integer, new_value integer) returns void
language plpgsql security definer set search_path = ''
as $$
declare
  low integer;
  high integer;
  current_value integer;
begin
  if not public.is_admin() then
    raise exception 'Only admins can change settings' using errcode = 'insufficient_privilege';
  end if;
  select r.low, r.high into low, high
    from (values ('petrol_price_rwf', 500, 10000),
                 ('diesel_price_rwf', 500, 10000),
                 ('commission_pct', 0, 30),
                 ('commission_collect_at_rwf', 1000, 1000000)) r(name, low, high)
   where r.name = change_setting.item;
  if not found then
    raise exception 'This setting cannot be changed in the app' using errcode = 'check_violation';
  end if;
  if new_value is null or new_value not between low and high then
    raise exception 'The value must be between % and %', low, high using errcode = 'check_violation';
  end if;
  execute format('select %I from public.settings for update', item) into current_value;
  if current_value is distinct from expected then
    raise exception 'This setting was changed meanwhile' using errcode = 'KB006';
  end if;
  if current_value <> new_value then
    -- The API refuses an UPDATE without WHERE (safeupdate), even for this one-row table.
    execute format('update public.settings set %I = $1, updated_at = now() where id', item) using new_value;
  end if;
end;
$$;

-- 3. The word list -----------------------------------------------------------------------------
drop policy blocked_words_admin on public.blocked_words;
revoke insert, update, delete on public.blocked_words from anon, authenticated;
create policy blocked_words_admin_read on public.blocked_words for select to authenticated
  using (public.is_admin());

-- Returns false when the word was already there.
create function public.add_blocked_word(word text) returns boolean
language plpgsql security definer set search_path = ''
as $$
begin
  if not public.is_admin() then
    raise exception 'Only admins can change the word list' using errcode = 'insufficient_privilege';
  end if;
  insert into public.blocked_words (word)
    values (lower(replace(btrim(add_blocked_word.word), '’', '''')))
    on conflict do nothing;
  return found;
end;
$$;

create function public.remove_blocked_word(word text) returns void
language plpgsql security definer set search_path = ''
as $$
begin
  if not public.is_admin() then
    raise exception 'Only admins can change the word list' using errcode = 'insufficient_privilege';
  end if;
  delete from public.blocked_words w where w.word = remove_blocked_word.word;
end;
$$;

revoke execute on function public.change_setting(text, integer, integer), public.add_blocked_word(text),
  public.remove_blocked_word(text) from public, anon;
grant execute on function public.change_setting(text, integer, integer), public.add_blocked_word(text),
  public.remove_blocked_word(text) to authenticated;

comment on column public.settings.commission_pct is 'KAB''s share of what each boarded rider pays; counted when a trip ends.';
