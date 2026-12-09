import { z } from "zod";
import { env } from "../../config/env.js";
import { paginationSchema } from "../../common/pagination.js";

const BOOKING_STATUSES = ["PENDING", "CONFIRMED", "CANCELLED", "EXPIRED", "COMPLETED"] as const;
const TICKET_STATUSES = ["RESERVED", "CONFIRMED", "USED", "CANCELLED"] as const;

export const bookingItemInputSchema = z.object({
  ticketTypeId: z.coerce.number().int().positive({ message: "ticketTypeId must be a positive integer" }),
  quantity: z.coerce.number().int().min(1, { message: "quantity must be at least 1" }),
});

const createBookingCanonicalSchema = z
  .object({
    eventId: z.coerce.number().int().positive({ message: "eventId must be a positive integer" }),
    items: z.array(bookingItemInputSchema).min(1, { message: "items must contain at least one ticket type" }),
    totalAmount: z.any().optional(), // ignored, computed on server
    /** When true (or inferred from FE body), create+pay and return { booking, tickets }. */
    confirmImmediately: z.boolean().optional(),
    attendees: z
      .array(
        z.object({
          name: z.string().trim().min(1).optional(),
          email: z.string().trim().email().optional(),
        })
      )
      .optional(),
  })
  .refine(
    (v) => {
      const ids = v.items.map((i) => i.ticketTypeId);
      return new Set(ids).size === ids.length;
    },
    { message: "Duplicate ticketTypeId in booking items is not allowed", path: ["items"] }
  )
  .refine(
    (v) => {
      const totalQuantity = v.items.reduce((sum, item) => sum + item.quantity, 0);
      return totalQuantity <= env.MAX_TICKETS_PER_BOOKING;
    },
    {
      message: `Total quantity cannot exceed maximum allowed per booking (${env.MAX_TICKETS_PER_BOOKING})`,
      path: ["items"],
    }
  );

/**
 * Accepts either:
 * - Canonical: `{ eventId, items: [{ ticketTypeId, quantity }] }`
 * - Frontend: `{ eventId, tierId, quantity, attendees? }` → mapped to items + confirmImmediately
 */
export const createBookingSchema = z.preprocess((raw) => {
  if (!raw || typeof raw !== "object" || Array.isArray(raw)) return raw;
  const body = raw as Record<string, unknown>;
  if (Array.isArray(body.items)) {
    return body;
  }
  if (body.tierId != null && body.quantity != null) {
    return {
      eventId: body.eventId,
      items: [{ ticketTypeId: body.tierId, quantity: body.quantity }],
      confirmImmediately: true,
      attendees: body.attendees,
    };
  }
  return body;
}, createBookingCanonicalSchema);

export type CreateBookingInput = z.infer<typeof createBookingCanonicalSchema>;

export const payBookingSchema = z
  .object({
    method: z.enum(["MOCK", "STRIPE"]).default("MOCK"),
    simulate: z.enum(["success", "fail"]).optional(),
  })
  .strict()
  .refine(
    (v) => v.simulate !== "fail" || env.NODE_ENV !== "production",
    { message: "Simulate failure is only allowed outside production environment", path: ["simulate"] }
  );

export type PayBookingInput = z.infer<typeof payBookingSchema>;

export const listBookingsQuerySchema = paginationSchema.extend({
  status: z.enum(BOOKING_STATUSES).optional(),
});

export type ListBookingsQuery = z.infer<typeof listBookingsQuerySchema>;

export const listTicketsQuerySchema = paginationSchema.extend({
  status: z.enum(TICKET_STATUSES).optional(),
});

export type ListTicketsQuery = z.infer<typeof listTicketsQuerySchema>;
