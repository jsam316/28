import { useCallback, useEffect, useState } from 'react';
import type { BotDifficulty, GameState } from '@twenty-eight/engine';
import { Home } from './components/Home';
import { GameScreen } from './components/GameScreen';
import { OnlineLobby } from './components/OnlineLobby';
import { OnlineGame } from './components/OnlineGame';
import { useLocalGame } from './hooks/useLocalGame';
import { UpdateToast } from './components/UpdateToast';
import { GuidedGame } from './components/GuidedGame';
import { InviteDialog } from './components/InviteDialog';
import { onInvite } from './native/invite';
import { onGameCenterSignIn, syncGameCenter } from './native/gameCenter';
import { loadStats } from './utils/stats';
import { loadJSON, saveJSON } from './utils/storage';

type Screen =
  | { kind: 'home' }
  | { kind: 'local'; name: string; baseCardsPerTeam: number; difficulty: BotDifficulty; resumeFrom?: GameState }
  | { kind: 'guided'; name: string }
  | { kind: 'online-lobby'; name: string }
  | { kind: 'online-game'; name: string; roomCode: string; create: boolean };

function LocalGame({
  name,
  baseCardsPerTeam,
  difficulty,
  resumeFrom,
  onExit,
}: {
  name: string;
  baseCardsPerTeam: number;
  difficulty: BotDifficulty;
  resumeFrom?: GameState;
  onExit: () => void;
}) {
  const { view, notice, bid, redeal, pickTrump, callTrump, play, nextRound } = useLocalGame(
    name,
    baseCardsPerTeam,
    difficulty,
    resumeFrom
  );
  return (
    <GameScreen
      view={view}
      mode="solo"
      actions={{ bid, redeal, pickTrump, callTrump, play, nextRound }}
      notice={notice ? `${notice.text}\u200b${notice.at}` : null}
      onExit={onExit}
    />
  );
}

export default function App() {
  const [screen, setScreen] = useState<Screen>({ kind: 'home' });
  const [invite, setInvite] = useState<string | null>(null);
  const closeInvite = useCallback(() => setInvite(null), []);
  useEffect(() => onInvite(setInvite), []);
  useEffect(() => onGameCenterSignIn(() => syncGameCenter(loadStats().all)), []);

  const currentRoom = screen.kind === 'online-game' ? screen.roomCode : null;
  const joinInvite = (name: string) => {
    if (!invite) return;
    if (name !== 'You') saveJSON('settings', { ...loadJSON<object>('settings', {}), name });
    setScreen({ kind: 'online-game', name, roomCode: invite, create: false });
    setInvite(null);
  };

  return (
    <>
      {/* The iOS app is updated by the App Store, never by itself. */}
      {!__IOS_APP__ && <UpdateToast canAutoReload={screen.kind === 'home' && !invite} />}
      <Screens screen={screen} setScreen={setScreen} />
      {/* An invite to the room already on screen needs no question. */}
      {invite && invite !== currentRoom && (
        <InviteDialog
          key={invite}
          roomCode={invite}
          leavesTable={currentRoom !== null}
          onJoin={joinInvite}
          onClose={closeInvite}
        />
      )}
    </>
  );
}

function Screens({ screen, setScreen }: { screen: Screen; setScreen: (s: Screen) => void }) {
  if (screen.kind === 'home') {
    return (
      <Home
        onPlaySolo={(name, baseCardsPerTeam, difficulty) => setScreen({ kind: 'local', name, baseCardsPerTeam, difficulty })}
        onResumeSolo={(saved) =>
          setScreen({
            kind: 'local',
            name: saved.humanName,
            baseCardsPerTeam: saved.baseCardsPerTeam,
            difficulty: saved.difficulty,
            resumeFrom: saved.state,
          })
        }
        onGuided={(name) => setScreen({ kind: 'guided', name })}
        onGoOnline={(name) => setScreen({ kind: 'online-lobby', name })}
      />
    );
  }

  if (screen.kind === 'local') {
    return (
      <LocalGame
        name={screen.name}
        baseCardsPerTeam={screen.baseCardsPerTeam}
        difficulty={screen.difficulty}
        resumeFrom={screen.resumeFrom}
        onExit={() => setScreen({ kind: 'home' })}
      />
    );
  }

  if (screen.kind === 'guided') {
    return (
      <GuidedGame
        name={screen.name}
        onPlay={() => setScreen({ kind: 'local', name: screen.name, baseCardsPerTeam: 6, difficulty: 'rookie' })}
        onExit={() => setScreen({ kind: 'home' })}
      />
    );
  }

  if (screen.kind === 'online-lobby') {
    return (
      <OnlineLobby
        name={screen.name}
        onJoined={(roomCode, create) => setScreen({ kind: 'online-game', name: screen.name, roomCode, create })}
        onExit={() => setScreen({ kind: 'home' })}
      />
    );
  }

  return (
    <OnlineGame
      key={screen.roomCode}
      name={screen.name}
      roomCode={screen.roomCode}
      create={screen.create}
      onExit={() => setScreen({ kind: 'home' })}
    />
  );
}
