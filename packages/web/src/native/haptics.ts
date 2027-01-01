// Short vibrations in the iOS app, for moments a player feels as well as sees.
// The phone's own "System Haptics" setting turns them off. The website has
// none: the plugin is only imported in the iOS build.
export type HapticName = 'card' | 'turn' | 'trump' | 'win' | 'lose';

const plugin = __IOS_APP__ ? import('@capacitor/haptics') : null;

export function haptic(name: HapticName): void {
  if (!plugin) return;
  void plugin
    .then(({ Haptics, ImpactStyle, NotificationType }) => {
      switch (name) {
        case 'card':
          return Haptics.impact({ style: ImpactStyle.Light });
        case 'turn':
          return Haptics.impact({ style: ImpactStyle.Medium });
        case 'trump':
          return Haptics.impact({ style: ImpactStyle.Heavy });
        case 'win':
          return Haptics.notification({ type: NotificationType.Success });
        case 'lose':
          return Haptics.notification({ type: NotificationType.Warning });
      }
    })
    // A missed vibration must never break the game.
    .catch(() => undefined);
}
