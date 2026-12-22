import { Alert, Platform } from 'react-native';

import { t } from '../i18n';

/** Asks before something that can't be undone. */
export function confirm(title: string, body: string, action: string, onConfirm: () => void) {
  // Alert.alert does nothing in the browser.
  if (Platform.OS === 'web') {
    if (window.confirm(`${title}\n\n${body}`)) onConfirm();
    return;
  }
  Alert.alert(title, body, [
    { text: t('common.cancel'), style: 'cancel' },
    { text: action, style: 'destructive', onPress: onConfirm },
  ]);
}
