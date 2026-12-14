-- KAB — upload limits (pgTAP). Run with: supabase test db
-- The storage server refuses files over the bucket's size limit or of another type.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(4);

select is((select file_size_limit from storage.buckets where id = 'avatars'),
          5242880::bigint, 'profile photos are limited to 5 MB');
select is((select allowed_mime_types from storage.buckets where id = 'avatars'),
          array['image/jpeg'], 'profile photos must be JPEG');
select is((select file_size_limit from storage.buckets where id = 'driver-documents'),
          5242880::bigint, 'driver documents are limited to 5 MB');
select is((select allowed_mime_types from storage.buckets where id = 'driver-documents'),
          array['image/jpeg'], 'driver documents must be JPEG');

select * from finish();
rollback;
