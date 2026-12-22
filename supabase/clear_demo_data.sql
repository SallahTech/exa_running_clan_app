-- One-off, run by hand in the SQL editor before launch. Permanently removes the
-- demo accounts and everything they own, plus every run, race and challenge, then
-- adds the club's two weekly runs. Real accounts are kept.
-- Needs migrations 0001 to 0007.

begin;

-- Members, posts, comments, kudos, RSVPs and activity go with the account.
delete from auth.users
where email like '%@exaclan.cy' or email like '%@exaclan.test';

delete from public.race;
delete from public.challenge;
delete from public.run_series;

insert into public.run_series
  (slug, title, weekday, start_time, meet_point_name,
   distance_label, surface, after_label, subtitle, description, pace_groups)
values
  ('track', 'Trackday', 2, '18:00', '20 Temmuz or GAU stadium',
   'Track session', 'Track', 'Coffee', 'Intervals · your own program',
   'Track and intervals. Everyone runs their own program. Usually at 20 Temmuz Stadium, next to 3rd Generation Café, or at the GAU stadium.',
   '{4:45,6:00,6:30,7:00,open}'),
  ('long', 'Long Run', 7, '06:30', 'Announced on WhatsApp',
   'Long run', 'Road', 'Coffee', 'Your distance · every pace welcome',
   'The week''s long run at your own distance and pace. The location is announced in the WhatsApp group. Coffee together afterwards.',
   '{4:45,6:00,6:30,7:00,open}');

select public.ensure_occurrences(8);

commit;

select (select count(*) from public.member)         as members_left,
       (select string_agg(email, ', ') from public.member) as who,
       (select count(*) from public.post)           as posts_left,
       (select count(*) from public.run_occurrence) as upcoming_runs;
