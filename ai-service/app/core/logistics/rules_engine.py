"""Rule-based resource planner. Pure functions: same request -> same plan."""

import math

from app.constants import Priority, ResourceCategory
from app.core.logistics import standards as std
from app.core.logistics.cost_estimator import midpoint, price_range, total_range
from app.schemas.logistics import (
    EventSummary,
    LogisticsRequest,
    LogisticsResponse,
    ResourceItem,
)
from app.utils.arabic_preprocessor import normalize_arabic

Text = tuple[str, str]  # (arabic, english)


def resolve_profile(event_type: str) -> std.EventProfile:
    text = normalize_arabic(event_type)
    for profile in std.EVENT_PROFILES:
        if any(keyword in text for keyword in profile.keywords):
            return profile
    return std.DEFAULT_PROFILE


def is_outdoor(venue_type: str) -> bool:
    text = normalize_arabic(venue_type)
    return any(keyword in text for keyword in std.OUTDOOR_VENUE_KEYWORDS)


def _pick(text: Text, locale: str) -> str:
    return text[0] if locale == "ar" else text[1]


def _tier(attendees: int) -> str:
    for limit, key in std.AUDIO_TIERS:
        if limit is None or attendees <= limit:
            return key
    return std.AUDIO_TIERS[-1][1]


def _led_plan(attendees: int) -> tuple[int, str]:
    for limit, screens, size in std.LED_TIERS:
        if limit is None or attendees <= limit:
            count = screens or math.ceil(attendees / std.ATTENDEES_PER_EXTRA_LED_SCREEN) + 1
            return count, size
    raise AssertionError("LED_TIERS must end with an unbounded tier")  # pragma: no cover


class _Planner:
    def __init__(self, request: LogisticsRequest) -> None:
        self.request = request
        self.locale = request.locale
        self.days = request.duration_days
        self.attendees = request.expected_attendees
        self.outdoor = is_outdoor(request.venue_type)
        self.profile = resolve_profile(request.event_type)
        self.items: list[ResourceItem] = []

    def add(
        self,
        category: ResourceCategory,
        service_key: str,
        name: Text,
        unit: Text,
        quantity: int,
        spec: Text,
        priority: Priority,
        rate: tuple[float, float],
        *,
        per_day: bool = False,
    ) -> None:
        if quantity <= 0:
            return
        self.items.append(
            ResourceItem(
                category=category,
                service_key=service_key,
                item_name=_pick(name, self.locale),
                quantity=quantity,
                unit=_pick(unit, self.locale),
                specification=_pick(spec, self.locale),
                priority=priority,
                estimated_cost_range=price_range(quantity, rate, days=self.days, per_day=per_day),
            )
        )

    def audio_visual(self) -> None:
        n, outdoor = self.attendees, self.outdoor
        watts = n * (
            std.SPEAKER_WATTS_PER_ATTENDEE_OUTDOOR if outdoor
            else std.SPEAKER_WATTS_PER_ATTENDEE_INDOOR
        )  # fmt: skip
        tier = _tier(n)
        self.add(
            ResourceCategory.AUDIO_VISUAL, "AUDIO_SYSTEMS",
            ("نظام صوتي رئيسي", "Main sound system"), ("باقة", "Package"), 1,
            (f"قدرة تقريبية {watts:,} واط ({'خارجي' if outdoor else 'داخلي'})",
             f"About {watts:,} W ({'outdoor' if outdoor else 'indoor'})"),
            Priority.MANDATORY, std.AUDIO_PACKAGE_RATES[tier],
        )  # fmt: skip

        speakers = min(
            std.MAX_SPEAKER_MICS,
            max(std.MIN_SPEAKER_MICS, math.ceil(n / std.ATTENDEES_PER_SPEAKER_MIC)),
        )
        mics = speakers + std.QA_MICS
        self.add(
            ResourceCategory.AUDIO_VISUAL, "AUDIO_SYSTEMS",
            ("ميكروفونات لاسلكية", "Wireless microphones"), ("جهاز", "Units"), mics,
            (f"{speakers} للمتحدثين و{std.QA_MICS} للمداخلات",
             f"{speakers} for speakers and {std.QA_MICS} for Q&A"),
            Priority.MANDATORY, std.RATE_WIRELESS_MIC,
        )  # fmt: skip

        screens, size = _led_plan(n)
        self.add(
            ResourceCategory.AUDIO_VISUAL, "LED_SCREENS",
            ("شاشات LED", "LED screens"), ("شاشة", "Screens"), screens,
            (f"مقاس {size} لكل شاشة", f"{size} per screen"),
            Priority.RECOMMENDED, std.RATE_LED_SCREEN,
        )  # fmt: skip

    def staging_lighting(self) -> None:
        sqm = min(
            std.MAX_STAGE_SQM,
            max(std.MIN_STAGE_SQM, math.ceil(self.attendees / std.ATTENDEES_PER_STAGE_SQM)),
        )
        self.add(
            ResourceCategory.STAGING_LIGHTING, "STAGING",
            ("منصة المسرح", "Stage platform"), ("م²", "sqm"), sqm,
            ("مساحة تناسب المتحدثين والرعاة", "Sized for speakers and sponsors"),
            self.profile.stage, std.RATE_STAGE_SQM,
        )  # fmt: skip
        rate = std.RATE_LIGHTING_OUTDOOR if self.outdoor else std.RATE_LIGHTING_INDOOR
        self.add(
            ResourceCategory.STAGING_LIGHTING, "LIGHTING",
            ("باقة إضاءة المسرح", "Stage lighting package"), ("باقة", "Package"), 1,
            ("إضاءة رئيسية وخلفية وأجواء", "Spot, wash and ambient lighting"),
            self.profile.lighting, rate,
        )  # fmt: skip

    def security(self) -> None:
        per_guard = (
            std.ATTENDEES_PER_GUARD_OUTDOOR if self.outdoor else std.ATTENDEES_PER_GUARD_INDOOR
        )
        guards = max(
            std.MIN_GUARDS, math.ceil(self.attendees * self.profile.security_scale / per_guard)
        )
        self.add(
            ResourceCategory.SECURITY, "SECURITY",
            ("طاقم أمن وتنظيم حشود", "Security and crowd-control staff"), ("فرد", "Guards"),
            guards,
            (f"حارس لكل {per_guard} حاضر تقريباً", f"About one guard per {per_guard} attendees"),
            Priority.MANDATORY, std.RATE_GUARD_PER_DAY, per_day=True,
        )  # fmt: skip
        self.add(
            ResourceCategory.SECURITY, "SECURITY",
            ("بوابات كشف المعادن", "Metal-detector gates"), ("بوابة", "Gates"),
            max(1, math.ceil(self.attendees / std.ATTENDEES_PER_METAL_DETECTOR)),
            ("لتفتيش الدخول", "For entry screening"),
            Priority.RECOMMENDED, std.RATE_METAL_DETECTOR,
        )  # fmt: skip

    def gate_operations(self) -> None:
        n = self.attendees
        lanes = max(1, math.ceil(n / std.ATTENDEES_PER_QR_LANE))
        self.add(
            ResourceCategory.GATE_OPERATIONS, "GATE_OPERATIONS",
            ("أجهزة مسح QR للدخول", "QR entry scanners"), ("جهاز", "Units"), lanes,
            (f"{lanes} ممر دخول لتفويج الحضور بسرعة", f"{lanes} entry lanes for fast check-in"),
            Priority.MANDATORY, std.RATE_QR_SCANNER,
        )  # fmt: skip
        self.add(
            ResourceCategory.GATE_OPERATIONS, "GATE_OPERATIONS",
            ("طابعات شارات", "Badge printers"), ("جهاز", "Units"),
            max(1, math.ceil(n / std.ATTENDEES_PER_BADGE_PRINTER)),
            ("طباعة حرارية للشارات", "Thermal badge printing"),
            Priority.RECOMMENDED, std.RATE_BADGE_PRINTER,
        )  # fmt: skip
        self.add(
            ResourceCategory.GATE_OPERATIONS, "GATE_OPERATIONS",
            ("أشرطة تعريف (Lanyards)", "Lanyards"), ("قطعة", "Pieces"), n,
            ("شريط لكل حاضر", "One per attendee"),
            Priority.OPTIONAL, std.RATE_LANYARD,
        )  # fmt: skip

    def hospitality(self) -> None:
        n, days = self.attendees, self.days
        bottles_per = (
            std.WATER_BOTTLES_PER_ATTENDEE_DAY_OUTDOOR if self.outdoor
            else std.WATER_BOTTLES_PER_ATTENDEE_DAY_INDOOR
        )  # fmt: skip
        self.add(
            ResourceCategory.HOSPITALITY, "CATERING",
            ("عبوات مياه", "Water bottles"), ("عبوة", "Bottles"),
            math.ceil(n * bottles_per * days),
            (f"{bottles_per:g} عبوة لكل حاضر يومياً", f"{bottles_per:g} per attendee per day"),
            Priority.RECOMMENDED, std.RATE_WATER_BOTTLE,
        )  # fmt: skip
        breaks = self.profile.coffee_breaks_per_day
        self.add(
            ResourceCategory.HOSPITALITY, "CATERING",
            ("استراحات قهوة", "Coffee break servings"), ("وجبة خفيفة", "Servings"),
            n * breaks * days,
            (f"{breaks} استراحة يومياً", f"{breaks} breaks per day"),
            Priority.RECOMMENDED, std.RATE_COFFEE_SERVING,
        )  # fmt: skip
        self.add(
            ResourceCategory.HOSPITALITY, "CATERING",
            ("وجبات غداء", "Lunch meals"), ("وجبة", "Meals"), n * days,
            ("وجبة لكل حاضر يومياً", "One per attendee per day"),
            self.profile.meals, std.RATE_MEAL,
        )  # fmt: skip

    def media(self) -> None:
        n = self.attendees
        self.add(
            ResourceCategory.MEDIA_STREAMING, "PHOTOGRAPHY",
            ("مصورون فوتوغرافيون", "Photographers"), ("فرد", "Persons"),
            max(1, math.ceil(n / std.ATTENDEES_PER_PHOTOGRAPHER)),
            ("تغطية فوتوغرافية يومية", "Daily photo coverage"),
            Priority.RECOMMENDED, std.RATE_PHOTOGRAPHER_PER_DAY, per_day=True,
        )  # fmt: skip
        cameras = std.MIN_VIDEO_CAMERAS + (1 if n > std.LARGE_EVENT_ATTENDEES else 0)
        self.add(
            ResourceCategory.MEDIA_STREAMING, "VIDEOGRAPHY",
            ("كاميرات فيديو", "Video cameras"), ("كاميرا", "Cameras"), cameras,
            ("توثيق الفعالية بالفيديو", "Video documentation"),
            Priority.OPTIONAL, std.RATE_VIDEO_CAMERA_PER_DAY, per_day=True,
        )  # fmt: skip
        self.add(
            ResourceCategory.MEDIA_STREAMING, "LIVE_STREAMING",
            ("باقة بث مباشر", "Live-streaming package"), ("باقة", "Package"), 1,
            ("بث مباشر للحضور عن بعد", "Live stream for remote attendees"),
            self.profile.streaming, std.RATE_STREAMING_PACKAGE,
        )  # fmt: skip

    def plan(self) -> list[ResourceItem]:
        self.audio_visual()
        self.staging_lighting()
        self.security()
        self.gate_operations()
        self.hospitality()
        self.media()
        return self.items


def estimate_logistics(request: LogisticsRequest) -> LogisticsResponse:
    items = _Planner(request).plan()
    cost = total_range(items)
    return LogisticsResponse(
        event_summary=EventSummary(
            capacity=request.expected_attendees,
            type=resolve_profile(request.event_type).key,
            venue_type=request.venue_type,
            duration_days=request.duration_days,
            total_estimated_cost=midpoint(cost),
            total_cost_range=cost,
            within_budget=cost.min <= request.estimated_budget,
        ),
        requirements=items,
    )
