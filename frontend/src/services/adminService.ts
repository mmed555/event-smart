import { apiClient, ApiResponse, IS_MOCK_FALLBACK } from './apiClient';
import {
  AdminModerationEvent,
  AdminUserItem,
  EventItem,
  EventStatus,
  KYCDocument,
  KYCStatus,
  Role,
  VendorKYCItem,
} from '../types';
import { INITIAL_ADMIN_USERS, INITIAL_MODERATION_EVENTS, INITIAL_VENDOR_KYC } from '../mock/adminData';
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
};

export default adminService;
