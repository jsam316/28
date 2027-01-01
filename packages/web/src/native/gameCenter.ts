// Leaderboards and achievements in the iOS app, through the small plugin in
// ios/App/App/GameCenterPlugin.swift. The website has none of this.
import { reportFor } from './gameCenterItems';
import type { Tally } from '../utils/tally';

interface GameCenterPlugin {
  // Both answer false when the player is not signed in to Game Center.
  report(options: ReturnType<typeof reportFor>): Promise<{ sent: boolean }>;
  open(): Promise<{ opened: boolean }>;
  addListener(event: 'signedIn', listener: () => void): Promise<unknown>;
}

// Wrapped in an object, because a promise would take the plugin itself for
// another promise: it answers to any method name, 'then' included.
const loaded = __IOS_APP__
  ? import('@capacitor/core').then(({ registerPlugin }) => ({ plugin: registerPlugin<GameCenterPlugin>('GameCenter') }))
  : null;

// Sends totals, not changes, so a report that is missed while offline is made
// good by the next one.
export function syncGameCenter(tally: Tally): void {
  if (!__IOS_APP__ || !loaded) return;
  void loaded.then(({ plugin }) => plugin.report(reportFor(tally))).catch(() => undefined);
}

// Catches Game Center up as soon as the player is signed in.
export function onGameCenterSignIn(listener: () => void): void {
  if (!__IOS_APP__ || !loaded) return;
  void loaded.then(({ plugin }) => plugin.addListener('signedIn', listener)).catch(() => undefined);
}

// Shows Game Center, or its sign-in page. False when it can show neither.
export async function openGameCenter(): Promise<boolean> {
  if (!__IOS_APP__ || !loaded) return false;
  try {
    const { plugin } = await loaded;
    return (await plugin.open()).opened;
  } catch {
    return false;
  }
}
