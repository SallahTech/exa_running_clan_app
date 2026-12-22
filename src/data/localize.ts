/**
 * Run text in the member's language. The server returns a run's English text;
 * its Turkish lives beside it in run_series.tr and is laid over here, so
 * switching language needs no new request.
 */

import type { FeedPost, RunText, SeriesDetails } from './types';
import type { Lang } from '../i18n';

const FIELDS: (keyof RunText)[] = [
  'title', 'subtitle', 'meet_point', 'distance_label', 'surface', 'after_label', 'description',
];

export function localizeRun<T extends RunText & { slug: string }>(
  run: T,
  series: SeriesDetails[],
  lang: Lang,
): T {
  const own = lang === 'tr' ? series.find((s) => s.slug === run.slug) : undefined;
  if (!own?.tr) return run;

  const out = { ...run };
  for (const field of FIELDS) {
    // A place set for one date only is the leader's own words. Leave it alone.
    if (field === 'meet_point' && run.meet_point !== own.meet_point_name) continue;
    const text = own.tr[field]?.trim();
    if (text) out[field] = text;
  }
  return out;
}

/** A post carries its run's English name. */
export function localizePost(post: FeedPost, series: SeriesDetails[], lang: Lang): FeedPost {
  if (lang !== 'tr' || !post.run_label) return post;
  const title = series.find((s) => s.title === post.run_label)?.tr?.title?.trim();
  return title ? { ...post, run_label: title } : post;
}
