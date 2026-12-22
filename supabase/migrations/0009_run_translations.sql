-- Turkish text for each weekly run. The plain columns stay English; tr holds the
-- Turkish for any of: title, subtitle, meet_point, distance_label, surface,
-- after_label, description. A missing or empty entry falls back to English.
-- Leaders edit it from the app under the existing series_leader_write policy.

alter table public.run_series
  add column if not exists tr jsonb not null default '{}'::jsonb
  check (jsonb_typeof(tr) = 'object');

update public.run_series set tr = jsonb_build_object(
  'title',          'Trackday',
  'subtitle',       'İnterval · kendi programın',
  'meet_point',     '20 Temmuz veya GAÜ stadı',
  'distance_label', 'Pist antrenmanı',
  'surface',        'Pist',
  'after_label',    'Kahve',
  'description',    'Pist ve interval. Herkes kendi programını koşar. Genelde 20 Temmuz Stadı’nda, 3rd Generation Café’nin yanında ya da GAÜ stadında.'
) where slug = 'track' and tr = '{}'::jsonb;

update public.run_series set tr = jsonb_build_object(
  'title',          'Uzun Koşu',
  'subtitle',       'Kendi mesafen · her tempoya yer var',
  'meet_point',     'WhatsApp’ta duyurulur',
  'distance_label', 'Uzun koşu',
  'surface',        'Yol',
  'after_label',    'Kahve',
  'description',    'Haftanın uzun koşusu, kendi mesafen ve kendi temponla. Yer WhatsApp grubunda duyurulur. Sonrasında birlikte kahve.'
) where slug = 'long' and tr = '{}'::jsonb;

-- The first real runs went in before their meeting points were known.
update public.run_series set
  meet_point_name = '20 Temmuz or GAU stadium',
  description = 'Track and intervals. Everyone runs their own program. Usually at 20 Temmuz Stadium, next to 3rd Generation Café, or at the GAU stadium.'
where slug = 'track' and meet_point_name ilike '%to be confirmed%';

update public.run_series set
  meet_point_name = 'Announced on WhatsApp',
  description = 'The week''s long run at your own distance and pace. The location is announced in the WhatsApp group. Coffee together afterwards.'
where slug = 'long' and meet_point_name ilike '%to be confirmed%';
