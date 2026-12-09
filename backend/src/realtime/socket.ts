import type { Server as HttpServer } from "node:http";
import { Server as SocketIOServer, Socket } from "socket.io";
import jwt from "jsonwebtoken";
import { env } from "../config/env.js";
import { prisma } from "../lib/prisma.js";
import {
  SOCKET_EVENTS,
  SOCKET_PATH,
  SOCKET_PATH_DEFAULT,
  SOCKET_ROOMS,
} from "./events.js";

export interface AttendanceUpdatePayload {
  eventId: number;
  checkedInCount: number;
  totalCapacity: number;
  /** Frontend AttendanceUpdatePayload alias for checkedInCount */
  admittedCount: number;
  ticketId?: string;
  attendeeName?: string;
  timestamp?: string;
}

interface SocketUser {
  id: number;
  role: string;
}

let ioPrimary: SocketIOServer | null = null;
let ioDefault: SocketIOServer | null = null;

function corsOriginCallback(
  origin: string | undefined,
  callback: (err: Error | null, allow?: boolean) => void
) {
  if (!origin) {
    callback(null, true);
    return;
  }
  const rawOrigins =
    process.env.CORS_ORIGINS !== undefined ? process.env.CORS_ORIGINS : env.CORS_ORIGINS;
  const allowlist = rawOrigins
    .split(",")
    .map((o) => o.trim())
    .filter((o) => o.length > 0 && o !== "*");
  callback(null, allowlist.includes(origin));
}

function extractHandshakeToken(socket: Socket): string | null {
  const authToken = socket.handshake.auth?.token;
  if (typeof authToken === "string" && authToken.trim()) return authToken.trim();

  const queryToken = socket.handshake.query?.token;
  if (typeof queryToken === "string" && queryToken.trim()) return queryToken.trim();
  if (Array.isArray(queryToken) && typeof queryToken[0] === "string" && queryToken[0].trim()) {
    return queryToken[0].trim();
  }

  const header = socket.handshake.headers.authorization;
  if (typeof header === "string" && header.startsWith("Bearer ")) {
    const bearer = header.slice("Bearer ".length).trim();
    if (bearer) return bearer;
  }

  return null;
}

async function authenticateSocket(socket: Socket, next: (err?: Error) => void) {
  try {
    const token = extractHandshakeToken(socket);
    if (!token) {
      return next(new Error("Authentication token required"));
    }

    let decoded: jwt.JwtPayload;
    try {
      decoded = jwt.verify(token, env.JWT_SECRET) as jwt.JwtPayload;
    } catch {
      return next(new Error("Invalid or expired token"));
    }

    const userId = Number(decoded.sub);
    if (!userId) {
      return next(new Error("Invalid token payload"));
    }

    const user = await prisma.user.findUnique({
      where: { id: userId },
      select: { id: true, status: true, role: { select: { name: true } } },
    });

    if (!user || user.status === "SUSPENDED") {
      return next(new Error("Account is inactive or suspended"));
    }

    socket.data.user = { id: user.id, role: user.role.name } as SocketUser;
    next();
  } catch {
    next(new Error("Authentication failed"));
  }
}

async function handleJoinEvent(
  socket: Socket,
  data: { eventId: number },
  ack?: (res: { success: boolean; error?: string }) => void
) {
  try {
    const eventId = Number(data?.eventId);
    if (!eventId) {
      ack?.({ success: false, error: "Invalid eventId" });
      return;
    }

    const user: SocketUser = socket.data.user;
    const event = await prisma.event.findUnique({
      where: { id: eventId },
      select: { id: true, organizerId: true },
    });

    if (!event) {
      ack?.({ success: false, error: "Event not found" });
      return;
    }

    const isOwner = user.id === event.organizerId;
    const isAdmin = user.role === "ADMIN";

    if (!isOwner && !isAdmin) {
      ack?.({ success: false, error: "Not authorized to join event room" });
      return;
    }

    await socket.join(SOCKET_ROOMS.event(eventId));
    ack?.({ success: true });
  } catch {
    ack?.({ success: false, error: "Failed to join event room" });
  }
}

async function handleLeaveEvent(
  socket: Socket,
  data: { eventId: number },
  ack?: (res: { success: boolean; error?: string }) => void
) {
  try {
    const eventId = Number(data?.eventId);
    if (!eventId) {
      ack?.({ success: false, error: "Invalid eventId" });
      return;
    }
    await socket.leave(SOCKET_ROOMS.event(eventId));
    ack?.({ success: true });
  } catch {
    ack?.({ success: false, error: "Failed to leave event room" });
  }
}

function wireConnectionHandlers(server: SocketIOServer) {
  server.use(authenticateSocket);

  server.on("connection", (socket: Socket) => {
    const user: SocketUser = socket.data.user;
    if (user?.id) {
      socket.join(SOCKET_ROOMS.user(user.id));
    }

    socket.on(SOCKET_EVENTS.JOIN_EVENT, (data, ack) => handleJoinEvent(socket, data, ack));
    socket.on(SOCKET_EVENTS.JOIN_GATE_ROOM, (data, ack) => handleJoinEvent(socket, data, ack));
    socket.on(SOCKET_EVENTS.LEAVE_EVENT, (data, ack) => handleLeaveEvent(socket, data, ack));
    socket.on(SOCKET_EVENTS.LEAVE_GATE_ROOM, (data, ack) => handleLeaveEvent(socket, data, ack));
  });
}

function createIo(httpServer: HttpServer, path: string): SocketIOServer {
  const server = new SocketIOServer(httpServer, {
    path,
    maxHttpBufferSize: 16 * 1024,
    pingTimeout: 20000,
    pingInterval: 25000,
    cors: {
      origin: corsOriginCallback,
      methods: ["GET", "POST"],
      credentials: true,
    },
  });
  wireConnectionHandlers(server);
  return server;
}

export function initSocketServer(httpServer: HttpServer): SocketIOServer {
  ioPrimary = createIo(httpServer, SOCKET_PATH);
  // Frontend socketService omits `path` → Socket.IO default `/socket.io`
  ioDefault = createIo(httpServer, SOCKET_PATH_DEFAULT);
  return ioPrimary;
}

export function getSocketServer(): SocketIOServer | null {
  return ioPrimary;
}

/**
 * Broadcasts attendance update to room `event:{eventId}` on both Socket.IO paths.
 * Safe no-op if socket server is not initialized.
 */
export function emitAttendanceUpdate(
  eventId: number,
  payload: Omit<AttendanceUpdatePayload, "admittedCount"> &
    Partial<Pick<AttendanceUpdatePayload, "admittedCount" | "ticketId" | "attendeeName" | "timestamp">>
): void {
  const fullPayload: AttendanceUpdatePayload = {
    eventId: payload.eventId,
    checkedInCount: payload.checkedInCount,
    totalCapacity: payload.totalCapacity,
    admittedCount: payload.admittedCount ?? payload.checkedInCount,
    ...(payload.ticketId !== undefined ? { ticketId: payload.ticketId } : {}),
    ...(payload.attendeeName !== undefined ? { attendeeName: payload.attendeeName } : {}),
    timestamp: payload.timestamp ?? new Date().toISOString(),
  };

  const room = SOCKET_ROOMS.event(eventId);
  ioPrimary?.to(room).emit(SOCKET_EVENTS.ATTENDANCE_UPDATE, fullPayload);
  ioDefault?.to(room).emit(SOCKET_EVENTS.ATTENDANCE_UPDATE, fullPayload);
}

/**
 * Emits realtime event to room `user:{userId}` on both Socket.IO paths.
 */
export function emitToUser(userId: number, event: string, payload: unknown): void {
  const room = SOCKET_ROOMS.user(userId);
  ioPrimary?.to(room).emit(event, payload);
  ioDefault?.to(room).emit(event, payload);
}
