import { useState } from 'react';
import { type ShareResult, inviteLink, shareInvite } from '../native/invite';

// Opens the share sheet with a link to the room, or copies it where the
// browser has no share sheet.
export function InviteButton({ roomCode }: { roomCode: string }) {
  const [result, setResult] = useState<ShareResult | null>(null);
  return (
    <>
      <button type="button" className="btn btn-primary" onClick={() => void shareInvite(roomCode).then(setResult)}>
        Invite friends
      </button>
      <p className="section-note" role="status">
        {result === 'copied' && 'Invite copied. Paste it to your friends.'}
        {result === 'failed' && `Send your friends this link: ${inviteLink(roomCode)}`}
      </p>
    </>
  );
}
