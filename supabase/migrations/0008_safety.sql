-- What the app stores ask of an app where members post: delete your account,
-- report content, block a member, and leaders who can act on a report.

-- ---------------------------------------------------------------- role

-- member_self_write lets a member update their own row, and `role` is in it, so
-- anyone could make themselves an admin. Only these columns are theirs to change.
-- Roles are set in the SQL editor.
revoke insert, update, delete on public.member from anon, authenticated;
grant update (
  full_name, avatar_url, pace_group, home_city, kit_size,
  emergency_contact_name, emergency_contact_phone,
  notify_run_day, notify_chat, default_days, monthly_target_m
) on public.member to authenticated;

-- ---------------------------------------------------------------- tables

create table public.member_block (
  blocker_id uuid not null references public.member (id) on delete cascade,
  blocked_id uuid not null references public.member (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  check (blocker_id <> blocked_id)
);
create index member_block_blocked_idx on public.member_block (blocked_id);

-- `body` is a copy, so a report still says something if the text is edited.
create table public.content_report (
  id          uuid primary key default gen_random_uuid(),
  reporter_id uuid references public.member (id) on delete set null,
  author_id   uuid not null references public.member (id) on delete cascade,
  kind        text not null check (kind in ('post', 'comment', 'message')),
  target_id   uuid not null,
  body        text not null,
  created_at  timestamptz not null default now(),
  resolved_at timestamptz,
  resolved_by uuid references public.member (id) on delete set null,
  unique (reporter_id, kind, target_id)
);
create index content_report_open_idx on public.content_report (created_at) where resolved_at is null;

-- No client policies: only the functions below touch these.
alter table public.member_block enable row level security;
alter table public.content_report enable row level security;
revoke all on public.member_block, public.content_report from anon, authenticated;

-- Either direction: neither of the two sees the other.
create or replace function public.is_blocked(p_other uuid) returns boolean
  language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.member_block
    where (blocker_id = auth.uid() and blocked_id = p_other)
       or (blocker_id = p_other and blocked_id = auth.uid())
  )
$$;

-- ---------------------------------------------------------------- blocking

create or replace function public.api_set_block(p_member uuid, p_on boolean) returns jsonb
  language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then
    raise exception 'not authenticated' using errcode = '28000';
  end if;
  if p_on then
    insert into public.member_block (blocker_id, blocked_id) values (auth.uid(), p_member)
    on conflict do nothing;
  else
    delete from public.member_block where blocker_id = auth.uid() and blocked_id = p_member;
  end if;
  return jsonb_build_object('ok', true);
end;
$$;

create or replace function public.api_my_blocks() returns jsonb
  language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('member_id', m.id, 'name', m.full_name)
    order by m.full_name), '[]'::jsonb)
  from public.member_block b join public.member m on m.id = b.blocked_id
  where b.blocker_id = auth.uid();
$$;

-- ---------------------------------------------------------------- reporting

create or replace function public.api_report(p_kind text, p_id uuid) returns jsonb
  language plpgsql security definer set search_path = public as $$
declare v_author uuid; v_body text;
begin
  if auth.uid() is null then
    raise exception 'not authenticated' using errcode = '28000';
  end if;

  if p_kind = 'post' then
    select author_id, body into v_author, v_body from public.post where id = p_id and deleted_at is null;
  elsif p_kind = 'comment' then
    select author_id, body into v_author, v_body from public.comment where id = p_id and deleted_at is null;
  elsif p_kind = 'message' then
    select author_id, body into v_author, v_body from public.run_message where id = p_id;
  end if;
  if v_author is null then
    raise exception 'nothing to report' using errcode = 'P0002';
  end if;

  insert into public.content_report (reporter_id, author_id, kind, target_id, body)
  values (auth.uid(), v_author, p_kind, p_id, v_body)
  on conflict (reporter_id, kind, target_id) do nothing;
  return jsonb_build_object('ok', true);
end;
$$;

-- One row per reported item, however many people reported it.
create or replace function public.api_open_reports() returns jsonb
  language plpgsql stable security definer set search_path = public as $$
declare v jsonb;
begin
  perform public.require_leader();
  select coalesce(jsonb_agg(to_jsonb(r) order by r.created_at), '[]'::jsonb) into v
  from (
    select c.kind, c.target_id, m.full_name as author, min(c.body) as body,
           count(*) as reports, min(c.created_at) as created_at,
           case when c.kind = 'post' then (
             select ph.storage_path from public.post_photo ph
             where ph.post_id = c.target_id order by ph.position limit 1
           ) end as photo
    from public.content_report c join public.member m on m.id = c.author_id
    where c.resolved_at is null
    group by c.kind, c.target_id, m.full_name
  ) r;
  return v;
end;
$$;

create or replace function public.api_resolve_report(p_kind text, p_id uuid, p_remove boolean) returns jsonb
  language plpgsql security definer set search_path = public as $$
begin
  perform public.require_leader();
  if not exists (
    select 1 from public.content_report
    where kind = p_kind and target_id = p_id and resolved_at is null
  ) then
    raise exception 'no open report' using errcode = 'P0002';
  end if;

  if p_remove then
    if p_kind = 'post' then
      update public.post set deleted_at = now() where id = p_id;
    elsif p_kind = 'comment' then
      update public.comment set deleted_at = now() where id = p_id;
    else
      delete from public.run_message where id = p_id;
    end if;
  end if;

  update public.content_report set resolved_at = now(), resolved_by = auth.uid()
  where kind = p_kind and target_id = p_id and resolved_at is null;
  return jsonb_build_object('ok', true);
end;
$$;

-- ---------------------------------------------------------------- deleting

create or replace function public.api_delete_content(p_kind text, p_id uuid) returns jsonb
  language plpgsql security definer set search_path = public as $$
begin
  if p_kind = 'post' then
    delete from public.post where id = p_id and author_id = auth.uid();
  elsif p_kind = 'comment' then
    delete from public.comment where id = p_id and author_id = auth.uid();
  elsif p_kind = 'message' then
    delete from public.run_message where id = p_id and author_id = auth.uid();
  end if;
  if not found then
    raise exception 'nothing to delete' using errcode = 'P0002';
  end if;
  return jsonb_build_object('ok', true);
end;
$$;

-- Everything the member owns cascades from the auth user. Their photo files are
-- removed by the app first, through the storage API.
create or replace function public.api_delete_account() returns jsonb
  language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then
    raise exception 'not authenticated' using errcode = '28000';
  end if;
  delete from auth.users where id = auth.uid();
  return jsonb_build_object('ok', found);
end;
$$;

-- ---------------------------------------------------------------- reads

-- As in 0003, minus anyone blocked, and with the author's id for the menu.
create or replace function public.api_feed(
  p_cursor timestamptz default null,
  p_limit  int default 20
) returns jsonb
  language sql stable security definer set search_path = public
as $$
  select coalesce(jsonb_agg(x order by (x->>'created_at') desc), '[]'::jsonb) from (
    select jsonb_build_object(
      'id',            p.id,
      'author_id',     p.author_id,
      'author',        m.full_name,
      'initials',      public.initials(m.full_name),
      'created_at',    p.created_at,
      'body',          p.body,
      'run_label',     s.title,
      'distance_m',    a.distance_m,
      'avg_pace_s_per_km', a.avg_pace_s_per_km,
      'photos', (
        select coalesce(jsonb_agg(ph.storage_path order by ph.position), '[]'::jsonb)
        from public.post_photo ph where ph.post_id = p.id
      ),
      'kudos_count',   (select count(*) from public.kudos k where k.post_id = p.id),
      'i_gave_kudos',  exists (
        select 1 from public.kudos k where k.post_id = p.id and k.member_id = auth.uid()
      ),
      'comment_count', (
        select count(*) from public.comment c where c.post_id = p.id and c.deleted_at is null
          and not public.is_blocked(c.author_id)
      )
    ) as x
    from public.post p
    join public.member m on m.id = p.author_id
    left join public.activity a on a.id = p.activity_id
    left join public.run_occurrence o on o.id = p.occurrence_id
    left join public.run_series s on s.id = o.series_id
    where p.deleted_at is null
      and not public.is_blocked(p.author_id)
      and (p_cursor is null or p.created_at < p_cursor)
    order by p.created_at desc
    limit p_limit
  ) f;
$$;

create or replace function public.api_run_detail(p_occurrence uuid)
  returns jsonb
  language sql stable security definer set search_path = public
as $$
  select jsonb_build_object(
    'occurrence_id',  o.id,
    'slug',           s.slug,
    'title',          s.title,
    'subtitle',       s.subtitle,
    'starts_at',      o.starts_at,
    'status',         o.status,
    'meet_point',     coalesce(o.override_meet_point_name, s.meet_point_name),
    'meet_lat',       coalesce(o.override_meet_lat, s.meet_lat),
    'meet_lng',       coalesce(o.override_meet_lng, s.meet_lng),
    'distance_label', s.distance_label,
    'surface',        s.surface,
    'after_label',    s.after_label,
    'description',    s.description,
    'override_notes', o.override_notes,
    'going_count', (
      select count(*) from public.rsvp r where r.occurrence_id = o.id and r.state = 'going'
    ),
    'my_rsvp', (
      select jsonb_build_object('state', r.state, 'pace_group', r.pace_group)
      from public.rsvp r where r.occurrence_id = o.id and r.member_id = auth.uid()
    ),
    'pace_group_counts', (
      select coalesce(jsonb_object_agg(g, n), '{}'::jsonb) from (
        select r.pace_group as g, count(*) as n
        from public.rsvp r
        where r.occurrence_id = o.id and r.state = 'going'
        group by r.pace_group
      ) pg
    ),
    'roster', (
      -- signed-in member first, so their accent "YOU" chip leads the grid
      select coalesce(jsonb_agg(x order by x->>'sort'), '[]'::jsonb) from (
        select jsonb_build_object(
          'member_id',  m.id,
          'initials',   public.initials(m.full_name),
          'name',       m.full_name,
          'pace_group', r.pace_group,
          'is_me',      m.id = auth.uid(),
          'sort',       case when m.id = auth.uid() then '0' else '1' || m.full_name end
        ) as x
        from public.rsvp r
        join public.member m on m.id = r.member_id
        where r.occurrence_id = o.id and r.state = 'going' and m.deleted_at is null
      ) roster
    ),
    'messages', (
      select coalesce(jsonb_agg(x order by x->>'created_at'), '[]'::jsonb) from (
        select jsonb_build_object(
          'id',         msg.id,
          'author_id',  msg.author_id,
          'author',     m.full_name,
          'initials',   public.initials(m.full_name),
          'body',       msg.body,
          'pinned',     msg.pinned,
          'created_at', msg.created_at
        ) as x
        from public.run_message msg
        join public.member m on m.id = msg.author_id
        where msg.occurrence_id = o.id
          and not public.is_blocked(msg.author_id)
        order by msg.created_at desc
        limit 50
      ) chat
    )
  )
  from public.run_occurrence o
  join public.run_series s on s.id = o.series_id
  where o.id = p_occurrence;
$$;

create or replace function public.api_post_comments(p_post uuid)
  returns jsonb
  language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', c.id,
    'author_id', c.author_id,
    'author', m.full_name,
    'initials', public.initials(m.full_name),
    'body', c.body,
    'created_at', c.created_at,
    'is_mine', c.author_id = auth.uid()
  ) order by c.created_at), '[]'::jsonb)
  from public.comment c
  join public.member m on m.id = c.author_id
  where c.post_id = p_post and c.deleted_at is null
    and not public.is_blocked(c.author_id);
$$;

-- ---------------------------------------------------------------- access

do $$
declare f text;
begin
  foreach f in array array[
    'is_blocked(uuid)',
    'api_set_block(uuid, boolean)',
    'api_my_blocks()',
    'api_report(text, uuid)',
    'api_open_reports()',
    'api_resolve_report(text, uuid, boolean)',
    'api_delete_content(text, uuid)',
    'api_delete_account()'
  ] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
end $$;
