create schema if not exists private;

-- Validate the path and check access for the signed-in user.
create function private.can_access_photo_object(object_name text, write_access boolean)
returns boolean
language plpgsql
stable
security invoker
set search_path = ''
as $$
declare
  requester_id uuid := auth.uid();
  uuid_pattern constant text := '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}';
  path_parts text[];
begin
  -- Reject requests for signed upload URLs.
  if requester_id is null or storage.allow_only_operation('object.sign_upload_url') then
    return false;
  end if;

  path_parts := regexp_match(object_name,
    '^(' || uuid_pattern || ')/(cover[.]jpg|(?:tasks|defects)/' || uuid_pattern || '[.]jpg)$'
  );
  if path_parts is null then
    return false;
  end if;

  return exists (
    select 1
    from public.project as project
    join public.profile as viewer on viewer.id = requester_id
    where project.id = path_parts[1]::uuid
      and viewer.company_id = project.company_id
      and case viewer.role
        when 'director' then true
        when 'engineer' then
          (not write_access or path_parts[2] <> 'cover.jpg')
          and exists (
            select 1
            from public.project_member as member
            where member.project_id = project.id and member.profile_id = viewer.id
          )
        else false
      end
  );
end;
$$;

revoke execute on function private.can_access_photo_object(text, boolean) from public;
grant usage on schema private to authenticated;
grant execute on function private.can_access_photo_object(text, boolean) to authenticated;

create policy photos_select on storage.objects
for select to authenticated
using (bucket_id = 'photos' and private.can_access_photo_object(name, false));

create policy photos_insert on storage.objects
for insert to authenticated
with check (bucket_id = 'photos' and private.can_access_photo_object(name, true));

-- Allow content replacement only at the existing path.
create policy photos_update on storage.objects
for update to authenticated
using (
  bucket_id = 'photos'
  and storage.allow_any_operation(array['object.upload_update', 'object.upload'])
  and private.can_access_photo_object(name, true)
)
with check (
  bucket_id = 'photos'
  and storage.allow_any_operation(array['object.upload_update', 'object.upload'])
  and private.can_access_photo_object(name, true)
);

create policy photos_delete on storage.objects
for delete to authenticated
using (bucket_id = 'photos' and private.can_access_photo_object(name, true));
