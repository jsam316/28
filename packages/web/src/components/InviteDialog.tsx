import { useEffect, useRef, useState } from 'react';
import { appLink } from '../native/invite';
import { loadJSON } from '../utils/storage';

interface InviteDialogProps {
  roomCode: string;
  // True when accepting means giving up a seat at another online table.
  leavesTable: boolean;
  onJoin: (name: string) => void;
  onClose: () => void;
}

// iPads report themselves as Macs, but only iPads have a touch screen.
const onIPhoneOrIPad = /iPhone|iPad/.test(navigator.userAgent) || (/Mac/.test(navigator.userAgent) && navigator.maxTouchPoints > 1);

// Shown when someone opens an invite link, over whatever is on screen.
export function InviteDialog({ roomCode, leavesTable, onJoin, onClose }: InviteDialogProps) {
  const [name, setName] = useState(() => loadJSON<{ name?: string }>('settings', {}).name ?? '');
  const inputRef = useRef<HTMLInputElement>(null);

  useEffect(() => {
    inputRef.current?.focus();
    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'Escape') onClose();
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [onClose]);

  return (
    <div className="overlay invite-overlay">
      <form
        className="overlay-card invite-card"
        role="dialog"
        aria-modal="true"
        aria-labelledby="invite-title"
        onSubmit={(e) => {
          e.preventDefault();
          onJoin(name.trim() || 'You');
        }}
      >
        <h2 id="invite-title">You're invited to play</h2>
        <p>
          Room <strong>{roomCode}</strong>
          {leavesTable && '. Joining leaves the table you are at now.'}
        </p>
        <label className="field">
          Your name
          <input
            ref={inputRef}
            type="text"
            value={name}
            maxLength={20}
            placeholder="Enter your name"
            onChange={(e) => setName(e.target.value)}
          />
        </label>
        <button type="submit" className="btn btn-primary">
          Join room
        </button>
        {!__IOS_APP__ && onIPhoneOrIPad && (
          <a className="btn-link" href={appLink(roomCode)}>
            Have the Kunukku 28 app? Open it there
          </a>
        )}
        <button type="button" className="btn-link" onClick={onClose}>
          Not now
        </button>
      </form>
    </div>
  );
}
