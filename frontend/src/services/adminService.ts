import { apiClient, ApiResponse, IS_MOCK_FALLBACK } from './apiClient';
import {
  AdminBroadcastItem,
  AdminCategoryItem,
  AdminDisputeItem,
  AdminModerationEvent,
  AdminLiveOverview,
  AdminSystemHealthMetrics,
  EMPTY_ADMIN_LIVE_OVERVIEW,
  AdminUserItem,
  EventItem,
  EventStatus,
  KYCDocument,
  KYCStatus,
  Role,
  VendorKYCItem,
} from '../types';
import {
  INITIAL_ADMIN_USERS,
  INITIAL_MODERATION_EVENTS,
  INITIAL_VENDOR_KYC,
} from '../mock/adminData';
import { getEventsApiErrorMessage } from './eventsService';

export { getEventsApiErrorMessage as getAdminApiErrorMessage };

const ROLE_FROM_API: Record<string, Role> = {
  ATTENDEE: 'attendee',
  ORGANIZER: 'organizer',
  VENDOR: 'vendor',
  ADMIN: 'admin',
  attendee: 'attendee',
  organizer: 'organizer',
  vendor: 'vendor',
  admin: 'admin',
};

const ROLE_TO_API: Record<Role, 'ATTENDEE' | 'ORGANIZER' | 'VENDOR' | 'ADMIN'> = {
  attendee: 'ATTENDEE',
  organizer: 'ORGANIZER',
  vendor: 'VENDOR',
  admin: 'ADMIN',
};

const ADMIN_EVENT_STATUSES = ['PENDING_APPROVAL', 'APPROVED', 'REJECTED', 'PUBLISHED'] as const;
const KYC_STATUSES = ['PENDING', 'VERIFIED', 'REJECTED', 'REVISION_REQUESTED'] as const;

interface AdminUserRow {
  id: number;
  email: string;
  name: string;
  phone?: string | null;
  status: string;
  createdAt: string;
  role: { name: string } | string;
  organizer?: { organizationName?: string | null } | null;
  executionCompany?: { companyName?: string | null } | null;
}

interface AdminCompanyRow {
  id: number;
  userId: number;
  companyName: string;
  contactPerson: string;
  location?: string | null;
  verificationStatus: KYCStatus | 'REVISION_REQUESTED';
  kycSubmittedAt?: string | null;
  reviewedAt?: string | null;
  rejectionReason?: string | null;
  hasCommercialRegister?: boolean;
  hasTaxCard?: boolean;
  user?: { id: number; email: string; name: string; phone?: string | null };
}

function unwrapList<T>(payload: T[] | { items?: T[] } | undefined): T[] {
  if (!payload) return [];
  if (Array.isArray(payload)) return payload;
  if (Array.isArray(payload.items)) return payload.items;
  return [];
}

function emptyDoc(
  type: KYCDocument['type'],
  title: string,
  titleAr: string,
  fileUrl: string
): KYCDocument {
  return {
    type,
    title,
    titleAr,
    docNumber: '—',
    issueDate: '—',
    expiryDate: '—',
    fileUrl,
    fileSize: '—',
    verified: false,
  };
}

export function mapEventToModeration(event: EventItem & { submittedAt?: string }): AdminModerationEvent {
  return {
    id: event.id,
    title: event.title,
    titleAr: event.titleAr || event.title,
    category: event.cat,
    categoryAr: event.cat,
    organizerName: event.organizer || 'Organizer',
    organizerEmail: '',
    date: event.date,
    time: event.time || '10:00',
    venue: event.venue,
    city: event.city,
    price: event.price,
    capacity: event.capacity || event.left || 0,
    submittedAt: event.submittedAt || event.date,
    status: (event.status || 'PendingApproval') as EventStatus,
    description: event.description || '',
    descriptionAr: event.descriptionAr,
    coverImage: event.img || '',
    tiers: event.tiers || [],
    speakers: event.speakers || [],
    agenda: event.agenda || [],
    complianceCheck: {
      venueConfirmed: Boolean(event.venue),
      pricingValid: event.price >= 0,
      termsAccepted: true,
      aiContentClean: true,
    },
  };
}

function mapAdminUser(row: AdminUserRow): AdminUserItem {
  const roleName = typeof row.role === 'string' ? row.role : row.role?.name;
  return {
    id: String(row.id),
    name: row.name,
    email: row.email,
    phone: row.phone || undefined,
    role: ROLE_FROM_API[roleName] || 'attendee',
    active: row.status === 'ACTIVE',
    joinedDate: String(row.createdAt).slice(0, 10),
    auditLog: [],
  };
}

async function fetchKycDocumentUrl(companyId: number, type: 'commercial-register' | 'tax-card'): Promise<string> {
  try {
    const response = await apiClient.get(`/admin/companies/${companyId}/documents/${type}`, {
      responseType: 'blob',
    });
    const blob = response.data as Blob;
    if (!blob || blob.size === 0) return '';
    return URL.createObjectURL(blob);
  } catch {
    return '';
  }
}

async function mapCompany(row: AdminCompanyRow, withDocs: boolean): Promise<VendorKYCItem> {
  const crUrl =
    withDocs && row.hasCommercialRegister
      ? await fetchKycDocumentUrl(row.userId, 'commercial-register')
      : '';
  const taxUrl =
    withDocs && row.hasTaxCard ? await fetchKycDocumentUrl(row.userId, 'tax-card') : '';

  return {
    id: String(row.userId),
    companyName: row.companyName,
    category: 'Services',
    contactPerson: row.contactPerson,
    email: row.user?.email || '',
    phone: row.user?.phone || '',
    submittedAt: row.kycSubmittedAt ? String(row.kycSubmittedAt).replace('T', ' ').slice(0, 16) : '',
    reviewedAt: row.reviewedAt ? String(row.reviewedAt).replace('T', ' ').slice(0, 16) : undefined,
    status: row.verificationStatus,
    rejectionReason: row.rejectionReason || undefined,
    revisionNotes: row.verificationStatus === 'REVISION_REQUESTED' ? row.rejectionReason || undefined : undefined,
    documents: {
      commercialRegister: emptyDoc('commercial_register', 'Commercial Register', 'السجل التجاري', crUrl),
      taxCard: emptyDoc('tax_card', 'Tax Card', 'البطاقة الضريبية', taxUrl),
    },
    city: row.location || '',
    establishedYear: 0,
    taxRegistrationNumber: '—',
    commercialRegistrationNumber: '—',
  };
}

interface EventCategoryRow {
  id: number;
  name: string;
  slug: string;
  icon?: string | null;
}

interface ServiceCategoryRow {
  id: number;
  name: string;
  icon?: string | null;
  _count?: { services?: number };
}

interface DisputeRow {
  id: number;
  bookingId?: number | null;
  serviceOrderId?: number | null;
  contractId?: number | null;
  reason: string;
  description: string;
  status: string;
  resolutionNotes?: string | null;
  createdAt: string;
  updatedAt: string;
  reporter?: { name?: string; email?: string } | null;
}

interface AdminAnalyticsRow {
  ticketsSold?: number;
  grossRevenue?: number;
  usersByRole?: Record<string, number>;
  eventsByStatus?: Record<string, number>;
  bookingsByStatus?: Record<string, number>;
  verifiedCompanies?: number;
  rfqsByStatus?: Record<string, number>;
  serviceOrdersByStatus?: Record<string, number>;
  last30Days?: {
    newUsersByDay?: { date: string; count: number }[];
    bookingsByDay?: { date: string; count: number }[];
  };
  health?: {
    memoryMb?: number;
    dbPingMs?: number;
    requests?: {
      total?: number;
      avgMs?: number;
      byStatusClass?: { '2xx'?: number };
    };
    ai?: {
      avgLatencyMs?: number;
      calls?: number;
      failures?: number;
      breakerState?: string;
    };
  };
}

const EMPTY_METRICS: AdminSystemHealthMetrics = {
  apiLatencyMs: 0,
  apiSuccessRate: 0,
  aiLatencyMs: 0,
  aiUptimePercent: 0,
  aiExtractionAccuracy: 0,
  gateCheckinAvgMs: 0,
  gateThroughputPerMin: 0,
  activeGateSockets: 0,
  totalCheckinsToday: 0,
  dbPoolUsagePercent: 0,
  memoryUsagePercent: 0,
};

function slugify(value: string): string {
  return value
    .trim()
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '')
    .slice(0, 100);
}

function mapEventCategory(row: EventCategoryRow): AdminCategoryItem {
  return {
    id: `event:${row.id}`,
    name: row.name,
    nameAr: row.name,
    type: 'event',
    slug: row.slug,
    iconName: row.icon || 'Tag',
    color: '#2563EB',
    count: 0,
    active: true,
  };
}

function mapServiceCategory(row: ServiceCategoryRow): AdminCategoryItem {
  return {
    id: `service:${row.id}`,
    name: row.name,
    nameAr: row.name,
    type: 'service',
    slug: slugify(row.name) || String(row.id),
    iconName: row.icon || 'Briefcase',
    color: '#2563EB',
    count: row._count?.services ?? 0,
    active: true,
  };
}

function mapDisputeStatus(status: string): AdminDisputeItem['status'] {
  if (status === 'UNDER_REVIEW') return 'In Progress';
  if (status === 'RESOLVED' || status === 'DISMISSED') return 'Resolved';
  return 'Open';
}

function mapDispute(row: DisputeRow): AdminDisputeItem {
  const createdAt = String(row.createdAt).replace('T', ' ').slice(0, 16);
  const updatedAt = String(row.updatedAt).replace('T', ' ').slice(0, 16);
  const timeline: AdminDisputeItem['timeline'] = [
    {
      id: `dispute-${row.id}-open`,
      author: row.reporter?.name || 'Reporter',
      role: 'attendee',
      message: row.description,
      timestamp: createdAt,
    },
  ];
  if (row.resolutionNotes) {
    timeline.push({
      id: `dispute-${row.id}-resolution`,
      author: 'Admin',
      role: 'admin',
      message: row.resolutionNotes,
      timestamp: updatedAt,
    });
  }
  return {
    id: String(row.id),
    title: row.reason,
    titleAr: row.reason,
    type: row.serviceOrderId || row.contractId ? 'rfq' : 'event',
    status: mapDisputeStatus(row.status),
    priority: 'Medium',
    complainant: {
      name: row.reporter?.name || 'Reporter',
      role: 'attendee',
      email: row.reporter?.email || '',
    },
    respondent: {
      name: '—',
      role: row.serviceOrderId || row.contractId ? 'vendor' : 'organizer',
      email: '',
    },
    createdAt,
    updatedAt,
    description: row.description,
    resolutionNotes: row.resolutionNotes || undefined,
    timeline,
  };
}

function countMap(source: Record<string, number> | undefined): number {
  if (!source) return 0;
  return Object.values(source).reduce((sum, value) => sum + (Number(value) || 0), 0);
}

function mapOverview(row: AdminAnalyticsRow): AdminLiveOverview {
  const events = row.eventsByStatus || {};
  const rfqs = row.rfqsByStatus || {};
  const orders = row.serviceOrdersByStatus || {};
  const bookings = row.bookingsByStatus || {};
  return {
    attendees: row.usersByRole?.ATTENDEE ?? 0,
    organizers: row.usersByRole?.ORGANIZER ?? 0,
    vendors: row.usersByRole?.VENDOR ?? row.verifiedCompanies ?? 0,
    ticketsSold: row.ticketsSold ?? 0,
    grossRevenue: row.grossRevenue ?? 0,
    cancelledBookings: bookings.CANCELLED ?? 0,
    eventsTotal: countMap(events),
    publishedEvents: (events.PUBLISHED ?? 0) + (events.ACTIVE ?? 0),
    completedEvents: events.COMPLETED ?? 0,
    pendingEvents: events.PENDING_APPROVAL ?? 0,
    verifiedCompanies: row.verifiedCompanies ?? 0,
    openRfqs: rfqs.OPEN ?? 0,
    awardedRfqs: rfqs.AWARDED ?? 0,
    completedOrders: orders.COMPLETED ?? 0,
    aiCalls: row.health?.ai?.calls ?? 0,
    bookingsTotal: countMap(bookings),
    recentDays: (row.last30Days?.newUsersByDay || []).slice(-8).map((day, index, days) => {
      const source = row.last30Days?.newUsersByDay || [];
      const offset = source.length - days.length;
      const bookingDay = row.last30Days?.bookingsByDay?.[offset + index];
      return {
        date: String(day.date).slice(5),
        users: Number(day.count) || 0,
        bookings: Number(bookingDay?.count) || 0,
      };
    }),
  };
}

function mapMetrics(row: AdminAnalyticsRow): AdminSystemHealthMetrics {
  const requests = row.health?.requests;
  const total = requests?.total ?? 0;
  const okCount = requests?.byStatusClass?.['2xx'] ?? 0;
  const ai = row.health?.ai;
  const calls = ai?.calls ?? 0;
  const failures = ai?.failures ?? 0;
  return {
    ...EMPTY_METRICS,
    apiLatencyMs: Math.round(requests?.avgMs ?? 0),
    apiSuccessRate: total > 0 ? Number(((okCount / total) * 100).toFixed(2)) : 100,
    aiLatencyMs: Math.round(ai?.avgLatencyMs ?? 0),
    aiUptimePercent: calls > 0 ? Number((((calls - failures) / calls) * 100).toFixed(2)) : ai?.breakerState === 'OPEN' ? 0 : 100,
    totalCheckinsToday: row.ticketsSold ?? 0,
    memoryUsagePercent: Math.round(row.health?.memoryMb ?? 0),
    dbPoolUsagePercent: Math.round(row.health?.dbPingMs ?? 0),
  };
}

export const adminService = {
  async listModerationEvents(): Promise<AdminModerationEvent[]> {
    try {
      const pages = await Promise.all(
        ADMIN_EVENT_STATUSES.map((status) =>
          apiClient.get<ApiResponse<EventItem[]>>('/admin/events', {
            params: { status, limit: 50, page: 1 },
          })
        )
      );
      const items = pages.flatMap((res) => unwrapList(res.data.data));
      const byId = new Map<number, AdminModerationEvent>();
      for (const item of items) {
        byId.set(item.id, mapEventToModeration(item));
      }
      return Array.from(byId.values());
    } catch (error) {
      if (IS_MOCK_FALLBACK) return INITIAL_MODERATION_EVENTS;
      throw error;
    }
  },

  async getModerationEvent(id: number): Promise<AdminModerationEvent | null> {
    try {
      const response = await apiClient.get<ApiResponse<EventItem>>(`/events/${id}`);
      if (response.data.success && response.data.data) {
        return mapEventToModeration(response.data.data);
      }
      return null;
    } catch (error) {
      if (IS_MOCK_FALLBACK) {
        return INITIAL_MODERATION_EVENTS.find((e) => e.id === id) || null;
      }
      throw error;
    }
  },

  async reviewEvent(id: number, decision: 'APPROVE' | 'REJECT', reason?: string): Promise<void> {
    try {
      const response = await apiClient.post<ApiResponse>(`/admin/events/${id}/review`, {
        decision,
        ...(reason ? { reason } : {}),
      });
      if (!response.data.success) {
        throw new Error(response.data.error?.message || 'Failed to review event');
      }
    } catch (error) {
      if (IS_MOCK_FALLBACK) return;
      throw error;
    }
  },

  async cancelEvent(id: number, reason: string): Promise<void> {
    try {
      const response = await apiClient.post<ApiResponse>(`/events/${id}/cancel`, { reason });
      if (!response.data.success) {
        throw new Error(response.data.error?.message || 'Failed to cancel event');
      }
    } catch (error) {
      if (IS_MOCK_FALLBACK) return;
      throw error;
    }
  },

  async listKycQueue(): Promise<VendorKYCItem[]> {
    try {
      const pages = await Promise.all(
        KYC_STATUSES.map((status) =>
          apiClient.get<ApiResponse<{ items: AdminCompanyRow[] } | AdminCompanyRow[]>>('/admin/companies', {
            params: { status, limit: 50, page: 1 },
          })
        )
      );
      const rows = pages.flatMap((res) => unwrapList(res.data.data as { items?: AdminCompanyRow[] }));
      return Promise.all(rows.map((row) => mapCompany(row, true)));
    } catch (error) {
      if (IS_MOCK_FALLBACK) return INITIAL_VENDOR_KYC;
      throw error;
    }
  },

  async reviewKyc(
    companyId: string,
    decision: 'VERIFIED' | 'REJECTED' | 'REVISION_REQUESTED',
    reason?: string
  ): Promise<void> {
    try {
      const response = await apiClient.patch<ApiResponse>(`/admin/companies/${companyId}/kyc`, {
        decision,
        ...(reason ? { reason } : {}),
      });
      if (!response.data.success) {
        throw new Error(response.data.error?.message || 'Failed to review KYC');
      }
    } catch (error) {
      if (IS_MOCK_FALLBACK) return;
      throw error;
    }
  },

  async listUsers(): Promise<AdminUserItem[]> {
    try {
      const response = await apiClient.get<ApiResponse<{ items: AdminUserRow[] } | AdminUserRow[]>>(
        '/admin/users',
        { params: { limit: 50, page: 1 } }
      );
      return unwrapList(response.data.data as { items?: AdminUserRow[] }).map(mapAdminUser);
    } catch (error) {
      if (IS_MOCK_FALLBACK) return INITIAL_ADMIN_USERS;
      throw error;
    }
  },

  async setUserStatus(userId: string, status: 'ACTIVE' | 'SUSPENDED', reason?: string): Promise<void> {
    try {
      const response = await apiClient.patch<ApiResponse>(`/admin/users/${userId}/status`, {
        status,
        ...(reason ? { reason } : {}),
      });
      if (!response.data.success) {
        throw new Error(response.data.error?.message || 'Failed to update user status');
      }
    } catch (error) {
      if (IS_MOCK_FALLBACK) return;
      throw error;
    }
  },

  async createUser(input: {
    name: string;
    email: string;
    phone?: string;
    role: Role;
    password: string;
  }): Promise<AdminUserItem> {
    try {
      const response = await apiClient.post<ApiResponse<AdminUserRow>>('/admin/users', {
        name: input.name,
        email: input.email,
        ...(input.phone ? { phone: input.phone } : {}),
        role: ROLE_TO_API[input.role],
        password: input.password,
      });
      if (response.data.success && response.data.data) {
        return mapAdminUser(response.data.data);
      }
      throw new Error(response.data.error?.message || 'Failed to create user');
    } catch (error) {
      if (IS_MOCK_FALLBACK) {
        return {
          id: `USR-${Date.now()}`,
          name: input.name,
          email: input.email,
          phone: input.phone,
          role: input.role,
          active: true,
          joinedDate: new Date().toISOString().slice(0, 10),
          auditLog: [],
        };
      }
      throw error;
    }
  },

  async listCategories(): Promise<AdminCategoryItem[]> {
    try {
      const [events, services] = await Promise.all([
        apiClient.get<ApiResponse<EventCategoryRow[]>>('/admin/categories'),
        apiClient.get<ApiResponse<ServiceCategoryRow[]>>('/service-categories'),
      ]);
      return [
        ...unwrapList(events.data.data).map(mapEventCategory),
        ...unwrapList(services.data.data).map(mapServiceCategory),
      ];
    } catch (error) {
      if (IS_MOCK_FALLBACK) return [];
      throw error;
    }
  },

  async createCategory(input: Omit<AdminCategoryItem, 'id'>): Promise<void> {
    const slug = slugify(input.slug || input.name);
    if (input.type === 'service') {
      const response = await apiClient.post<ApiResponse>('/admin/service-categories', {
        name: input.name.trim(),
        icon: input.iconName,
      });
      if (!response.data.success) {
        throw new Error(response.data.error?.message || 'Failed to create service category');
      }
      return;
    }
    const response = await apiClient.post<ApiResponse>('/admin/categories', {
      name: input.name.trim(),
      slug: slug.length >= 2 ? slug : `category-${Date.now()}`,
      icon: input.iconName,
    });
    if (!response.data.success) {
      throw new Error(response.data.error?.message || 'Failed to create category');
    }
  },

  async listDisputes(): Promise<AdminDisputeItem[]> {
    try {
      const response = await apiClient.get<ApiResponse<DisputeRow[] | { items?: DisputeRow[] }>>(
        '/admin/disputes',
        { params: { limit: 50, page: 1 } }
      );
      return unwrapList(response.data.data).map(mapDispute);
    } catch (error) {
      if (IS_MOCK_FALLBACK) return [];
      throw error;
    }
  },

  async updateDispute(
    id: string,
    status: 'Open' | 'In Progress' | 'Resolved',
    note?: string
  ): Promise<void> {
    const next = status === 'Resolved' ? 'RESOLVED' : status === 'In Progress' ? 'UNDER_REVIEW' : null;
    if (!next) {
      throw new Error('Disputes can move to review or a closed status');
    }
    const resolutionNotes = (note || '').trim();
    if (next === 'RESOLVED' && resolutionNotes.length < 3) {
      throw new Error('Resolution notes of at least 3 characters are required to close a dispute');
    }
    const response = await apiClient.patch<ApiResponse>(`/admin/disputes/${id}`, {
      status: next,
      ...(resolutionNotes ? { resolutionNotes } : {}),
    });
    if (!response.data.success) {
      throw new Error(response.data.error?.message || 'Failed to update dispute');
    }
  },

  async sendBroadcast(input: Omit<AdminBroadcastItem, 'id' | 'sentAt'>): Promise<AdminBroadcastItem> {
    const audience =
      input.targetRole === 'attendee'
        ? 'ATTENDEES'
        : input.targetRole === 'organizer'
          ? 'ORGANIZERS'
          : input.targetRole === 'vendor'
            ? 'VENDORS'
            : 'ALL';
    const title = input.title.trim().slice(0, 120);
    const message = [input.body.trim(), input.bodyAr.trim() && input.bodyAr.trim() !== input.body.trim() ? input.bodyAr.trim() : '']
      .filter(Boolean)
      .join('\n')
      .slice(0, 1000);
    const response = await apiClient.post<ApiResponse<{ recipients?: number }>>(
      '/admin/notifications/broadcast',
      { title, message, audience }
    );
    if (!response.data.success) {
      throw new Error(response.data.error?.message || 'Failed to send broadcast');
    }
    return {
      ...input,
      id: `BRD-${Date.now()}`,
      sentAt: new Date().toISOString().replace('T', ' ').slice(0, 16),
      recipientsCount: response.data.data?.recipients ?? 0,
    };
  },

  async getHealthMetrics(): Promise<AdminSystemHealthMetrics> {
    const snapshot = await this.getAnalyticsSnapshot();
    return snapshot.metrics;
  },

  async getAnalyticsSnapshot(): Promise<{
    metrics: AdminSystemHealthMetrics;
    overview: AdminLiveOverview;
  }> {
    try {
      const response = await apiClient.get<ApiResponse<AdminAnalyticsRow>>('/admin/analytics');
      if (!response.data.data) {
        return { metrics: EMPTY_METRICS, overview: EMPTY_ADMIN_LIVE_OVERVIEW };
      }
      return {
        metrics: mapMetrics(response.data.data),
        overview: mapOverview(response.data.data),
      };
    } catch (error) {
      if (IS_MOCK_FALLBACK) {
        return { metrics: EMPTY_METRICS, overview: EMPTY_ADMIN_LIVE_OVERVIEW };
      }
      throw error;
    }
  },
};

export default adminService;
