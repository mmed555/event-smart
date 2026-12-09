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
  const { events } = useApp();
  const { language } = useI18n();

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
      text:
        language === 'ar'
          ? 'أهلاً بك! أنا إيفيك (Eviq)، مساعدك الذكي لاكتشاف الفعاليات وحجز التذاكر. أخبرني بما تبحث عنه بالعربية أو الإنجليزية — مثل مجالك المفضل، ميزانيتك، أو مدينتك.'
          : 'Hello! I am Eviq, your AI Event Assistant. Tell me what kind of events you are looking for in English or Egyptian Arabic — such as your favorite topic, budget limit, or city.',
      timestamp: '10:00 AM',
    },
  ]);

  // Update initial message language if only 1 message exists
  useEffect(() => {
    if (messages.length === 1 && messages[0].id === 'init-msg-1') {
      setMessages([
        {
          id: 'init-msg-1',
          sender: 'ai',
          text:
            language === 'ar'
              ? 'أهلاً بك! أنا إيفيك (Eviq)، مساعدك الذكي لاكتشاف الفعاليات وحجز التذاكر. أخبرني بما تبحث عنه بالعربية أو الإنجليزية — مثل مجالك المفضل، ميزانيتك، أو مدينتك.'
              : 'Hello! I am Eviq, your AI Event Assistant. Tell me what kind of events you are looking for in English or Egyptian Arabic — such as your favorite topic, budget limit, or city.',
          timestamp: '10:00 AM',
        },
      ]);
    }
  }, [language]);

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
      const response = await aiService.sendMessage({
        message: text,
        language: language === 'ar' ? 'ar' : 'en',
        currentSlots: extractedSlots,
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

      const suggested =
        response.suggestedEventIds && response.suggestedEventIds.length > 0
          ? response.suggestedEventIds
          : events.slice(0, 2).map((e) => e.id);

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
