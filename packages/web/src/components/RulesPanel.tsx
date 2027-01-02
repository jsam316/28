import { useEffect, useRef } from 'react';

interface RulesPanelProps {
  onClose: () => void;
  // Starts the guided game. Left out at the table, where it would end the game.
  onGuided?: () => void;
}

// The rules of 28 as this app plays them, house rules included. Opened from
// the home screen and from the table.
export function RulesPanel({ onClose, onGuided }: RulesPanelProps) {
  const closeRef = useRef<HTMLButtonElement>(null);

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
        aria-labelledby="rules-title"
        onClick={(e) => e.stopPropagation()}
      >
        <div className="rules-header">
          <h2 id="rules-title">How to play 28</h2>
          <button ref={closeRef} type="button" className="icon-btn" onClick={onClose} aria-label="Close rules">
            <span aria-hidden="true">✕</span>
          </button>
        </div>
        <div className="rules-body">
          {onGuided && (
            <button type="button" className="btn btn-secondary rules-guided" onClick={onGuided}>
              Learn by playing a guided game
            </button>
          )}
          <section>
            <h3>The deck and the points</h3>
            <p>
              32 cards, 7 to Ace, four players in two partnerships sitting opposite each other. In every suit the
              order is <strong>J, 9, A, 10, K, Q, 8, 7</strong>. Jacks are worth 3, nines 2, aces and tens 1, the rest
              nothing: 28 points in all.
            </p>
          </section>

          <section>
            <h3>Dealing and the first bidding round</h3>
            <p>
              Deal and play go <strong>counter-clockwise</strong>. Each player gets four cards. The player to the
              dealer's right opens and <strong>must bid at least 14</strong> (if all four of their cards are K, Q, 8 or
              7 they may demand a redeal instead). Bidding goes round to the right; each bid must beat the last and there is no cap short of 28. Once you pass you are out for the round.
            </p>
            <p>
              To raise over your own partner's bid you must bid <strong>at least 20</strong>.
            </p>
          </section>

          <section>
            <h3>Setting the trump aside</h3>
            <p>
              Every time someone takes the lead in the bidding they immediately choose one card from their hand and place
              it face down beside them: that card's suit is the trump, known only to them. If they are outbid, the card
              goes back into their hand and the new leader sets one aside.
            </p>
          </section>

          <section>
            <h3>The second bidding round</h3>
            <p>
              Four more cards are dealt to everyone (a hand with all four Jacks is shown and the deal is thrown in). Any
              player may now raise the bid to <strong>24 or more</strong>; the standing bidder may let their bid stand.
              Whoever holds the bid at the end is the declarer; the player to the dealer's right leads the first kai.
            </p>
          </section>

          <section>
            <h3>Playing a kai (trick)</h3>
            <p>
              You must follow suit if you can. The set-aside trump card stays out of the declarer's hand and does not
              count for following suit. Until the trump is called, <strong>trumps have no power</strong>: the highest card
              of the suit led wins the kai. The winner leads the next kai. While the trump is still concealed the
              declarer may not lead the trump suit, unless they hold no other suit or another player has already led
              it.
            </p>
            <p>
              A player who cannot follow suit may <strong>call for the trump</strong>. The declarer shows the card, it
              returns to their hand, and from then on the trump suit beats everything. The caller must play a trump to
              that kai if they hold one; after that, trumping is never compulsory. Once a kai has been trumped, a player
              who cannot follow suit must either <strong>overtrump</strong> or discard another suit; a lower trump is
              not allowed unless it is all they hold. A trump-suit card discarded before
              the call was just a discard and never counts as a trump, but when the trump suit itself was led the
              highest trump in the kai wins it. If nobody has called for the trump by the end of the seventh kai, the
              round is <strong>void</strong>: nothing is scored and the same dealer deals again.
            </p>
          </section>

          <section>
            <h3>Making the bid</h3>
            <p>
              The declaring side must capture at least as many points as their bid. The moment the defenders have
              captured more than 28 minus the bid, the round ends: the bid can no longer be made. A made bid plays out to
              the end so a <strong>full kai</strong> (all eight kai) can be claimed.
            </p>
          </section>

          <section>
            <h3>Base cards and stakes</h3>
            <p>
              Each side starts with a stack of base cards (3, 6 or 9). The losing side of every round hands base cards to
              the winners: <strong>one card</strong> for a bid under 20, <strong>two</strong> for 20 to 23 and{' '}
              <strong>four</strong> for 24 or more. A side that has no base cards left gets one last stand: if it loses again
              while at zero it is <strong>broken</strong>, the base cards are shared out again at the starting split,
              and play goes on.
            </p>
          </section>

          <section>
            <h3>Kunukku (the ear clip)</h3>
            <p>
              When a side is stripped of its last base card, both partners wear a kunukku clip. A clip is shed only by
              winning the bid as declarer and making it: a made bid frees one clip per base card staked, starting with
              the bidder. A clipped bidder who fails their bid sinks deeper and takes a second clip (or passes it to the
              partner once both ears are full). Clips stay on through a break until they are shed.
            </p>
          </section>

          {!__IOS_APP__ && (
            <section>
              <h3>Keyboard</h3>
              <p>
                Tab moves between cards and buttons; Enter or Space plays. During a kai the keys <strong>1 to 8</strong> play
                the matching card in your hand, and <strong>T</strong> calls for the trump when you may.
              </p>
            </section>
          )}
        </div>
      </div>
    </div>
  );
}
