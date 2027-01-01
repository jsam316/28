// Room invitations. The link people share always opens the website, so a friend
// needs no app; the website can hand over to the iOS app through its own URL
// scheme (registered in ios/App/App/Info.plist).
const ROOM_CODE = /^[A-Z0-9]{4,8}$/;
const APP_SCHEME = 'kunukku28:';

export function inviteLink(roomCode: string): string {
  const site = __IOS_APP__ ? (import.meta.env.VITE_SITE_URL as string) : window.location.origin + window.location.pathname;
  return `${site}?room=${roomCode}`;
}

export function appLink(roomCode: string): string {
  return `${APP_SCHEME}//join?room=${roomCode}`;
}

// The room named in an invite link, or null. Links come from anywhere, so only
// something shaped like a room code gets through.
export function roomFromLink(link: string): string | null {
  try {
    const code = new URL(link).searchParams.get('room')?.trim().toUpperCase() ?? '';
    return ROOM_CODE.test(code) ? code : null;
  } catch {
    return null;
  }
}

export type ShareResult = 'shared' | 'copied' | 'cancelled' | 'failed';

export async function shareInvite(roomCode: string): Promise<ShareResult> {
  const url = inviteLink(roomCode);
  const text = `Join my table for a game of 28. Room code: ${roomCode}`;
  try {
    if (__IOS_APP__) {
      const { Share } = await import('@capacitor/share');
      await Share.share({ title: 'Kunukku 28', text, url });
      return 'shared';
    }
    if (typeof navigator.share === 'function') {
      await navigator.share({ title: '28', text, url });
      return 'shared';
    }
  } catch (err) {
    // Closing the share sheet is reported as an error, on the web and on iOS.
    if ((err as Error).name === 'AbortError' || /cancel/i.test((err as Error).message)) return 'cancelled';
  }
  try {
    await navigator.clipboard.writeText(`${text}\n${url}`);
    return 'copied';
  } catch {
    return 'failed';
  }
}

// Calls back with the room of every invite that opens this page or app, and
// returns a function that stops listening.
export function onInvite(callback: (roomCode: string) => void): () => void {
  if (!__IOS_APP__) {
    const code = roomFromLink(window.location.href);
    if (code) {
      // Take it out of the address, so a reload does not ask again.
      window.history.replaceState(null, '', window.location.pathname);
      callback(code);
    }
    return () => undefined;
  }

  let stopped = false;
  let remove = () => undefined as void;
  void import('@capacitor/app')
    .then(async ({ App }) => {
      const open = (link: string | undefined) => {
        const code = link ? roomFromLink(link) : null;
        if (code && !stopped) callback(code);
      };
      // Capacitor keeps the link that launched the app and replays it to the
      // first listener, so launches and later links both arrive here.
      const handle = await App.addListener('appUrlOpen', ({ url }) => open(url));
      if (stopped) void handle.remove();
      else remove = () => void handle.remove();
    })
    .catch(() => undefined);
  return () => {
    stopped = true;
    remove();
  };
}
