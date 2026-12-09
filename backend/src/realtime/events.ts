/** Documented / internal Socket.IO path (verify scripts + OpenAPI). */
export const SOCKET_PATH = "/realtime" as const;

/**
 * Additional path matching the default Socket.IO client (frontend omits `path`).
 * Both paths share the same auth + room handlers.
 */
export const SOCKET_PATH_DEFAULT = "/socket.io" as const;

export const SOCKET_EVENTS = {
  JOIN_EVENT: "join_event",
  /** Frontend gate client alias for JOIN_EVENT */
  JOIN_GATE_ROOM: "join_gate_room",
  LEAVE_EVENT: "leave_event",
  /** Frontend gate client alias for LEAVE_EVENT */
  LEAVE_GATE_ROOM: "leave_gate_room",
  ATTENDANCE_UPDATE: "attendance_update",
  NOTIFICATION: "notification",
} as const;

export const SOCKET_ROOMS = {
  user: (userId: number | string) => `user:${userId}`,
  event: (eventId: number | string) => `event:${eventId}`,
} as const;
