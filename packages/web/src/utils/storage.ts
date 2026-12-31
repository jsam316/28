// Thin, failure-tolerant wrappers over the device's storage. Every read and
// write is guarded: private windows, storage quotas and some embedded contexts
// throw, and the app must simply carry on with defaults when they do.
//
// The website uses localStorage. The iOS app uses native preferences instead,
// because iOS may clear a web view's localStorage when space runs low. Native
// reads are asynchronous, so everything is loaded into memory once at startup
// (loadNativeStorage) and writes go to memory and the device together.
import type { PreferencesPlugin } from '@capacitor/preferences';

const PREFIX = '28.';

interface Backend {
  get(key: string): string | null;
  set(key: string, value: string): void;
  remove(key: string): void;
}

const browser: Backend = {
  get: (key) => window.localStorage.getItem(key),
  set: (key, value) => window.localStorage.setItem(key, value),
  remove: (key) => window.localStorage.removeItem(key),
};

// Imported only in the iOS build, so the website never ships it.
let preferences: PreferencesPlugin | null = null;
const memory = new Map<string, string>();
const ignore = () => undefined;
const native: Backend = {
  get: (key) => memory.get(key) ?? null,
  set: (key, value) => {
    memory.set(key, value);
    void preferences?.set({ key, value }).catch(ignore);
  },
  remove: (key) => {
    memory.delete(key);
    void preferences?.remove({ key }).catch(ignore);
  },
};

const backend = __IOS_APP__ ? native : browser;

// Must finish before the first render of the iOS app.
export async function loadNativeStorage(): Promise<void> {
  if (!__IOS_APP__) return;
  try {
    const { Preferences } = await import('@capacitor/preferences');
    // Not awaited or returned bare: a Capacitor plugin answers to any method
    // name, 'then' included, so a promise would try to resolve it.
    preferences = Preferences;
    const { keys } = await Preferences.keys();
    await Promise.all(
      keys
        .filter((key) => key.startsWith(PREFIX))
        .map(async (key) => {
          const { value } = await Preferences.get({ key });
          if (value !== null) memory.set(key, value);
        })
    );
  } catch {
    // Nothing readable: start with defaults.
  }
}

export function loadJSON<T>(key: string, fallback: T): T {
  try {
    const raw = backend.get(PREFIX + key);
    if (raw === null) return fallback;
    return JSON.parse(raw) as T;
  } catch {
    return fallback;
  }
}

export function saveJSON(key: string, value: unknown): void {
  try {
    backend.set(PREFIX + key, JSON.stringify(value));
  } catch {
    // Storage unavailable or full: the value simply is not remembered.
  }
}

export function removeKey(key: string): void {
  try {
    backend.remove(PREFIX + key);
  } catch {
    // ignore
  }
}
