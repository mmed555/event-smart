import { z } from "zod";
import type { NlpChatRequest, NlpChatResponse, NlpChatSlots } from "./ai.contract.js";

export const fastapiEnvelopeSchema = z.object({
  success: z.boolean(),
  data: z.unknown().optional(),
  error: z
    .object({
      code: z.string().optional(),
      message: z.string().optional(),
    })
    .nullable()
    .optional(),
});

export const fastapiNlpDataSchema = z.object({
  reply_text: z.string(),
  extracted_slots: z
    .object({
      category: z.string().nullable().optional(),
      format: z.enum(["IN_PERSON", "ONLINE", "HYBRID"]).nullable().optional(),
      location: z.string().nullable().optional(),
      budget_min: z.number().nullable().optional(),
      budget_max: z.number().nullable().optional(),
      free_only: z.boolean().nullable().optional(),
      date_range: z
        .object({
          start: z.union([z.string(), z.date()]),
          end: z.union([z.string(), z.date()]),
        })
        .nullable()
        .optional(),
    })
    .passthrough()
    .default({}),
  query_filters: z
    .object({
      category_slug: z.string().nullable().optional(),
      format: z.enum(["IN_PERSON", "ONLINE", "HYBRID"]).nullable().optional(),
      city: z.string().nullable().optional(),
      min_price: z.number().nullable().optional(),
      max_price: z.number().nullable().optional(),
      free_only: z.boolean().nullable().optional(),
      date_from: z.string().nullable().optional(),
      date_to: z.string().nullable().optional(),
    })
    .passthrough()
    .optional(),
  is_complete: z.boolean().optional(),
  missing_slots: z.array(z.string()).optional(),
});

export type FastapiUserRole = "ATTENDEE" | "ORGANIZER" | "VENDOR" | "ADMIN";

export function toFastapiChatRequest(
  payload: NlpChatRequest,
  sessionId: string,
  userRole?: FastapiUserRole
) {
  const locale =
    payload.language === "ar" || payload.language === "en" ? payload.language : "ar";

  return {
    session_id: sessionId,
    message: payload.message,
    locale,
    history: (payload.history ?? []).map((m) => ({
      sender: m.sender === "assistant" ? "ASSISTANT" : "USER",
      text: m.text,
    })),
    ...(userRole ? { user_role: userRole } : {}),
  };
}

function asIso(value: string | Date | null | undefined): string | undefined {
  if (value == null) return undefined;
  const d = value instanceof Date ? value : new Date(value);
  return Number.isNaN(d.getTime()) ? undefined : d.toISOString();
}

export function mapFastapiNlpToInternal(
  data: z.infer<typeof fastapiNlpDataSchema>,
  priorSlots: NlpChatSlots = {}
): NlpChatResponse {
  const slots: NlpChatSlots = { ...priorSlots };
  const extracted = data.extracted_slots ?? {};
  const filters = data.query_filters ?? {};

  const category = extracted.category ?? filters.category_slug;
  if (category) slots.category = String(category);

  const city = extracted.location ?? filters.city;
  if (city) slots.city = String(city);

  const format = extracted.format ?? filters.format;
  if (format === "IN_PERSON" || format === "ONLINE" || format === "HYBRID") {
    slots.format = format;
  }

  const maxBudget = extracted.budget_max ?? filters.max_price;
  if (typeof maxBudget === "number" && maxBudget >= 0) {
    slots.maxBudget = maxBudget;
  }

  const dateFrom =
    asIso(extracted.date_range?.start) ??
    (filters.date_from ? asIso(filters.date_from) : undefined);
  const dateTo =
    asIso(extracted.date_range?.end) ??
    (filters.date_to ? asIso(filters.date_to) : undefined);
  if (dateFrom) slots.dateFrom = dateFrom;
  if (dateTo) slots.dateTo = dateTo;

  return {
    reply: data.reply_text,
    slots,
    intent: data.is_complete === false ? "SEARCH" : "SEARCH",
  };
}

export function presentPublicChatResponse(result: {
  sessionId: string;
  reply: string;
  slots: NlpChatSlots;
  events: Array<{ id: number }>;
  source: "AI" | "FALLBACK";
  degraded: boolean;
  assistantMode?: string;
  role?: string;
}) {
  const extractedSlots: Record<string, unknown> = {};
  if (result.slots.category) extractedSlots.category = result.slots.category;
  if (result.slots.city) extractedSlots.city = result.slots.city;
  if (typeof result.slots.maxBudget === "number") extractedSlots.budgetMax = result.slots.maxBudget;
  if (result.slots.format === "IN_PERSON") extractedSlots.format = "In-Person";
  if (result.slots.format === "ONLINE") extractedSlots.format = "Online";
  if (result.slots.format === "HYBRID") extractedSlots.format = "Hybrid";

  return {
    sessionId: result.sessionId,
    reply: result.reply,
    extractedSlots,
    suggestedEventIds: result.events.map((e) => e.id),
    // retained for existing verify/demo consumers
    slots: result.slots,
    events: result.events,
    source: result.source,
    degraded: result.degraded,
    ...(result.assistantMode ? { assistantMode: result.assistantMode } : {}),
    ...(result.role ? { role: result.role } : {}),
  };
}
