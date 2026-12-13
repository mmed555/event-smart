import { AxiosError } from 'axios';
import { apiClient, ApiResponse, IS_MOCK_FALLBACK } from './apiClient';
import { DigitalTicket, Booking } from '../types';

export interface BookingPayload {
  eventId: number;
  tierId: string;
  quantity: number;
  attendees?: { name: string; email?: string }[];
}

export interface CanonicalBookingPayload {
  eventId: number;
  items: Array<{ ticketTypeId: number; quantity: number }>;
  confirmImmediately?: boolean;
  attendees?: { name: string; email?: string }[];
}

export interface GateVerifyResult {
  valid: boolean;
  ticket?: DigitalTicket;
  message: string;
  code: 'ADMIT' | 'DUPLICATE' | 'INVALID' | 'REVOKED';
  reason?: string;
  attendeeName?: string;
}

export function getTicketsApiErrorMessage(error: unknown, fallback: string): string {
  if (error instanceof AxiosError) {
    const apiMessage = error.response?.data?.error?.message;
    if (typeof apiMessage === 'string' && apiMessage.trim()) return apiMessage;
  }
  if (error instanceof Error && error.message) return error.message;
  return fallback;
}

function mockBookingBundle(payload: BookingPayload): { booking: Booking; tickets: DigitalTicket[] } {
  const mockBookingId = `BK-${Date.now().toString(36).toUpperCase()}`;
  const mockBooking: Booking = {
    id: mockBookingId,
    eventId: payload.eventId,
    eventTitle: 'Event Booking',
    eventDate: new Date().toISOString().split('T')[0],
    venue: 'Cairo International Convention Centre',
    tierName: 'General Admission',
    quantity: payload.quantity,
    unitPrice: 250,
    total: 250 * payload.quantity,
    status: 'Confirmed',
    createdAt: new Date().toISOString().split('T')[0],
    attendeeName: payload.attendees?.[0]?.name || 'Attendee',
    attendeeEmail: payload.attendees?.[0]?.email || 'attendee@example.com',
  };
  const mockTickets: DigitalTicket[] = Array.from({ length: payload.quantity }, (_, idx) => ({
    id: `TCK-${mockBookingId}-${idx + 1}`,
    bookingId: mockBookingId,
    eventId: payload.eventId,
    eventTitle: 'Event Booking',
    eventDate: new Date().toISOString().split('T')[0],
    eventTime: '10:00 AM',
    venue: 'Cairo International Convention Centre',
    city: 'Cairo',
    seat: `GA-${idx + 1}`,
    tierName: 'General Admission',
    status: 'Confirmed',
    qrToken: `EVQ-${payload.eventId}-${Date.now().toString(36)}-${Math.random().toString(36).substring(2, 6)}`,
    attendeeName: payload.attendees?.[idx]?.name || 'Attendee',
    gate: 'Gate 3',
  }));
  return { booking: mockBooking, tickets: mockTickets };
}

interface BookingListItem {
  id: number | string;
  eventId: number;
  totalAmount: number;
  status: string;
  createdAt: string;
  event?: { id: number; title: string; startAt: string; endAt?: string; format?: string } | null;
  items?: Array<{ quantity: number; unitPrice: number; ticketTypeName?: string }>;
}

interface BookingDetail extends BookingListItem {
  tickets?: Array<{ id: number; ticketCode: string; status: string; ticketTypeId: number }>;
}

interface TicketListItem {
  id: number;
  bookingId: number;
  ticketCode: string;
  status: string;
  eventTitle: string;
  eventStartAt: string;
  ticketTypeName: string;
  price: number;
}

function unwrapItems<T>(payload: T[] | { items?: T[] } | undefined): T[] {
  if (Array.isArray(payload)) return payload;
  if (payload && Array.isArray(payload.items)) return payload.items;
  return [];
}

function mapBookingStatus(status: string): Booking['status'] {
  const value = status.toUpperCase();
  if (value === 'PENDING') return 'Pending';
  if (value === 'CONFIRMED') return 'Confirmed';
  if (value === 'COMPLETED') return 'Completed';
  return 'Cancelled';
}

function mapTicketStatus(status: string): DigitalTicket['status'] {
  const value = status.toUpperCase();
  if (value === 'RESERVED') return 'Reserved';
  if (value === 'USED') return 'Used';
  if (value === 'CANCELLED') return 'Cancelled';
  return 'Confirmed';
}

function dateOnly(value?: string): string {
  if (!value) return '';
  return value.slice(0, 10);
}

function timeOnly(value?: string): string {
  if (!value) return '';
  const parsed = new Date(value);
  if (Number.isNaN(parsed.getTime())) return value.slice(11, 16);
  return parsed.toISOString().slice(11, 16);
}

export const ticketsService = {
  async listMyWallet(attendee: { name: string; email: string }): Promise<{ bookings: Booking[]; tickets: DigitalTicket[] }> {
    const [bookingsRes, ticketsRes] = await Promise.all([
      apiClient.get<ApiResponse<BookingListItem[] | { items?: BookingListItem[] }>>('/bookings', {
        params: { limit: 50, page: 1 },
      }),
      apiClient.get<ApiResponse<TicketListItem[] | { items?: TicketListItem[] }>>('/tickets/me', {
        params: { limit: 50, page: 1 },
      }),
    ]);

    const bookingRows = unwrapItems(bookingsRes.data.data);
    const ticketRows = unwrapItems(ticketsRes.data.data);
    const details = await Promise.all(
      bookingRows.map(async (row) => {
        try {
          const detail = await apiClient.get<ApiResponse<BookingDetail>>(`/bookings/${row.id}`);
          return detail.data.data ?? row;
        } catch {
          return row;
        }
      })
    );

    const bookings: Booking[] = details.map((row) => {
      const quantity = row.items?.reduce((sum, item) => sum + item.quantity, 0) ?? 0;
      const first = row.items?.[0];
      return {
        id: String(row.id),
        eventId: row.eventId,
        eventTitle: row.event?.title || '',
        eventDate: dateOnly(row.event?.startAt),
        venue: '',
        tierName: first?.ticketTypeName || '',
        quantity,
        unitPrice: first?.unitPrice ?? 0,
        total: Number(row.totalAmount) || 0,
        status: mapBookingStatus(String(row.status)),
        createdAt: dateOnly(String(row.createdAt)),
        attendeeName: attendee.name,
        attendeeEmail: attendee.email,
      };
    });

    const bookingById = new Map(details.map((row) => [String(row.id), row]));
    const tickets: DigitalTicket[] = [];
    for (const row of ticketRows) {
      const booking = bookingById.get(String(row.bookingId));
      const ticket: DigitalTicket = {
        id: String(row.id),
        bookingId: String(row.bookingId),
        eventId: booking?.eventId ?? 0,
        eventTitle: row.eventTitle,
        eventDate: dateOnly(row.eventStartAt),
        eventTime: timeOnly(row.eventStartAt),
        venue: '',
        city: '',
        seat: '',
        tierName: row.ticketTypeName,
        status: mapTicketStatus(row.status),
        qrToken: row.ticketCode,
        ticketCode: row.ticketCode,
        attendeeName: attendee.name,
        gate: '',
      };
      if (ticket.status === 'Confirmed') {
        try {
          const qr = await this.getTicketQr(ticket.id);
          ticket.qrToken = qr.token;
          ticket.qrImageDataUrl = qr.qrImageDataUrl;
          ticket.ticketCode = qr.ticketCode;
        } catch {
          // Keep the ticket visible even if the QR image is not available yet.
        }
      }
      tickets.push(ticket);
    }

    return { bookings, tickets };
  },

  async getTicketQr(ticketId: string): Promise<{ ticketCode: string; token: string; qrImageDataUrl: string }> {
    const response = await apiClient.get<ApiResponse<{ ticketCode: string; token: string; qrImageDataUrl: string }>>(
      `/tickets/${ticketId}/qr`
    );
    if (response.data.success && response.data.data) return response.data.data;
    throw new Error(response.data.error?.message || 'Failed to load ticket QR');
  },

  async cancelBooking(bookingId: string): Promise<void> {
    const response = await apiClient.post<ApiResponse>(`/bookings/${bookingId}/cancel`);
    if (!response.data.success) {
      throw new Error(response.data.error?.message || 'Failed to cancel booking');
    }
  },

  /**
   * FE-shaped create+pay booking (`tierId` → ticketTypeId; returns `{ booking, tickets }`).
   */
  async createBooking(payload: BookingPayload): Promise<{ booking: Booking; tickets: DigitalTicket[] }> {
    try {
      const response = await apiClient.post<ApiResponse<{ booking: Booking; tickets: DigitalTicket[] }>>(
        '/bookings',
        payload
      );
      if (response.data.success && response.data.data?.booking && response.data.data?.tickets) {
        return response.data.data;
      }
      throw new Error(response.data.error?.message || 'Booking failed');
    } catch (error) {
      if (IS_MOCK_FALLBACK) {
        return mockBookingBundle(payload);
      }
      throw error;
    }
  },

  /**
   * Multi-tier create+pay using canonical `{ items }` body.
   */
  async createBookingWithItems(
    payload: CanonicalBookingPayload
  ): Promise<{ booking: Booking; tickets: DigitalTicket[] }> {
    try {
      const response = await apiClient.post<ApiResponse<{ booking: Booking; tickets: DigitalTicket[] }>>(
        '/bookings',
        { ...payload, confirmImmediately: payload.confirmImmediately ?? true }
      );
      if (response.data.success && response.data.data?.booking && response.data.data?.tickets) {
        return response.data.data;
      }
      throw new Error(response.data.error?.message || 'Booking failed');
    } catch (error) {
      if (IS_MOCK_FALLBACK) {
        const quantity = payload.items.reduce((sum, i) => sum + i.quantity, 0);
        return mockBookingBundle({
          eventId: payload.eventId,
          tierId: String(payload.items[0]?.ticketTypeId ?? '1'),
          quantity,
          attendees: payload.attendees,
        });
      }
      throw error;
    }
  },

  async payBooking(bookingId: string): Promise<void> {
    try {
      const response = await apiClient.post<ApiResponse>(`/bookings/${bookingId}/pay`, { method: 'MOCK' });
      if (!response.data.success) {
        throw new Error(response.data.error?.message || 'Payment failed');
      }
    } catch (error) {
      if (IS_MOCK_FALLBACK) return;
      throw error;
    }
  },

  /**
   * Gate QR Verification - atomic check-in (organizer/admin).
   */
  async verifyGateQR(qrToken: string): Promise<GateVerifyResult> {
    try {
      const response = await apiClient.post<ApiResponse<GateVerifyResult>>('/checkins/verify', { qrToken });
      if (response.data.success && response.data.data) {
        return response.data.data;
      }
      // Business failures may still return presented gate codes in error envelope path
      throw new Error(response.data.error?.message || 'Check-in failed');
    } catch (error) {
      if (error instanceof AxiosError && error.response?.data?.data) {
        const data = error.response.data.data as GateVerifyResult;
        if (data?.code) return data;
      }
      if (IS_MOCK_FALLBACK) {
        return {
          valid: true,
          message: 'Admitted successfully (Mock Verification)',
          code: 'ADMIT',
        };
      }
      throw error;
    }
  },
};

export default ticketsService;
