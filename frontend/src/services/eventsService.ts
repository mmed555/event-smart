import { AxiosError } from 'axios';
import { apiClient, ApiResponse, IS_MOCK_FALLBACK } from './apiClient';
import { AgendaItem, EventItem, TicketTier } from '../types';
import { INITIAL_EVENTS } from '../mock/data';

export interface EventFilterParams {
  category?: string;
  city?: string;
  date?: string;
  q?: string;
  page?: number;
  limit?: number;
  status?: string;
}

export interface CreateTicketTypePayload {
  name: string;
  price: number;
  capacity: number;
  cancellable?: boolean;
}

export interface CreateSchedulePayload {
  title: string;
  startAt: string;
  endAt: string;
  locationRoom?: string | null;
}

/** Wizard / FE create payload accepted by backend createParser (ADR-0003). */
export type CreateEventPayload = Partial<EventItem> & {
  category?: string;
  format?: string;
  startAt?: string;
  endAt?: string;
  coverImagePath?: string;
};

export function getEventsApiErrorMessage(error: unknown, fallback: string): string {
  if (error instanceof AxiosError) {
    const apiMessage = error.response?.data?.error?.message;
    if (typeof apiMessage === 'string' && apiMessage.trim()) return apiMessage;
  }
  if (error instanceof Error && error.message) return error.message;
  return fallback;
}

/**
 * Map a loose agenda time label ("09:00 AM", "10:00") onto the event date as ISO timestamps.
 */
export function agendaItemToSchedulePayload(
  eventDate: string,
  item: AgendaItem,
  durationMinutes = 60
): CreateSchedulePayload | null {
  const match = item.time.match(/(\d{1,2}):(\d{2})\s*(AM|PM)?/i);
  if (!match) return null;

  let hours = Number(match[1]);
  const minutes = Number(match[2]);
  const meridiem = match[3]?.toUpperCase();
  if (meridiem === 'PM' && hours < 12) hours += 12;
  if (meridiem === 'AM' && hours === 12) hours = 0;

  const start = new Date(`${eventDate.slice(0, 10)}T00:00:00.000Z`);
  if (Number.isNaN(start.getTime())) return null;
  start.setUTCHours(hours, minutes, 0, 0);
  const end = new Date(start.getTime() + durationMinutes * 60 * 1000);

  return {
    title: item.title.trim() || 'Session',
    startAt: start.toISOString(),
    endAt: end.toISOString(),
    locationRoom: item.stage ?? item.speaker ?? null,
  };
}

function mockCreatedEvent(eventData: CreateEventPayload): EventItem {
  return {
    id: Date.now(),
    title: eventData.title || 'Untitled Event',
    cat: eventData.cat || eventData.category || 'Conference',
    date: eventData.date || new Date().toISOString().split('T')[0],
    time: eventData.time || '10:00',
    venue: eventData.venue || 'Cairo International Convention Centre',
    city: eventData.city || 'Cairo',
    address: eventData.address,
    price: eventData.price || 0,
    left: eventData.left || eventData.capacity || 100,
    capacity: eventData.capacity || 100,
    status: eventData.status || 'Draft',
    img: eventData.img || eventData.coverImagePath || '',
    organizer: eventData.organizer || 'Event Organizer',
    description: eventData.description,
    tiers: eventData.tiers,
    agenda: eventData.agenda,
    speakers: eventData.speakers,
    sponsors: eventData.sponsors,
  };
}

export const eventsService = {
  /**
   * Fetch public discovery events with filters and pagination.
   */
  async getEvents(params: EventFilterParams = {}): Promise<EventItem[]> {
    try {
      const response = await apiClient.get<ApiResponse<EventItem[]>>('/events', { params });
      if (response.data.success && response.data.data) {
        return response.data.data;
      }
      throw new Error(response.data.error?.message || 'Failed to fetch events');
    } catch (error) {
      if (IS_MOCK_FALLBACK) {
        return INITIAL_EVENTS;
      }
      throw error;
    }
  },

  /**
   * Organizer portfolio: GET /organizer/events (includes drafts & pending).
   */
  async getMyEvents(params: EventFilterParams = {}): Promise<EventItem[]> {
    try {
      const response = await apiClient.get<ApiResponse<EventItem[]>>('/organizer/events', {
        params: { limit: params.limit ?? 50, page: params.page ?? 1, status: params.status },
      });
      if (response.data.success && response.data.data) {
        return response.data.data;
      }
      throw new Error(response.data.error?.message || 'Failed to fetch organizer events');
    } catch (error) {
      if (IS_MOCK_FALLBACK) {
        return INITIAL_EVENTS.filter((e) => e.organizer);
      }
      throw error;
    }
  },

  /**
   * Fetch event by ID
   */
  async getEventById(id: number): Promise<EventItem | null> {
    try {
      const response = await apiClient.get<ApiResponse<EventItem>>(`/events/${id}`);
      if (response.data.success && response.data.data) {
        return response.data.data;
      }
      return null;
    } catch (error) {
      if (IS_MOCK_FALLBACK) {
        const found = INITIAL_EVENTS.find((e) => e.id === id);
        return found || null;
      }
      throw error;
    }
  },

  /**
   * Create new event as DRAFT (Organizer). Accepts FE EventItem-like body.
   */
  async createEvent(eventData: CreateEventPayload): Promise<EventItem> {
    try {
      const response = await apiClient.post<ApiResponse<EventItem>>('/events', eventData);
      if (response.data.success && response.data.data) {
        return response.data.data;
      }
      throw new Error(response.data.error?.message || 'Failed to create event');
    } catch (error) {
      if (IS_MOCK_FALLBACK) {
        return mockCreatedEvent(eventData);
      }
      throw error;
    }
  },

  async createTicketType(eventId: number, payload: CreateTicketTypePayload): Promise<TicketTier> {
    try {
      const response = await apiClient.post<ApiResponse<{ id: number; name: string; price: number; capacity: number; availableQuantity: number }>>(
        `/events/${eventId}/ticket-types`,
        payload
      );
      if (response.data.success && response.data.data) {
        const row = response.data.data;
        return {
          id: String(row.id),
          name: row.name,
          price: Number(row.price),
          capacity: row.capacity,
          remaining: row.availableQuantity ?? row.capacity,
          perks: [],
        };
      }
      throw new Error(response.data.error?.message || 'Failed to create ticket type');
    } catch (error) {
      if (IS_MOCK_FALLBACK) {
        return {
          id: `t-${Date.now()}`,
          name: payload.name,
          price: payload.price,
          capacity: payload.capacity,
          remaining: payload.capacity,
          perks: [],
        };
      }
      throw error;
    }
  },

  async updateEvent(eventId: number, payload: Record<string, unknown>): Promise<void> {
    const response = await apiClient.patch<ApiResponse>(`/events/${eventId}`, payload);
    if (!response.data.success) {
      throw new Error(response.data.error?.message || 'Failed to update event');
    }
  },

  async updateTicketType(
    eventId: number,
    ticketTypeId: string,
    payload: Partial<CreateTicketTypePayload>
  ): Promise<void> {
    const response = await apiClient.patch<ApiResponse>(`/events/${eventId}/ticket-types/${ticketTypeId}`, payload);
    if (!response.data.success) {
      throw new Error(response.data.error?.message || 'Failed to update ticket type');
    }
  },

  async deleteTicketType(eventId: number, ticketTypeId: string): Promise<void> {
    await apiClient.delete(`/events/${eventId}/ticket-types/${ticketTypeId}`);
  },

  async updateSchedule(eventId: number, scheduleId: string, payload: Partial<CreateSchedulePayload>): Promise<void> {
    await apiClient.patch(`/events/${eventId}/schedules/${scheduleId}`, payload);
  },

  async deleteSchedule(eventId: number, scheduleId: string): Promise<void> {
    await apiClient.delete(`/events/${eventId}/schedules/${scheduleId}`);
  },

  async createSpeaker(payload: { name: string; bio?: string; photoPath?: string; linkedinUrl?: string }): Promise<number> {
    const response = await apiClient.post<ApiResponse<{ id: number }>>('/speakers', payload);
    if (response.data.success && response.data.data?.id) return response.data.data.id;
    throw new Error(response.data.error?.message || 'Failed to create speaker');
  },

  async linkSpeaker(eventId: number, speakerId: number): Promise<void> {
    await apiClient.post(`/events/${eventId}/speakers`, { speakerId });
  },

  async unlinkSpeaker(eventId: number, speakerId: string): Promise<void> {
    await apiClient.delete(`/events/${eventId}/speakers/${speakerId}`);
  },

  async createSponsor(
    eventId: number,
    payload: { name: string; logoPath?: string; tier?: string }
  ): Promise<void> {
    await apiClient.post(`/events/${eventId}/sponsors`, payload);
  },

  async deleteSponsor(eventId: number, sponsorId: string): Promise<void> {
    await apiClient.delete(`/events/${eventId}/sponsors/${sponsorId}`);
  },

  async createSchedule(eventId: number, payload: CreateSchedulePayload): Promise<void> {
    try {
      const response = await apiClient.post<ApiResponse>(`/events/${eventId}/schedules`, payload);
      if (!response.data.success) {
        throw new Error(response.data.error?.message || 'Failed to create schedule');
      }
    } catch (error) {
      if (IS_MOCK_FALLBACK) return;
      throw error;
    }
  },

  /**
   * DRAFT → PENDING_APPROVAL
   * Mutation response may be internal detail shape; re-load via organizer list (FE EventItem).
   */
  async submitEvent(eventId: number): Promise<EventItem> {
    try {
      const response = await apiClient.post<ApiResponse<unknown>>(`/events/${eventId}/submit`);
      if (!response.data.success) {
        throw new Error(response.data.error?.message || 'Failed to submit event');
      }
      const owned = await this.getMyEvents({ limit: 50 });
      const found = owned.find((e) => e.id === eventId);
      if (found) return found;
      return {
        ...mockCreatedEvent({}),
        id: eventId,
        status: 'PendingApproval',
      };
    } catch (error) {
      if (IS_MOCK_FALLBACK) {
        const found = INITIAL_EVENTS.find((e) => e.id === eventId);
        return { ...(found || mockCreatedEvent({})), id: eventId, status: 'PendingApproval' };
      }
      throw error;
    }
  },

  /**
   * APPROVED → PUBLISHED
   * Mutation response may be internal detail shape; re-load via organizer list (FE EventItem).
   */
  async publishEvent(eventId: number): Promise<EventItem> {
    try {
      const response = await apiClient.post<ApiResponse<unknown>>(`/events/${eventId}/publish`);
      if (!response.data.success) {
        throw new Error(response.data.error?.message || 'Failed to publish event');
      }
      const owned = await this.getMyEvents({ limit: 50 });
      const found = owned.find((e) => e.id === eventId);
      if (found) return found;
      const detail = await this.getEventById(eventId);
      if (detail) return { ...detail, status: 'Published' };
      return {
        ...mockCreatedEvent({}),
        id: eventId,
        status: 'Published',
      };
    } catch (error) {
      if (IS_MOCK_FALLBACK) {
        const found = INITIAL_EVENTS.find((e) => e.id === eventId);
        return { ...(found || mockCreatedEvent({})), id: eventId, status: 'Published' };
      }
      throw error;
    }
  },

  /**
   * Full wizard path: create → ticket types → schedules (best-effort) → submit.
   */
  async createAndSubmitEvent(eventData: CreateEventPayload): Promise<EventItem> {
    const created = await this.createEvent({
      ...eventData,
      // Ensure start time is HH:MM for createParser
      time: extractStartTime(eventData.time),
    });

    const tiers = eventData.tiers?.length
      ? eventData.tiers
      : [
          {
            id: 'default',
            name: 'General Admission',
            price: eventData.price || 0,
            capacity: eventData.capacity || 100,
            remaining: eventData.capacity || 100,
            perks: [],
          },
        ];

    for (const tier of tiers) {
      await this.createTicketType(created.id, {
        name: tier.name,
        price: tier.price,
        capacity: tier.capacity,
      });
    }

    const eventDate = created.date || eventData.date || new Date().toISOString().slice(0, 10);
    if (eventData.agenda?.length) {
      for (const item of eventData.agenda) {
        const schedule = agendaItemToSchedulePayload(eventDate, item);
        if (!schedule) continue;
        await this.createSchedule(created.id, schedule);
      }
    }

    if (eventData.speakers?.length) {
      for (const speaker of eventData.speakers) {
        const speakerId = await this.createSpeaker({
          name: speaker.name,
          bio: speaker.bio,
          photoPath: speaker.avatar || undefined,
          linkedinUrl: speaker.linkedin,
        });
        await this.linkSpeaker(created.id, speakerId);
      }
    }

    if (eventData.sponsors?.length) {
      for (const sponsor of eventData.sponsors) {
        await this.createSponsor(created.id, {
          name: sponsor.name,
          logoPath: sponsor.logo || undefined,
          tier: sponsor.tier,
        });
      }
    }

    return this.submitEvent(created.id);
  },
};

function extractStartTime(time?: string): string {
  if (!time) return '10:00';
  const match = time.match(/(\d{1,2}):(\d{2})\s*(AM|PM)?/i);
  if (!match) return '10:00';
  let hours = Number(match[1]);
  const minutes = match[2];
  const meridiem = match[3]?.toUpperCase();
  if (meridiem === 'PM' && hours < 12) hours += 12;
  if (meridiem === 'AM' && hours === 12) hours = 0;
  return `${String(hours).padStart(2, '0')}:${minutes}`;
}

export default eventsService;
