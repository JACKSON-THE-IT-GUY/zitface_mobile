begin;

create schema if not exists private;

create table if not exists private.account_deletion_requests (
  user_id uuid primary key references auth.users (id) on delete cascade,
  requested_at timestamptz not null default now(),
  delete_after timestamptz not null default (now() + interval '30 days'),
  constraint account_deletion_window check (delete_after = requested_at + interval '30 days')
);

alter table private.account_deletion_requests enable row level security;
revoke all on table private.account_deletion_requests from public, anon, authenticated;

create table if not exists private.safety_reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references auth.users (id) on delete cascade,
  category text not null,
  details text not null,
  target_handle text,
  created_at timestamptz not null default now(),
  status text not null default 'open',
  constraint safety_reports_category_not_empty check (length(trim(category)) > 0),
  constraint safety_reports_details_length check (
    char_length(trim(details)) between 10 and 2000
  ),
  constraint safety_reports_status check (
    status in ('open', 'investigating', 'resolved', 'dismissed')
  )
);

alter table private.safety_reports enable row level security;
revoke all on table private.safety_reports from public, anon, authenticated;

create table public.user_blocks (
  blocker_id uuid not null references public.profiles (id) on delete cascade,
  blocked_id uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  constraint user_blocks_distinct_users check (blocker_id <> blocked_id)
);

alter table public.user_blocks enable row level security;
revoke all on table public.user_blocks from anon, authenticated;
grant select, insert (blocker_id, blocked_id), delete
  on public.user_blocks to authenticated;

create policy "Users can read blocks they created"
  on public.user_blocks for select to authenticated
  using (blocker_id = (select auth.uid()));
create policy "Users can block other members"
  on public.user_blocks for insert to authenticated
  with check (
    blocker_id = (select auth.uid())
    and blocker_id <> blocked_id
  );
create policy "Users can unblock members"
  on public.user_blocks for delete to authenticated
  using (blocker_id = (select auth.uid()));

create or replace function public.are_users_blocked(first_user_id uuid, second_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.user_blocks block
    where (
      block.blocker_id = first_user_id
      and block.blocked_id = second_user_id
    ) or (
      block.blocker_id = second_user_id
      and block.blocked_id = first_user_id
    )
  );
$$;

revoke all on function public.are_users_blocked(uuid, uuid)
  from public, anon, authenticated;
grant execute on function public.are_users_blocked(uuid, uuid)
  to authenticated;

create or replace function public.block_member_by_handle(p_handle text, p_blocked boolean)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_user_id uuid := auth.uid();
  target_user_id uuid;
  normalized_handle text := lower(
    regexp_replace(trim(coalesce(p_handle, '')), '^@', '')
  );
begin
  if current_user_id is null then
    raise exception 'Sign in before changing a block.';
  end if;
  select profile.id
  into target_user_id
  from public.profiles profile
  where profile.handle = normalized_handle;
  if target_user_id is null then
    raise exception 'No member was found with that handle.';
  end if;
  if target_user_id = current_user_id then
    raise exception 'You cannot block your own account.';
  end if;

  if p_blocked then
    insert into public.user_blocks (blocker_id, blocked_id)
    values (current_user_id, target_user_id)
    on conflict do nothing;
  else
    delete from public.user_blocks
    where blocker_id = current_user_id
      and blocked_id = target_user_id;
  end if;
  return target_user_id;
end;
$$;

revoke all on function public.block_member_by_handle(text, boolean)
  from public, anon, authenticated;
grant execute on function public.block_member_by_handle(text, boolean)
  to authenticated;

create or replace function public.submit_safety_report(
  p_category text,
  p_details text,
  p_target_handle text default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  report_id uuid;
begin
  if auth.uid() is null then
    raise exception 'Sign in before submitting a report.';
  end if;
  if char_length(trim(coalesce(p_details, ''))) not between 10 and 2000 then
    raise exception 'Describe the issue in 10 to 2000 characters.';
  end if;
  if char_length(trim(coalesce(p_category, ''))) = 0 then
    raise exception 'Choose a report category.';
  end if;

  insert into private.safety_reports (
    reporter_id,
    category,
    details,
    target_handle
  )
  values (
    auth.uid(),
    trim(p_category),
    trim(p_details),
    nullif(lower(regexp_replace(trim(coalesce(p_target_handle, '')), '^@', '')), '')
  )
  returning id into report_id;
  return report_id;
end;
$$;

revoke all on function public.submit_safety_report(text, text, text)
  from public, anon, authenticated;
grant execute on function public.submit_safety_report(text, text, text)
  to authenticated;

create or replace function public.schedule_account_deletion(target_user_id uuid)
returns table (requested_at timestamptz, delete_after timestamptz)
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into private.account_deletion_requests (user_id)
  values (target_user_id)
  on conflict (user_id) do nothing;

  return query
  select request.requested_at, request.delete_after
  from private.account_deletion_requests request
  where request.user_id = target_user_id;
end;
$$;

revoke all on function public.schedule_account_deletion(uuid)
  from public, anon, authenticated;
grant execute on function public.schedule_account_deletion(uuid)
  to service_role;

create or replace function public.is_account_pending_deletion(target_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from private.account_deletion_requests request
    where request.user_id = target_user_id
  );
$$;

revoke all on function public.is_account_pending_deletion(uuid)
  from public, anon, authenticated;
grant execute on function public.is_account_pending_deletion(uuid)
  to authenticated;

create policy "Pending deletion profiles are hidden"
  on public.profiles as restrictive for select to authenticated
  using (not public.is_account_pending_deletion(id));
create policy "Pending deletion friend requests are hidden"
  on public.friend_requests as restrictive for select to authenticated
  using (
    not public.is_account_pending_deletion(sender_id)
    and not public.is_account_pending_deletion(recipient_id)
  );
create policy "Pending deletion posts are hidden"
  on public.posts as restrictive for select to authenticated
  using (not public.is_account_pending_deletion(author_id));
create policy "Pending deletion comments are hidden"
  on public.comments as restrictive for select to authenticated
  using (not public.is_account_pending_deletion(author_id));
create policy "Pending deletion reactions are hidden"
  on public.reactions as restrictive for select to authenticated
  using (not public.is_account_pending_deletion(user_id));
create policy "Pending deletion stories are hidden"
  on public.stories as restrictive for select to authenticated
  using (not public.is_account_pending_deletion(author_id));
create policy "Pending deletion conversations are hidden"
  on public.conversations as restrictive for select to authenticated
  using (not public.is_account_pending_deletion(created_by));

create policy "Blocked profiles are hidden"
  on public.profiles as restrictive for select to authenticated
  using (
    id = (select auth.uid())
    or not public.are_users_blocked((select auth.uid()), id)
  );
create policy "Blocked friend relationships are hidden"
  on public.friend_requests as restrictive for all to authenticated
  using (
    not public.are_users_blocked((select auth.uid()), sender_id)
    and not public.are_users_blocked((select auth.uid()), recipient_id)
  )
  with check (
    not public.are_users_blocked((select auth.uid()), sender_id)
    and not public.are_users_blocked((select auth.uid()), recipient_id)
  );
create policy "Blocked follows are hidden"
  on public.follows as restrictive for all to authenticated
  using (
    not public.are_users_blocked((select auth.uid()), follower_id)
    and not public.are_users_blocked((select auth.uid()), following_id)
  )
  with check (
    not public.are_users_blocked((select auth.uid()), follower_id)
    and not public.are_users_blocked((select auth.uid()), following_id)
  );
create policy "Blocked posts are hidden"
  on public.posts as restrictive for select to authenticated
  using (not public.are_users_blocked((select auth.uid()), author_id));
create policy "Blocked comments are hidden"
  on public.comments as restrictive for select to authenticated
  using (not public.are_users_blocked((select auth.uid()), author_id));
create policy "Blocked reactions are hidden"
  on public.reactions as restrictive for select to authenticated
  using (not public.are_users_blocked((select auth.uid()), user_id));
create policy "Blocked stories are hidden"
  on public.stories as restrictive for select to authenticated
  using (not public.are_users_blocked((select auth.uid()), author_id));
create policy "Blocked messages are hidden"
  on public.messages as restrictive for select to authenticated
  using (not public.are_users_blocked((select auth.uid()), sender_id));
create policy "Blocked marketplace listings are hidden"
  on public.market_listings as restrictive for select to authenticated
  using (not public.are_users_blocked((select auth.uid()), seller_id));

create or replace function public.is_conversation_unavailable_for_viewer(
  target_conversation_id uuid,
  viewer_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.conversation_members member
    where member.conversation_id = target_conversation_id
      and member.user_id <> viewer_id
      and (
        public.are_users_blocked(viewer_id, member.user_id)
        or public.is_account_pending_deletion(member.user_id)
      )
  );
$$;

revoke all on function public.is_conversation_unavailable_for_viewer(uuid, uuid)
  from public, anon, authenticated;
grant execute on function public.is_conversation_unavailable_for_viewer(uuid, uuid)
  to authenticated;

create policy "Unavailable conversations are hidden"
  on public.conversations as restrictive for all to authenticated
  using (
    not public.is_conversation_unavailable_for_viewer(
      id,
      (select auth.uid())
    )
  )
  with check (
    not public.is_conversation_unavailable_for_viewer(
      id,
      (select auth.uid())
    )
  );
create policy "Unavailable conversation members are hidden"
  on public.conversation_members as restrictive for all to authenticated
  using (
    not public.is_conversation_unavailable_for_viewer(
      conversation_id,
      (select auth.uid())
    )
  )
  with check (
    not public.is_conversation_unavailable_for_viewer(
      conversation_id,
      (select auth.uid())
    )
  );
create policy "Unavailable messages are hidden"
  on public.messages as restrictive for all to authenticated
  using (
    not public.is_conversation_unavailable_for_viewer(
      conversation_id,
      (select auth.uid())
    )
  )
  with check (
    not public.is_conversation_unavailable_for_viewer(
      conversation_id,
      (select auth.uid())
    )
  );

create or replace function public.open_direct_conversation(p_peer_id uuid)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_user_id uuid := auth.uid();
  conversation_id uuid;
begin
  if current_user_id is null then
    raise exception 'Sign in before starting a conversation.';
  end if;
  if p_peer_id is null or p_peer_id = current_user_id then
    raise exception 'Choose another member to message.';
  end if;
  if public.are_users_blocked(current_user_id, p_peer_id) then
    raise exception 'This conversation is unavailable because a member is blocked.';
  end if;
  if not exists (
    select 1 from public.profiles where id = p_peer_id
  ) then
    raise exception 'The selected member is not available for messaging.';
  end if;

  perform pg_advisory_xact_lock(
    hashtextextended(
      least(current_user_id::text, p_peer_id::text)
        || ':' || greatest(current_user_id::text, p_peer_id::text),
      0
    )
  );

  select conversation.id into conversation_id
  from public.conversations conversation
  where conversation.conversation_type = 'direct'
    and (select count(*)
      from public.conversation_members member
      where member.conversation_id = conversation.id) = 2
    and exists (
      select 1 from public.conversation_members member
      where member.conversation_id = conversation.id
        and member.user_id = current_user_id
    )
    and exists (
      select 1 from public.conversation_members member
      where member.conversation_id = conversation.id
        and member.user_id = p_peer_id
    )
  limit 1;

  if conversation_id is not null then
    return conversation_id;
  end if;

  insert into public.conversations (created_by, conversation_type)
  values (current_user_id, 'direct')
  returning id into conversation_id;
  insert into public.conversation_members (conversation_id, user_id)
  values (conversation_id, p_peer_id);
  return conversation_id;
end;
$$;

revoke all on function public.open_direct_conversation(uuid)
  from public, anon, authenticated;
grant execute on function public.open_direct_conversation(uuid)
  to authenticated;
create policy "Pending deletion messages are hidden"
  on public.messages as restrictive for select to authenticated
  using (not public.is_account_pending_deletion(sender_id));
create policy "Pending deletion listings are hidden"
  on public.market_listings as restrictive for select to authenticated
  using (not public.is_account_pending_deletion(seller_id));
create policy "Pending deletion cohorts are hidden"
  on public.academic_cohorts as restrictive for select to authenticated
  using (not public.is_account_pending_deletion(created_by));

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
        'market-media'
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

create extension if not exists pg_cron;

select cron.unschedule(jobid)
from cron.job
where jobname = 'zitface-account-retention';

select cron.schedule(
  'zitface-account-retention',
  '15 3 * * *',
  'select public.process_account_retention();'
);

commit;
