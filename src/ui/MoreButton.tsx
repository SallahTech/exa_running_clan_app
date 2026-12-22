/**
 * The "..." on anything a member wrote. On your own: delete. On someone else's:
 * report it, or block them.
 */

import { MoreHorizontal } from 'lucide-react-native';
import { Alert, Platform, Pressable } from 'react-native';

import * as api from '../data/api';
import { removePhotos } from '../data/photos';
import type { ContentKind } from '../data/types';
import { t } from '../i18n';
import { usePalette } from '../theme/ThemeProvider';
import { confirm } from './confirm';
import { useToast } from './Toast';

export interface MoreButtonProps {
  kind: ContentKind;
  id: string;
  authorId: string;
  author: string;
  mine: boolean;
  /** Storage paths to remove along with an own post. */
  photos?: string[];
  /** Something was deleted or hidden; read the list again. */
  onChanged: () => void;
}

export function MoreButton({ kind, id, authorId, author, mine, photos, onChanged }: MoreButtonProps) {
  const p = usePalette();
  const toast = useToast();

  const run = async (work: () => Promise<unknown>, done: string) => {
    try {
      await work();
      toast.show(done, 'info');
      onChanged();
    } catch {
      toast.show(t('more.failed'));
    }
  };

  const remove = () =>
    confirm(t('more.deleteTitle'), t('more.deleteBody'), t('more.delete'), () => {
      void run(async () => {
        await api.deleteContent(kind, id);
        if (photos?.length) await removePhotos(photos).catch(() => undefined);
      }, t('more.deleted'));
    });

  const report = () => void run(() => api.report(kind, id), t('more.reported'));

  const block = () =>
    confirm(t('more.blockTitle', { name: author }), t('more.blockBody'), t('more.block'), () => {
      void run(() => api.setBlock(authorId, true), t('more.blocked'));
    });

  const open = () => {
    if (mine) return remove();
    if (Platform.OS === 'web') {
      if (window.confirm(`${t('more.reportTitle')}\n\n${t('more.reportBody')}`)) report();
      else block();
      return;
    }
    // Three buttons is the most Android shows.
    Alert.alert(t('more.reportTitle'), t('more.reportBody'), [
      { text: t('more.report'), onPress: report },
      { text: t('more.blockName', { name: author }), style: 'destructive', onPress: block },
      { text: t('common.cancel'), style: 'cancel' },
    ]);
  };

  return (
    <Pressable
      onPress={open}
      hitSlop={12}
      accessibilityRole="button"
      accessibilityLabel={t(mine ? 'more.labelMine' : 'more.label', { name: author })}
      style={({ pressed }) => ({ padding: 4, opacity: pressed ? 0.5 : 1 })}
    >
      <MoreHorizontal size={20} color={p.muted} strokeWidth={2.5} strokeLinecap="square" />
    </Pressable>
  );
}
