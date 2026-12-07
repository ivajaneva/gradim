-- Photo paths in Storage
-- {project_id}/tasks/{photo_id}.jpg
-- {project_id}/defects/{photo_id}.jpg
-- {project_id}/cover.jpg

insert into storage.buckets (
  id,
  name,
  public,
  file_size_limit,
  allowed_mime_types
) values (
  'photos',
  'photos',
  false,
  5 * 1024 * 1024,
  array['image/jpeg']
);
