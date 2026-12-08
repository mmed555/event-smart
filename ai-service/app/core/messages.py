"""Bilingual (ar/en) user-facing strings. Single place for all localized text."""

from app.constants import DEFAULT_LOCALE

_MESSAGES: dict[str, dict[str, str]] = {
    # --- NLP follow-up questions (one per missing slot) ---
    "ask_category": {
        "ar": "إيه نوع الفعالية اللي بتدور عليها؟ (مثلاً: تكنولوجيا، أعمال، موسيقى، رياضة)",
        "en": "What type of event are you looking for? (e.g. technology, business, music, sports)",
    },
    "ask_format": {
        "ar": "تفضّل الفعالية تكون حضورية ولا أونلاين ولا هجينة؟",
        "en": "Do you prefer an in-person, online or hybrid event?",
    },
    "ask_location": {
        "ar": "تحب الفعالية تكون في أنهي مدينة؟ (مثلاً: القاهرة أو الإسكندرية)",
        "en": "Which city should the event be in? (e.g. Cairo or Alexandria)",
    },
    "ask_budget": {
        "ar": "إيه أقصى ميزانية للتذكرة؟",
        "en": "What is your maximum ticket budget?",
    },
    "ask_date_range": {
        "ar": "امتى تحب تحضر؟ (مثلاً: الأسبوع الجاي أو يوم معيّن)",
        "en": "When would you like to attend? (e.g. next week or a specific date)",
    },
    "chat_complete": {
        "ar": "تمام! جهّزت طلبك وهدوّر لك على الفعاليات المناسبة.",
        "en": "Great! Your request is ready and I will look for matching events.",
    },
    # --- Recommendation reasons ---
    "rec_content": {
        "ar": "مطابق لاهتماماتك",
        "en": "Matches your interests",
    },
    "rec_history": {
        "ar": "مشابه لفعاليات حضرتها قبل كده",
        "en": "Similar to events you attended before",
    },
    "rec_city": {
        "ar": "يُقام في مدينتك ({city})",
        "en": "Takes place in your city ({city})",
    },
    "rec_popular": {
        "ar": "فعالية عليها إقبال وتقييم مرتفع",
        "en": "Popular event with strong ratings",
    },
    "rec_soon": {
        "ar": "تُقام قريباً (خلال {days} يوم)",
        "en": "Happening soon (within {days} days)",
    },
    "rec_general": {
        "ar": "ترشيح عام حسب الشعبية",
        "en": "General suggestion based on popularity",
    },
    # --- Vendor matching reasons ---
    "match_services": {
        "ar": "يغطي {matched} من {required} خدمات مطلوبة",
        "en": "Covers {matched} of {required} required services",
    },
    "match_available": {
        "ar": "متاح في مواعيد الفعالية",
        "en": "Available on the event dates",
    },
    "match_conflict": {
        "ar": "لديه حجوزات متعارضة مع مواعيد الفعالية",
        "en": "Has conflicting bookings on the event dates",
    },
    "match_rating": {
        "ar": "تقييم مرتفع ({rating}/5) من {reviews} تقييم",
        "en": "High rating ({rating}/5) from {reviews} reviews",
    },
    "match_same_city": {
        "ar": "المقر في نفس مدينة الفعالية ({city})",
        "en": "Based in the same city as the event ({city})",
    },
    "match_same_region": {
        "ar": "المقر في نفس المنطقة الجغرافية للفعالية",
        "en": "Based in the same region as the event",
    },
    "match_experience": {
        "ar": "نفّذ {orders} عملية مكتملة",
        "en": "Completed {orders} service orders",
    },
    "match_budget_ok": {
        "ar": "السعر التقديري ضمن الميزانية",
        "en": "Estimated rate fits the budget",
    },
    "match_budget_over": {
        "ar": "السعر التقديري أعلى من الميزانية",
        "en": "Estimated rate exceeds the budget",
    },
}


def translate(key: str, locale: str = DEFAULT_LOCALE, **params: object) -> str:
    entry = _MESSAGES[key]
    template = entry.get(locale) or entry[DEFAULT_LOCALE]
    return template.format(**params) if params else template
