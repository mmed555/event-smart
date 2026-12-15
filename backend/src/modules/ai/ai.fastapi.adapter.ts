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
  is_search: z.boolean().optional(),
  missing_slots: z.array(z.string()).optional(),
  suggested_action: z.record(z.string(), z.unknown()).nullable().optional(),
});

export type FastapiUserRole = "ATTENDEE" | "ORGANIZER" | "VENDOR" | "ADMIN";

export function toFastapiChatRequest(
  payload: NlpChatRequest,
  sessionId: string,
  userRole?: FastapiUserRole
) {
  const locale =
    payload.language === "ar" || payload.language === "en" ? payload.language : "ar";

  const slotsPayload: Record<string, unknown> = {};
  if (payload.currentSlots?.category) slotsPayload.category = payload.currentSlots.category;
  if (payload.currentSlots?.city) slotsPayload.city = payload.currentSlots.city;
  if (payload.currentSlots?.format) slotsPayload.format = payload.currentSlots.format;
  if (typeof payload.currentSlots?.maxBudget === "number") {
    slotsPayload.maxBudget = payload.currentSlots.maxBudget;
  }

  return {
    session_id: sessionId,
    message: payload.message,
    locale,
    history: (payload.history ?? []).map((m) => ({
      sender: m.sender === "assistant" ? "ASSISTANT" : "USER",
      text: m.text,
    })),
    ...(payload.currentSlots !== undefined ? { current_slots: slotsPayload } : {}),
    ...(userRole ? { user_role: userRole } : {}),
    ...(payload.roleContext ? { role_context: payload.roleContext } : {}),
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
    intent: data.is_search === false ? "SMALLTALK" : "SEARCH",
    ...(data.suggested_action ? { suggestedAction: data.suggested_action } : {}),
  };
}

function unwrapFastapiData(payload: unknown): unknown {
  if (payload && typeof payload === "object" && "success" in payload && "data" in payload) {
    return (payload as { data: unknown }).data;
  }
  return payload;
}

function reasonObjects(reasons: unknown): Array<{ code: string; weight: number }> {
  if (!Array.isArray(reasons)) return [];
  return reasons.slice(0, 50).map((reason) => {
    if (reason && typeof reason === "object" && "code" in reason) {
      const item = reason as { code: string; weight?: number };
      return { code: String(item.code).slice(0, 100), weight: Math.max(0, Math.min(1, Number(item.weight ?? 0.5))) };
    }
    return { code: String(reason).slice(0, 100), weight: 0.5 };
  });
}

export function mapFastapiRecommendResponse(payload: unknown): {
  items: Array<{ eventId: number; score: number; reasons: Array<{ code: string; weight: number }> }>;
} {
  const data = unwrapFastapiData(payload) as {
    items?: Array<{ eventId: number; score: number; reasons: unknown }>;
    recommendations?: Array<{ event_id: number; score: number; reasons?: unknown }>;
  };
  if (Array.isArray(data?.items)) {
    return {
      items: data.items.map((item) => ({
        eventId: item.eventId,
        score: item.score,
        reasons: reasonObjects(item.reasons),
      })),
    };
  }
  const recommendations = Array.isArray(data?.recommendations) ? data.recommendations : [];
  return {
    items: recommendations.map((item) => ({
      eventId: item.event_id,
      score: item.score > 1 ? item.score / 100 : item.score,
      reasons: reasonObjects(item.reasons),
    })),
  };
}

export function toFastapiRecommendRequest(payload: {
  customerId: number;
  history: {
    categoryCounts: Record<string, number>;
    cityCounts: Record<string, number>;
  };
  candidates: Array<{
    eventId: number;
    categorySlug: string;
    city: string;
    startAt: string;
    minPrice: number;
    popularity: { bookings: number; views: number; ratingAverage: number | null };
  }>;
  limit: number;
}) {
  const topCity =
    Object.entries(payload.history.cityCounts).sort((a, b) => b[1] - a[1])[0]?.[0] ?? "";
  return {
    user_id: payload.customerId,
    user_interests: Object.keys(payload.history.categoryCounts),
    user_city: topCity,
    booking_history_categories: Object.keys(payload.history.categoryCounts),
    candidate_events: payload.candidates.map((candidate) => ({
      id: candidate.eventId,
      title: candidate.categorySlug,
      description: "",
      category: candidate.categorySlug,
      city: candidate.city,
      price: candidate.minPrice,
      start_date: candidate.startAt,
      views_count: candidate.popularity.views,
      bookings_count: candidate.popularity.bookings,
      avg_rating: candidate.popularity.ratingAverage ?? 0,
    })),
    limit: payload.limit,
    locale: "ar",
  };
}

export function toFastapiLogisticsRequest(payload: {
  event: { category: string; format: string; capacity: number; durationHours: number };
  estimatedBudget?: number;
}) {
  return {
    event_type: payload.event.category || "conference",
    expected_attendees: Math.max(1, payload.event.capacity || 1),
    venue_type: payload.event.format || "IN_PERSON",
    estimated_budget: payload.estimatedBudget ?? 0,
    duration_days: Math.max(1, Math.ceil((payload.event.durationHours || 1) / 24)),
    locale: "ar",
  };
}

export function mapFastapiLogisticsResponse(
  payload: unknown,
  services: Array<{ id: number; name: string; categoryName: string }>
): {
  suggestions: Array<{
    serviceId: number;
    priority: "HIGH" | "MEDIUM" | "LOW";
    quantity: number;
    estimatedCost?: number;
    rationale: string;
  }>;
  estimatedTotal?: number;
} {
  const data = unwrapFastapiData(payload) as {
    suggestions?: Array<{
      serviceId: number;
      priority: "HIGH" | "MEDIUM" | "LOW";
      quantity: number;
      estimatedCost?: number;
      rationale: string;
    }>;
    estimatedTotal?: number;
    requirements?: Array<{
      service_key: string;
      item_name: string;
      category: string;
      quantity: number;
      priority: string;
      specification?: string;
      estimated_cost_range?: { min: number; max: number };
    }>;
    event_summary?: { total_estimated_cost?: number };
  };
  if (Array.isArray(data?.suggestions)) {
    return { suggestions: data.suggestions, estimatedTotal: data.estimatedTotal };
  }
  const requirements = Array.isArray(data?.requirements) ? data.requirements : [];
  const suggestions = requirements.flatMap((item) => {
    const needle = `${item.service_key} ${item.item_name} ${item.category}`.toLowerCase();
    const match =
      services.find((service) => needle.includes(service.name.toLowerCase())) ||
      services.find((service) => service.categoryName.toLowerCase().includes(String(item.category).toLowerCase())) ||
      services.find((service) => String(item.category).toLowerCase().includes(service.categoryName.toLowerCase()));
    if (!match) return [];
    const priorityRaw = String(item.priority).toUpperCase();
    const priority: "HIGH" | "MEDIUM" | "LOW" =
      priorityRaw === "HIGH" || priorityRaw === "LOW" ? priorityRaw : "MEDIUM";
    return [
      {
        serviceId: match.id,
        priority,
        quantity: item.quantity,
        estimatedCost: item.estimated_cost_range
          ? (item.estimated_cost_range.min + item.estimated_cost_range.max) / 2
          : undefined,
        rationale: item.specification || item.item_name,
      },
    ];
  });
  return {
    suggestions,
    estimatedTotal: data?.event_summary?.total_estimated_cost,
  };
}

export function toFastapiMatchRequest(payload: {
  rfq: { serviceId: number; city: string; executionDate: string; estimatedBudget?: number };
  vendors: Array<{
    companyId: number;
    servicesMatch: boolean;
    city: string;
    busyOnDate: boolean;
    ratingAverage: number | null;
    reviewsCount: number;
    completedOrders: number;
    pricingReference?: number;
  }>;
}) {
  const execution = new Date(payload.rfq.executionDate);
  const day = Number.isNaN(execution.getTime())
    ? new Date().toISOString().slice(0, 10)
    : execution.toISOString().slice(0, 10);
  return {
    rfq_id: payload.rfq.serviceId,
    required_services: [String(payload.rfq.serviceId)],
    event_city: payload.rfq.city,
    event_dates: { start: day, end: day },
    max_budget: payload.rfq.estimatedBudget ?? 0,
    candidate_vendors: payload.vendors.map((vendor) => ({
      id: vendor.companyId,
      company_name: `Vendor ${vendor.companyId}`,
      city: vendor.city,
      service_keys: vendor.servicesMatch ? [String(payload.rfq.serviceId)] : [],
      verified_kyc: true,
      avg_rating: vendor.ratingAverage ?? 0,
      total_reviews: vendor.reviewsCount,
      completed_orders: vendor.completedOrders,
      has_conflicting_bookings: vendor.busyOnDate,
      estimated_base_rate: vendor.pricingReference,
    })),
    locale: "ar",
  };
}

export function mapFastapiMatchResponse(payload: unknown): {
  matches: Array<{
    companyId: number;
    score: number;
    breakdown: {
      servicesMatch: number;
      locationProximity: number;
      availability: number;
      rating: number;
      experience: number;
      estimatedCost: number;
    };
  }>;
} {
  const data = unwrapFastapiData(payload) as {
    matches?: Array<{
      companyId?: number;
      vendor_id?: number;
      score?: number;
      match_score?: number;
      match_percentage?: number;
      breakdown?: {
        servicesMatch: number;
        locationProximity: number;
        availability: number;
        rating: number;
        experience: number;
        estimatedCost: number;
      };
      factor_scores?: {
        service_match: number;
        availability: number;
        rating_score: number;
        location_proximity: number;
        experience: number;
        budget_alignment: number;
      };
    }>;
  };
  const matches = Array.isArray(data?.matches) ? data.matches : [];
  return {
    matches: matches.map((item) => {
      if (item.companyId && item.breakdown && typeof item.score === "number") {
        return {
          companyId: item.companyId,
          score: item.score,
          breakdown: item.breakdown,
        };
      }
      const factors = item.factor_scores;
      const score =
        typeof item.match_percentage === "number"
          ? item.match_percentage
          : (item.match_score ?? 0) <= 1
            ? (item.match_score ?? 0) * 100
            : item.match_score ?? 0;
      return {
        companyId: item.vendor_id ?? item.companyId ?? 0,
        score,
        breakdown: {
          servicesMatch: Math.round((factors?.service_match ?? 0) * 30),
          locationProximity: Math.round((factors?.location_proximity ?? 0) * 20),
          availability: Math.round((factors?.availability ?? 0) * 15),
          rating: Math.round((factors?.rating_score ?? 0) * 15),
          experience: Math.round((factors?.experience ?? 0) * 10),
          estimatedCost: Math.round((factors?.budget_alignment ?? 0) * 10),
        },
      };
    }),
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
  suggestedAction?: Record<string, unknown>;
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
    ...(result.suggestedAction ? { suggestedAction: result.suggestedAction } : {}),
  };
}
