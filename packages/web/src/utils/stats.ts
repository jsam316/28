import type { PlayerView } from '@twenty-eight/engine';
import { syncGameCenter } from '../native/gameCenter';
import { loadJSON, saveJSON } from './storage';
import { addRound, readStats, type GameMode, type Stats } from './tally';

const KEY = 'stats';

export function loadStats(): Stats {
  return readStats(loadJSON<unknown>(KEY, null));
}

export function recordRound(view: PlayerView, mode: GameMode): void {
  const stats = addRound(loadStats(), view, mode);
  saveJSON(KEY, stats);
  syncGameCenter(stats.all);
}
