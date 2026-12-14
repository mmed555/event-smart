import React, { createContext, useContext, useState, useEffect, useCallback, useRef } from 'react';
import { AIChatMessage, AISlots, AISuggestedAction } from '../types';
import { useApp } from './AppContext';
import { useI18n } from '../i18n';
import { aiService } from '../services/aiService';

export type RobotState = 'idle' | 'peek' | 'wave' | 'point' | 'welcome';

interface AIChatContextType {
  messages: AIChatMessage[];
  isThinking: boolean;
  extractedSlots: AISlots;
  isFloatingOpen: boolean;
  robotState: RobotState;
  hasUnread: boolean;
  handleSend: (textToSend?: string) => void;
  startConversation: () => void;
  applyLogisticsPlan: (messageId: string, action: AISuggestedAction) => Promise<void>;
  clearChat: () => void;
  removeSlot: (key: keyof AISlots) => void;
  setIsFloatingOpen: (open: boolean) => void;
  toggleFloating: () => void;
  setRobotState: (state: RobotState) => void;
  triggerRobotInteraction: (state?: RobotState) => void;
}

const AIChatContext = createContext<AIChatContextType | null>(null);

export const AIChatProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
  const { currentUser } = useApp();
  const { language } = useI18n();
  const activeRole = (currentUser?.role || 'attendee').toLowerCase();

  const buildWelcomeText = useCallback(
    (lang: 'ar' | 'en', role: string) => {
      const firstName = currentUser?.name ? ` ${currentUser.name.split(' ')[0]}` : '';
      if (role === 'organizer') {
        return lang === 'ar'
          ? `أهلاً بك${firstName}! كيف أقدر أساعدك اليوم في فعالياتك أو خطة اللوجستيات؟`
          : `Welcome${firstName}! How can I help with your events or logistics planning today?`;
      }
      if (role === 'vendor') {
        return lang === 'ar'
          ? `أهلاً بك${firstName}! اسألني عن حالة التوثيق أو طلبات عروض الأسعار المتاحة.`
          : `Welcome${firstName}! Ask me about your KYC status, catalog, or open RFQs.`;
      }
      if (role === 'admin') {
        return lang === 'ar'
          ? `أهلاً بك${firstName}! جاهز لتلخيص مؤشرات المنصة والطلبات المعلّقة.`
          : `Welcome${firstName}! Ready to summarize platform KPIs and pending reviews.`;
      }
      return lang === 'ar'
        ? `أهلاً بك${firstName}! أنا إيفيك، أخبرني بنوع الفعالية أو المدينة أو الميزانية التي تبحث عنها.`
        : `Hello${firstName}! I am Eviq — tell me what event, city, or budget you're looking for.`;
    },
    [currentUser?.name]
  );

  const [isFloatingOpen, setIsFloatingOpen] = useState(false);
  const [hasUnread, setHasUnread] = useState(false);
  const [isThinking, setIsThinking] = useState(false);
  const [robotState, setRobotState] = useState<RobotState>('peek');

  const [extractedSlots, setExtractedSlots] = useState<AISlots>({});
  const sessionIdRef = useRef<string | undefined>(undefined);

  const [messages, setMessages] = useState<AIChatMessage[]>([]);

  // Reset session when active user role changes (keep clean empty state until started)
  const prevRoleRef = useRef<string>(activeRole);
  useEffect(() => {
    if (prevRoleRef.current !== activeRole) {
      prevRoleRef.current = activeRole;
      sessionIdRef.current = undefined;
      setExtractedSlots({});
      setMessages([]);
    }
  }, [activeRole]);

  // Temporary robot state triggers (e.g. wave for 3s then return to idle)
  const triggerRobotInteraction = useCallback((state: RobotState = 'wave') => {
    setRobotState(state);
    const timer = setTimeout(() => {
      setRobotState('idle');
    }, 3200);
    return () => clearTimeout(timer);
  }, []);

  const startConversation = useCallback(() => {
    const lang = language === 'ar' ? 'ar' : 'en';
    setMessages([
      {
        id: `welcome-${Date.now()}`,
        sender: 'ai',
        text: buildWelcomeText(lang, activeRole),
        timestamp: new Date().toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' }),
      },
    ]);
    triggerRobotInteraction('wave');
  }, [language, activeRole, buildWelcomeText, triggerRobotInteraction]);

  const toggleFloating = () => {
    setIsFloatingOpen((prev) => {
      const next = !prev;
      if (next) {
        setHasUnread(false);
        triggerRobotInteraction('welcome');
      }
      return next;
    });
  };

  const removeSlot = (key: keyof AISlots) => {
    setExtractedSlots((prev) => {
      const updated = { ...prev };
      delete updated[key];
      return updated;
    });
  };

  const clearChat = () => {
    sessionIdRef.current = undefined;
    setMessages([]);
    setExtractedSlots({});
    triggerRobotInteraction('wave');
  };

  const applyLogisticsPlan = async (messageId: string, action: AISuggestedAction) => {
    setIsThinking(true);
    try {
      const result = await aiService.applyLogisticsAction({
        eventId: action.eventId,
        items: action.items.map((item) => ({
          ...(item.serviceId ? { serviceId: item.serviceId } : {}),
          serviceName: item.serviceName,
          ...(item.category ? { category: item.category } : {}),
          quantity: item.quantity,
          estimatedCost: item.estimatedCost,
        })),
      });
      setMessages((prev) => [
        ...prev.map((msg) =>
          msg.id === messageId && msg.suggestedAction
            ? { ...msg, suggestedAction: { ...msg.suggestedAction, applied: true } }
            : msg
        ),
        {
          id: `ai-action-${Date.now()}`,
          sender: 'ai',
          text:
            language === 'ar'
              ? `تم اعتماد الخطة وتسجيل ${result.createdRfqs.length} طلبات عروض أسعار (RFQs) لفعالية «${result.eventTitle}» بنجاح:\n` +
                result.createdRfqs.map((r) => `• RFQ #${r.id}: ${r.title} (${r.status})`).join('\n')
              : `Approved! Created ${result.createdRfqs.length} open RFQs for «${result.eventTitle}»:\n` +
                result.createdRfqs.map((r) => `• RFQ #${r.id}: ${r.title} (${r.status})`).join('\n'),
          timestamp: new Date().toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' }),
        },
      ]);
    } catch {
      setMessages((prev) => [
        ...prev,
        {
          id: `ai-action-err-${Date.now()}`,
          sender: 'ai',
          text:
            language === 'ar'
              ? 'تعذر تسجيل طلبات عروض الأسعار الآن. تأكد من صلاحية المنظّم واتصال الباك اند.'
              : 'Could not create RFQs right now. Please verify organizer permissions and backend connection.',
          timestamp: new Date().toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' }),
        },
      ]);
    } finally {
      setIsThinking(false);
    }
  };

  const handleSend = async (textToSend?: string) => {
    const text = textToSend?.trim();
    if (!text) return;

    const userMsg: AIChatMessage = {
      id: `u-${Date.now()}`,
      sender: 'user',
      text,
      timestamp: new Date().toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' }),
    };

    setMessages((prev) => [...prev, userMsg]);
    setIsThinking(true);
    setRobotState('point');

    try {
      const hasArabic = /[\u0600-\u06FF]/.test(text);
      const hasLatin = /[A-Za-z]/.test(text);
      const messageLanguage =
        hasArabic && !hasLatin ? 'ar' : hasLatin && !hasArabic ? 'en' : language === 'ar' ? 'ar' : 'en';

      const response = await aiService.sendMessage({
        message: text,
        language: messageLanguage,
        currentSlots: activeRole === 'attendee' ? extractedSlots : {},
        ...(sessionIdRef.current ? { sessionId: sessionIdRef.current } : {}),
      });
      if (response.sessionId) {
        sessionIdRef.current = response.sessionId;
      }

      const newSlots: AISlots = {
        ...extractedSlots,
        ...(response.extractedSlots || {}),
      };
      setExtractedSlots(newSlots);

      const suggested = response.suggestedEventIds ?? [];

      const aiResponse: AIChatMessage = {
        id: `ai-${Date.now() + 1}`,
        sender: 'ai',
        text: response.reply,
        timestamp: new Date().toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' }),
        suggestedEventIds: suggested,
        extractedSlots: newSlots,
        ...(response.suggestedAction ? { suggestedAction: response.suggestedAction } : {}),
      };

      setMessages((prev) => [...prev, aiResponse]);
    } catch (error) {
      const isArabic = language === 'ar' || /[\u0600-\u06FF]/.test(text);
      const status = (error as { response?: { status?: number } })?.response?.status;
      const errText =
        status === 403
          ? isArabic
            ? 'حسابك لا يملك صلاحية المحادثة مع المساعد.'
            : 'Your account lacks AI chat permission.'
          : isArabic
            ? 'تعذر الاتصال بمساعد الذكاء الآن. تأكد من تشغيل الباك وخدمة الذكاء.'
            : 'Could not reach the AI assistant. Ensure backend + AI service are running.';
      setMessages((prev) => [
        ...prev,
        {
          id: `ai-err-${Date.now()}`,
          sender: 'ai',
          text: errText,
          timestamp: new Date().toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' }),
        },
      ]);
    } finally {
      setIsThinking(false);
      triggerRobotInteraction('wave');
      if (!isFloatingOpen) {
        setHasUnread(true);
      }
    }
  };

  return (
    <AIChatContext.Provider
      value={{
        messages,
        isThinking,
        extractedSlots,
        isFloatingOpen,
        robotState,
        hasUnread,
        handleSend,
        startConversation,
        applyLogisticsPlan,
        clearChat,
        removeSlot,
        setIsFloatingOpen,
        toggleFloating,
        setRobotState,
        triggerRobotInteraction,
      }}
    >
      {children}
    </AIChatContext.Provider>
  );
};

export const useAIChat = () => {
  const context = useContext(AIChatContext);
  if (!context) {
    throw new Error('useAIChat must be used within an AIChatProvider');
  }
  return context;
};
