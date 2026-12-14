import React, { createContext, useContext, useState, useEffect, useCallback, useRef } from 'react';
import { AIChatMessage, AISlots } from '../types';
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
      if (role === 'organizer') {
        return lang === 'ar'
          ? 'أهلاً بك في وضع المنظّم! أقدر أساعدك في متابعة فعالياتك النشطة، ملخص المبيعات والإيرادات، وتخطيط اللوجستيات وطلبات عروض الأسعار.'
          : 'Welcome to Organizer mode! I can help you check active events, sales & revenue summaries, logistics planning, and RFQs.';
      }
      if (role === 'vendor') {
        return lang === 'ar'
          ? 'أهلاً بك في وضع المورّد! أقدر أساعدك في متابعة حالة التوثيق (KYC)، كتالوج خدماتك، طلبات التسعير المفتوحة، وأوامر التنفيذ.'
          : 'Welcome to Vendor mode! I can help you check your KYC status, service catalog, open RFQs, and active service orders.';
      }
      if (role === 'admin') {
        return lang === 'ar'
          ? 'أهلاً بك في وضع الإدارة! أقدر ألخّص لك مؤشرات المنصة، الفعاليات وطلبات التوثيق المعلّقة، والنزاعات المفتوحة.'
          : 'Welcome to Admin mode! I can summarize platform KPIs, pending event/KYC reviews, and open disputes.';
      }
      return lang === 'ar'
        ? 'أهلاً بك! أنا إيفيك (Eviq)، مساعدك الذكي لاكتشاف الفعاليات وحجز التذاكر. أخبرني بما تبحث عنه بالعربية أو الإنجليزية — مثل مجالك المفضل، ميزانيتك، أو مدينتك.'
        : 'Hello! I am Eviq, your AI Event Assistant. Tell me what kind of events you are looking for in English or Egyptian Arabic — such as your favorite topic, budget limit, or city.';
    },
    []
  );

  const [isFloatingOpen, setIsFloatingOpen] = useState(false);
  const [hasUnread, setHasUnread] = useState(false);
  const [isThinking, setIsThinking] = useState(false);
  const [robotState, setRobotState] = useState<RobotState>('peek');

  const [extractedSlots, setExtractedSlots] = useState<AISlots>({});
  const sessionIdRef = useRef<string | undefined>(undefined);

  const [messages, setMessages] = useState<AIChatMessage[]>([
    {
      id: 'init-msg-1',
      sender: 'ai',
      text: buildWelcomeText(language === 'ar' ? 'ar' : 'en', activeRole),
      timestamp: '10:00 AM',
    },
  ]);

  // Reset session and update greeting when language or active user role changes
  const prevRoleRef = useRef<string>(activeRole);
  useEffect(() => {
    const lang = language === 'ar' ? 'ar' : 'en';
    if (prevRoleRef.current !== activeRole) {
      prevRoleRef.current = activeRole;
      sessionIdRef.current = undefined;
      setExtractedSlots({});
      setMessages([
        {
          id: 'init-msg-1',
          sender: 'ai',
          text: buildWelcomeText(lang, activeRole),
          timestamp: new Date().toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' }),
        },
      ]);
      return;
    }
    if (messages.length === 1 && messages[0].id === 'init-msg-1') {
      setMessages([
        {
          id: 'init-msg-1',
          sender: 'ai',
          text: buildWelcomeText(lang, activeRole),
          timestamp: '10:00 AM',
        },
      ]);
    }
  }, [language, activeRole, buildWelcomeText]);

  // Temporary robot state triggers (e.g. wave for 3s then return to idle)
  const triggerRobotInteraction = useCallback((state: RobotState = 'wave') => {
    setRobotState(state);
    const timer = setTimeout(() => {
      setRobotState('idle');
    }, 3200);
    return () => clearTimeout(timer);
  }, []);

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
    setMessages([
      {
        id: `clear-${Date.now()}`,
        sender: 'ai',
        text:
          language === 'ar'
            ? 'تم بدء محادثة جديدة. كيف يمكنني مساعدتك اليوم؟'
            : 'Starting a fresh conversation. How can I assist you today?',
        timestamp: new Date().toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' }),
      },
    ]);
    setExtractedSlots({});
    triggerRobotInteraction('wave');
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
