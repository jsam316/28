import { useEffect, useState } from 'react';
import { type GameState, getCurrentActorSeat, getPlayerView } from '@twenty-eight/engine';
import { loadSavedLocalGame } from '../hooks/useLocalGame';
import { saveJSON } from '../utils/storage';
import {
  type Guide,
  GUIDED_BID,
  INTRO,
  createGuidedGame,
  lessonFor,
  playOthers,
  playerBid,
  playerCallsTrump,
  playerCard,
  waitingText,
} from '../utils/guidedGame';
import { GameScreen } from './GameScreen';
import { TRICK_ANIM_TOTAL_MS } from './TrickArea';

interface GuidedGameProps {
  name: string;
  onPlay: () => void;
  onExit: () => void;
}

// A little slower than a normal game, so each card can be followed.
const OTHERS_DELAY_MS = 1000;

// Without this mark iPhones draw the suit signs as emoji.
const asText = (text: string) => text.replace(/[♠♥♦♣]/gu, '$&\uFE0E');

export function GuidedGame({ name, onPlay, onExit }: GuidedGameProps) {
  const [state, setState] = useState<GameState>(() => createGuidedGame(name));
  const [intro, setIntro] = useState(0);
  // A game in progress must not be replaced from here.
  const [hasSavedGame] = useState(() => loadSavedLocalGame() !== null);
  const reading = intro < INTRO.length;

  useEffect(() => {
    if (state.phase === 'round_end') saveJSON('guided', 'done');
    const actor = getCurrentActorSeat(state);
    if (actor === null || actor === 0) return;
    const startsKai = state.phase === 'playing' && state.trick.cards.length === 0;
    const timer = setTimeout(() => setState(playOthers), startsKai ? TRICK_ANIM_TOTAL_MS + 400 : OTHERS_DELAY_MS);
    return () => clearTimeout(timer);
  }, [state]);

  const lesson = lessonFor(state);
  const guide: Guide | undefined = reading ? { reading: true } : lesson?.guide;

  const coach = state.phase !== 'round_end' && (
    <div className={`coach ${reading || lesson ? '' : 'coach-waiting'}`} role="status">
      <p>{asText(reading ? INTRO[intro] : (lesson?.text ?? waitingText(state)))}</p>
      {reading && (
        <button type="button" className="btn btn-primary" onClick={() => setIntro(intro + 1)}>
          Next
        </button>
      )}
    </div>
  );

  const taken = state.history[0]?.pointsCaptured[0];
  const ending = (
    <div className="overlay">
      <div className="overlay-card result-card" role="dialog" aria-modal="true" aria-labelledby="guided-end">
        <h2 id="guided-end">You made your bid!</h2>
        <p>
          You promised {GUIDED_BID} points and your side won {taken}. The other side pays you one of its base cards. If
          you had failed, you would have paid them.
        </p>
        <p>A side that loses all its base cards wears the kunukku, the ear clip of shame, until it makes a bid again.</p>
        <p>You know enough to play. Tap ? at the table to read the full rules.</p>
        {!hasSavedGame && (
          <button type="button" className="btn btn-primary" onClick={onPlay}>
            Play vs Bots
          </button>
        )}
        <p>
          <button type="button" className="btn-link" onClick={onExit}>
            Back home
          </button>
        </p>
      </div>
    </div>
  );

  return (
    <GameScreen
      view={getPlayerView(state, 0)}
      mode={null}
      guide={guide}
      coach={coach}
      ending={ending}
      actions={{
        bid: (value) => setState((s) => playerBid(s, value)),
        pickTrump: (card) => setState((s) => playerCard(s, card)),
        play: (card) => setState((s) => playerCard(s, card)),
        callTrump: () => setState(playerCallsTrump),
        redeal: () => undefined,
      }}
      onExit={onExit}
    />
  );
}
