/** Leader tools: what members have reported, and whether it stays or goes. */

import { useRouter } from 'expo-router';
import { useCallback, useEffect, useState } from 'react';
import { ScrollView, StyleSheet, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import * as api from '@/data/api';
import { relativeTime } from '@/data/format';
import type { ContentReport } from '@/data/types';
import { t } from '@/i18n';
import { useClan } from '@/state/ClanProvider';
import { usePalette } from '@/theme/ThemeProvider';
import { space } from '@/theme/tokens';
import { SecondaryButton } from '@/ui/Button';
import { confirm } from '@/ui/confirm';
import { Photo } from '@/ui/Photo';
import { ScreenHeader } from '@/ui/ScreenHeader';
import { useToast } from '@/ui/Toast';
import { Txt } from '@/ui/Txt';

export default function Reports() {
  const p = usePalette();
  const router = useRouter();
  const toast = useToast();
  const { isLeader, refresh } = useClan();
  const [reports, setReports] = useState<ContentReport[] | null>(null);
  const [failed, setFailed] = useState(false);
  const [busy, setBusy] = useState(false);

  const load = useCallback(() => {
    if (!isLeader) return;
    api
      .getReports()
      .then((r) => {
        setReports(r);
        setFailed(false);
      })
      .catch(() => setFailed(true));
  }, [isLeader]);
  useEffect(load, [load]);

  const resolve = async (r: ContentReport, remove: boolean) => {
    setBusy(true);
    try {
      await api.resolveReport(r.kind, r.target_id, remove);
      load();
      if (remove) void refresh();
    } catch {
      toast.show(t('more.failed'));
    }
    setBusy(false);
  };

  const message = !isLeader
    ? t('manage.notAllowed')
    : failed
      ? t('more.loadFailed')
      : reports?.length === 0
        ? t('reports.empty')
        : null;

  return (
    <SafeAreaView style={[styles.root, { backgroundColor: p.paper }]} edges={['top', 'bottom']}>
      <ScreenHeader
        kicker={t('manage.kicker')}
        title={t('reports.title')}
        actionLabel={t('common.back')}
        onAction={() => (router.canGoBack() ? router.back() : router.replace('/settings'))}
      />
      <ScrollView contentContainerStyle={styles.scroll}>
        {message ? (
          <Txt role="appBody" muted>
            {message}
          </Txt>
        ) : null}
        {reports?.map((r) => (
          <View key={`${r.kind}:${r.target_id}`} style={[styles.card, { backgroundColor: p.surface }]}>
            <Txt role="listTitle">{r.author}</Txt>
            <Txt role="appMeta" muted>
              {t(`reports.${r.kind}`)} · {t('reports.count', { n: r.reports })} · {relativeTime(r.created_at)}
            </Txt>
            {r.photo ? <Photo path={r.photo} fallbackLabel={t('feed.photo')} height={180} /> : null}
            <Txt role="appBody">{r.body}</Txt>
            <View style={styles.actions}>
              <View style={styles.action}>
                <SecondaryButton label={t('reports.keep')} disabled={busy} onPress={() => void resolve(r, false)} />
              </View>
              <View style={styles.action}>
                <SecondaryButton
                  label={t('reports.remove')}
                  disabled={busy}
                  onPress={() =>
                    confirm(t('reports.removeTitle'), t('reports.removeBody'), t('reports.remove'), () => void resolve(r, true))
                  }
                />
              </View>
            </View>
          </View>
        ))}
      </ScrollView>
    </SafeAreaView>
  );
}

const styles = StyleSheet.create({
  root: { flex: 1 },
  scroll: { paddingHorizontal: space.gutter, paddingBottom: space.block, gap: 12 },
  card: { padding: 16, gap: 8 },
  actions: { flexDirection: 'row', gap: 8, marginTop: 6 },
  action: { flex: 1 },
});
