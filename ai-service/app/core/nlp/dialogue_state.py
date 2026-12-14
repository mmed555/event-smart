"""Dialogue state tracking: intent routing, role-aware replies, and anti-loop slot filling."""

import re
from datetime import datetime

from app.config import Settings, get_settings
from app.constants import REQUIRED_SLOTS, ChatSender
from app.core.messages import translate
from app.core.nlp.external_provider import (
    ExternalProviderError,
    chat_with_gemini,
    extract_with_gemini,
)
from app.core.nlp.slot_extractor import extract_slots
from app.core.reference_data import find_category
from app.schemas.nlp import ChatRequest, ChatResponseData, ExtractedSlots, QueryFilters
from app.utils.arabic_preprocessor import normalize_arabic
from app.utils.logger import get_logger

logger = get_logger("nlp")

_ARABIC_CHAR_RE = re.compile(r"[\u0600-\u06FF]")
_LATIN_CHAR_RE = re.compile(r"[A-Za-z]")

_GREETING_KEYWORDS = (
    "اهلا", "مرحبا", "السلام عليكم", "سلام", "صباح الخير", "مساء الخير", "ازيك", "عامل ايه",
    "hello", "hi", "hey", "good morning", "good evening",
)
_CAPABILITY_KEYWORDS = (
    "تقدر تساعد", "تساعدني في ايه", "تساعد ب اي", "تساعد بايه", "بتعمل ايه", "مهامك",
    "تقدر تعمل ايه", "كيف تساعد", "مساعدة", "مساعده",
    "what can you", "how can you help", "help me", "capabilities", "what do you do",
)
_PUBLIC_SEARCH_KEYWORDS = (
    "ابحث عن فعاليه", "دور علي فعاليه", "رشحلي فعاليه", "عايز احجز", "اريد احجز",
    "search events", "find events", "recommend events", "book ticket",
)


def _resolve_locale(message: str, fallback_locale: str) -> str:
    """Match reply language to the user's message script when unambiguous."""
    has_ar = bool(_ARABIC_CHAR_RE.search(message))
    has_en = bool(_LATIN_CHAR_RE.search(message))
    if has_ar and not has_en:
        return "ar"
    if has_en and not has_ar:
        return "en"
    return fallback_locale if fallback_locale in ("ar", "en") else "ar"


def _matches_any(normalized_text: str, keywords: tuple[str, ...]) -> bool:
    return any(normalize_arabic(kw) in normalized_text for kw in keywords)


def merge_slots(base: ExtractedSlots, update: ExtractedSlots) -> ExtractedSlots:
    """Values from `update` win; unset (None) values keep what `base` already knew."""
    merged = base.model_dump()
    for field, value in update.model_dump().items():
        if value is not None:
            merged[field] = value
    # A new explicit budget replaces an older "free" request and vice versa.
    if update.free_only:
        merged["budget_min"], merged["budget_max"] = None, 0.0
    elif update.budget_max is not None:
        merged["free_only"] = None
    return ExtractedSlots.model_validate(merged)


def collect_local_slots(request: ChatRequest, now: datetime | None = None) -> ExtractedSlots:
    """Seed from persisted backend slots, then re-read USER turns and latest message."""
    slots = ExtractedSlots()
    if request.current_slots:
        cs = request.current_slots
        seeded = {
            "category": cs.get("category"),
            "format": cs.get("format"),
            "location": cs.get("city") or cs.get("location"),
            "budget_max": (
                cs.get("maxBudget") if cs.get("maxBudget") is not None else cs.get("budget_max")
            ),
        }
        slots = merge_slots(
            slots,
            ExtractedSlots.model_validate({k: v for k, v in seeded.items() if v is not None}),
        )
    user_turns = [m.text for m in request.history if m.sender == ChatSender.USER]
    for text in [*user_turns, request.message]:
        slots = merge_slots(slots, extract_slots(text, now))
    return slots


def find_missing_slots(slots: ExtractedSlots) -> list[str]:
    missing = []
    for name in REQUIRED_SLOTS:
        if name == "budget":
            filled = slots.budget_max is not None or slots.free_only is True
        else:
            filled = getattr(slots, name) is not None
        if not filled:
            missing.append(name)
    return missing


def build_query_filters(slots: ExtractedSlots) -> QueryFilters:
    category = find_category(slots.category)
    return QueryFilters(
        category_slug=category.slug if category else None,
        format=slots.format,
        city=slots.location,
        min_price=slots.budget_min,
        max_price=slots.budget_max,
        free_only=slots.free_only,
        date_from=slots.date_range.start.date().isoformat() if slots.date_range else None,
        date_to=slots.date_range.end.date().isoformat() if slots.date_range else None,
    )


def _resolve_slots(
    request: ChatRequest, settings: Settings, now: datetime | None
) -> ExtractedSlots:
    local = collect_local_slots(request, now)
    if not settings.external_enabled:
        return local
    try:
        external = extract_with_gemini(request.message, request.history, settings, now=now)
    except ExternalProviderError as exc:
        logger.warning("external NLP failed, using local engine", extra={"reason": str(exc)})
        return local
    return merge_slots(local, external)


def _role_capabilities_reply(role: str, locale: str) -> str:
    if role == "ORGANIZER":
        return (
            "بصفتك منظّم فعاليات، أقدر أساعدك في:\n"
            "• متابعة فعالياتك النشطة وحالة الاعتماد والمبيعات.\n"
            "• تلخيص الإيرادات والتذاكر المباعة ونسبة الحضور.\n"
            "• اقتراح خطة اللوجستيات والمعدات وطلبات عروض الأسعار (RFQ).\n"
            "اسألني مثلاً: «إيه الفعاليات الشغالة؟» أو «ملخص الإحصائيات»."
            if locale == "ar"
            else "As an Event Organizer, I can help you with:\n"
            "• Checking your active/published events and approval status.\n"
            "• Summarizing ticket sales, revenue, and attendance.\n"
            "• Planning event logistics and guiding RFQs.\n"
            "Try asking: 'Which events are active?' or 'Show my event stats'."
        )
    if role == "VENDOR":
        return (
            "بصفتك شركة تنفيذ (مورّد)، أقدر أساعدك في:\n"
            "• متابعة حالة توثيق الحساب (KYC) وكتالوج خدماتك.\n"
            "• استعراض طلبات عروض الأسعار (RFQs) المفتوحة وعروضك المقدّمة.\n"
            "• متابعة أوامر التنفيذ الجارية.\n"
            "اسألني مثلاً: «حالة التوثيق إيه؟» أو «عندي كام RFQ متاح؟»."
            if locale == "ar"
            else "As a Vendor, I can help you with:\n"
            "• Checking your KYC verification status and service catalog.\n"
            "• Reviewing open RFQs and your submitted quotations.\n"
            "• Tracking active service orders.\n"
            "Try asking: 'What is my KYC status?' or 'How many open RFQs?'."
        )
    if role == "ADMIN":
        return (
            "بصفتك مدير النظام (Super Admin)، أقدر أساعدك في:\n"
            "• ملخص مؤشرات المنصة (المستخدمون، الفعاليات، التذاكر).\n"
            "• عدد طلبات توثيق المورّدين (KYC) والفعاليات بانتظار المراجعة.\n"
            "• متابعة النزاعات المفتوحة وحالة التشغيل.\n"
            "اسألني مثلاً: «إيه الطلبات المعلقة؟» أو «ملخص المنصة»."
            if locale == "ar"
            else "As Super Admin, I can help you with:\n"
            "• Platform KPIs (users, events, tickets sold).\n"
            "• Pending vendor KYC reviews and event moderation queues.\n"
            "• Open disputes and operational status.\n"
            "Try asking: 'What is pending review?' or 'Platform summary'."
        )
    return (
        "أنا مساعدك الذكي لاكتشاف الفعاليات! أقدر أساعدك في:\n"
        "• ترشيح فعاليات حسب اهتمامك (تكنولوجيا، أعمال، موسيقى، رياضة).\n"
        "• الفلترة بالمدينة (القاهرة، الإسكندرية...) أو الميزانية أو الحضور (من المقر / أونلاين).\n"
        "اكتبلي مثلاً: «عايز مؤتمر تكنولوجيا في القاهرة أونلاين بأقل من 500 جنيه»."
        if locale == "ar"
        else "I'm your smart event discovery assistant! I can help you:\n"
        "• Find events by topic (Technology, Business, Music, Sports).\n"
        "• Filter by city, budget, format (in-person / online / hybrid), or date.\n"
        "Try typing: 'Tech conference in Cairo under 500 EGP next week'."
    )


def _build_organizer_logistics_plan(
    text_norm: str, locale: str, ctx: dict
) -> tuple[str, dict | None]:
    events = ctx.get("organizerEvents") or []
    if not events:
        msg = (
            "لا توجد لديك فعاليات مسجّلة حالياً."
            " أنشئ فعالية أولاً ثم اطلب مني تجهيز خطة اللوجستيات لها."
            if locale == "ar"
            else "You don't have any events yet."
            " Create an event first, then ask me to build its logistics plan."
        )
        return msg, None

    chosen = events[0]
    for ev in events:
        title_norm = normalize_arabic(str(ev.get("title", "")))
        if title_norm and title_norm in text_norm:
            chosen = ev
            break

    capacity = max(int(chosen.get("capacity") or 150), 20)
    fmt = str(chosen.get("format") or "IN_PERSON").upper()
    scale = max(1, round(capacity / 150))

    items = [
        {
            "serviceName": "Sound & PA System" if locale == "en" else "نظام صوتيات وميكروفونات",
            "category": "AUDIO_VISUAL",
            "quantity": scale,
            "estimatedCost": 8000 * scale,
            "priority": "MANDATORY",
        },
        {
            "serviceName": "Stage & Lighting Rig" if locale == "en" else "إضاءة ومسرح رئيسي",
            "category": "STAGING_LIGHTING",
            "quantity": 1,
            "estimatedCost": 12000 * scale,
            "priority": "MANDATORY",
        },
    ]
    if fmt in ("ONLINE", "HYBRID"):
        items.append(
            {
                "serviceName": (
                    "Live Streaming & AV Capture" if locale == "en" else "بث مباشر وتصوير"
                ),
                "category": "MEDIA_STREAMING",
                "quantity": 1,
                "estimatedCost": 7500,
                "priority": "MANDATORY",
            }
        )
    if fmt in ("IN_PERSON", "HYBRID"):
        items.append(
            {
                "serviceName": (
                    "Security & Gate Operations"
                    if locale == "en"
                    else "تأمين وتنظيم بوابات الدخول"
                ),
                "category": "SECURITY",
                "quantity": max(2, scale * 2),
                "estimatedCost": 4500 * scale,
                "priority": "RECOMMENDED",
            }
        )

    total = sum(int(item["estimatedCost"]) for item in items)
    title = chosen.get("title", "Event")
    lines = "\n".join(
        f"• {i['serviceName']} (×{i['quantity']}) — {i['estimatedCost']:,} "
        + ("EGP" if locale == "en" else "ج.م")
        for i in items
    )

    reply = (
        f"جهزت لك خطة لوجستيات مقترحة لفعالية «{title}» (السعة: {capacity}):\n"
        f"{lines}\n"
        f"الإجمالي التقديري: {total:,} ج.م.\n"
        "اضغط على زر الاعتماد بالأسفل لتحويل الخطة إلى طلبات عروض أسعار (RFQs) مسجّلة."
        if locale == "ar"
        else f"Here is a tailored logistics plan for «{title}» (capacity: {capacity}):\n"
        f"{lines}\n"
        f"Estimated total: {total:,} EGP.\n"
        "Click the button below to approve and create live RFQs in the database."
    )
    action = {
        "type": "APPLY_LOGISTICS_PLAN",
        "eventId": chosen["id"],
        "eventTitle": title,
        "estimatedTotal": total,
        "items": items,
    }
    return reply, action


def _format_role_data_reply(
    role: str, locale: str, text_norm: str, ctx: dict | None
) -> tuple[str, dict | None]:
    ctx = ctx or {}
    if role == "ORGANIZER":
        if any(
            k in text_norm
            for k in ("لوجست", "تجهيز", "معدات", "خطه", "خطة", "logistics", "equipment", "plan")
        ):
            return _build_organizer_logistics_plan(text_norm, locale, ctx)

        recent_rfqs = ctx.get("recentRfqs") or []
        recent_orders = ctx.get("recentOrders") or []
        if any(
            k in text_norm
            for k in ("اخبار", "حاله", "اتعمل", "طلبات", "عروض", "اوامر", "rfq", "status", "orders")
        ):
            rfq_lines = (
                "\n".join(
                    f"• RFQ #{r['id']}: {r['title']} ({r['eventTitle']}) — {r['status']} | "
                    + (
                        f"عروض: {r['quotationsCount']}"
                        if locale == "ar"
                        else f"Quotes: {r['quotationsCount']}"
                    )
                    for r in recent_rfqs[:5]
                )
                if recent_rfqs
                else (
                    "لا توجد طلبات عروض أسعار مسجّلة حتى الآن."
                    if locale == "ar"
                    else "No RFQs created yet."
                )
            )
            order_lines = (
                "\n".join(
                    f"• Order #{o['id']}: {o['vendorName']} — {o['status']}"
                    for o in recent_orders[:3]
                )
                if recent_orders
                else ""
            )
            extra = (
                (
                    "\nأوامر التنفيذ:\n" + order_lines
                    if locale == "ar"
                    else "\nService orders:\n" + order_lines
                )
                if order_lines
                else ""
            )
            header = (
                "حالة طلبات اللوجستيات وعروض الأسعار الخاصة بك:\n"
                if locale == "ar"
                else "Status of your logistics RFQs & orders:\n"
            )
            return header + rfq_lines + extra, None

        total = ctx.get("totalEvents", 0)
        active_titles: list[str] = ctx.get("activeEventTitles", [])
        pending_count = ctx.get("pendingEvents", 0)
        tickets_sold = ctx.get("ticketsSold", 0)
        revenue = ctx.get("totalRevenue", 0)
        open_rfqs = ctx.get("openRfqs", 0)

        active_line_ar = (
            f"الفعاليات النشطة/المنشورة حالياً: {', '.join(active_titles)}."
            if active_titles
            else "لا توجد فعاليات منشورة أو نشطة حالياً."
        )
        active_line_en = (
            f"Currently active/published events: {', '.join(active_titles)}."
            if active_titles
            else "You currently have no published or active events."
        )
        reply = (
            f"ملخص حسابك كمنظّم:\n"
            f"• إجمالي الفعاليات: {total} (بانتظار الموافقة: {pending_count})\n"
            f"• {active_line_ar}\n"
            f"• التذاكر المباعة: {tickets_sold} | إجمالي الإيرادات: {revenue} ج.م\n"
            f"• طلبات عروض الأسعار المفتوحة (RFQs): {open_rfqs}"
            if locale == "ar"
            else f"Organizer summary:\n"
            f"• Total events: {total} (pending approval: {pending_count})\n"
            f"• {active_line_en}\n"
            f"• Tickets sold: {tickets_sold} | Total revenue: {revenue} EGP\n"
            f"• Open RFQs: {open_rfqs}"
        )
        return reply, None

    if role == "VENDOR":
        company = ctx.get("companyName") or ("شركتك" if locale == "ar" else "your company")
        kyc = ctx.get("kycStatus", "PENDING")
        services = ctx.get("activeServices", 0)
        open_rfqs = ctx.get("openRfqs", 0)
        quotes = ctx.get("submittedQuotations", 0)
        orders = ctx.get("activeOrders", 0)
        reply = (
            f"ملخص حساب المورّد ({company}):\n"
            f"• حالة التوثيق (KYC): {kyc}\n"
            f"• الخدمات النشطة في الكتالوج: {services}\n"
            f"• فرص عروض الأسعار المتاحة (RFQs): {open_rfqs} | عروضك المقدّمة: {quotes}\n"
            f"• أوامر التنفيذ الجارية: {orders}"
            if locale == "ar"
            else f"Vendor summary ({company}):\n"
            f"• KYC verification status: {kyc}\n"
            f"• Active catalog services: {services}\n"
            f"• Open RFQ opportunities: {open_rfqs} | Submitted quotes: {quotes}\n"
            f"• Active service orders: {orders}"
        )
        return reply, None

    if role == "ADMIN":
        users = ctx.get("totalUsers", 0)
        events = ctx.get("totalEvents", 0)
        published = ctx.get("publishedEvents", 0)
        pending_events = ctx.get("pendingEvents", 0)
        pending_kyc = ctx.get("pendingKyc", 0)
        open_disputes = ctx.get("openDisputes", 0)
        tickets = ctx.get("ticketsSold", 0)
        reply = (
            f"ملخص لوحة الإدارة:\n"
            f"• المستخدمون: {users} | الفعاليات: {events} (منشورة: {published})\n"
            f"• فعاليات بانتظار المراجعة: {pending_events} | طلبات KYC معلّقة: {pending_kyc}\n"
            f"• النزاعات المفتوحة: {open_disputes} | إجمالي التذاكر المباعة: {tickets}"
            if locale == "ar"
            else f"Admin platform summary:\n"
            f"• Users: {users} | Events: {events} (published: {published})\n"
            f"• Pending event approvals: {pending_events} | Pending KYC reviews: {pending_kyc}\n"
            f"• Open disputes: {open_disputes} | Total tickets sold: {tickets}"
        )
        return reply, None

    return _role_capabilities_reply(role, locale), None


_FAQ_HANDLERS: tuple[tuple[tuple[str, ...], str, str], ...] = (
    (
        ("احجز", "حجز", "تذكرة", "تذاكر", "ادفع", "دفع", "book", "ticket", "pay", "checkout"),
        "لحجز تذكرة: افتح صفحة الفعالية واضغط «احجز الآن»، اختر فئة التذكرة والكمية،"
        " وأكمل الدفع لتظهر تذكرتك برمز QR في قسم «تذاكري».",
        "To book tickets: open an event page, click Book Now, select your tier and quantity,"
        " and complete checkout. Your signed QR ticket will appear in My Tickets.",
    ),
    (
        ("الغي", "الغاء", "اكنسل", "استرداد", "cancel", "refund"),
        "يمكنك إلغاء الحجز من صفحة «تذاكري» قبل موعد الفعالية،"
        " وسيتم تحرير المقاعد وتحديث حالة الحجز فوراً.",
        "You can cancel an eligible booking from My Tickets before the event starts;"
        " seats are released and your booking status updates immediately.",
    ),
    (
        ("qr", "باركود", "دخول", "بوابة", "ماسح", "check-in", "checkin", "scan"),
        "كل تذكرة تحتوي على رمز QR مشفّر ضد التكرار؛"
        " عند البوابة يمسحه المنظّم مرة واحدة فقط لتأكيد الدخول لحظياً.",
        "Each ticket has a tamper-proof signed QR code. At the gate, the organizer scans it"
        " once for instant atomic check-in.",
    ),
    (
        ("توثيق", "kyc", "سجل تجاري", "بطاقة ضريبية", "verify", "documents"),
        "لتوثيق حساب المورّد: ارفع السجل التجاري والبطاقة الضريبية من تبويب «التوثيق»"
        " ليراجعها السوبر أدمن ويفعّل حسابك لتقديم عروض الأسعار.",
        "For Vendor KYC: upload your commercial register and tax card in the Verification tab;"
        " once approved by Super Admin, you can submit RFQ quotations.",
    ),
)


def _match_faq_reply(text_norm: str, locale: str) -> str | None:
    for keywords, ar_reply, en_reply in _FAQ_HANDLERS:
        if any(normalize_arabic(kw) in text_norm for kw in keywords):
            return ar_reply if locale == "ar" else en_reply
    return None


def _pick_non_repeating_question(
    missing: list[str], request: ChatRequest, locale: str
) -> str:
    """Ask the next missing slot, but never repeat the exact same question twice in a row."""
    last_assistant = next(
        (m.text for m in reversed(request.history) if m.sender == ChatSender.ASSISTANT),
        "",
    )
    for slot_name in missing:
        candidate = translate(f"ask_{slot_name}", locale)
        if candidate not in last_assistant:
            return candidate

    return (
        "تقدر تكتبلي أي تفصيل تحبه بحرية (مثلاً: المدينة، السعر، حضوري/من المقر أو أونلاين)،"
        " وهحدّث الترشيحات فوراً."
        if locale == "ar"
        else "Feel free to share any preference you have (city, budget, in-person or online)"
        " and I will refine the event matches right away."
    )


def chat_with_user(
    request: ChatRequest, settings: Settings | None = None, now: datetime | None = None
) -> ChatResponseData:
    settings = settings or get_settings()
    locale = _resolve_locale(request.message, request.locale)
    role = (request.user_role or "ATTENDEE").upper()
    text_norm = normalize_arabic(request.message)

    # 1. Handle greetings and capability questions directly for ALL roles
    if _matches_any(text_norm, _CAPABILITY_KEYWORDS):
        slots = _resolve_slots(request, settings, now)
        return ChatResponseData(
            is_complete=False,
            missing_slots=find_missing_slots(slots),
            extracted_slots=slots,
            reply_text=_role_capabilities_reply(role, locale),
            query_filters=build_query_filters(slots),
        )

    if _matches_any(text_norm, _GREETING_KEYWORDS) and len(text_norm.split()) <= 4:
        slots = _resolve_slots(request, settings, now)
        greeting = (
            "أهلاً بك! " if locale == "ar" else "Hello! "
        ) + _role_capabilities_reply(role, locale)
        return ChatResponseData(
            is_complete=False,
            missing_slots=find_missing_slots(slots),
            extracted_slots=slots,
            reply_text=greeting,
            query_filters=build_query_filters(slots),
        )

    # 2. For Organizer / Vendor / Admin: answer with real role-scoped context
    #    unless the user explicitly asks to search public events.
    if role in ("ORGANIZER", "VENDOR", "ADMIN") and not _matches_any(
        text_norm, _PUBLIC_SEARCH_KEYWORDS
    ):
        reply_text, suggested_action = _format_role_data_reply(
            role, locale, text_norm, request.role_context
        )
        return ChatResponseData(
            is_complete=True,
            missing_slots=[],
            extracted_slots=ExtractedSlots(),
            reply_text=reply_text,
            query_filters=QueryFilters(),
            suggested_action=suggested_action,
        )

    # 3. Handle platform/general FAQ questions directly instead of forcing slots
    faq_reply = _match_faq_reply(text_norm, locale)
    if faq_reply and not _matches_any(text_norm, _PUBLIC_SEARCH_KEYWORDS):
        slots = _resolve_slots(request, settings, now)
        return ChatResponseData(
            is_complete=True,
            missing_slots=[],
            extracted_slots=slots,
            reply_text=faq_reply,
            query_filters=build_query_filters(slots),
        )

    # 4. If external LLM (Gemini) is enabled, use flexible conversational generation
    if settings.external_enabled:
        try:
            base_slots = collect_local_slots(request, now)
            reply_text, ext_slots, _is_search = chat_with_gemini(
                request.message,
                request.history,
                settings,
                locale=locale,
                user_role=role,
                role_context=request.role_context,
                now=now,
            )
            merged_slots = merge_slots(base_slots, ext_slots)
            missing = find_missing_slots(merged_slots)
            return ChatResponseData(
                is_complete=not missing,
                missing_slots=missing,
                extracted_slots=merged_slots,
                reply_text=reply_text,
                query_filters=build_query_filters(merged_slots),
            )
        except ExternalProviderError as exc:
            logger.warning(
                "external chat failed, falling back to local",
                extra={"reason": str(exc)},
            )

    # 5. Attendee discovery flow (offline fallback with anti-loop protection)
    slots = _resolve_slots(request, settings, now)
    missing = find_missing_slots(slots)

    if missing:
        reply = _pick_non_repeating_question(missing, request, locale)
    else:
        reply = translate("chat_complete", locale)

    return ChatResponseData(
        is_complete=not missing,
        missing_slots=missing,
        extracted_slots=slots,
        reply_text=reply,
        query_filters=build_query_filters(slots),
    )
