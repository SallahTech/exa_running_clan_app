/**
 * The club's own channels and web pages. If the WhatsApp invite is ever reset,
 * this is the line to change. The pages are in docs/, served by GitHub Pages.
 */

import { Linking } from 'react-native';

const WHATSAPP_URL = 'https://chat.whatsapp.com/DyMyCLxZNehJJVPGSHdyrO';
const INSTAGRAM_URL = 'https://www.instagram.com/exarunningclan/';

export const openWhatsApp = () => void Linking.openURL(WHATSAPP_URL).catch(() => undefined);
export const openInstagram = () => void Linking.openURL(INSTAGRAM_URL).catch(() => undefined);

const SITE = 'https://sallahtech.github.io/exa_running_clan_app';

export const openPrivacy = () => void Linking.openURL(`${SITE}/privacy.html`).catch(() => undefined);
export const openRules = () => void Linking.openURL(`${SITE}/rules.html`).catch(() => undefined);
