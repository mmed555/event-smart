import React, { useState, useRef, useEffect } from 'react';
import { useApp } from '../../context/AppContext';
import { useAIChat } from '../../context/AIChatContext';
import { useI18n } from '../../i18n';
import { AIAssistantFullSkeleton } from '../../components/ui/skeleton';
import {
  Sparkles,
  Send,
  Bot,
  User,
  Filter,
  X,
  Trash2,
  Calendar,
  MapPin,
  ArrowRight,
  ArrowLeft,
  CheckCircle,
  CheckCircle2,
} from 'lucide-react';
import clsx from 'clsx';

export const AIAssistantView: React.FC = () => {
  const { events, go, isLoading, currentUser } = useApp();
  const {
    messages,
    isThinking,
    extractedSlots,
    handleSend,
    startConversation,
    applyLogisticsPlan,
    clearChat,
    removeSlot,
  } = useAIChat();
  const { t, dir, language } = useI18n();

  const [inputVal, setInputVal] = useState('');
  const chatScrollRef = useRef<HTMLDivElement>(null);
  const inputRef = useRef<HTMLInputElement>(null);

  const isRtl = dir === 'rtl';
  const activeRole = (currentUser?.role || 'attendee').toLowerCase();

  const quickPrompts =
    activeRole === 'organizer'
      ? language === 'ar'
        ? [
            { text: 'اعمل خطة لوجستيات لفعاليتي', icon: '📋' },
            { text: 'إيه الفعاليات الشغالة؟', icon: '📊' },
            { text: 'أخبار طلبات عروض الأسعار', icon: '🧾' },
          ]
        : [
            { text: 'Build a logistics plan for my event', icon: '📋' },
            { text: 'Which events are active?', icon: '📊' },
            { text: 'Show my RFQ status', icon: '🧾' },
          ]
      : activeRole === 'vendor'
        ? language === 'ar'
          ? [
              { text: 'حالة التوثيق إيه؟', icon: '🛡️' },
              { text: 'عندي كام RFQ متاح؟', icon: '💼' },
            ]
          : [
              { text: 'What is my KYC status?', icon: '🛡️' },
              { text: 'How many open RFQs?', icon: '💼' },
            ]
        : activeRole === 'admin'
          ? language === 'ar'
            ? [
                { text: 'ملخص المنصة', icon: '📈' },
                { text: 'إيه الطلبات المعلقة؟', icon: '⚖️' },
              ]
            : [
                { text: 'Platform summary', icon: '📈' },
                { text: 'What is pending review?', icon: '⚖️' },
              ]
          : language === 'ar'
            ? [
                { text: 'عايز ورش عمل تك في القاهرة بميزانية أقل من 500 جنيه', icon: '💻' },
                { text: 'عايز مؤتمر ريادة أعمال في الإسكندرية', icon: '🚀' },
                { text: 'فعاليات أونلاين مجانية', icon: '🎟️' },
              ]
            : [
                { text: 'Tech conference in Cairo under 500 EGP', icon: '💻' },
                { text: 'Show free networking events this weekend', icon: '🎟️' },
                { text: 'Indie music festivals in Cairo', icon: '🎵' },
              ];

  // Scroll only the internal chat container when messages arrive (never scroll the window on mount)
  useEffect(() => {
    if (messages.length === 0 && !isThinking) return;
    const container = chatScrollRef.current;
    if (container) {
      container.scrollTo({ top: container.scrollHeight, behavior: 'smooth' });
    }
  }, [messages, isThinking]);

  const onSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    if (!inputVal.trim() || isThinking) return;
    handleSend(inputVal.trim());
    setInputVal('');
  };

  if (isLoading) {
    return <AIAssistantFullSkeleton />;
  }

  const hasSlots =
    extractedSlots.category ||
    extractedSlots.city ||
    extractedSlots.budgetMax !== undefined;

  return (
    <div className="w-full max-w-7xl mx-auto px-3 sm:px-6 py-4">
      <div className="flex flex-col rounded-3xl border border-slate-200 bg-white shadow-xl shadow-slate-900/5 overflow-hidden h-[calc(100vh-148px)] min-h-[540px]">
        {/* Integrated Compact Header */}
        <div className="bg-gradient-to-r from-indigo-900 via-indigo-800 to-blue-900 px-5 py-3.5 text-white shrink-0">
          <div className="flex items-center justify-between gap-3 flex-wrap">
            <div className="flex items-center gap-3">
              <div className="flex size-10 shrink-0 items-center justify-center rounded-xl bg-white/15 border border-white/20">
                <Sparkles className="size-5 text-yellow-300" />
              </div>
              <div>
                <div className="flex items-center gap-2 flex-wrap">
                  <h1 className="text-base sm:text-lg font-black tracking-tight text-white">
                    {t('AI Event Assistant')}
                  </h1>
                  <span className="rounded-full bg-emerald-400/20 border border-emerald-400/30 px-2 py-0.5 text-[10px] font-bold text-emerald-300">
                    NLP Advisory Mode
                  </span>
                </div>
                <p className="text-[11px] text-indigo-100/80 hidden sm:block">
                  {language === 'ar'
                    ? 'مساعد ذكي ثنائي اللغة يفهم دورك (حاضر، منظّم، مورّد، أدمن) ويدعم تخطيط اللوجستيات.'
                    : 'Bilingual role-aware assistant for event discovery, logistics planning, and live ops.'}
                </p>
              </div>
            </div>

            {messages.length > 0 && (
              <button
                type="button"
                onClick={clearChat}
                className="flex items-center gap-1.5 rounded-xl border border-white/20 bg-white/10 hover:bg-white/20 px-3 py-1.5 text-xs font-semibold text-white transition-all"
              >
                <Trash2 className="size-3.5" />
                <span>{t('Clear Chat')}</span>
              </button>
            )}
          </div>

          {/* Active Extracted Slots Strip */}
          {hasSlots && (
            <div className="mt-3 pt-2.5 border-t border-white/10 flex items-center gap-2 flex-wrap">
              <span className="text-[11px] font-bold text-indigo-200 flex items-center gap-1">
                <Filter className="size-3" />
                {t('Active Filters')}
              </span>
              {extractedSlots.category && (
                <span className="inline-flex items-center gap-1 rounded-full bg-white/15 border border-white/20 px-2.5 py-0.5 text-[11px] font-semibold text-white">
                  <span>{extractedSlots.category}</span>
                  <button type="button" onClick={() => removeSlot('category')} className="hover:text-red-300">
                    <X className="size-3" />
                  </button>
                </span>
              )}
              {extractedSlots.city && (
                <span className="inline-flex items-center gap-1 rounded-full bg-white/15 border border-white/20 px-2.5 py-0.5 text-[11px] font-semibold text-white">
                  <span>{extractedSlots.city}</span>
                  <button type="button" onClick={() => removeSlot('city')} className="hover:text-red-300">
                    <X className="size-3" />
                  </button>
                </span>
              )}
              {extractedSlots.budgetMax !== undefined && (
                <span className="inline-flex items-center gap-1 rounded-full bg-white/15 border border-white/20 px-2.5 py-0.5 text-[11px] font-semibold text-white">
                  <span>
                    {extractedSlots.budgetMax === 0 ? t('Free') : `≤ ${extractedSlots.budgetMax} ${t('EGP')}`}
                  </span>
                  <button type="button" onClick={() => removeSlot('budgetMax')} className="hover:text-red-300">
                    <X className="size-3" />
                  </button>
                </span>
              )}
            </div>
          )}
        </div>

        {/* Messages Stream */}
        <div ref={chatScrollRef} className="flex-1 overflow-y-auto p-4 sm:p-6 space-y-5 bg-slate-50/60">
          {messages.length === 0 && !isThinking && (
            <div className="flex h-full flex-col items-center justify-center text-center px-4 space-y-4">
              <div className="flex size-16 items-center justify-center rounded-2xl bg-indigo-100 text-indigo-600 shadow-xs">
                <Sparkles className="size-8" />
              </div>
              <div className="space-y-1.5 max-w-lg">
                <h2 className="text-lg font-black text-slate-900">
                  {language === 'ar' ? 'المساعد الذكي جاهز لمساعدتك' : 'Eviq AI Assistant is Ready'}
                </h2>
                <p className="text-xs sm:text-sm text-slate-500 leading-relaxed">
                  {language === 'ar'
                    ? 'اضغط على «بدء المحادثة» أو اختر أحد الاقتراحات السريعة بالأسفل أو اكتب سؤالك مباشرة.'
                    : 'Click Start Conversation, pick a quick prompt below, or type your question directly.'}
                </p>
              </div>
              <button
                type="button"
                onClick={startConversation}
                className="inline-flex items-center gap-2 rounded-xl bg-gradient-to-r from-blue-600 to-indigo-600 px-6 py-3 text-sm font-bold text-white shadow-md hover:from-blue-700 hover:to-indigo-700 transition-all"
              >
                <Bot className="size-4" />
                <span>{language === 'ar' ? 'بدء المحادثة' : 'Start Conversation'}</span>
              </button>
            </div>
          )}

          {messages.map((m) => {
            const isUser = m.sender === 'user';
            return (
              <div
                key={m.id}
                className={clsx(
                  'flex gap-3 max-w-[90%] sm:max-w-[78%]',
                  isUser ? 'ms-auto flex-row-reverse' : 'me-auto'
                )}
              >
                <div
                  className={clsx(
                    'flex size-9 shrink-0 items-center justify-center rounded-2xl shadow-sm text-white font-bold text-xs',
                    isUser
                      ? 'bg-slate-900'
                      : 'bg-gradient-to-tr from-indigo-600 to-blue-500 border border-indigo-400/30'
                  )}
                >
                  {isUser ? <User className="size-4" /> : <Bot className="size-5" />}
                </div>

                <div className="space-y-3 flex-1 min-w-0">
                  <div
                    className={clsx(
                      'rounded-2xl px-4 sm:px-5 py-3 text-sm leading-relaxed shadow-xs',
                      isUser
                        ? 'bg-gradient-to-r from-blue-600 to-indigo-600 text-white rounded-tr-none'
                        : 'border border-slate-200/80 bg-white text-slate-800 rounded-tl-none'
                    )}
                  >
                    <p className="whitespace-pre-line text-sm break-words">{m.text}</p>
                    <div
                      className={clsx(
                        'mt-1.5 flex items-center justify-end gap-1 text-[10px]',
                        isUser ? 'text-blue-100' : 'text-slate-400'
                      )}
                    >
                      <span>{m.timestamp}</span>
                      {isUser && <CheckCircle className="size-2.5" />}
                    </div>
                  </div>

                  {/* Actionable Logistics Plan Card */}
                  {m.suggestedAction && m.suggestedAction.type === 'APPLY_LOGISTICS_PLAN' && (
                    <div className="rounded-2xl border border-indigo-200 bg-indigo-50/70 p-4 space-y-3">
                      <div className="flex items-center justify-between text-xs font-bold text-indigo-900">
                        <span>{m.suggestedAction.eventTitle}</span>
                        <span>
                          {m.suggestedAction.estimatedTotal.toLocaleString()}{' '}
                          {language === 'ar' ? 'ج.م' : 'EGP'}
                        </span>
                      </div>
                      <button
                        type="button"
                        disabled={Boolean(m.suggestedAction.applied) || isThinking}
                        onClick={() => applyLogisticsPlan(m.id, m.suggestedAction!)}
                        className={clsx(
                          'w-full inline-flex items-center justify-center gap-2 rounded-xl px-4 py-2.5 text-xs font-bold transition-all',
                          m.suggestedAction.applied
                            ? 'bg-emerald-100 text-emerald-800 cursor-default'
                            : 'bg-indigo-600 text-white hover:bg-indigo-700 disabled:opacity-50'
                        )}
                      >
                        <CheckCircle2 className="size-4" />
                        <span>
                          {m.suggestedAction.applied
                            ? language === 'ar'
                              ? 'تم الاعتماد والتسجيل ✓'
                              : 'Approved & Saved ✓'
                            : language === 'ar'
                              ? 'اعتماد وإنشاء طلبات عروض الأسعار (RFQs)'
                              : 'Approve & Create RFQs'}
                        </span>
                      </button>
                    </div>
                  )}

                  {/* Suggested Event Cards */}
                  {m.suggestedEventIds && m.suggestedEventIds.length > 0 && (
                    <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-3 pt-1">
                      {m.suggestedEventIds.map((id) => {
                        const ev = events.find((e) => e.id === id);
                        if (!ev) return null;
                        return (
                          <div
                            key={ev.id}
                            className="group flex flex-col justify-between rounded-2xl border border-slate-200 bg-white p-3 shadow-xs hover:border-indigo-300 hover:shadow-md transition-all"
                          >
                            <div>
                              <div className="relative h-28 w-full overflow-hidden rounded-xl bg-slate-100 mb-2">
                                <img
                                  src={ev.img}
                                  alt={ev.title}
                                  className="h-full w-full object-cover group-hover:scale-105 transition-transform duration-300"
                                />
                                <span className="absolute top-2 left-2 rounded-lg bg-indigo-600/90 px-2 py-0.5 text-[10px] font-bold text-white">
                                  {ev.match || 95}% {t('Match')}
                                </span>
                                <span className="absolute bottom-2 right-2 rounded-lg bg-black/60 px-2 py-0.5 text-[10px] font-semibold text-white">
                                  {ev.price === 0 ? t('Free') : `${ev.price} ${t('EGP')}`}
                                </span>
                              </div>
                              <h4 className="font-bold text-xs text-slate-900 line-clamp-1">
                                {language === 'ar' && ev.titleAr ? ev.titleAr : ev.title}
                              </h4>
                              <div className="mt-1 flex items-center gap-2 text-[11px] text-slate-500">
                                <span className="flex items-center gap-1">
                                  <MapPin className="size-3 text-slate-400" />
                                  {ev.city}
                                </span>
                                <span>·</span>
                                <span className="flex items-center gap-1">
                                  <Calendar className="size-3 text-slate-400" />
                                  {ev.date}
                                </span>
                              </div>
                            </div>
                            <button
                              type="button"
                              onClick={() => go('details', { id: ev.id })}
                              className="mt-3 flex w-full items-center justify-center gap-1 rounded-xl bg-slate-900 py-1.5 text-xs font-bold text-white hover:bg-indigo-600 transition-colors"
                            >
                              <span>{t('View Details')}</span>
                              {isRtl ? <ArrowLeft className="size-3" /> : <ArrowRight className="size-3" />}
                            </button>
                          </div>
                        );
                      })}
                    </div>
                  )}
                </div>
              </div>
            );
          })}

          {isThinking && (
            <div className="flex gap-3 max-w-sm me-auto">
              <div className="flex size-9 shrink-0 items-center justify-center rounded-2xl bg-gradient-to-tr from-indigo-600 to-blue-500 text-white shadow-sm">
                <Bot className="size-5" />
              </div>
              <div className="flex items-center gap-1.5 rounded-2xl border border-slate-200 bg-white px-4 py-3 shadow-xs">
                <span className="text-xs font-semibold text-slate-500">
                  {language === 'ar' ? 'جارٍ تحليل الطلب...' : 'Thinking...'}
                </span>
                <span className="inline-flex gap-1">
                  <span className="size-1.5 rounded-full bg-indigo-600 animate-bounce" />
                  <span className="size-1.5 rounded-full bg-indigo-600 animate-bounce [animation-delay:0.2s]" />
                  <span className="size-1.5 rounded-full bg-indigo-600 animate-bounce [animation-delay:0.4s]" />
                </span>
              </div>
            </div>
          )}
        </div>

        {/* Bottom Docked Quick Prompts + Input Bar */}
        <div className="border-t border-slate-200 bg-white px-4 py-3 space-y-2.5 shrink-0">
          <div className="flex flex-wrap items-center gap-1.5">
            {quickPrompts.map((p, idx) => (
              <button
                key={idx}
                type="button"
                onClick={() => handleSend(p.text)}
                className="inline-flex items-center gap-1.5 rounded-full border border-slate-200 bg-slate-50 px-3 py-1 text-[11px] font-medium text-slate-700 hover:border-indigo-300 hover:bg-indigo-50 hover:text-indigo-700 transition-all"
              >
                <span>{p.icon}</span>
                <span>{p.text}</span>
              </button>
            ))}
          </div>

          <form onSubmit={onSubmit} className="flex items-center gap-2.5">
            <input
              ref={inputRef}
              type="text"
              value={inputVal}
              onChange={(e) => setInputVal(e.target.value)}
              placeholder={
                language === 'ar'
                  ? 'اكتب رسالتك هنا...'
                  : 'Type your message here...'
              }
              className="flex-1 rounded-2xl border border-slate-200 bg-slate-50 px-4 py-3 text-sm text-slate-900 placeholder:text-slate-400 focus:border-indigo-500 focus:bg-white focus:outline-none transition-all"
            />
            <button
              type="submit"
              disabled={!inputVal.trim() || isThinking}
              className="inline-flex items-center gap-2 rounded-2xl bg-gradient-to-r from-blue-600 to-indigo-600 px-5 py-3 text-sm font-bold text-white shadow-sm hover:from-blue-700 hover:to-indigo-700 disabled:opacity-40 transition-all shrink-0"
            >
              <Send className="size-4" />
              <span>{t('Send')}</span>
            </button>
          </form>
        </div>
      </div>
    </div>
  );
};
