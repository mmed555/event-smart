import type { BookingStatus as PrismaBookingStatus, TicketStatus as PrismaTicketStatus } from "../../generated/prisma/client.js";

export type PublicBookingStatus = "Pending" | "Confirmed" | "Cancelled" | "Completed" | "Expired";
export type PublicTicketStatus = "Reserved" | "Confirmed" | "Used" | "Cancelled";

const BOOKING_STATUS_TO_PUBLIC: Record<PrismaBookingStatus, PublicBookingStatus> = {
  PENDING: "Pending",
  CONFIRMED: "Confirmed",
  CANCELLED: "Cancelled",
  EXPIRED: "Expired",
  COMPLETED: "Completed",
};

const TICKET_STATUS_TO_PUBLIC: Record<PrismaTicketStatus, PublicTicketStatus> = {
  RESERVED: "Reserved",
  CONFIRMED: "Confirmed",
  USED: "Used",
  CANCELLED: "Cancelled",
};

type TicketSource = {
  id: number;
  ticketCode: string;
  status: PrismaTicketStatus;
  ticketTypeId: number;
  ticketType?: { name?: string; price?: number | { toString(): string } } | null;
  qrTicket?: { token?: string | null } | null;
};

type BookingSource = {
  id: number;
  eventId: number;
  totalAmount: number | { toString(): string };
  status: PrismaBookingStatus;
  createdAt: Date;
  event?: {
    id: number;
    title: string;
    startAt: Date;
    endAt?: Date;
    format?: string;
    venue?: { name?: string; city?: string } | null;
  } | null;
  items?: Array<{
    quantity: number;
    unitPrice: number | { toString(): string };
    ticketTypeId: number;
    ticketType?: { name?: string } | null;
  }>;
  tickets?: TicketSource[];
};

function num(v: number | { toString(): string }): number {
  return typeof v === "number" ? v : Number(v);
}

function dateOnly(d: Date): string {
  return d.toISOString().slice(0, 10);
}

function timeOnly(d: Date): string {
  return d.toISOString().slice(11, 16);
}

export function presentPublicBooking(
  booking: BookingSource,
  attendee: { name: string; email: string }
) {
  const firstItem = booking.items?.[0];
  const quantity = booking.items?.reduce((sum, i) => sum + i.quantity, 0) ?? 0;
  const unitPrice = firstItem ? num(firstItem.unitPrice) : 0;
  const firstQr = booking.tickets?.find((t) => t.qrTicket?.token)?.qrTicket?.token;

  return {
    id: String(booking.id),
    eventId: booking.eventId,
    eventTitle: booking.event?.title ?? "",
    eventDate: booking.event?.startAt ? dateOnly(booking.event.startAt) : "",
    venue: booking.event?.venue?.name ?? "",
    tierName: firstItem?.ticketType?.name ?? firstItem?.ticketTypeId?.toString() ?? "",
    quantity,
    unitPrice,
    total: num(booking.totalAmount),
    status: BOOKING_STATUS_TO_PUBLIC[booking.status],
    createdAt: dateOnly(booking.createdAt),
    ...(firstQr ? { qrToken: firstQr } : {}),
    attendeeName: attendee.name,
    attendeeEmail: attendee.email,
  };
}

export function presentDigitalTickets(
  booking: BookingSource,
  attendee: { name: string }
) {
  const event = booking.event;
  const startAt = event?.startAt;
  return (booking.tickets ?? []).map((ticket, index) => {
    const tierName =
      ticket.ticketType?.name ??
      booking.items?.find((i) => i.ticketTypeId === ticket.ticketTypeId)?.ticketType?.name ??
      "";
    return {
      id: String(ticket.id),
      bookingId: String(booking.id),
      eventId: booking.eventId,
      eventTitle: event?.title ?? "",
      eventDate: startAt ? dateOnly(startAt) : "",
      eventTime: startAt ? timeOnly(startAt) : "",
      venue: event?.venue?.name ?? "",
      city: event?.venue?.city ?? "",
      seat: `GA-${index + 1}`,
      tierName,
      status: TICKET_STATUS_TO_PUBLIC[ticket.status],
      qrToken: ticket.qrTicket?.token ?? "",
      attendeeName: attendee.name,
      gate: "",
    };
  });
}

export function presentFeBookingBundle(
  booking: BookingSource,
  attendee: { name: string; email: string }
) {
  return {
    booking: presentPublicBooking(booking, attendee),
    tickets: presentDigitalTickets(booking, attendee),
  };
}
