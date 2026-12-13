import { apiClient, ApiResponse, IS_MOCK_FALLBACK } from './apiClient';
import {
  KYCStatus,
  QuotationStatus,
  ServiceOrderStatus,
  UserProfile,
  VendorCompanyProfile,
  VendorQuotationItem,
  VendorReviewItem,
  VendorRFQItem,
  VendorRFQStatus,
  VendorServiceItem,
  VendorServiceOrderItem,
} from '../types';
import {
  INITIAL_VENDOR_ORDERS,
  INITIAL_VENDOR_PROFILE,
  INITIAL_VENDOR_QUOTATIONS,
  INITIAL_VENDOR_REVIEWS,
  INITIAL_VENDOR_RFQS,
  INITIAL_VENDOR_SERVICES,
} from '../mock/vendorData';
import { getEventsApiErrorMessage } from './eventsService';

export { getEventsApiErrorMessage as getVendorApiErrorMessage };

interface CompanyProfileRow {
  id: number;
  companyName: string;
  contactPerson: string;
  location: string;
  serviceAreas?: unknown;
  verified: boolean;
  ratingAverage: number | null;
  reviewsCount: number;
  verificationStatus?: string;
  rejectionReason?: string | null;
  kycSubmittedAt?: string | null;
  reviewedAt?: string | null;
}

interface CatalogRow {
  id: number;
  serviceId: number;
  pricingReference?: string | null;
  description?: string | null;
  isAvailable: boolean;
  service?: {
    name: string;
    description?: string | null;
    category?: { name: string } | null;
  };
}

interface TaxonomyService {
  id: number;
  name: string;
  categoryId: number;
  category?: { id: number; name: string } | null;
}

interface RfqRow {
  id: number;
  title: string;
  requirementsText: string;
  estimatedBudget?: string | number | null;
  executionDate: string;
  quotationDeadline: string;
  status: string;
  event?: { id: number; title: string } | null;
  service?: { id: number; name: string } | null;
  organizer?: { organizationName?: string | null } | null;
  quotations?: Array<{ id: number }>;
  myQuotation?: { id: number } | null;
}

interface QuotationRow {
  id: number;
  requestId: number;
  proposedPrice: string | number;
  scopeOfWork: string;
  deliveryDays: number;
  terms?: string | null;
  deliverablesJson?: unknown;
  status: string;
  createdAt: string;
  request?: {
    id: number;
    title: string;
    quotationDeadline?: string;
    event?: { id: number; title: string } | null;
  } | null;
}

interface OrderRow {
  id: number;
  orderNumber: string;
  status: string;
  createdAt: string;
  rfqTitle?: string;
  eventTitle?: string;
  vendorName?: string;
  organizerName?: string | null;
  proposedPrice?: number;
  deliveryDays?: number;
}

interface ReviewRow {
  id: number;
  eventId?: number | null;
  ratingOverall: number;
  qualityScore?: number | null;
  communicationScore?: number | null;
  valueScore?: number | null;
  comment?: string | null;
  createdAt: string;
  author?: { displayName?: string } | null;
}

function unwrapList<T>(payload: T[] | { items?: T[] } | undefined): T[] {
  if (!payload) return [];
  if (Array.isArray(payload)) return payload;
  if (Array.isArray(payload.items)) return payload.items;
  return [];
}

function parsePrice(reference?: string | null): number {
  if (!reference) return 0;
  const match = reference.replace(/,/g, '').match(/(\d+(?:\.\d+)?)/);
  return match ? Number(match[1]) : 0;
}

export function mapKycStatus(status?: string, submittedAt?: string | null): KYCStatus {
  if (status === 'VERIFIED') return 'VERIFIED';
  if (status === 'REJECTED' || status === 'REVISION_REQUESTED') return 'REJECTED';
  if (status === 'PENDING' && submittedAt) return 'PENDING';
  return 'UNVERIFIED';
}

function serviceAreas(value: unknown): string[] {
  if (Array.isArray(value)) return value.map(String);
  return [];
}

export function mapVendorProfile(row: CompanyProfileRow, user?: UserProfile | null): VendorCompanyProfile {
  const areas = serviceAreas(row.serviceAreas);
  return {
    ...INITIAL_VENDOR_PROFILE,
    id: String(row.id),
    name: row.companyName,
    nameAr: row.companyName,
    tagline: row.contactPerson,
    taglineAr: row.contactPerson,
    bio: row.location,
    bioAr: row.location,
    cities: areas.length ? areas : row.location ? [row.location] : [],
    citiesAr: areas.length ? areas : row.location ? [row.location] : [],
    address: row.location || '',
    addressAr: row.location || '',
    phone: user?.phone || '',
    email: user?.email || '',
    kycStatus: mapKycStatus(row.verificationStatus, row.kycSubmittedAt),
    kycSubmittedAt: row.kycSubmittedAt || undefined,
    kycReviewedAt: row.reviewedAt || undefined,
    rejectionReason: row.rejectionReason || undefined,
    averageRating: row.ratingAverage ?? 0,
    totalReviews: row.reviewsCount ?? 0,
    completedOrdersCount: 0,
    activeOrdersCount: 0,
    totalEarnings: 0,
    responseRatePercent: 0,
    onTimeDeliveryRate: 0,
    crNumber: '—',
    taxNumber: '—',
    gallery: [],
    categories: [],
    categoriesAr: [],
    establishedYear: 0,
    website: undefined,
    logo: '',
    coverImage: '',
  };
}

export function mapCatalogItem(row: CatalogRow): VendorServiceItem {
  const name = row.service?.name || 'Service';
  const category = row.service?.category?.name || '';
  const description = row.description || row.service?.description || '';
  return {
    id: String(row.id),
    title: name,
    titleAr: name,
    category,
    categoryAr: category,
    description,
    descriptionAr: description,
    pricingModel: 'fixed',
    basePrice: parsePrice(row.pricingReference),
    turnaroundDays: 1,
    isActive: row.isAvailable,
    features: [],
    featuresAr: [],
  };
}

function mapRfqStatus(row: RfqRow, hasQuoted: boolean): VendorRFQStatus {
  if (hasQuoted) return 'QUOTED';
  if (row.status === 'EXPIRED' || new Date(row.quotationDeadline).getTime() <= Date.now()) return 'EXPIRED';
  return 'NEW';
}

export function mapVendorRfq(row: RfqRow, hasQuoted = false): VendorRFQItem {
  const serviceName = row.service?.name || row.title;
  const eventTitle = row.event?.title || row.title;
  return {
    id: String(row.id),
    rfqCode: `RFQ-${row.id}`,
    eventTitle,
    eventTitleAr: eventTitle,
    organizerName: row.organizer?.organizationName || 'Organizer',
    organizerAvatar: '',
    organizerEmail: '',
    category: serviceName,
    categoryAr: serviceName,
    requiredServices: [serviceName],
    requiredServicesAr: [serviceName],
    eventDate: row.executionDate,
    eventLocation: '',
    eventCity: '',
    estimatedBudgetMax: Number(row.estimatedBudget || 0),
    deadline: row.quotationDeadline,
    aiMatchScore: 0,
    matchReasons: [],
    matchReasonsAr: [],
    status: mapRfqStatus(row, hasQuoted),
    scopeDescription: row.requirementsText,
    scopeDescriptionAr: row.requirementsText,
    requirementsList: row.requirementsText ? [row.requirementsText] : [],
    requirementsListAr: row.requirementsText ? [row.requirementsText] : [],
    expectedAttendees: 0,
    hasQuoted,
  };
}

function mapQuoteStatus(status: string): QuotationStatus {
  if (status === 'ACCEPTED' || status === 'REJECTED' || status === 'EXPIRED' || status === 'PENDING') {
    return status;
  }
  return 'REJECTED';
}

function mapQuoteItems(value: unknown): VendorQuotationItem['items'] {
  if (!Array.isArray(value)) return [];
  return value.map((item) => {
    const row = item as { title?: string; titleAr?: string; qty?: number; unitPrice?: number };
    return {
      title: row.title || '',
      titleAr: row.titleAr || row.title || '',
      qty: Number(row.qty || 0),
      unitPrice: Number(row.unitPrice || 0),
    };
  });
}

export function mapVendorQuotation(row: QuotationRow): VendorQuotationItem {
  const eventTitle = row.request?.event?.title || row.request?.title || `RFQ-${row.requestId}`;
  return {
    id: String(row.id),
    rfqId: String(row.requestId),
    rfqCode: `RFQ-${row.requestId}`,
    eventTitle,
    eventTitleAr: eventTitle,
    organizerName: 'Organizer',
    proposedPrice: Number(row.proposedPrice),
    depositPercent: 0,
    timelineDays: row.deliveryDays,
    scopeSummary: row.scopeOfWork,
    scopeSummaryAr: row.scopeOfWork,
    items: mapQuoteItems(row.deliverablesJson),
    terms: row.terms || '',
    termsAr: row.terms || '',
    status: mapQuoteStatus(row.status),
    submittedAt: row.createdAt,
    validUntil: row.request?.quotationDeadline || row.createdAt,
  };
}

function mapOrderStatus(status: string): ServiceOrderStatus {
  if (status === 'COMPLETED' || status === 'CANCELLED' || status === 'IN_PROGRESS' || status === 'PENDING') {
    return status;
  }
  if (status === 'ACCEPTED') return 'IN_PROGRESS';
  return 'PENDING';
}

function milestonesFor(status: string, createdAt: string): VendorServiceOrderItem['milestones'] {
  const accepted = status !== 'PENDING' && status !== 'CANCELLED';
  const started = status === 'IN_PROGRESS' || status === 'COMPLETED' || status === 'ACCEPTED';
  const done = status === 'COMPLETED';
  return [
    {
      id: 'accept',
      title: 'Accept order',
      titleAr: 'قبول أمر التشغيل',
      isCompleted: accepted,
      dueDate: createdAt,
    },
    {
      id: 'progress',
      title: 'Execution in progress',
      titleAr: 'بدء التنفيذ',
      isCompleted: started && status !== 'ACCEPTED' ? true : status === 'COMPLETED',
      dueDate: createdAt,
    },
    {
      id: 'complete',
      title: 'Delivery sign-off',
      titleAr: 'التسليم النهائي',
      isCompleted: done,
      dueDate: createdAt,
    },
  ];
}

export function mapVendorOrder(row: OrderRow): VendorServiceOrderItem {
  const milestones = milestonesFor(row.status, row.createdAt);
  const completed = milestones.filter((item) => item.isCompleted).length;
  const eventTitle = row.eventTitle || row.rfqTitle || row.orderNumber;
  return {
    id: String(row.id),
    orderNumber: row.orderNumber,
    rfqId: '',
    quotationId: '',
    eventTitle,
    eventTitleAr: eventTitle,
    organizerName: row.organizerName || 'Organizer',
    organizerPhone: '',
    organizerEmail: '',
    venueName: row.vendorName || '',
    venueCity: '',
    eventDate: row.createdAt,
    contractValue: Number(row.proposedPrice || 0),
    paidAmount: 0,
    status: mapOrderStatus(row.status),
    progressPercent: Math.round((completed / milestones.length) * 100),
    milestones,
    notes: [],
    createdAt: row.createdAt,
  };
}

export function mapVendorReview(row: ReviewRow): VendorReviewItem {
  const rating = row.ratingOverall;
  const title = row.eventId ? `Event #${row.eventId}` : 'Service review';
  return {
    id: String(row.id),
    organizerName: row.author?.displayName || 'Organizer',
    organizerAvatar: '',
    eventTitle: title,
    eventTitleAr: title,
    rating,
    qualityRating: row.qualityScore ?? rating,
    punctualityRating: rating,
    communicationRating: row.communicationScore ?? rating,
    valueRating: row.valueScore ?? rating,
    comment: row.comment || '',
    date: row.createdAt,
  };
}

async function listTaxonomy(): Promise<TaxonomyService[]> {
  const response = await apiClient.get<ApiResponse<TaxonomyService[]>>('/services');
  return unwrapList(response.data.data);
}

export const vendorService = {
  async getProfile(userId: string, user?: UserProfile | null): Promise<VendorCompanyProfile> {
    try {
      const response = await apiClient.get<ApiResponse<CompanyProfileRow>>(`/companies/${userId}`);
      if (!response.data.data) throw new Error('Company profile not found');
      return mapVendorProfile(response.data.data, user);
    } catch (error) {
      if (IS_MOCK_FALLBACK) return INITIAL_VENDOR_PROFILE;
      throw error;
    }
  },

  async listCatalog(): Promise<VendorServiceItem[]> {
    try {
      const response = await apiClient.get<ApiResponse<CatalogRow[]>>('/companies/services');
      return unwrapList(response.data.data).map(mapCatalogItem);
    } catch (error) {
      if (IS_MOCK_FALLBACK) return INITIAL_VENDOR_SERVICES;
      throw error;
    }
  },

  async addCatalogItem(input: VendorServiceItem | Omit<VendorServiceItem, 'id'>): Promise<void> {
    const [taxonomy, catalog] = await Promise.all([listTaxonomy(), this.listCatalog()]);
    const used = new Set(
      catalog
        .map((item) => taxonomy.find((service) => service.name === item.title)?.id)
        .filter((id): id is number => typeof id === 'number')
    );
    const byTitle = taxonomy.find(
      (service) => service.name.toLowerCase() === input.title.trim().toLowerCase() && !used.has(service.id)
    );
    const byCategory = taxonomy.find(
      (service) =>
        !used.has(service.id) &&
        (service.category?.name === input.category ||
          service.name.toLowerCase().includes(input.category.toLowerCase()) ||
          input.category.toLowerCase().includes((service.category?.name || '').toLowerCase()))
    );
    const fallback = taxonomy.find((service) => !used.has(service.id));
    const chosen = byTitle || byCategory || fallback;
    if (!chosen) throw new Error('No matching marketplace service is available to add');

    const response = await apiClient.post<ApiResponse>('/companies/services', {
      serviceId: chosen.id,
      pricingReference: `${input.basePrice} EGP`.slice(0, 255),
      description: (input.description || input.title).slice(0, 2000),
      isAvailable: input.isActive !== false,
    });
    if (!response.data.success) {
      throw new Error(response.data.error?.message || 'Failed to add catalog service');
    }
  },

  async updateCatalogItem(
    id: string,
    updates: Partial<VendorServiceItem>
  ): Promise<void> {
    const response = await apiClient.patch<ApiResponse>(`/companies/services/${id}`, {
      ...(updates.description !== undefined ? { description: updates.description } : {}),
      ...(updates.basePrice !== undefined ? { pricingReference: `${updates.basePrice} EGP`.slice(0, 255) } : {}),
      ...(updates.isActive !== undefined ? { isAvailable: updates.isActive } : {}),
    });
    if (!response.data.success) {
      throw new Error(response.data.error?.message || 'Failed to update catalog service');
    }
  },

  async deleteCatalogItem(id: string): Promise<void> {
    const response = await apiClient.delete<ApiResponse>(`/companies/services/${id}`);
    if (!response.data.success) {
      throw new Error(response.data.error?.message || 'Failed to delete catalog service');
    }
  },

  async listRfqs(quotedIds: Set<string>): Promise<VendorRFQItem[]> {
    try {
      const response = await apiClient.get<ApiResponse<{ items?: RfqRow[] } | RfqRow[]>>('/rfq', {
        params: { limit: 50, page: 1 },
      });
      const rows = unwrapList(response.data.data as { items?: RfqRow[] });
      const detailed = await Promise.all(
        rows.map(async (row) => {
          try {
            const detail = await apiClient.get<ApiResponse<RfqRow>>(`/rfq/${row.id}`);
            return detail.data.data || row;
          } catch {
            return row;
          }
        })
      );
      return detailed.map((row) =>
        mapVendorRfq(row, quotedIds.has(String(row.id)) || Boolean(row.myQuotation))
      );
    } catch (error) {
      if (IS_MOCK_FALLBACK) return INITIAL_VENDOR_RFQS;
      const status = (error as { response?: { status?: number } }).response?.status;
      if (status === 403) return [];
      throw error;
    }
  },

  async listQuotations(): Promise<VendorQuotationItem[]> {
    try {
      const response = await apiClient.get<ApiResponse<{ items?: QuotationRow[] } | QuotationRow[]>>(
        '/quotations/mine',
        { params: { limit: 50, page: 1 } }
      );
      return unwrapList(response.data.data as { items?: QuotationRow[] })
        .filter((row) => row.status !== 'WITHDRAWN')
        .map(mapVendorQuotation);
    } catch (error) {
      if (IS_MOCK_FALLBACK) return INITIAL_VENDOR_QUOTATIONS;
      throw error;
    }
  },

  async submitQuotation(input: Omit<VendorQuotationItem, 'id' | 'submittedAt' | 'status'>): Promise<void> {
    const scope = (input.scopeSummary || input.scopeSummaryAr || 'Vendor quotation scope').trim();
    const response = await apiClient.post<ApiResponse>('/quotations', {
      requestId: Number(input.rfqId),
      proposedPrice: input.proposedPrice,
      scopeOfWork: scope.length >= 10 ? scope : `${scope} proposal`,
      deliveryDays: Math.max(1, input.timelineDays || 1),
      terms: input.terms,
      deliverables: input.items,
    });
    if (!response.data.success) {
      throw new Error(response.data.error?.message || 'Failed to submit quotation');
    }
  },

  async withdrawQuotation(id: string): Promise<void> {
    const response = await apiClient.post<ApiResponse>(`/quotations/${id}/withdraw`);
    if (!response.data.success) {
      throw new Error(response.data.error?.message || 'Failed to withdraw quotation');
    }
  },

  async listOrders(): Promise<VendorServiceOrderItem[]> {
    try {
      const response = await apiClient.get<ApiResponse<{ items?: OrderRow[] } | OrderRow[]>>(
        '/service-orders',
        { params: { limit: 50, page: 1 } }
      );
      return unwrapList(response.data.data as { items?: OrderRow[] }).map(mapVendorOrder);
    } catch (error) {
      if (IS_MOCK_FALLBACK) return INITIAL_VENDOR_ORDERS;
      throw error;
    }
  },

  async updateOrderStatus(id: string, target: ServiceOrderStatus): Promise<void> {
    const detail = await apiClient.get<ApiResponse<{ status: string }>>(`/service-orders/${id}`);
    let current = detail.data.data?.status || 'PENDING';
    const steps: string[] = [];
    if (target === 'CANCELLED') {
      steps.push('CANCELLED');
    } else if (target === 'COMPLETED') {
      if (current === 'PENDING') steps.push('ACCEPTED', 'IN_PROGRESS', 'COMPLETED');
      else if (current === 'ACCEPTED') steps.push('IN_PROGRESS', 'COMPLETED');
      else if (current === 'IN_PROGRESS') steps.push('COMPLETED');
    } else if (target === 'IN_PROGRESS') {
      if (current === 'PENDING') steps.push('ACCEPTED', 'IN_PROGRESS');
      else if (current === 'ACCEPTED') steps.push('IN_PROGRESS');
    } else if (target === 'PENDING' && current === 'PENDING') {
      return;
    }
    for (const status of steps) {
      const response = await apiClient.patch<ApiResponse>(`/service-orders/${id}/status`, { status });
      if (!response.data.success) {
        throw new Error(response.data.error?.message || 'Failed to update service order');
      }
      current = status;
    }
  },

  async listReviews(): Promise<VendorReviewItem[]> {
    try {
      const response = await apiClient.get<ApiResponse<ReviewRow[] | { items?: ReviewRow[] }>>(
        '/vendor/reviews',
        { params: { limit: 50, page: 1 } }
      );
      return unwrapList(response.data.data as { items?: ReviewRow[] }).map(mapVendorReview);
    } catch (error) {
      if (IS_MOCK_FALLBACK) return INITIAL_VENDOR_REVIEWS;
      throw error;
    }
  },

  async submitKyc(commercialRegister: File, taxCard: File): Promise<void> {
    const form = new FormData();
    form.append('commercialRegister', commercialRegister);
    form.append('taxCard', taxCard);
    const response = await apiClient.post<ApiResponse>('/companies/kyc', form, {
      transformRequest: [
        (data, headers) => {
          if (headers) {
            delete headers['Content-Type'];
          }
          return data;
        },
      ],
    });
    if (!response.data.success) {
      throw new Error(response.data.error?.message || 'Failed to submit KYC documents');
    }
  },

  async getKycDocumentUrl(type: 'commercial-register' | 'tax-card'): Promise<string> {
    const response = await apiClient.get(`/companies/kyc/documents/${type}`, { responseType: 'blob' });
    const blob = response.data as Blob;
    if (!blob || blob.size === 0) return '';
    return URL.createObjectURL(blob);
  },
};

export default vendorService;
