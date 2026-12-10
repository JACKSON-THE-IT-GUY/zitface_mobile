begin;

create or replace function private.notify_friend_request()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.notifications (
    recipient_id,
    actor_id,
    notification_type,
    entity_type,
    entity_id
  )
  values (
    new.recipient_id,
    new.sender_id,
    'friend_request',
    'friend_request',
    new.id
  );
  return new;
end;
$$;

create or replace function private.notify_friend_request_accepted()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.status = 'accepted' and old.status <> 'accepted' then
    insert into public.notifications (
      recipient_id,
      actor_id,
      notification_type,
      entity_type,
      entity_id
    )
    values (
      new.sender_id,
      new.recipient_id,
      'friend_request_accepted',
      'friend_request',
      new.id
    );
  end if;
  return new;
end;
$$;

create or replace function private.notify_conversation_message()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.notifications (
    recipient_id,
    actor_id,
    notification_type,
    entity_type,
    entity_id
  )
  select
    member.user_id,
    new.sender_id,
    'new_message',
    'conversation',
    new.conversation_id
  from public.conversation_members member
  where member.conversation_id = new.conversation_id
    and member.user_id <> new.sender_id
  on conflict do nothing;
  return new;
end;
$$;

drop trigger if exists friend_requests_notify_recipient on public.friend_requests;
create trigger friend_requests_notify_recipient
  after insert on public.friend_requests
  for each row execute function private.notify_friend_request();

drop trigger if exists friend_requests_notify_accepted on public.friend_requests;
create trigger friend_requests_notify_accepted
  after update of status on public.friend_requests
  for each row execute function private.notify_friend_request_accepted();

drop trigger if exists messages_notify_conversation on public.messages;
create trigger messages_notify_conversation
  after insert on public.messages
  for each row execute function private.notify_conversation_message();

do $$
begin
  if exists (
    select 1 from pg_publication where pubname = 'supabase_realtime'
  ) then
    if not exists (
      select 1 from pg_publication_tables
      where pubname = 'supabase_realtime'
        and schemaname = 'public'
        and tablename = 'friend_requests'
    ) then
      alter publication supabase_realtime add table public.friend_requests;
    end if;
    if not exists (
      select 1 from pg_publication_tables
      where pubname = 'supabase_realtime'
        and schemaname = 'public'
        and tablename = 'notifications'
    ) then
      alter publication supabase_realtime add table public.notifications;
    end if;
  end if;
end;
$$;

commit;
