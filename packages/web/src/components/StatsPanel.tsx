import { useEffect, useRef, useState } from 'react';
import { openGameCenter } from '../native/gameCenter';
import { loadStats } from '../utils/stats';
import type { Stats, Tally } from '../utils/tally';

interface StatsPanelProps {
  onClose: () => void;
}

const TABS: { key: keyof Stats; label: string }[] = [
  { key: 'all', label: 'All' },
  { key: 'solo', label: 'Solo' },
  { key: 'online', label: 'Online' },
];

const share = (part: number, whole: number) => (whole ? `${Math.round((part / whole) * 100)}%` : '–');

function Figure({ value, label, note }: { value: string | number; label: string; note?: string }) {
  return (
    <div className="stat">
      <dt>{label}</dt>
      <dd>
        <strong>{value}</strong>
        {note && <span>{note}</span>}
      </dd>
    </div>
  );
}

function Figures({ tally }: { tally: Tally }) {
  return (
    <>
      <h3>Rounds</h3>
      <dl className="stat-grid">
        <Figure value={tally.rounds} label="Played" />
        <Figure value={share(tally.won, tally.rounds)} label="Win rate" note={`${tally.won} won`} />
        <Figure value={tally.bestStreak} label="Best streak" note={`${tally.streak} now`} />
      </dl>
      <h3>Your bids</h3>
      <dl className="stat-grid">
        <Figure value={tally.bids} label="Called" />
        <Figure value={share(tally.bidsMade, tally.bids)} label="Success" note={`${tally.bidsMade} made`} />
        <Figure value={tally.highestBid || '–'} label="Highest made" />
      </dl>
      <h3>Your side</h3>
      <dl className="stat-grid stat-pair">
        <Figure value={tally.fullKais} label="Full kai" />
        <Figure value={tally.breaks} label="Times you broke the other side" />
      </dl>
    </>
  );
}

export function StatsPanel({ onClose }: StatsPanelProps) {
  const closeRef = useRef<HTMLButtonElement>(null);
  const [stats] = useState(loadStats);
  const [tab, setTab] = useState<keyof Stats>('all');
  const [signedOut, setSignedOut] = useState(false);

  useEffect(() => {
    closeRef.current?.focus();
    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'Escape') onClose();
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [onClose]);

  return (
    <div className="overlay" onClick={onClose}>
      <div
        className="overlay-card rules-card"
        role="dialog"
        aria-modal="true"
        aria-labelledby="stats-title"
        onClick={(e) => e.stopPropagation()}
      >
        <div className="rules-header">
          <h2 id="stats-title">Your statistics</h2>
          <button ref={closeRef} type="button" className="icon-btn" onClick={onClose} aria-label="Close statistics">
            <span aria-hidden="true">✕</span>
          </button>
        </div>
        <div className="rules-body">
          <div className="stat-tabs" role="group" aria-label="Which games to show">
            {TABS.map(({ key, label }) => (
              <button key={key} type="button" aria-pressed={tab === key} onClick={() => setTab(key)}>
                {label}
              </button>
            ))}
          </div>
          <Figures tally={stats[tab]} />
          {__IOS_APP__ && (
            <div className="stat-game-center">
              <button
                type="button"
                className="btn btn-secondary"
                onClick={() => void openGameCenter().then((opened) => setSignedOut(!opened))}
              >
                Game Center
              </button>
              {signedOut && (
                <p role="status" ref={(el) => el?.scrollIntoView({ block: 'nearest' })}>
                  To see leaderboards and achievements, sign in to Game Center in the Settings app.
                </p>
              )}
            </div>
          )}
          <p className="stat-note">
            {stats.all.rounds === 0
              ? 'Finish a round and it will be counted here.'
              : __IOS_APP__
                ? 'Kept on this device. If you use Game Center, your leaderboard scores and achievements are sent there too.'
                : 'Kept in this browser only. Void rounds are not counted.'}
          </p>
        </div>
      </div>
    </div>
  );
}
