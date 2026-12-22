-- The track run changes day with the season, so nothing may be named after a
-- weekday: members pick 'track' and 'long', and leaders can move a run to
-- another day from the app.

alter table public.member alter column default_days set default '{track,long}';
alter table public.member alter column home_city set default 'Girne';

update public.member set default_days =
  array_replace(array_replace(default_days, 'wed', 'track'), 'sun', 'long');

create or replace function public.handle_new_user() returns trigger
  language plpgsql security definer set search_path = public
as $$
begin
  insert into public.member (id, full_name, email, pace_group, default_days, membership_status)
  values (
    new.id,
    coalesce(nullif(new.raw_user_meta_data ->> 'full_name', ''), split_part(new.email, '@', 1)),
    new.email,
    coalesce(nullif(new.raw_user_meta_data ->> 'pace_group', ''), 'open'),
    coalesce(
      (select array_agg(value::text) from jsonb_array_elements_text(
        case jsonb_typeof(new.raw_user_meta_data -> 'default_days')
          when 'array' then new.raw_user_meta_data -> 'default_days'
          else '["track","long"]'::jsonb
        end) as value),
      '{track,long}'
    ),
    'trial'
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

-- Adds p_weekday (ISO, 1 = Monday). Dropped first: a second signature beside the
-- old one would make calls ambiguous.
drop function public.api_update_series(uuid, text, text, text, numeric, numeric, text, text);

create function public.api_update_series(
  p_series      uuid,
  p_title       text,
  p_start_time  text,
  p_meet_point  text,
  p_lat         numeric default null,
  p_lng         numeric default null,
  p_after       text default null,
  p_description text default null,
  p_weekday     int default null
) returns jsonb
  language plpgsql security definer set search_path = public as $$
declare
  v_time time := p_start_time::time;
begin
  perform public.require_leader();

  update public.run_series set
    title = trim(p_title),
    weekday = coalesce(p_weekday, weekday),
    start_time = v_time,
    meet_point_name = trim(p_meet_point),
    meet_lat = p_lat,
    meet_lng = p_lng,
    after_label = coalesce(nullif(trim(coalesce(p_after, '')), ''), after_label),
    description = coalesce(nullif(trim(coalesce(p_description, '')), ''), description)
  where id = p_series;

  -- Each upcoming date moves within its own week and keeps its RSVPs. If this
  -- week's new day has already gone, this week's run stays where it was.
  update public.run_occurrence o set starts_at = n.starts_at
  from (
    select x.id,
           ((date_trunc('week', public.club_date(x.starts_at)::timestamp)::date
             + (s.weekday - 1) + v_time) at time zone s.timezone) as starts_at
    from public.run_occurrence x
    join public.run_series s on s.id = x.series_id
    where s.id = p_series and x.starts_at > now()
  ) n
  where o.id = n.id and n.starts_at > now();

  return jsonb_build_object('ok', true);
end;
$$;

revoke all on function public.api_update_series(uuid, text, text, text, numeric, numeric, text, text, int) from public, anon;
grant execute on function public.api_update_series(uuid, text, text, text, numeric, numeric, text, text, int) to authenticated;
