/**
 * Persistent 5-tab bar, in glass: screens scroll behind it, blurred. The tint over
 * the blur is what keeps the labels readable when a bright photo passes under. Square-capped Lucide icons, so they share the app's zero
 * radius, over a short label. The active tab is the accent; nothing else moves.
 */

import {
  CalendarDays,
  ChartColumn,
  House,
  Newspaper,
  UserRound,
  type LucideIcon,
} from 'lucide-react-native';
import { BlurView } from 'expo-blur';
import type { RefObject } from 'react';
import { Pressable, StyleSheet, View, type ViewInstance } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';

import { usePalette } from '../theme/ThemeProvider';
import { Txt } from './Txt';

const ICONS: Record<string, LucideIcon> = {
  index: House,
  runs: CalendarDays,
  stats: ChartColumn,
  feed: Newspaper,
  you: UserRound,
};

export interface TabItem {
  key: string;
  label: string;
  focused: boolean;
  onPress: () => void;
}

/** Icon, label and the padding above them. */
const BAR = 54;

/** What a tab screen leaves clear at the bottom, so its last row isn't under the glass. */
export function useTabBarSpace(): number {
  return BAR + Math.max(useSafeAreaInsets().bottom, 12);
}

export function TabBar({
  items,
  blurTarget,
}: {
  items: TabItem[];
  /** What Android blurs. iOS and web blur whatever is behind. */
  blurTarget: RefObject<ViewInstance | null>;
}) {
  const p = usePalette();
  const insets = useSafeAreaInsets();
  const dark = p.scheme === 'dark';
  const bottomPad = Math.max(insets.bottom, 12);

  return (
    <BlurView
      intensity={55}
      tint={dark ? 'dark' : 'light'}
      blurTarget={blurTarget}
      // Older Android gets the tint without the blur; blurring there is slow.
      blurMethod="dimezisBlurViewSdk31Plus"
      style={[
        styles.row,
        { borderTopColor: dark ? 'rgba(255,255,255,0.16)' : 'rgba(0,0,0,0.12)' },
      ]}
    >
      <View
        pointerEvents="none"
        style={[
          StyleSheet.absoluteFill,
          { backgroundColor: dark ? 'rgba(28,28,33,0.58)' : 'rgba(255,255,255,0.55)' },
        ]}
      />
      {items.map((t) => {
        const Icon = ICONS[t.key];
        // Over glass the ground can be mid-grey, where the usual red is too dark to read.
        const color = t.focused ? (dark ? '#ff5c66' : p.accentText) : p.text;
        return (
          <Pressable
            key={t.key}
            accessibilityRole="tab"
            accessibilityState={{ selected: t.focused }}
            accessibilityLabel={t.label}
            onPress={t.onPress}
            // The press area runs down through the inset, so a tap just below the
            // label still lands.
            style={({ pressed }) => [
              styles.tab,
              { paddingBottom: bottomPad, opacity: pressed ? 0.6 : 1 },
            ]}
          >
            {Icon ? (
              <Icon
                size={23}
                color={color}
                strokeWidth={2.25}
                strokeLinecap="square"
                strokeLinejoin="miter"
              />
            ) : null}
            <Txt role="tabLabel" color={color}>
              {t.label}
            </Txt>
          </Pressable>
        );
      })}
    </BlurView>
  );
}

const styles = StyleSheet.create({
  row: {
    position: 'absolute',
    left: 0,
    right: 0,
    bottom: 0,
    overflow: 'hidden',
    flexDirection: 'row',
    borderTopWidth: StyleSheet.hairlineWidth,
  },
  tab: { flex: 1, paddingTop: 10, alignItems: 'center', gap: 5 },
});
