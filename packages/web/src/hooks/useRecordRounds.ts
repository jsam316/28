import { useEffect, useRef } from 'react';
import type { PlayerView } from '@twenty-eight/engine';
import { recordRound } from '../utils/stats';
import { roundJustEnded, type GameMode } from '../utils/tally';

// Adds each round to the player's statistics as it is settled.
// Without a mode nothing is counted (the guided first game).
export function useRecordRounds(view: PlayerView, mode: GameMode | null) {
  const prev = useRef<PlayerView | null>(null);
  useEffect(() => {
    const last = prev.current;
    prev.current = view;
    if (mode && roundJustEnded(last, view)) recordRound(view, mode);
  }, [view, mode]);
}
