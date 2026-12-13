import { apiClient, ApiResponse, IS_MOCK_FALLBACK } from './apiClient';
import {
  EventItem,
  OrganizerQuotationComparison,
  OrganizerRFQPayload,
  OrganizerServiceOrder,
} from '../types';
import {
  INITIAL_ORGANIZER_ORDERS,
  INITIAL_ORGANIZER_RFQS,
  INITIAL_QUOTATIONS_COMPARISON,
} from '../mock/organizerData';
import { getEventsApiErrorMessage } from './eventsService';

export { getEventsApiErrorMessage as getOrganizerMarketplaceErrorMessage };

const PLACEHOLDER_IMAGE =
  'data:image/svg+xml;utf8,<svg xmlns="http://www.w3.org/2000/svg" width="120" height="120"><rect width="120" height="120" fill="%23e2e8f0"/></svg>';

const CATEGORY_SERVICE_NAMES: Record<string, string> = {
  'Sound & Audio': 'PA & Sound Systems',
  'Stage & Lighting': 'Stage & Ambient Lighting',
  'Visual & LED Screens': 'Live Multi-Camera Video Production',
  'Photography & Live Stream': 'Live Multi-Camera Video Production',
  'Badges & Gate Registration': 'Branded Signage & Wayfinding',
  'Catering & Hospitality': 'Buffet Catering',
};

export interface OrganizerMarketplaceVendor {
  id: string;
  name: string;
  nameAr: string;
  category: string;
  categoryAr: string;
  logo: string;
  cover: string;
  rating: number;
  reviewsCount: number;
  completedOrders: number;
  city: string;
  cityAr: string;
  verifiedKyc: boolean;
  aiMatchScore: number;
  bio: string;
  bioAr: string;
  tags: string[];
}

export interface CreateOrganizerRfqInput {
  eventId: number;
  eventTitle: string;
  eventDate: string;
  category: string;
  categoryAr: string;
  items: OrganizerRFQPayload['items'];
  budgetMax: number;
  deadline: string;
  invitedVendors: string[];
}

interface TaxonomyService {
  id: number;
  name: string;
  category?: { id: number; name: string } | null;
}

interface OrganizerRfqRow {
  id: number;
  eventId: number;
  serviceId: number;
  title: string;
  requirementsText: string;
  estimatedBudget?: string | number | null;
  executionDate: string;
  quotationDeadline: string;
  status: string;
  createdAt: string;
  quotationsCount?: number;
  event?: { id: number; title: string } | null;
  service?: { id: number; name: string } | null;
}

interface ComparisonQuoteRow {
  id: number;
  proposedPrice: number;
  deliveryDays: number;
  scopeOfWork: string;
  terms?: string | null;
  status: string;
  company?: { name: string; location?: string; verified?: boolean } | null;
  ratingAverage?: number | null;
  reviewsCount?: number;
  isCheapest?: boolean;
  isFastest?: boolean;
  createdAt: string;
}

interface OrderRow {
  id: number;
  orderNumber: string;
  status: string;
  completionDate?: string | null;
  createdAt: string;
  rfqTitle?: string;
  eventTitle?: string;
  vendorName?: string;
  proposedPrice?: number;
  deliveryDays?: number;
}

interface CompanyRow {
  id: number;
  companyName: string;
  contactPerson?: string;
  location?: string;
  verified?: boolean;
  services?: Array<{ serviceName?: string; categoryName?: string }>;
}

interface CompanyProfileRow {
  ratingAverage?: number | null;
  reviewsCount?: number;
}

interface ReviewRow {
  serviceOrderId?: number | null;
}

function unwrapList<T>(payload: T[] | { items?: T[] } | undefined): T[] {
  if (!payload) return [];
  if (Array.isArray(payload)) return payload;
  if (Array.isArray(payload.items)) return payload.items;
  return [];
}

function dateOnly(value: string): string {
  const parsed = new Date(value);
  if (Number.isNaN(parsed.getTime())) return value.slice(0, 10);
  return parsed.toISOString().slice(0, 10);
}

function mapRfqStatus(status: string, quotationsCount: number): OrganizerRFQPayload['status'] {
  if (status === 'AWARDED') return 'AWARDED';
  if (status === 'CLOSED' || status === 'EXPIRED') return 'CANCELLED';
  if (status === 'OPEN' && quotationsCount > 0) return 'QUOTED';
  if (status === 'OPEN') return 'OPEN';
  return 'OPEN';
}

function parseItems(requirementsText: string): OrganizerRFQPayload['items'] {
  const lines = requirementsText
    .split('\n')
    .map((line) => line.trim())
    .filter(Boolean);
  const parsed = lines.map((line) => {
    const match = line.match(/^(.*) × (\d+) ([^—]+)(?: — (.*))?$/);
    if (!match) return null;
    return {
      name: match[1].trim(),
      qty: Number(match[2]),
      unit: match[3].trim(),
      specs: (match[4] || '').trim(),
    };
  });
  if (parsed.length > 0 && parsed.every((item) => item !== null)) {
    return parsed as OrganizerRFQPayload['items'];
  }
  return [
    {
      name: requirementsText || 'Service requirements',
      qty: 1,
      unit: 'set',
      specs: requirementsText,
    },
  ];
}

export function encodeRequirements(items: OrganizerRFQPayload['items']): string {
  const text = items
    .map((item) => `${item.name} × ${item.qty} ${item.unit}${item.specs ? ` — ${item.specs}` : ''}`)
    .join('\n')
    .trim();
  return text.length >= 10 ? text : `${text} requirements`.trim();
}

export function mapOrganizerRfq(row: OrganizerRfqRow): OrganizerRFQPayload {
  const quotationsCount = row.quotationsCount ?? 0;
  const category = row.service?.name || row.title;
  const eventTitle = row.event?.title || row.title;
  return {
    id: String(row.id),
    rfqCode: `RFQ-${row.id}`,
    eventId: row.event?.id || row.eventId,
    eventTitle,
    eventDate: dateOnly(row.executionDate),
    category,
    categoryAr: category,
    items: parseItems(row.requirementsText),
    budgetMax: Number(row.estimatedBudget || 0),
    deadline: dateOnly(row.quotationDeadline),
    status: mapRfqStatus(row.status, quotationsCount),
    invitedVendors: [],
    quotationsReceivedCount: quotationsCount,
    createdAt: dateOnly(row.createdAt),
  };
}

function mapQuoteStatus(status: string): OrganizerQuotationComparison['status'] {
  if (status === 'ACCEPTED') return 'ACCEPTED';
  if (status === 'PENDING') return 'PENDING';
  return 'REJECTED';
}

export function mapOrganizerQuote(
  row: ComparisonQuoteRow,
  rfqId: string,
  vendorId: string
): OrganizerQuotationComparison {
  const highlights: string[] = [];
  if (row.isCheapest) highlights.push('Lowest proposed price');
  if (row.isFastest) highlights.push('Fastest delivery');
  if (row.company?.verified) highlights.push('Verified company');
  return {
    id: String(row.id),
    rfqId,
    vendorId,
    vendorName: row.company?.name || 'Vendor',
    vendorLogo: PLACEHOLDER_IMAGE,
    vendorRating: row.ratingAverage ?? 0,
    vendorReviewsCount: row.reviewsCount ?? 0,
    verifiedKyc: Boolean(row.company?.verified),
    proposedPrice: Number(row.proposedPrice),
    currency: 'EGP',
    deliveryDays: row.deliveryDays,
    scopeSummary: row.scopeOfWork,
    scopeSummaryAr: row.scopeOfWork,
    paymentTerms: row.terms || '',
    aiMatchScore: 0,
    matchHighlights: highlights,
    submittedAt: dateOnly(row.createdAt),
    status: mapQuoteStatus(row.status),
  };
}

function mapOrderStatus(status: string): OrganizerServiceOrder['status'] {
  if (status === 'COMPLETED') return 'COMPLETED';
  if (status === 'CANCELLED') return 'CANCELLED';
  if (status === 'IN_PROGRESS') return 'IN_PROGRESS';
  return 'CONFIRMED';
}

function orderProgress(status: string): number {
  if (status === 'COMPLETED') return 100;
  if (status === 'IN_PROGRESS') return 60;
  if (status === 'ACCEPTED') return 40;
  if (status === 'CANCELLED') return 0;
  return 20;
}

function orderMilestone(status: string): { current: string; currentAr: string } {
  if (status === 'COMPLETED') return { current: 'Delivery completed', currentAr: 'اكتمل التسليم' };
  if (status === 'IN_PROGRESS') return { current: 'Execution in progress', currentAr: 'التنفيذ جارٍ' };
  if (status === 'ACCEPTED') return { current: 'Vendor accepted the order', currentAr: 'قبل المورد أمر التنفيذ' };
  if (status === 'CANCELLED') return { current: 'Order cancelled', currentAr: 'تم إلغاء أمر التنفيذ' };
  return { current: 'Awaiting vendor acceptance', currentAr: 'بانتظار قبول المورد' };
}

export function mapOrganizerOrder(
  row: OrderRow,
  vendorId: string,
  reviewed: boolean
): OrganizerServiceOrder {
  const progress = orderProgress(row.status);
  const milestone = orderMilestone(row.status);
  const created = dateOnly(row.createdAt);
  const completion = row.completionDate ? dateOnly(row.completionDate) : created;
  const accepted = row.status !== 'PENDING' && row.status !== 'CANCELLED';
  const started = row.status === 'IN_PROGRESS' || row.status === 'COMPLETED';
  const done = row.status === 'COMPLETED';
  return {
    id: String(row.id),
    orderCode: row.orderNumber,
    rfqId: '',
    quotationId: '',
    eventId: 0,
    eventTitle: row.eventTitle || row.rfqTitle || row.orderNumber,
    vendorId,
    vendorName: row.vendorName || 'Vendor',
    vendorPhone: '—',
    vendorEmail: '—',
    category: row.rfqTitle || '',
    categoryAr: row.rfqTitle || '',
    totalAmount: Number(row.proposedPrice || 0),
    status: mapOrderStatus(row.status),
    currentMilestone: milestone.current,
    currentMilestoneAr: milestone.currentAr,
    progressPercent: progress,
    startDate: created,
    completionDate: completion,
    milestones: [
      { id: 'accept', title: 'Vendor acceptance', titleAr: 'قبول المورد', completed: accepted, dueDate: created },
      { id: 'progress', title: 'Execution in progress', titleAr: 'بدء التنفيذ', completed: started, dueDate: created },
      { id: 'complete', title: 'Delivery sign-off', titleAr: 'التسليم النهائي', completed: done, dueDate: completion },
    ],
    deliverablesAccepted: done && reviewed,
    reviewed,
  };
}

function localDateTime(date: string, time: string): Date {
  const safeTime = /^\d{2}:\d{2}/.test(time) ? time.slice(0, 5) : '10:00';
  return new Date(`${date.slice(0, 10)}T${safeTime}:00`);
}

export function buildRfqSchedule(event: EventItem, deadlineDate: string): {
  executionDate: string;
  quotationDeadline: string;
} {
  const execution = localDateTime(event.date, event.time || '10:00');
  if (Number.isNaN(execution.getTime()) || execution.getTime() <= Date.now()) {
    throw new Error('Execution date must be in the future for the selected event');
  }

  let deadline = localDateTime(deadlineDate, '12:00');
  if (Number.isNaN(deadline.getTime())) {
    throw new Error('Quotation deadline must be a valid date');
  }
  if (deadline.getTime() >= execution.getTime()) {
    deadline = new Date(execution.getTime() - 60 * 60 * 1000);
  }
  if (deadline.getTime() <= Date.now()) {
    deadline = new Date(Date.now() + 60 * 60 * 1000);
  }
  if (deadline.getTime() >= execution.getTime() || deadline.getTime() <= Date.now()) {
    throw new Error('Quotation deadline must be in the future and before the event start');
  }

  return {
    executionDate: execution.toISOString(),
    quotationDeadline: deadline.toISOString(),
  };
}

async function listTaxonomy(): Promise<TaxonomyService[]> {
  const response = await apiClient.get<ApiResponse<TaxonomyService[]>>('/services');
  return unwrapList(response.data.data);
}

async function resolveServiceId(category: string): Promise<number> {
  const taxonomy = await listTaxonomy();
  const preferred = CATEGORY_SERVICE_NAMES[category];
  const exact = taxonomy.find((service) => service.name === preferred);
  if (exact) return exact.id;
  const byName = taxonomy.find((service) => service.name.toLowerCase() === category.trim().toLowerCase());
  if (byName) return byName.id;
  const byCategory = taxonomy.find(
    (service) =>
      service.category?.name === category ||
      service.name.toLowerCase().includes(category.toLowerCase()) ||
      category.toLowerCase().includes((service.category?.name || '').toLowerCase())
  );
  if (byCategory) return byCategory.id;
  if (taxonomy[0]) return taxonomy[0].id;
  throw new Error('No marketplace service is available for this RFQ');
}

async function listCompanies(): Promise<CompanyRow[]> {
  const response = await apiClient.get<ApiResponse<CompanyRow[] | { items?: CompanyRow[] }>>('/companies', {
    params: { limit: 50, page: 1 },
  });
  return unwrapList(response.data.data);
}

function companyIdByName(companies: CompanyRow[], name?: string): string {
  if (!name) return '';
  const match = companies.find((company) => company.companyName === name);
  return match ? String(match.id) : '';
}

async function reviewedOrderIds(companies: CompanyRow[], orders: OrderRow[]): Promise<Set<string>> {
  const reviewed = new Set<string>();
  const completed = orders.filter((order) => order.status === 'COMPLETED');
  await Promise.all(
    completed.map(async (order) => {
      const companyId = companyIdByName(companies, order.vendorName);
      if (!companyId) return;
      try {
        const response = await apiClient.get<ApiResponse<ReviewRow[] | { items?: ReviewRow[] }>>(
          `/companies/${companyId}/reviews`,
          { params: { limit: 50, page: 1 } }
        );
        const match = unwrapList(response.data.data).some(
          (review) => review.serviceOrderId === order.id
        );
        if (match) reviewed.add(String(order.id));
      } catch {
        // Review state stays unmarked when the public review list is unavailable.
      }
    })
  );
  return reviewed;
}

export const organizerMarketplaceService = {
  async listRfqs(): Promise<OrganizerRFQPayload[]> {
    try {
      const response = await apiClient.get<ApiResponse<{ items?: OrganizerRfqRow[] } | OrganizerRfqRow[]>>(
        '/rfq',
        { params: { limit: 50, page: 1 } }
      );
      return unwrapList(response.data.data as { items?: OrganizerRfqRow[] }).map(mapOrganizerRfq);
    } catch (error) {
      if (IS_MOCK_FALLBACK) return INITIAL_ORGANIZER_RFQS;
      throw error;
    }
  },

  async listQuotesForRfqs(
    rfqs: OrganizerRFQPayload[],
    companies?: CompanyRow[]
  ): Promise<Record<string, OrganizerQuotationComparison[]>> {
    try {
      const directory = companies || (await listCompanies().catch(() => [] as CompanyRow[]));
      const entries = await Promise.all(
        rfqs.map(async (rfq) => {
          const response = await apiClient.get<
            ApiResponse<{ quotations?: ComparisonQuoteRow[] }>
          >(`/rfq/${rfq.id}/quotations`);
          const quotes = response.data.data?.quotations || [];
          return [
            rfq.id,
            quotes.map((quote) =>
              mapOrganizerQuote(quote, rfq.id, companyIdByName(directory, quote.company?.name))
            ),
          ] as const;
        })
      );
      return Object.fromEntries(entries);
    } catch (error) {
      if (IS_MOCK_FALLBACK) return INITIAL_QUOTATIONS_COMPARISON;
      throw error;
    }
  },

  async createRfq(input: CreateOrganizerRfqInput, event: EventItem): Promise<void> {
    const serviceId = await resolveServiceId(input.category);
    const schedule = buildRfqSchedule(event, input.deadline);
    const title = `${input.category} · ${input.eventTitle}`.slice(0, 200);
    const response = await apiClient.post<ApiResponse>('/rfq', {
      eventId: input.eventId,
      serviceId,
      title: title.length >= 3 ? title : input.eventTitle.slice(0, 200),
      requirementsText: encodeRequirements(input.items),
      estimatedBudget: input.budgetMax,
      executionDate: schedule.executionDate,
      quotationDeadline: schedule.quotationDeadline,
    });
    if (!response.data.success) {
      throw new Error(response.data.error?.message || 'Failed to create RFQ');
    }
  },

  async awardQuotation(rfqId: string, quotationId: string): Promise<void> {
    const response = await apiClient.patch<ApiResponse>(`/rfq/${rfqId}/select-vendor`, {
      quotationId: Number(quotationId),
    });
    if (!response.data.success) {
      throw new Error(response.data.error?.message || 'Failed to award quotation');
    }
  },

  async listOrders(): Promise<OrganizerServiceOrder[]> {
    try {
      const [response, companies] = await Promise.all([
        apiClient.get<ApiResponse<{ items?: OrderRow[] } | OrderRow[]>>('/service-orders', {
          params: { limit: 50, page: 1 },
        }),
        listCompanies().catch(() => [] as CompanyRow[]),
      ]);
      const rows = unwrapList(response.data.data as { items?: OrderRow[] });
      const reviewed = await reviewedOrderIds(companies, rows);
      return rows.map((row) =>
        mapOrganizerOrder(row, companyIdByName(companies, row.vendorName), reviewed.has(String(row.id)))
      );
    } catch (error) {
      if (IS_MOCK_FALLBACK) return INITIAL_ORGANIZER_ORDERS;
      throw error;
    }
  },

  async listMarketplaceVendors(): Promise<OrganizerMarketplaceVendor[]> {
    try {
      const companies = await listCompanies();
      return Promise.all(
        companies.map(async (company) => {
          let rating = 0;
          let reviewsCount = 0;
          try {
            const profile = await apiClient.get<ApiResponse<CompanyProfileRow>>(`/companies/${company.id}`);
            rating = profile.data.data?.ratingAverage ?? 0;
            reviewsCount = profile.data.data?.reviewsCount ?? 0;
          } catch {
            rating = 0;
          }
          const services = company.services || [];
          const category = services[0]?.categoryName || services[0]?.serviceName || '';
          const tags = services.map((service) => service.serviceName || '').filter(Boolean);
          const bio = company.contactPerson || tags.join(', ');
          return {
            id: String(company.id),
            name: company.companyName,
            nameAr: company.companyName,
            category,
            categoryAr: category,
            logo: PLACEHOLDER_IMAGE,
            cover: PLACEHOLDER_IMAGE,
            rating,
            reviewsCount,
            completedOrders: 0,
            city: company.location || '',
            cityAr: company.location || '',
            verifiedKyc: company.verified !== false,
            aiMatchScore: 0,
            bio,
            bioAr: bio,
            tags,
          };
        })
      );
    } catch (error) {
      if (IS_MOCK_FALLBACK) return [];
      throw error;
    }
  },

  async submitVendorReview(
    orderId: string,
    vendorId: string,
    vendorName: string,
    rating: number,
    comment: string
  ): Promise<void> {
    let companyId = vendorId;
    if (!companyId || Number.isNaN(Number(companyId))) {
      const companies = await listCompanies();
      companyId = companyIdByName(companies, vendorName);
    }
    if (!companyId) throw new Error('Vendor company was not found for this review');
    const response = await apiClient.post<ApiResponse>(`/companies/${companyId}/reviews`, {
      serviceOrderId: Number(orderId),
      ratingOverall: rating,
      qualityScore: rating,
      communicationScore: rating,
      valueScore: rating,
      comment,
    });
    if (!response.data.success) {
      throw new Error(response.data.error?.message || 'Failed to submit vendor review');
    }
  },
};

export default organizerMarketplaceService;
