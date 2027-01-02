import { isRaisingOverPartner, minNextBid, type BiddingState, type Player, type Seat } from '@twenty-eight/engine';

import type { Guide } from '../utils/guidedGame';

interface BiddingPanelProps {
  bidding: BiddingState;
  you: Seat;
  players: Player[];
  secondBatchDealt: boolean;
  canDemandRedeal: boolean;
  onBid: (value: 'pass' | number) => void;
  onRedeal: () => void;
  guide?: Guide;
}

export function BiddingPanel({
  bidding,
  you,
  players,
  secondBatchDealt,
  canDemandRedeal,
  onBid,
  onRedeal,
  guide,
}: BiddingPanelProps) {
  const isYourTurn = bidding.turnSeat === you && !bidding.passed[you];
  // The opener may not pass: with no bid or pass yet in round one, the only
  // choices are to open at the minimum (or redeal a pointless hand).
  const mustOpen = !secondBatchDealt && bidding.history.length === 0;
  // Raising over your own partner's standing bid requires at least 20.
  const raisingOverPartner = isRaisingOverPartner(bidding, you);
  const nextBid = minNextBid(bidding.currentBid, bidding.minBid, secondBatchDealt, raisingOverPartner);
  const options: number[] = [];
  for (let v = nextBid; v <= Math.min(bidding.maxBid, nextBid + 5); v++) options.push(v);
  // A guide allows one answer, so only that one is offered.
  const offered = (value: 'pass' | number) => !guide || guide.bid === value;

  const turnName = players.find((p) => p.seat === bidding.turnSeat)?.name ?? '';
  const passLabel = secondBatchDealt && bidding.currentBidderSeat === you ? 'Hold my bid' : 'Pass';

  return (
    <div className="bidding-panel">
      <div className="bidding-stage">
        {secondBatchDealt ? 'Second round — bids of 24 to 28, or let it stand' : 'First round — bidding opens at 14'}
        {!guide && <div className="bidding-stakes-note">Stakes: 20–23 bids double (2 cards), 24+ quadruple (4 cards)</div>}
      </div>
      <div className="bidding-status">
        <strong>{bidding.currentBid === null ? 'No bid yet' : `Current bid: ${bidding.currentBid}`}</strong>
        {bidding.currentBidderSeat !== null && (
          <span> by {players.find((p) => p.seat === bidding.currentBidderSeat)?.name}</span>
        )}
        <div className="bidding-turn">{isYourTurn ? 'Your turn to bid' : `Waiting for ${turnName}...`}</div>
      </div>
      {canDemandRedeal && (
        <div className="redeal-offer">
          <div className="redeal-note">Your four cards hold no points — you may throw the hand in.</div>
          <button type="button" className="btn btn-danger btn-redeal" onClick={onRedeal}>
            Demand a redeal
          </button>
        </div>
      )}
      {isYourTurn && mustOpen && !guide && (
        <div className="bidding-stakes-note">You open the bidding — you must bid (no passing).</div>
      )}
      {isYourTurn && raisingOverPartner && !secondBatchDealt && (
        <div className="bidding-stakes-note">Raising over your partner — minimum bid 20.</div>
      )}
      {isYourTurn && (
        <div className="bidding-actions">
          {!mustOpen && offered('pass') && (
            <button type="button" className="btn btn-pass" onClick={() => onBid('pass')}>
              {passLabel}
            </button>
          )}
          {options.filter(offered).map((v) => (
            <button key={v} type="button" className="btn btn-bid" onClick={() => onBid(v)}>
              Bid {v}
            </button>
          ))}
          {bidding.maxBid > nextBid + 5 && offered(bidding.maxBid) && (
            <button type="button" className="btn btn-bid" onClick={() => onBid(bidding.maxBid)}>
              Bid {bidding.maxBid} (max)
            </button>
          )}
        </div>
      )}
    </div>
  );
}
