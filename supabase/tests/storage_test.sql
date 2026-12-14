-- KAB — file storage security tests (pgTAP). Run with: supabase test db
-- Profile photos: you can only upload into your own folder; everyone signed in can see them.
-- Driver documents: only the owner (and admins) can see them.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(9);

-- Carol = rider, Dan = driver (ids chosen not to clash with other test files)
insert into auth.users (id, phone) values
  ('00000000-0000-0000-0000-0000000000c1', '+250780000101'),
  ('00000000-0000-0000-0000-0000000000d1', '+250780000102');

-- Carol ------------------------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000c1","role":"authenticated"}', true);
set local role authenticated;

select lives_ok(
  $$ insert into storage.objects (bucket_id, name)
     values ('avatars', '00000000-0000-0000-0000-0000000000c1/photo.jpg') $$,
  'a user can upload a photo into their own avatar folder');

select throws_ok(
  $$ insert into storage.objects (bucket_id, name)
     values ('avatars', '00000000-0000-0000-0000-0000000000d1/photo.jpg') $$,
  '42501', null, 'a user cannot upload into someone else''s avatar folder');

select throws_ok(
  $$ insert into storage.objects (bucket_id, name)
     values ('avatars', 'photo.jpg') $$,
  '42501', null, 'a user cannot upload a photo outside any folder');
reset role;

-- Dan --------------------------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000d1","role":"authenticated"}', true);
set local role authenticated;

select is((select count(*)::int from storage.objects
           where bucket_id = 'avatars' and name = '00000000-0000-0000-0000-0000000000c1/photo.jpg'),
          1, 'signed-in users can see other people''s profile photos');

update storage.objects set metadata = '{"hacked": true}'
 where bucket_id = 'avatars' and name = '00000000-0000-0000-0000-0000000000c1/photo.jpg';
select lives_ok(
  $$ insert into storage.objects (bucket_id, name)
     values ('driver-documents', '00000000-0000-0000-0000-0000000000d1/licence.jpg') $$,
  'a driver can upload their own documents');
reset role;

select is((select metadata from storage.objects
           where bucket_id = 'avatars' and name = '00000000-0000-0000-0000-0000000000c1/photo.jpg'),
          null, 'a user cannot change someone else''s photo');

-- Carol again ------------------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000c1","role":"authenticated"}', true);
set local role authenticated;

select is((select count(*)::int from storage.objects where bucket_id = 'driver-documents'),
          0, 'a user cannot see someone else''s driver documents');

select throws_ok(
  $$ insert into storage.objects (bucket_id, name)
     values ('driver-documents', '00000000-0000-0000-0000-0000000000d1/fake.jpg') $$,
  '42501', null, 'a user cannot put files into someone else''s driver documents');
reset role;

-- Not signed in ----------------------------------------------------------------
set local role anon;
select is((select count(*)::int from storage.objects where bucket_id = 'avatars'),
          0, 'a visitor who is not signed in cannot see profile photos');
reset role;

select * from finish();
rollback;
