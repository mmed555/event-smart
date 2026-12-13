import { apiClient, ApiResponse, IS_MOCK_FALLBACK } from './apiClient';
import { NotificationItem, Role, UserProfile } from '../types';
import { getEventsApiErrorMessage } from './eventsService';

export { getEventsApiErrorMessage as getAccountApiErrorMessage };

export interface EventCategoryOption {
  id: number;
  name: string;
  nameAr: string;
  slug: string;
}

interface FavoriteRow {
  eventId: number;
}

interface NotificationRow {
  id: number;
  title?: string;
  message?: string;
  isRead?: boolean;
  createdAt?: string;
}

interface MeRow {
  id: number;
  name: string;
  email: string;
  phone?: string | null;
  createdAt?: string;
  role?: { name?: string } | string;
  customer?: { city?: string | null; preferencesJson?: unknown } | null;
  organizer?: { organizationName?: string | null; bio?: string | null } | null;
  executionCompany?: { companyName?: string | null } | null;
}

function unwrapItems<T>(payload: T[] | { items?: T[] } | undefined): T[] {
  if (Array.isArray(payload)) return payload;
  if (payload && Array.isArray(payload.items)) return payload.items;
  return [];
}

function roleFromApi(role: MeRow['role']): Role {
  const name = typeof role === 'string' ? role : role?.name;
  const normalized = (name || 'ATTENDEE').toUpperCase();
  if (normalized === 'ORGANIZER') return 'organizer';
  if (normalized === 'VENDOR') return 'vendor';
  if (normalized === 'ADMIN') return 'admin';
  return 'attendee';
}

function preferencesOf(value: unknown): Record<string, unknown> {
  if (value && typeof value === 'object' && !Array.isArray(value)) {
    return value as Record<string, unknown>;
  }
  return {};
}

export function mapMeToProfile(row: MeRow, previous?: UserProfile | null): UserProfile {
  const prefs = preferencesOf(row.customer?.preferencesJson);
  const interests = Array.isArray(prefs.interests) ? prefs.interests.map(String) : previous?.interests ?? [];
  return {
    id: String(row.id),
    name: row.name,
    email: row.email,
    phone: row.phone || undefined,
    avatar: previous?.avatar || '',
    role: roleFromApi(row.role),
    jobTitle: typeof prefs.jobTitle === 'string' ? prefs.jobTitle : previous?.jobTitle,
    company:
      row.organizer?.organizationName ||
      row.executionCompany?.companyName ||
      (typeof prefs.company === 'string' ? prefs.company : previous?.company),
    city: row.customer?.city || previous?.city,
    country: typeof prefs.country === 'string' ? prefs.country : previous?.country,
    bio: row.organizer?.bio || (typeof prefs.bio === 'string' ? prefs.bio : previous?.bio),
    interests,
    notificationsEnabled:
      typeof prefs.notificationsEnabled === 'boolean'
        ? prefs.notificationsEnabled
        : previous?.notificationsEnabled ?? true,
    emailUpdates: typeof prefs.emailUpdates === 'boolean' ? prefs.emailUpdates : previous?.emailUpdates ?? true,
    smsTickets: typeof prefs.smsTickets === 'boolean' ? prefs.smsTickets : previous?.smsTickets ?? false,
    twoFactorEnabled: previous?.twoFactorEnabled ?? false,
    joinedDate: row.createdAt ? row.createdAt.slice(0, 10) : previous?.joinedDate || '',
  };
}

export const accountService = {
  async getMe(previous?: UserProfile | null): Promise<UserProfile> {
    const response = await apiClient.get<ApiResponse<MeRow>>('/users/me');
    if (response.data.success && response.data.data) {
      return mapMeToProfile(response.data.data, previous);
    }
    throw new Error(response.data.error?.message || 'Failed to load profile');
  },

  async updateMe(updates: Partial<UserProfile>, current: UserProfile): Promise<UserProfile> {
    const body: Record<string, unknown> = {};
    if (updates.name && updates.name.trim().length >= 2) body.name = updates.name.trim();
    if (updates.phone !== undefined) body.phone = updates.phone?.trim() || null;
    if (updates.city !== undefined) body.city = updates.city?.trim() || null;
    if (current.role === 'organizer') {
      if (updates.company && updates.company.trim().length >= 2) body.organizationName = updates.company.trim();
      if (updates.bio !== undefined) body.bio = updates.bio;
    }
    if (current.role === 'vendor' && updates.company && updates.company.trim().length >= 2) {
      body.companyName = updates.company.trim();
    }
    body.preferencesJson = {
      interests: updates.interests ?? current.interests,
      jobTitle: updates.jobTitle ?? current.jobTitle ?? '',
      company: updates.company ?? current.company ?? '',
      bio: updates.bio ?? current.bio ?? '',
      country: updates.country ?? current.country ?? '',
      notificationsEnabled: updates.notificationsEnabled ?? current.notificationsEnabled,
      emailUpdates: updates.emailUpdates ?? current.emailUpdates,
      smsTickets: updates.smsTickets ?? current.smsTickets,
    };

    const response = await apiClient.patch<ApiResponse<MeRow>>('/users/me', body);
    if (!response.data.success) {
      throw new Error(response.data.error?.message || 'Failed to save profile');
    }
    return this.getMe({ ...current, ...updates });
  },

  async changePassword(currentPassword: string, newPassword: string): Promise<void> {
    const response = await apiClient.post<ApiResponse>('/users/me/password', {
      currentPassword,
      newPassword,
    });
    if (!response.data.success) {
      throw new Error(response.data.error?.message || 'Failed to change password');
    }
  },

  async listFavoriteIds(): Promise<number[]> {
    const response = await apiClient.get<ApiResponse<FavoriteRow[] | { items?: FavoriteRow[] }>>('/favorites', {
      params: { limit: 50, page: 1 },
    });
    return unwrapItems(response.data.data).map((row) => row.eventId);
  },

  async addFavorite(eventId: number): Promise<void> {
    await apiClient.post(`/events/${eventId}/favorite`);
  },

  async removeFavorite(eventId: number): Promise<void> {
    await apiClient.delete(`/events/${eventId}/favorite`);
  },

  async listNotifications(role: Role): Promise<NotificationItem[]> {
    const response = await apiClient.get<ApiResponse<NotificationRow[] | { items?: NotificationRow[] }>>(
      '/notifications',
      { params: { limit: 50, page: 1 } }
    );
    return unwrapItems(response.data.data).map((row) => ({
      id: String(row.id),
      role,
      title: row.title || 'Notification',
      body: row.message || '',
      read: Boolean(row.isRead),
      timestamp: row.createdAt ? new Date(row.createdAt).toLocaleString() : '',
    }));
  },

  async markAllNotificationsRead(): Promise<void> {
    await apiClient.post('/notifications/read-all');
  },

  async listCategories(): Promise<EventCategoryOption[]> {
    try {
      const response = await apiClient.get<ApiResponse<Array<{ id: number; name: string; slug: string }>>>(
        '/categories'
      );
      const rows = Array.isArray(response.data.data) ? response.data.data : [];
      return rows.map((row) => ({
        id: row.id,
        name: row.name,
        nameAr: row.name,
        slug: row.slug,
      }));
    } catch (error) {
      if (IS_MOCK_FALLBACK) return [];
      throw error;
    }
  },
};
