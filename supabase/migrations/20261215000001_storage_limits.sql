-- Limit what can be uploaded to file storage.
-- The app always shrinks photos and sends them as JPEG (the biggest so far is
-- about 0.6 MB), so anything else - other file types, or files over 5 MB - is
-- refused by the storage server. This stops anyone filling their folder with
-- huge or unrelated files that would cost storage.

update storage.buckets
   set file_size_limit = 5 * 1024 * 1024,
       allowed_mime_types = array['image/jpeg']
 where id in ('avatars', 'driver-documents');
