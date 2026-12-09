import type { EventFormat as PrismaEventFormat, EventStatus as PrismaEventStatus } from "../../generated/prisma/client.js";

export type PublicEventStatus =
  | "Draft"
  | "PendingApproval"
  | "Approved"
  | "Rejected"
  | "Published"
  | "Active"
  | "Completed"
  | "Cancelled";

export type PublicEventFormat = "In-Person" | "Online" | "Hybrid";

const STATUS_TO_PUBLIC: Record<PrismaEventStatus, PublicEventStatus> = {
  DRAFT: "Draft",
  PENDING_APPROVAL: "PendingApproval",
  APPROVED: "Approved",
  REJECTED: "Rejected",
  PUBLISHED: "Published",
  ACTIVE: "Active",
  COMPLETED: "Completed",
  CANCELLED: "Cancelled",
};

const FORMAT_TO_PUBLIC: Record<PrismaEventFormat, PublicEventFormat> = {
  IN_PERSON: "In-Person",
  ONLINE: "Online",
  HYBRID: "Hybrid",
};

const FORMAT_FROM_PUBLIC: Record<string, PrismaEventFormat> = {
  "In-Person": "IN_PERSON",
  "in-person": "IN_PERSON",
  IN_PERSON: "IN_PERSON",
  Online: "ONLINE",
  online: "ONLINE",
  ONLINE: "ONLINE",
  Hybrid: "HYBRID",
  hybrid: "HYBRID",
  HYBRID: "HYBRID",
};

export type EventTicketTypeSource = {
  id: number;
  name: string;
  price: number | { toString(): string };
  capacity: number;
  availableQuantity: number;
};

export type EventPresenterSource = {
  id: number;
  title: string;
  description?: string | null;
  format: PrismaEventFormat;
  coverImagePath?: string | null;
  capacity: number;
  startAt: Date;
  endAt: Date;
  status: PrismaEventStatus;
  category?: { id: number; name: string; slug: string; icon?: string | null } | null;
  venue?: {
    id: number;
    name: string;
    address: string;
    city: string;
    latitude?: { toString(): string } | number | null;
    longitude?: { toString(): string } | number | null;
    capacity?: number | null;
  } | null;
  organizer?: { id: number; name: string } | { userId: number; organizationName: string } | null;
  ticketTypes?: EventTicketTypeSource[];
  schedules?: Array<{
    id: number;
    title: string;
    startAt: Date;
    endAt: Date;
    locationRoom?: string | null;
  }>;
  speakers?: Array<{
    id: number;
    name: string;
    bio?: string | null;
    photoPath?: string | null;
    linkedinUrl?: string | null;
  }>;
  sponsors?: Array<{
    id: number;
    name: string;
    logoPath?: string | null;
    tier?: string | null;
  }>;
  ratingAverage?: number | null;
  reviewsCount?: number;
  isFavorite?: boolean;
  shareUrl?: string;
  minTicketPrice?: number | null;
};

function toNumber(value: number | { toString(): string } | null | undefined): number | undefined {
  if (value == null) return undefined;
  return typeof value === "number" ? value : Number(value);
}

function organizerName(
  organizer: EventPresenterSource["organizer"]
): string {
  if (!organizer) return "";
  if ("organizationName" in organizer) return organizer.organizationName;
  return organizer.name;
}

function formatDate(d: Date): string {
  return d.toISOString().slice(0, 10);
}

function formatTime(d: Date): string {
  return d.toISOString().slice(11, 16);
}

/**
 * Map a relational event row to the frontend EventItem view model (ADR-0003).
 */
export function presentEventItem(event: EventPresenterSource) {
  const ticketTypes = event.ticketTypes ?? [];
  const prices = ticketTypes.map((t) => toNumber(t.price) ?? 0);
  const price =
    event.minTicketPrice != null
      ? Number(event.minTicketPrice)
      : prices.length > 0
        ? Math.min(...prices)
        : 0;
  const left = ticketTypes.reduce((sum, t) => sum + t.availableQuantity, 0);
  const sold = ticketTypes.reduce((sum, t) => sum + (t.capacity - t.availableQuantity), 0);

  const lat = toNumber(event.venue?.latitude ?? null);
  const lng = toNumber(event.venue?.longitude ?? null);

  const item: Record<string, unknown> = {
    id: event.id,
    title: event.title,
    cat: event.category?.name ?? "",
    date: formatDate(event.startAt),
    time: formatTime(event.startAt),
    venue: event.venue?.name ?? (event.format === "ONLINE" ? "Online" : ""),
    city: event.venue?.city ?? "",
    price,
    left,
    capacity: event.capacity,
    sold,
    img: event.coverImagePath ?? "",
    status: STATUS_TO_PUBLIC[event.status],
    organizer: organizerName(event.organizer),
    description: event.description ?? undefined,
    format: FORMAT_TO_PUBLIC[event.format],
  };

  if (event.venue?.address) item.address = event.venue.address;
  if (lat != null && lng != null) item.coordinates = { lat, lng };

  if (ticketTypes.length > 0) {
    item.tiers = ticketTypes.map((t) => ({
      id: String(t.id),
      name: t.name,
      price: toNumber(t.price) ?? 0,
      capacity: t.capacity,
      remaining: t.availableQuantity,
      perks: [] as string[],
    }));
  }

  if (event.speakers && event.speakers.length > 0) {
    item.speakers = event.speakers.map((s) => ({
      id: String(s.id),
      name: s.name,
      role: "",
      company: "",
      avatar: s.photoPath ?? "",
      bio: s.bio ?? undefined,
      linkedin: s.linkedinUrl ?? undefined,
    }));
  }

  if (event.schedules && event.schedules.length > 0) {
    item.agenda = event.schedules.map((s) => ({
      id: String(s.id),
      time: formatTime(s.startAt),
      title: s.title,
      stage: s.locationRoom ?? undefined,
    }));
  }

  if (event.sponsors && event.sponsors.length > 0) {
    item.sponsors = event.sponsors.map((s) => ({
      id: String(s.id),
      name: s.name,
      tier: (s.tier as "Platinum" | "Gold" | "Silver") || "Silver",
      logo: s.logoPath ?? "",
    }));
  }

  if (event.ratingAverage != null) item.rating = event.ratingAverage;
  if (event.reviewsCount != null) item.reviewsCount = event.reviewsCount;
  if (event.isFavorite !== undefined) item.isFavorite = event.isFavorite;
  if (event.shareUrl) item.shareUrl = event.shareUrl;

  return item;
}

export function parsePublicEventFormat(raw: unknown): PrismaEventFormat | undefined {
  if (typeof raw !== "string" || !raw.trim()) return undefined;
  return FORMAT_FROM_PUBLIC[raw.trim()];
}

export { STATUS_TO_PUBLIC, FORMAT_TO_PUBLIC, FORMAT_FROM_PUBLIC };
