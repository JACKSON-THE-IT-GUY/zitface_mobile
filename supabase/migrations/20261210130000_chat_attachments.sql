begin;

alter table public.messages
  add column if not exists attachment_path text,
  add column if not exists attachment_name text,
  add column if not exists attachment_type text,
  add column if not exists attachment_size bigint,
  alter column body drop not null;

alter table public.messages
  drop constraint if exists messages_body_not_empty;

alter table public.messages
  add constraint messages_body_or_attachment
  check (
    nullif(trim(coalesce(body, '')), '') is not null
    or nullif(trim(coalesce(attachment_path, '')), '') is not null
  );

alter table public.messages
  add constraint messages_attachment_complete
  check (
    attachment_path is null
    or (
      attachment_name is not null
      and attachment_type is not null
      and attachment_size is not null
      and attachment_size between 1 and 52428800
    )
  );

insert into storage.buckets (
  id,
  name,
  public,
  file_size_limit
)
values (
  'message-media',
  'message-media',
  false,
  52428800
)
on conflict (id) do update
set public = excluded.public,
    file_size_limit = excluded.file_size_limit;

create policy "Conversation members can view message files"
  on storage.objects for select to authenticated
  using (
    bucket_id = 'message-media'
    and exists (
      select 1
      from public.messages message
      where message.attachment_path = name
        and public.is_conversation_member(message.conversation_id)
    )
  );

create policy "Users can upload their own message files"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'message-media'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

create policy "Users can delete their own message files"
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'message-media'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

grant select, insert (
  conversation_id,
  sender_id,
  body,
  attachment_path,
  attachment_name,
  attachment_type,
  attachment_size
) on public.messages to authenticated;

create or replace function public.process_account_retention()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  deleted_accounts integer := 0;
  deleted_stories integer := 0;
  request_record record;
  story_record record;
begin
  for story_record in
    select id, storage_path, audio_path
    from public.stories
    where expires_at <= now()
  loop
    delete from storage.objects
    where bucket_id = 'story-media'
      and name = story_record.storage_path;
    if story_record.audio_path is not null then
      delete from storage.objects
      where bucket_id = 'story-audio'
        and name = story_record.audio_path;
    end if;
    delete from public.stories where id = story_record.id;
    deleted_stories := deleted_stories + 1;
  end loop;

  for request_record in
    select user_id
    from private.account_deletion_requests
    where delete_after <= now()
  loop
    delete from storage.objects
    where name like request_record.user_id::text || '/%'
      and bucket_id in (
        'avatars',
        'post-media',
        'story-media',
        'story-audio',
        'market-media',
        'message-media'
      );
    delete from auth.users where id = request_record.user_id;
    deleted_accounts := deleted_accounts + 1;
  end loop;

  return jsonb_build_object(
    'deleted_accounts', deleted_accounts,
    'deleted_stories', deleted_stories
  );
end;
$$;

revoke all on function public.process_account_retention()
  from public, anon, authenticated;

commit;
