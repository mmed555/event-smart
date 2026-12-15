import { apiClient, ApiResponse, IS_MOCK_FALLBACK } from './apiClient';
import { AILogisticsItem, AISlots, AISuggestedAction } from '../types';

export interface AIChatRequestPayload {
  message: string;
  language?: 'ar' | 'en';
  currentSlots?: AISlots;
  sessionId?: string;
}

export interface AIChatResponsePayload {
  reply: string;
  extractedSlots?: AISlots;
  suggestedEventIds?: number[];
  sessionId?: string;
  suggestedAction?: AISuggestedAction;
}

export const aiService = {
  /**
   * Send user message to advisory conversational AI service (ADR-0002)
   * Path: Frontend → Backend `/api/v1/ai/chat` → FastAPI `/internal/v1/nlp/chat`
   */
  async sendMessage(payload: AIChatRequestPayload): Promise<AIChatResponsePayload> {
    try {
      const response = await apiClient.post<ApiResponse<AIChatResponsePayload>>(
        '/ai/chat',
        payload,
        { timeout: 30000 }
      );
      if (response.data.success && response.data.data) {
        return response.data.data;
      }
      throw new Error(response.data.error?.message || 'AI request failed');
    } catch (error) {
      if (IS_MOCK_FALLBACK) {
        const isAr = payload.language === 'ar' || /[\u0600-\u06FF]/.test(payload.message);
        return {
          reply: isAr
            ? 'تم تحليل طلبك بنجاح! هذه أبرز الفعاليات المطابقة لاهتماماتك في القاهرة.'
            : 'I found matching events for your request in Cairo! Here are the best options.',
          extractedSlots: {
            category: 'Technology',
            city: 'Cairo',
            budgetMax: 500,
          },
          suggestedEventIds: [1, 2],
        };
      }
      throw error;
    }
  },

  async getRecommendations(): Promise<Array<{ id: number; score: number }>> {
    const response = await apiClient.get<
      ApiResponse<{ events?: Array<{ id: number; score?: number }>; source?: string }>
    >('/ai/recommendations', { params: { limit: 12 } });
    const events = response.data.data?.events ?? [];
    return events.map((event) => ({
      id: event.id,
      score: Math.round((event.score ?? 0) * (event.score && event.score <= 1 ? 100 : 1)),
    }));
  },

  async suggestLogistics(eventId: number, estimatedBudget?: number): Promise<AILogisticsItem[]> {
    const response = await apiClient.post<
      ApiResponse<{
        suggestions?: Array<{
          serviceId: number;
          serviceName: string;
          categoryName: string;
          priority: string;
          quantity: number;
          estimatedCost?: number;
          rationale: string;
        }>;
        source?: string;
      }>
    >('/ai/logistics/suggest', { eventId, ...(estimatedBudget != null ? { estimatedBudget } : {}) });
    const suggestions = response.data.data?.suggestions ?? [];
    return suggestions.map((item) => ({
      id: String(item.serviceId),
      category: item.categoryName,
      categoryAr: item.categoryName,
      name: item.serviceName,
      nameAr: item.serviceName,
      suggestedQty: item.quantity,
      unit: item.priority,
      unitAr: item.priority,
      estimatedCostMin: item.estimatedCost ?? 0,
      estimatedCostMax: item.estimatedCost ?? 0,
      specs: item.rationale,
      specsAr: item.rationale,
      selected: true,
    }));
  },

  async applyLogisticsAction(payload: {
    eventId: number;
    items: Array<{
      serviceId?: number;
      serviceName: string;
      category?: string;
      quantity: number;
      estimatedCost: number;
    }>;
  }): Promise<{
    eventId: number;
    eventTitle: string;
    createdRfqs: Array<{ id: number; title: string; status: string; estimatedBudget: number }>;
  }> {
    const response = await apiClient.post<
      ApiResponse<{
        eventId: number;
        eventTitle: string;
        createdRfqs: Array<{ id: number; title: string; status: string; estimatedBudget: number }>;
      }>
    >('/ai/actions/apply-logistics', payload);
    if (response.data.success && response.data.data) {
      return response.data.data;
    }
    throw new Error(response.data.error?.message || 'Failed to apply logistics plan');
  },
};

export default aiService;
