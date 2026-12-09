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

export const ticketsService = {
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
