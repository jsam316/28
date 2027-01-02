import { useCallback, useEffect, useState } from 'react';
import type { BotDifficulty } from '@twenty-eight/engine';
import { useOnlineStatus } from '../hooks/useOnlineStatus';
import { APP_NAME } from '../utils/appName';
import { loadStats } from '../utils/stats';
import { loadJSON, saveJSON } from '../utils/storage';
import { type SavedLocalGame, clearSavedLocalGame, loadSavedLocalGame } from '../hooks/useLocalGame';
import { LicensesPanel } from './LicensesPanel';
import { RulesPanel } from './RulesPanel';
import { StatsPanel } from './StatsPanel';
import { SoundToggle } from './SoundToggle';
import { PlayingCard } from './Card';

interface HomeProps {
  onPlaySolo: (name: string, baseCardsPerTeam: number, difficulty: BotDifficulty) => void;
  onResumeSolo: (saved: SavedLocalGame) => void;
  onGuided: (name: string) => void;
  onGoOnline: (name: string) => void;
}

interface Settings {
  name: string;
  baseCards: number;
  difficulty: BotDifficulty;
}

// The app opens these in the browser, from the website.
const PAGES = __IOS_APP__ ? (import.meta.env.VITE_SITE_URL as string) : './';

const DEFAULT_SETTINGS: Settings = { name: '', baseCards: 6, difficulty: 'regular' };

function describeSaved(saved: SavedLocalGame): string {
  const s = saved.state;
  return `Round ${s.roundNumber} · base cards ${s.baseCards[0]}–${s.baseCards[1]} · ${saved.difficulty} bots`;
}

export function Home({ onPlaySolo, onResumeSolo, onGuided, onGoOnline }: HomeProps) {
  const [settings, setSettings] = useState<Settings>(() => ({ ...DEFAULT_SETTINGS, ...loadJSON<Partial<Settings>>('settings', {}) }));
  const [saved, setSaved] = useState<SavedLocalGame | null>(() => loadSavedLocalGame());
  const [showRules, setShowRules] = useState(false);
  const closeRules = useCallback(() => setShowRules(false), []);
  const [showStats, setShowStats] = useState(false);
  const closeStats = useCallback(() => setShowStats(false), []);
  const [showLicenses, setShowLicenses] = useState(false);
  const closeLicenses = useCallback(() => setShowLicenses(false), []);
  // Offered until the player finishes it, finishes any round, or says no.
  const [offerGuided, setOfferGuided] = useState(
    () => loadJSON<string | null>('guided', null) === null && loadStats().all.rounds === 0 && !loadSavedLocalGame()
  );
  const online = useOnlineStatus();

  useEffect(() => {
    saveJSON('settings', settings);
  }, [settings]);

  const update = (patch: Partial<Settings>) => setSettings((prev) => ({ ...prev, ...patch }));
  const { name, baseCards, difficulty } = settings;

  return (
    <div className="home">
      <div className="home-toolbar">
        <div className="home-links">
          <button type="button" className="btn-link" onClick={() => setShowRules(true)}>
            How to play
          </button>
          <button type="button" className="btn-link" onClick={() => setShowStats(true)}>
            Statistics
          </button>
        </div>
        <SoundToggle />
      </div>
      <div className="hero" aria-hidden="true">
        <div className="hero-fan">
          <PlayingCard card={{ rank: 'J', suit: 'S' }} size="md" />
          <PlayingCard card={{ rank: '9', suit: 'H' }} size="md" />
          <PlayingCard card={{ rank: 'A', suit: 'C' }} size="md" />
          <PlayingCard card={{ rank: '10', suit: 'D' }} size="md" />
        </div>
      </div>
      <h1>{APP_NAME}</h1>
      <p className="subtitle">The classic Kerala card game</p>
      <div className="kasavu" aria-hidden="true" />

      <label className="field">
        Your name
        <input
          type="text"
          value={name}
          maxLength={20}
          placeholder="Enter your name"
          onChange={(e) => update({ name: e.target.value })}
        />
      </label>

      {offerGuided && (
        <div className="home-section resume-section">
          <h2>New to 28?</h2>
          <p className="resume-summary">Play one round with a guide that explains each move. It takes about three minutes.</p>
          <div className="resume-actions">
            <button type="button" className="btn btn-primary" onClick={() => onGuided(name || 'You')}>
              Start the guide
            </button>
            <button
              type="button"
              className="btn-link"
              onClick={() => {
                saveJSON('guided', 'skipped');
                setOfferGuided(false);
              }}
            >
              I know the game
            </button>
          </div>
        </div>
      )}

      {saved && (
        <div className="home-section resume-section">
          <h2>Game in progress</h2>
          <p className="resume-summary">{describeSaved(saved)}</p>
          <div className="resume-actions">
            <button type="button" className="btn btn-primary" onClick={() => onResumeSolo(saved)}>
              Resume game
            </button>
            <button
              type="button"
              className="btn-link"
              onClick={() => {
                clearSavedLocalGame();
                setSaved(null);
              }}
            >
              Discard
            </button>
          </div>
        </div>
      )}

      <div className="home-grid">
      <div className="home-section">
        <h2>Single player</h2>
        <label className="field">
          Base cards per team
          <select value={baseCards} onChange={(e) => update({ baseCards: Number(e.target.value) })}>
            <option value={3}>3 — quick match (collect 6)</option>
            <option value={6}>6 — classic (collect 12)</option>
            <option value={9}>9 — marathon (collect 18)</option>
          </select>
        </label>
        <label className="field">
          Bot difficulty
          <select value={difficulty} onChange={(e) => update({ difficulty: e.target.value as BotDifficulty })}>
            <option value="rookie">Rookie — overbids, occasional mistakes</option>
            <option value="regular">Regular — sensible bids, feeds its partner</option>
            <option value="expert">Expert — counts every card, plays the endgame out</option>
          </select>
        </label>
        <button
          type="button"
          className="btn btn-primary"
          onClick={() => onPlaySolo(name || 'You', baseCards, difficulty)}
        >
          {saved ? 'Start a new game' : 'Play vs Bots'}
        </button>
      </div>

      <div className="home-section">
        <h2>Online multiplayer</h2>
        <p className="section-note">Play with up to 3 friends in real time, each on their own device. Empty seats are filled by bots.</p>
        <button
          type="button"
          className="btn btn-secondary"
          onClick={() => onGoOnline(name || 'You')}
          disabled={!online}
        >
          Play Online
        </button>
        {!online && <p className="offline-note">You're offline — single player still works.</p>}
      </div>
      </div>

      <p className="version-line">
        Version {__APP_VERSION__}
        {!__IOS_APP__ && ` · build ${__BUILD_SHA__} · ${__BUILD_DATE__}`}
      </p>
      <p className="version-line">
        <button type="button" className="btn-link" onClick={() => setShowLicenses(true)}>
          Acknowledgements
        </button>
        {' · '}
        <a className="btn-link" href={`${PAGES}privacy.html`} target="_blank" rel="noreferrer">
          Privacy
        </a>
        {' · '}
        <a className="btn-link" href={`${PAGES}support.html`} target="_blank" rel="noreferrer">
          Support
        </a>
      </p>

      {showRules && <RulesPanel onClose={closeRules} onGuided={() => onGuided(name || 'You')} />}
      {showStats && <StatsPanel onClose={closeStats} />}
      {showLicenses && <LicensesPanel onClose={closeLicenses} />}
    </div>
  );
}
