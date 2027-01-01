import { useEffect, useRef } from 'react';
import type { PlayerView } from '@twenty-eight/engine';
import { recordRound } from '../utils/stats';
import { roundJustEnded, type GameMode } from '../utils/tally';

// Adds each round to the player's statistics as it is settled.
export function useRecordRounds(view: PlayerView, mode: GameMode) {
  const prev = useRef<PlayerView | null>(null);
  useEffect(() => {
    const last = prev.current;
    prev.current = view;
    if (roundJustEnded(last, view)) recordRound(view, mode);
  }, [view, mode]);
}
