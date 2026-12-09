import { io, Socket } from 'socket.io-client';

const SOCKET_URL = import.meta.env.VITE_SOCKET_URL || 'http://localhost:5000';

let socket: Socket | null = null;

export interface AttendanceUpdatePayload {
  eventId: number;
  ticketId: string;
  attendeeName: string;
  admittedCount: number;
  totalCapacity: number;
  timestamp: string;
}

function readAccessToken(): string | undefined {
  const token = localStorage.getItem('eviq-jwt-token');
  return token && token.trim() ? token.trim() : undefined;
}

export const getSocket = (): Socket => {
  if (!socket) {
    // Backend dual-mounts `/socket.io` (default) and `/realtime`.
    // Prefer default path so this client needs no custom `path` option.
    socket = io(SOCKET_URL, {
      autoConnect: false,
      reconnection: true,
      reconnectionAttempts: 5,
      reconnectionDelay: 1000,
      transports: ['websocket', 'polling'],
      auth: (cb) => {
        cb({ token: readAccessToken() });
      },
    });

    socket.on('connect', () => {
      console.info('[Socket.IO] Connected to gate server');
    });

    socket.on('disconnect', (reason) => {
      console.warn('[Socket.IO] Disconnected:', reason);
    });

    socket.on('connect_error', (err) => {
      console.warn('[Socket.IO] Connection error (Backend may be offline):', err.message);
    });
  }
  return socket;
};

export const joinGateRoom = (eventId: number) => {
  const s = getSocket();
  if (!s.connected) {
    s.connect();
  }
  s.emit('join_gate_room', { eventId });
};

export const leaveGateRoom = (eventId: number) => {
  if (socket && socket.connected) {
    socket.emit('leave_gate_room', { eventId });
  }
};

export const onAttendanceUpdate = (callback: (data: AttendanceUpdatePayload) => void) => {
  const s = getSocket();
  const handler = (data: AttendanceUpdatePayload & { checkedInCount?: number }) => {
    callback({
      eventId: data.eventId,
      ticketId: data.ticketId ?? '',
      attendeeName: data.attendeeName ?? '',
      admittedCount: data.admittedCount ?? data.checkedInCount ?? 0,
      totalCapacity: data.totalCapacity,
      timestamp: data.timestamp ?? new Date().toISOString(),
    });
  };
  s.on('attendance_update', handler);
  return () => {
    s.off('attendance_update', handler);
  };
};

export default {
  getSocket,
  joinGateRoom,
  leaveGateRoom,
  onAttendanceUpdate,
};
