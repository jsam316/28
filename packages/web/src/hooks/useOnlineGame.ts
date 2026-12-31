import { useCallback, useEffect, useRef, useState } from 'react';
import { PROTOCOL_VERSION, type Card, type PlayerView, type Seat } from '@twenty-eight/engine';
import { getSocket } from '../net/socket';
import { getPlayerId } from '../utils/identity';

export interface RoomSeatInfo {
  seat: Seat;
  name: string | null;
  isBot: boolean;
  connected: boolean;
  ready: boolean;
}

export interface RoomState {
  roomCode: string;
  seats: RoomSeatInfo[];
  started: boolean;
}

// connecting: first contact, not yet seated. reconnecting: we had a seat and
// the socket dropped; socket.io is retrying and the seat is reclaimed on the
// next successful join. error: the room refused us. outdated: this build is too
// old for the server and has to be updated before it can play online.
export type ConnectionStatus = 'connecting' | 'connected' | 'reconnecting' | 'error' | 'outdated';

export function useOnlineGame(name: string, roomCode: string, create = false) {
  const socketRef = useRef(getSocket());
  const [status, setStatus] = useState<ConnectionStatus>('connecting');
  const [error, setError] = useState<string | null>(null);
  const [notice, setNotice] = useState<{ text: string; at: number } | null>(null);
  const [seat, setSeat] = useState<Seat | null>(null);
  const [room, setRoom] = useState<RoomState | null>(null);
  const [view, setView] = useState<PlayerView | null>(null);
  // Set when the server answered with a different (or no) protocol version:
  // it is running an older build and will not apply the rules this client shows.
  const [serverMismatch, setServerMismatch] = useState<string | null>(null);
  const hadSeat = useRef(false);

  useEffect(() => {
    const socket = socketRef.current;
    const playerId = getPlayerId();

    function onConnect() {
      // Only the host's first join may create the room; every rejoin (and
      // every guest) joins an existing one.
      socket.emit('room:join', { roomCode, name, playerId, create: create && !hadSeat.current, protocol: PROTOCOL_VERSION });
    }
    function onJoined({
      seat: s,
      protocol,
      minProtocol,
      commit,
    }: {
      roomCode: string;
      seat: Seat;
      protocol?: number;
      minProtocol?: number;
      commit?: string;
    }) {
      // A newer server that still supports this build is fine: installed apps
      // are often a version behind.
      const compatible =
        protocol === PROTOCOL_VERSION ||
        (protocol !== undefined && minProtocol !== undefined && protocol > PROTOCOL_VERSION && minProtocol <= PROTOCOL_VERSION);
      hadSeat.current = true;
      setSeat(s);
      setStatus('connected');
      setError(null);
      setServerMismatch(
        compatible
          ? null
          : `The game server is running an older build (server ${protocol ?? 'pre-version'}${commit ? ` @ ${commit}` : ''}, app ${PROTOCOL_VERSION}). Online games will not follow the current rules until the server is redeployed from main.`
      );
    }
    function onRoomState(s: RoomState) {
      setRoom(s);
    }
    function onView(v: PlayerView) {
      setView(v);
    }
    function onError({ message }: { message: string }) {
      setError(message);
      setNotice({ text: message, at: Date.now() });
      setStatus((prev) => (prev === 'connected' ? prev : 'error'));
    }
    function onOutdated() {
      setStatus('outdated');
      socket.disconnect();
    }
    function onDisconnect(reason: string) {
      // We hung up ourselves (leaving, or told to update): nothing to retry.
      if (reason === 'io client disconnect') return;
      // A seat we already held survives on the server; keep the table up and
      // show that we are reconnecting rather than throwing the player out.
      if (hadSeat.current) {
        setStatus('reconnecting');
      } else {
        setStatus('connecting');
      }
    }
    function onConnectError(err: Error) {
      // While the socket keeps retrying, stay in connecting/reconnecting; the
      // UI turns a long wait into a "server waking up" hint.
      setError(err.message);
    }

    socket.on('connect', onConnect);
    socket.on('room:joined', onJoined);
    socket.on('room:state', onRoomState);
    socket.on('game:view', onView);
    socket.on('room:error', onError);
    socket.on('room:outdated', onOutdated);
    socket.on('disconnect', onDisconnect);
    socket.on('connect_error', onConnectError);

    if (socket.connected) {
      onConnect();
    } else {
      socket.connect();
    }

    return () => {
      socket.off('connect', onConnect);
      socket.off('room:joined', onJoined);
      socket.off('room:state', onRoomState);
      socket.off('game:view', onView);
      socket.off('room:error', onError);
      socket.off('room:outdated', onOutdated);
      socket.off('disconnect', onDisconnect);
      socket.off('connect_error', onConnectError);
      socket.emit('room:leave', {});
      socket.disconnect();
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [roomCode, name, create]);

  const startGame = useCallback((baseCards: number) => {
    socketRef.current.emit('room:start', { baseCards });
  }, []);

  const setReady = useCallback((ready: boolean) => {
    socketRef.current.emit('room:ready', { ready });
  }, []);

  const bid = useCallback((value: 'pass' | number) => {
    socketRef.current.emit('game:bid', { value });
  }, []);

  const redeal = useCallback(() => {
    socketRef.current.emit('game:redeal', {});
  }, []);

  const pickTrump = useCallback((card: Card) => {
    socketRef.current.emit('game:trump', { card });
  }, []);

  const callTrump = useCallback(() => {
    socketRef.current.emit('game:revealTrump', {});
  }, []);

  const play = useCallback((card: Card) => {
    socketRef.current.emit('game:play', { card });
  }, []);

  const nextRound = useCallback(() => {
    socketRef.current.emit('game:nextRound', {});
  }, []);

  return {
    status,
    error,
    notice,
    serverMismatch,
    seat,
    room,
    view,
    startGame,
    setReady,
    bid,
    redeal,
    pickTrump,
    callTrump,
    play,
    nextRound,
  };
}
