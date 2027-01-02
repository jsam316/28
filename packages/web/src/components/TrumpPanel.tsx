import { type Card, cardId } from '@twenty-eight/engine';
import type { Guide } from '../utils/guidedGame';
import { PlayingCard } from './Card';

interface TrumpPanelProps {
  hand: Card[];
  bidAmount: number;
  onChoose: (card: Card) => void;
  guide?: Guide;
}

export function TrumpPanel({ hand, bidAmount, onChoose, guide }: TrumpPanelProps) {
  return (
    <div className="trump-panel">
      {!guide && <h3>You lead the bidding at {bidAmount}. Tap a card to set aside as your trump — its suit stays hidden until called.</h3>}
      <div className="trump-panel-hand">
        {hand.map((c) => (
          <PlayingCard key={`${c.rank}${c.suit}`} card={c} size="md" disabled={guide !== undefined && guide.card !== cardId(c)} onClick={() => onChoose(c)} />
        ))}
      </div>
    </div>
  );
}
