import { z } from "zod";
import { prisma } from "../../lib/prisma.js";
import { AppError } from "../../common/errors.js";
import { createEventSchema, type CreateEventInput } from "./events.schemas.js";
import { parsePublicEventFormat } from "./events.presenter.js";

const feCreateEventSchema = z
  .object({
    title: z.string().trim().min(3).max(255),
    description: z.string().trim().min(10).optional(),
    cat: z.string().trim().min(1).optional(),
    categoryId: z.coerce.number().int().positive().optional(),
    date: z.string().trim().min(1).optional(),
    time: z.string().trim().optional(),
    startAt: z.coerce.date().optional(),
    endAt: z.coerce.date().optional(),
    venue: z.string().trim().min(1).optional(),
    venueId: z.coerce.number().int().positive().nullable().optional(),
    city: z.string().trim().min(1).optional(),
    format: z.string().trim().optional(),
    capacity: z.coerce.number().int().positive().optional(),
    left: z.coerce.number().int().positive().optional(),
    img: z.string().trim().max(500).optional(),
    coverImagePath: z.string().trim().max(500).nullable().optional(),
    price: z.coerce.number().min(0).optional(),
  })
  .passthrough();

function combineDateAndTime(date: string, time?: string): Date {
  const normalizedTime = time && /^\d{2}:\d{2}/.test(time) ? time.slice(0, 5) : "10:00";
  const iso = `${date.slice(0, 10)}T${normalizedTime}:00.000Z`;
  const parsed = new Date(iso);
  if (Number.isNaN(parsed.getTime())) {
    throw new AppError(400, "INVALID_DATE", "Invalid event date/time");
  }
  return parsed;
}

/**
 * Accept either the canonical createEventSchema body or a frontend EventItem-like payload.
 */
export async function resolveCreateEventInput(body: unknown): Promise<CreateEventInput> {
  const direct = createEventSchema.safeParse(body);
  if (direct.success) return direct.data;

  const fe = feCreateEventSchema.parse(body);

  let categoryId = fe.categoryId;
  if (categoryId == null && fe.cat) {
    const category = await prisma.eventCategory.findFirst({
      where: {
        OR: [
          { slug: fe.cat.toLowerCase().replace(/\s+/g, "-") },
          { name: fe.cat },
        ],
      },
    });
    if (!category) {
      throw new AppError(400, "INVALID_CATEGORY", `Unknown category "${fe.cat}"`);
    }
    categoryId = category.id;
  }
  if (categoryId == null) {
    throw new AppError(400, "INVALID_CATEGORY", "categoryId or cat is required");
  }

  const format = parsePublicEventFormat(fe.format) ?? "IN_PERSON";

  let venueId = fe.venueId ?? null;
  if (venueId == null && format !== "ONLINE") {
    if (!fe.venue) {
      throw new AppError(400, "INVALID_VENUE", "venue or venueId is required for non-online events");
    }
    const venue = await prisma.venue.findFirst({
      where: {
        name: fe.venue,
        ...(fe.city ? { city: fe.city } : {}),
      },
    });
    if (!venue) {
      throw new AppError(
        400,
        "INVALID_VENUE",
        `Venue "${fe.venue}"${fe.city ? ` in ${fe.city}` : ""} was not found`
      );
    }
    venueId = venue.id;
  }

  const startAt =
    fe.startAt ??
    (fe.date ? combineDateAndTime(fe.date, fe.time) : undefined);
  if (!startAt) {
    throw new AppError(400, "INVALID_DATE", "startAt or date is required");
  }
  const endAt = fe.endAt ?? new Date(startAt.getTime() + 3 * 60 * 60 * 1000);

  const capacity = fe.capacity ?? fe.left;
  if (capacity == null) {
    throw new AppError(400, "INVALID_CAPACITY", "capacity or left is required");
  }

  const description =
    fe.description && fe.description.trim().length >= 10
      ? fe.description.trim()
      : `${fe.title.trim()} event details.`;

  return createEventSchema.parse({
    title: fe.title,
    description,
    categoryId,
    venueId,
    format,
    coverImagePath: fe.coverImagePath ?? fe.img ?? null,
    capacity,
    startAt,
    endAt,
  });
}
