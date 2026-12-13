import { apiClient, ApiResponse } from './apiClient';
import { GateScanRecord } from '../types';

export interface OrganizerBookingRow {
  id: string;
  bookingId: number;
  eventId: number;
  eventTitle: string;
  attendeeName: string;
  tierName: string;
  totalAmount: number;
  status: string;
  paymentStatus: string;
  createdAt: string;
}

interface BookingApiRow {
  bookingId: number;
  customerName: string;
  ticketCountByType: Record<string, number>;
  totalAmount: number;
  paymentStatus: string;
  bookingStatus: string;
  createdAt: string;
}

interface CheckinApiRow {
  id: number;
  ticketCode: string;
  ticketTypeName: string;
  attendeeName: string;
  attendeeEmail?: string;
  gateNumber?: string | null;
  checkedInAt: string;
}

function unwrapItems<T>(payload: T[] | { items?: T[] } | undefined): T[] {
  if (Array.isArray(payload)) return payload;
  if (payload && Array.isArray(payload.items)) return payload.items;
  return [];
}

export const organizerOpsService = {
  async listEventBookings(eventId: number, eventTitle: string): Promise<OrganizerBookingRow[]> {
    const response = await apiClient.get<ApiResponse<BookingApiRow[] | { items?: BookingApiRow[] }>>(
      `/organizer/events/${eventId}/bookings`,
      { params: { limit: 50, page: 1 } }
    );
    return unwrapItems(response.data.data).map((row) => ({
      id: `${eventId}-${row.bookingId}`,
      bookingId: row.bookingId,
      eventId,
      eventTitle,
      attendeeName: row.customerName,
      tierName: Object.entries(row.ticketCountByType || {})
        .map(([name, count]) => `${name} × ${count}`)
        .join(', '),
      totalAmount: row.totalAmount,
      status: row.bookingStatus,
      paymentStatus: row.paymentStatus,
      createdAt: row.createdAt,
    }));
  },

  async exportEventBookingsCsv(eventId: number): Promise<string> {
    const response = await apiClient.get<string>(`/organizer/events/${eventId}/bookings`, {
      params: { format: 'csv' },
      responseType: 'text',
      transformResponse: [(data) => data],
    });
    return typeof response.data === 'string' ? response.data : '';
  },

  async listEventCheckins(eventId: number, eventTitle: string): Promise<GateScanRecord[]> {
    const response = await apiClient.get<ApiResponse<CheckinApiRow[] | { items?: CheckinApiRow[] }>>(
      `/organizer/events/${eventId}/checkins`,
      { params: { limit: 50, page: 1 } }
    );
    return unwrapItems(response.data.data).map((row) => ({
      id: String(row.id),
      ticketId: row.ticketCode,
      attendeeName: row.attendeeName,
      attendeeEmail: row.attendeeEmail,
      eventTitle,
      tier: row.ticketTypeName,
      timestamp: new Date(row.checkedInAt).toLocaleString(),
      status: 'ADMIT' as const,
      gateName: row.gateNumber || 'Gate',
    }));
  },

  async getAttendance(eventId: number): Promise<{ admittedCount: number; totalCapacity: number }> {
    const response = await apiClient.get<ApiResponse<Record<string, number>>>(
      `/organizer/events/${eventId}/attendance`
    );
    const data = response.data.data || {};
    return {
      admittedCount: Number(data.checkedInCount ?? data.admittedCount ?? data.checkedIn ?? 0),
      totalCapacity: Number(data.capacity ?? data.totalCapacity ?? data.sold ?? 0),
    };
  },
};
