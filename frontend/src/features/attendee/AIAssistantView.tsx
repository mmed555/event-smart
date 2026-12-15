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
  MessageSquarePlus,
  Compass,
  BarChart3,
  ClipboardList,
  ShieldCheck,
  Briefcase,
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

  const isRtl = dir === 'rtl';
  const activeRole = (currentUser?.role || 'attendee').toLowerCase();

  const roleLabel =
    activeRole === 'organizer'
      ? language === 'ar'
        ? 'وضع المنظّم'
        : 'Organizer Mode'
      : activeRole === 'vendor'
        ? language === 'ar'
          ? 'وضع المورّد'
          : 'Vendor Mode'
        : activeRole === 'admin'
          ? language === 'ar'
            ? 'وضع الإدارة'
            : 'Admin Mode'
          : language === 'ar'
            ? 'وضع الحاضر'
            : 'Attendee Mode';

  const quickPrompts =
    activeRole === 'organizer'
      ? language === 'ar'
        ? [
            { text: 'اعمل خطة لوجستيات لفعاليتي', Icon: ClipboardList },
            { text: 'إيه الفعاليات الشغالة؟', Icon: BarChart3 },
            { text: 'أخبار طلبات عروض الأسعار', Icon: Briefcase },
          ]
        : [
            { text: 'Build a logistics plan for my event', Icon: ClipboardList },
            { text: 'Which events are active?', Icon: BarChart3 },
            { text: 'Show my RFQ status', Icon: Briefcase },
          ]
      : activeRole === 'vendor'
        ? language === 'ar'
          ? [
              { text: 'حالة التوثيق إيه؟', Icon: ShieldCheck },
              { text: 'عندي كام RFQ متاح؟', Icon: Briefcase },
            ]
          : [
              { text: 'What is my KYC status?', Icon: ShieldCheck },
              { text: 'How many open RFQs?', Icon: Briefcase },
            ]
        : activeRole === 'admin'
          ? language === 'ar'
            ? [
                { text: 'ملخص المنصة', Icon: BarChart3 },
                { text: 'إيه الطلبات المعلقة؟', Icon: ShieldCheck },
              ]
            : [
                { text: 'Platform summary', Icon: BarChart3 },
                { text: 'What is pending review?', Icon: ShieldCheck },
              ]
          : language === 'ar'
            ? [
                { text: 'عايز ورش عمل تك في القاهرة بميزانية أقل من 500 جنيه', Icon: Compass },
                { text: 'عايز مؤتمر ريادة أعمال في الإسكندرية', Icon: Sparkles },
                { text: 'فعاليات أونلاين مجانية', Icon: Calendar },
              ]
            : [
                { text: 'Tech conference in Cairo under 500 EGP', Icon: Compass },
                { text: 'Show free networking events this weekend', Icon: Sparkles },
                { text: 'Indie music festivals in Cairo', Icon: Calendar },
              ];

  // Always land at the top of the page when opening /ai
  useEffect(() => {
    window.scrollTo({ top: 0, behavior: 'auto' });
  }, []);

  // Scroll only the internal chat container when messages update (never the page window)
  useEffect(() => {
    if (messages.length === 0 && !isThinking) return;
    const el = chatScrollRef.current;
    if (el) {
      el.scrollTo({ top: el.scrollHeight, behavior: 'smooth' });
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
    <div className="w-full px-3 py-3 sm:px-6 lg:px-8">
      <div className="flex flex-col rounded-2xl border border-slate-200 bg-white shadow-sm overflow-hidden h-[calc(100vh-148px)] min-h-[540px]">
        {/* Compact Workspace Header */}
        <div className="flex flex-wrap items-center justify-between gap-3 border-b border-slate-200 bg-gradient-to-r from-indigo-900 via-indigo-800 to-blue-900 px-4 py-3 sm:px-6 text-white shrink-0">
          <div className="flex items-center gap-3 min-w-0">
            <div className="flex size-10 shrink-0 items-center justify-center rounded-xl bg-white/10 border border-white/20">
              <Bot className="size-5 text-cyan-200" />
            </div>
            <div className="min-w-0">
              <div className="flex items-center gap-2 flex-wrap">
                <h1 className="text-base sm:text-lg font-extrabold tracking-tight text-white">
                  {t('AI Event Assistant')}
                </h1>
                <span className="rounded-full bg-emerald-400/20 border border-emerald-300/30 px-2.5 py-0.5 text-[11px] font-semibold text-emerald-200">
                  {roleLabel}
                </span>
              </div>
              <p className="text-[11px] sm:text-xs text-indigo-100/85 truncate">
                {language === 'ar'
                  ? 'مساعد ذكي باللغة العربية والإنجليزية — اكتشاف فعاليات، تخطيط لوجستيات، ومتابعة فورية.'
                  : 'Bilingual AI Assistant — event discovery, logistics planning, and live status insights.'}
              </p>
            </div>
          </div>

          <div className="flex items-center gap-2 shrink-0">
            {messages.length > 0 && (
              <button
                type="button"
                onClick={clearChat}
                className="flex items-center gap-1.5 rounded-xl border border-white/20 bg-white/10 hover:bg-white/20 px-3 py-1.5 text-xs font-semibold text-white transition-colors"
              >
                <Trash2 className="size-3.5" />
                <span>{t('Clear Chat')}</span>
              </button>
            )}
          </div>
        </div>

        {/* Active Slots Strip */}
        {hasSlots && (
          <div className="flex items-center gap-2 flex-wrap border-b border-indigo-100 bg-indigo-50/70 px-4 py-2 sm:px-6 shrink-0">
            <span className="text-xs font-bold text-indigo-800 flex items-center gap-1">
              <Filter className="size-3.5" />
              {t('Active Filters')}
            </span>
            {extractedSlots.category && (
              <span className="inline-flex items-center gap-1.5 rounded-full bg-white border border-indigo-200 px-2.5 py-0.5 text-xs font-semibold text-indigo-900">
                <span>
                  {t('Category')}: {extractedSlots.category}
                </span>
                <button
                  type="button"
                  onClick={() => removeSlot('category')}
                  className="text-slate-400 hover:text-red-600 transition-colors"
                >
                  <X className="size-3" />
                </button>
              </span>
            )}
            {extractedSlots.city && (
              <span className="inline-flex items-center gap-1.5 rounded-full bg-white border border-indigo-200 px-2.5 py-0.5 text-xs font-semibold text-indigo-900">
                <span>
                  {t('City')}: {extractedSlots.city}
                </span>
                <button
                  type="button"
                  onClick={() => removeSlot('city')}
                  className="text-slate-400 hover:text-red-600 transition-colors"
                >
                  <X className="size-3" />
                </button>
              </span>
            )}
            {extractedSlots.budgetMax !== undefined && (
              <span className="inline-flex items-center gap-1.5 rounded-full bg-white border border-indigo-200 px-2.5 py-0.5 text-xs font-semibold text-indigo-900">
                <span>
                  {t('Budget')}:{' '}
                  {extractedSlots.budgetMax === 0
                    ? t('Free')
                    : language === 'ar'
                      ? `أقل من ${extractedSlots.budgetMax} ${t('EGP')}`
                      : `< ${extractedSlots.budgetMax} ${t('EGP')}`}
                </span>
                <button
                  type="button"
                  onClick={() => removeSlot('budgetMax')}
                  className="text-slate-400 hover:text-red-600 transition-colors"
                >
                  <X className="size-3" />
                </button>
              </span>
            )}
          </div>
        )}

        {/* Messages Stream */}
        <div
          ref={chatScrollRef}
          className="flex-1 overflow-y-auto bg-slate-50/70 px-4 py-6 sm:px-8"
        >
          <div className="mx-auto max-w-4xl space-y-5 h-full">
            {messages.length === 0 && !isThinking && (
              <div className="flex h-full min-h-[300px] flex-col items-center justify-center text-center px-4 space-y-5">
                <div className="flex size-16 items-center justify-center rounded-2xl bg-indigo-100 text-indigo-600">
                  <MessageSquarePlus className="size-8" />
                </div>
                <div className="space-y-1.5 max-w-lg">
                  <h2 className="text-lg font-bold text-slate-900">
                    {language === 'ar' ? 'ابدأ محادثتك مع المساعد الذكي' : 'Start Your AI Conversation'}
                  </h2>
                  <p className="text-xs sm:text-sm text-slate-600 leading-relaxed">
                    {language === 'ar'
                      ? 'اضغط على بدء المحادثة للترحيب، أو اختر أحد الاقتراحات السريعة بالأسفل.'
                      : 'Click Start Conversation to begin, or pick one of the quick prompts below.'}
                  </p>
                </div>

                <button
                  type="button"
                  onClick={startConversation}
                  className="inline-flex items-center gap-2 rounded-xl bg-gradient-to-r from-blue-600 to-indigo-600 px-6 py-2.5 text-xs sm:text-sm font-bold text-white shadow-sm hover:from-blue-700 hover:to-indigo-700 transition-all"
                >
                  <Bot className="size-4" />
                  <span>{language === 'ar' ? 'بدء المحادثة' : 'Start Conversation'}</span>
                </button>

                <div className="flex flex-wrap items-center justify-center gap-2 pt-1 max-w-2xl">
                  {quickPrompts.map(({ text, Icon }) => (
                    <button
                      key={text}
                      type="button"
                      onClick={() => handleSend(text)}
                      className="inline-flex items-center gap-2 rounded-xl border border-slate-200 bg-white px-3.5 py-2 text-xs font-medium text-slate-700 hover:border-indigo-300 hover:bg-indigo-50/60 hover:text-indigo-700 transition-colors"
                    >
                      <Icon className="size-3.5 text-indigo-600 shrink-0" />
                      <span>{text}</span>
                    </button>
                  ))}
                </div>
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
                      'flex size-9 shrink-0 items-center justify-center rounded-xl text-white text-xs font-bold',
                      isUser ? 'bg-slate-900' : 'bg-gradient-to-tr from-indigo-600 to-blue-500'
                    )}
                  >
                    {isUser ? <User className="size-4" /> : <Bot className="size-5" />}
                  </div>

                  <div className="space-y-3 flex-1 min-w-0">
                    <div
                      className={clsx(
                        'rounded-2xl px-4 sm:px-5 py-3 text-sm leading-relaxed',
                        isUser
                          ? 'bg-gradient-to-r from-blue-600 to-indigo-600 text-white rounded-tr-none'
                          : 'border border-slate-200 bg-white text-slate-800 rounded-tl-none'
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
                                ? 'تم الاعتماد والتسجيل'
                                : 'Approved & Saved'
                              : language === 'ar'
                                ? 'اعتماد وإنشاء طلبات عروض الأسعار (RFQs)'
                                : 'Approve & Create RFQs'}
                          </span>
                        </button>
                      </div>
                    )}

                    {/* Suggested Event Cards */}
                    {m.suggestedEventIds && m.suggestedEventIds.length > 0 && (
                      <div className="pt-1 space-y-2">
                        <div className="flex items-center gap-1.5 text-xs font-bold text-slate-700">
                          <Sparkles className="size-3.5 text-indigo-600" />
                          <span>{t('Suggested Events')}</span>
                        </div>
                        <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                          {m.suggestedEventIds.map((id) => {
                            const ev = events.find((e) => e.id === id);
                            if (!ev) return null;
                            return (
                              <div
                                key={ev.id}
                                className="group flex flex-col justify-between rounded-2xl border border-slate-200 bg-white p-3 hover:border-indigo-300 transition-all"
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
                                    <span className="absolute bottom-2 right-2 rounded-lg bg-black/65 px-2 py-0.5 text-[10px] font-semibold text-white">
                                      {ev.price === 0 ? t('Free') : `${ev.price} ${t('EGP')}`}
                                    </span>
                                  </div>

                                  <h4 className="font-bold text-xs text-slate-900 line-clamp-1 group-hover:text-indigo-600 transition-colors">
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
                                  {isRtl ? (
                                    <ArrowLeft className="size-3" />
                                  ) : (
                                    <ArrowRight className="size-3" />
                                  )}
                                </button>
                              </div>
                            );
                          })}
                        </div>
                      </div>
                    )}
                  </div>
                </div>
              );
            })}

            {isThinking && (
              <div className="flex gap-3 max-w-sm me-auto">
                <div className="flex size-9 shrink-0 items-center justify-center rounded-xl bg-gradient-to-tr from-indigo-600 to-blue-500 text-white">
                  <Bot className="size-5" />
                </div>
                <div className="flex items-center gap-1.5 rounded-2xl border border-slate-200 bg-white px-4 py-3">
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
        </div>

        {/* Full-Width Input Composer */}
        <form
          onSubmit={onSubmit}
          className="border-t border-slate-200 bg-white px-4 py-3 sm:px-6 shrink-0"
        >
          <div className="mx-auto max-w-4xl flex items-center gap-2.5">
            <input
              type="text"
              value={inputVal}
              onChange={(e) => setInputVal(e.target.value)}
              placeholder={
                language === 'ar'
                  ? 'اكتب طلبك هنا بالعربية أو الإنجليزية...'
                  : 'Type your request in English or Arabic...'
              }
              className="flex-1 rounded-xl border border-slate-200 bg-slate-50 px-4 py-2.5 text-sm text-slate-900 placeholder:text-slate-400 focus:border-indigo-500 focus:bg-white focus:outline-none transition-colors"
            />
            <button
              type="submit"
              disabled={!inputVal.trim() || isThinking}
              className="inline-flex items-center gap-2 rounded-xl bg-gradient-to-r from-blue-600 to-indigo-600 px-5 py-2.5 text-xs sm:text-sm font-bold text-white shadow-sm hover:from-blue-700 hover:to-indigo-700 disabled:opacity-40 transition-all shrink-0"
            >
              <Send className="size-4" />
              <span>{language === 'ar' ? 'إرسال' : 'Send'}</span>
            </button>
          </div>
        </form>
      </div>
    </div>
  );
};
