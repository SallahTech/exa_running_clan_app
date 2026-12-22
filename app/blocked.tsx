/** Members you have blocked, and the way to undo it. */

import { useRouter } from 'expo-router';
import { useCallback, useEffect, useState } from 'react';
import { ScrollView, StyleSheet, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import * as api from '@/data/api';
import type { BlockedMember } from '@/data/types';
import { t } from '@/i18n';
import { useClan } from '@/state/ClanProvider';
import { usePalette } from '@/theme/ThemeProvider';
import { space } from '@/theme/tokens';
import { SecondaryButton } from '@/ui/Button';
import { ScreenHeader } from '@/ui/ScreenHeader';
import { useToast } from '@/ui/Toast';
import { Txt } from '@/ui/Txt';

export default function Blocked() {
  const p = usePalette();
  const router = useRouter();
  const toast = useToast();
  const { refresh } = useClan();
  const [members, setMembers] = useState<BlockedMember[] | null>(null);
  const [failed, setFailed] = useState(false);

  const load = useCallback(() => {
    api
      .getBlocked()
      .then((m) => {
        setMembers(m);
        setFailed(false);
      })
      .catch(() => setFailed(true));
  }, []);
  useEffect(load, [load]);

  const unblock = async (id: string) => {
    try {
      await api.setBlock(id, false);
      load();
      void refresh();
    } catch {
      toast.show(t('more.failed'));
    }
  };

  return (
    <SafeAreaView style={[styles.root, { backgroundColor: p.paper }]} edges={['top', 'bottom']}>
      <ScreenHeader
        title={t('blocked.title')}
        actionLabel={t('common.back')}
        onAction={() => (router.canGoBack() ? router.back() : router.replace('/settings'))}
      />
      <ScrollView contentContainerStyle={styles.scroll}>
        {failed || members?.length === 0 ? (
          <Txt role="appBody" muted>
            {t(failed ? 'more.loadFailed' : 'blocked.empty')}
          </Txt>
        ) : null}
        {members?.map((m) => (
          <View key={m.member_id} style={styles.row}>
            <Txt role="listTitle" style={styles.name}>
              {m.name}
            </Txt>
            <SecondaryButton label={t('blocked.unblock')} onPress={() => void unblock(m.member_id)} />
          </View>
        ))}
      </ScrollView>
    </SafeAreaView>
  );
}

const styles = StyleSheet.create({
  root: { flex: 1 },
  scroll: { paddingHorizontal: space.gutter, paddingBottom: space.block },
  row: { flexDirection: 'row', alignItems: 'center', gap: 12, paddingVertical: 8 },
  name: { flex: 1 },
});
