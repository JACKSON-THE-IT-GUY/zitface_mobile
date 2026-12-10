begin;

create or replace function public.complete_my_student_onboarding(
  p_member_number text,
  p_school text,
  p_program text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_user_id uuid := auth.uid();
  normalized_number text := nullif(trim(p_member_number), '');
  normalized_school text := nullif(trim(p_school), '');
  normalized_program text := nullif(trim(p_program), '');
  intake_year integer;
  calculated_year integer;
begin
  if current_user_id is null then
    raise exception 'Sign in before completing student setup.';
  end if;
  if normalized_number !~ '^(19|2[0-7])[0-9]{6}$' then
    raise exception
      'Student SIN must be 8 digits, with a year prefix from 19 to 27.';
  end if;
  if normalized_school is null
     or char_length(normalized_school) > 120 then
    raise exception 'Choose your CBU school.';
  end if;
  if normalized_program is null
     or char_length(normalized_program) > 160 then
    raise exception 'Enter your program.';
  end if;

  intake_year := 2000 + left(normalized_number, 2)::integer;
  if intake_year > extract(year from current_date)::integer + 1 then
    raise exception 'The student SIN intake year is in the future.';
  end if;
  calculated_year := least(
    greatest(
      extract(year from current_date)::integer - intake_year + 1,
      1
    ),
    10
  );

  insert into private.member_identity (
    user_id,
    member_type,
    member_number,
    status,
    submitted_at,
    reviewed_at
  )
  values (
    current_user_id,
    'student',
    normalized_number,
    'approved',
    now(),
    null
  )
  on conflict (user_id) do update
  set member_type = excluded.member_type,
      member_number = excluded.member_number,
      status = 'approved',
      submitted_at = now(),
      reviewed_at = null;

  update public.profiles
  set school = normalized_school,
      program = normalized_program,
      year_of_study = 'Year ' || calculated_year::text,
      updated_at = now()
  where id = current_user_id;

  return jsonb_build_object(
    'status', 'approved',
    'school', normalized_school,
    'program', normalized_program,
    'academic_year', calculated_year
  );
end;
$$;

create or replace function public.get_my_academic_context()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select case
    when identity.user_id is null then null
    else jsonb_build_object(
      'status', identity.status,
      'member_type', identity.member_type,
      'school', profile.school,
      'program', profile.program,
      'year_of_study', profile.year_of_study,
      'academic_year', case
        when identity.member_type = 'student'
          and profile.year_of_study ~ '^Year [0-9]+$'
          then substring(profile.year_of_study from '[0-9]+')::integer
        else null
      end
    )
  end
  from (select auth.uid() as user_id) current_account
  left join private.member_identity identity
    on identity.user_id = current_account.user_id
  left join public.profiles profile
    on profile.id = current_account.user_id;
$$;

revoke all on function public.complete_my_student_onboarding(text, text, text)
  from public, anon, authenticated;
revoke all on function public.get_my_academic_context()
  from public, anon, authenticated;
grant execute on function public.complete_my_student_onboarding(text, text, text)
  to authenticated;
grant execute on function public.get_my_academic_context()
  to authenticated;

commit;
