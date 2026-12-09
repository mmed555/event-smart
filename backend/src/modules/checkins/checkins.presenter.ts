import type { VerifySuccessResult } from "./checkins.service.js";
import { AppError } from "../../common/errors.js";

export type GateUiCode = "ADMIT" | "DUPLICATE" | "INVALID" | "REVOKED";

const REASON_TO_UI: Record<string, GateUiCode> = {
  ALREADY_USED: "DUPLICATE",
  CANCELLED: "REVOKED",
  FORGED: "INVALID",
  EXPIRED: "INVALID",
  NOT_OPEN_YET: "INVALID",
  NOT_YOUR_EVENT: "INVALID",
};

const GATE_BUSINESS_CODES = new Set(Object.keys(REASON_TO_UI));

export function isGateBusinessError(err: unknown): err is AppError {
  return err instanceof AppError && GATE_BUSINESS_CODES.has(err.code);
}

export function presentGateSuccess(result: VerifySuccessResult) {
  return {
    valid: true as const,
    message: "Ticket admitted",
    code: "ADMIT" as const,
    ticket: {
      id: String(result.ticket.id),
      bookingId: "",
      eventId: 0,
      eventTitle: "",
      eventDate: "",
      eventTime: "",
      venue: "",
      city: "",
      seat: "",
      tierName: result.ticket.ticketTypeName,
      status: "Used" as const,
      qrToken: "",
      attendeeName: result.attendeeName,
      gate: "",
    },
    attendeeName: result.attendeeName,
    checkedInCount: result.checkedInCount,
    capacity: result.capacity,
    admittedCount: result.checkedInCount,
  };
}

export function presentGateFailure(err: AppError) {
  const code = REASON_TO_UI[err.code] ?? "INVALID";
  return {
    valid: false as const,
    message: err.message,
    code,
    reason: err.code,
    ...(err.data && typeof err.data === "object" ? err.data : {}),
  };
}
