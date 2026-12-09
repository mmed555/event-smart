import crypto from "crypto";
import { prisma } from "../../lib/prisma.js";
import { hashPassword } from "../../common/security.js";

/** Shared mailbox for anonymous discovery chat (treated as ATTENDEE). */
export const GUEST_ATTENDEE_EMAIL = "guest-ai@system.event-smart.local";

/**
 * Ensures a durable Customer row for unauthenticated chat sessions.
 * Conversations remain isolated by `sessionId`; this user only satisfies the FK.
 */
export async function ensureGuestAttendeeCustomerId(): Promise<number> {
  const existing = await prisma.user.findUnique({
    where: { email: GUEST_ATTENDEE_EMAIL },
    select: { id: true, customer: { select: { userId: true } } },
  });

  if (existing) {
    if (!existing.customer) {
      await prisma.customer.create({ data: { userId: existing.id } });
    }
    return existing.id;
  }

  const attendeeRole = await prisma.role.findUnique({ where: { name: "ATTENDEE" } });
  if (!attendeeRole) {
    throw new Error("ATTENDEE role missing — run db seed");
  }

  const passwordHash = await hashPassword(crypto.randomBytes(32).toString("hex"));
  const user = await prisma.user.create({
    data: {
      email: GUEST_ATTENDEE_EMAIL,
      name: "Guest Attendee",
      passwordHash,
      roleId: attendeeRole.id,
      status: "ACTIVE",
      emailVerifiedAt: new Date(),
      customer: { create: {} },
    },
    select: { id: true },
  });

  return user.id;
}
