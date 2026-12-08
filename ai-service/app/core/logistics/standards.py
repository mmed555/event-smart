"""Standard ratios, event-type profiles and sample unit rates for the logistics planner.

NOTE: unit rates are indicative sample estimates in EGP, NOT supplier quotes. They must be
replaced with operations-approved prices before any commercial use.
"""

from dataclasses import dataclass

from app.constants import Priority

# --- People / gate ratios ---------------------------------------------------
ATTENDEES_PER_GUARD_INDOOR = 80
ATTENDEES_PER_GUARD_OUTDOOR = 50
MIN_GUARDS = 2
ATTENDEES_PER_METAL_DETECTOR = 500
ATTENDEES_PER_QR_LANE = 150
ATTENDEES_PER_BADGE_PRINTER = 500
ATTENDEES_PER_PHOTOGRAPHER = 300
MIN_VIDEO_CAMERAS = 1
LARGE_EVENT_ATTENDEES = 200  # above this a second video camera is added

# --- Audio / visual / staging ----------------------------------------------
SPEAKER_WATTS_PER_ATTENDEE_INDOOR = 10
SPEAKER_WATTS_PER_ATTENDEE_OUTDOOR = 25
ATTENDEES_PER_SPEAKER_MIC = 100
MIN_SPEAKER_MICS = 2
MAX_SPEAKER_MICS = 12
QA_MICS = 2
ATTENDEES_PER_STAGE_SQM = 25
MIN_STAGE_SQM = 12
MAX_STAGE_SQM = 400
ATTENDEES_PER_EXTRA_LED_SCREEN = 1000

# (max attendees, tier key); last tier has no upper bound
AUDIO_TIERS: tuple[tuple[int | None, str], ...] = (
    (100, "SMALL"),
    (500, "MEDIUM"),
    (2000, "LARGE"),
    (None, "XLARGE"),
)
# (max attendees, screens, size)
LED_TIERS: tuple[tuple[int | None, int, str], ...] = (
    (200, 1, "4x3 m"),
    (1000, 2, "8x4 m"),
    (None, 0, "8x4 m"),  # 0 -> computed from ATTENDEES_PER_EXTRA_LED_SCREEN
)

# --- Hospitality ------------------------------------------------------------
WATER_BOTTLES_PER_ATTENDEE_DAY_INDOOR = 1.5
WATER_BOTTLES_PER_ATTENDEE_DAY_OUTDOOR = 3.0

# --- Sample unit rates (EGP): (min, max) ------------------------------------
AUDIO_PACKAGE_RATES = {
    "SMALL": (15_000.0, 25_000.0),
    "MEDIUM": (25_000.0, 35_000.0),
    "LARGE": (60_000.0, 90_000.0),
    "XLARGE": (120_000.0, 180_000.0),
}
RATE_WIRELESS_MIC = (400.0, 700.0)
RATE_LED_SCREEN = (8_000.0, 15_000.0)
RATE_STAGE_SQM = (350.0, 600.0)
RATE_LIGHTING_INDOOR = (6_000.0, 12_000.0)
RATE_LIGHTING_OUTDOOR = (15_000.0, 30_000.0)
RATE_GUARD_PER_DAY = (600.0, 900.0)
RATE_METAL_DETECTOR = (1_500.0, 3_000.0)
RATE_QR_SCANNER = (300.0, 500.0)
RATE_BADGE_PRINTER = (1_500.0, 2_500.0)
RATE_LANYARD = (3.0, 6.0)
RATE_COFFEE_SERVING = (12.0, 20.0)
RATE_WATER_BOTTLE = (4.0, 8.0)
RATE_MEAL = (80.0, 150.0)
RATE_PHOTOGRAPHER_PER_DAY = (1_500.0, 2_500.0)
RATE_VIDEO_CAMERA_PER_DAY = (3_000.0, 5_000.0)
RATE_STREAMING_PACKAGE = (15_000.0, 40_000.0)

OUTDOOR_VENUE_KEYWORDS = ("outdoor", "open air", "stadium", "خارجي", "مفتوح", "استاد", "ملعب")


@dataclass(frozen=True)
class EventProfile:
    key: str
    keywords: tuple[str, ...]
    stage: Priority
    lighting: Priority
    streaming: Priority
    meals: Priority
    coffee_breaks_per_day: int
    security_scale: float  # >1 means more guards per attendee


EVENT_PROFILES: tuple[EventProfile, ...] = (
    EventProfile("CONFERENCE", ("conference", "summit", "موتمر", "ندوه", "قمه", "forum"),
                 Priority.MANDATORY, Priority.RECOMMENDED, Priority.OPTIONAL,
                 Priority.OPTIONAL, 2, 1.0),
    EventProfile("CONCERT", ("concert", "festival", "حفل", "مهرجان"),
                 Priority.MANDATORY, Priority.MANDATORY, Priority.OPTIONAL,
                 Priority.OPTIONAL, 0, 1.5),
    EventProfile("EXHIBITION", ("exhibition", "expo", "fair", "معرض"),
                 Priority.OPTIONAL, Priority.RECOMMENDED, Priority.OPTIONAL,
                 Priority.OPTIONAL, 1, 1.0),
    EventProfile("WORKSHOP", ("workshop", "training", "bootcamp", "ورشه", "تدريب", "دوره"),
                 Priority.RECOMMENDED, Priority.OPTIONAL, Priority.OPTIONAL,
                 Priority.OPTIONAL, 2, 0.5),
    EventProfile("HACKATHON", ("hackathon", "هاكاثون"),
                 Priority.RECOMMENDED, Priority.OPTIONAL, Priority.RECOMMENDED,
                 Priority.RECOMMENDED, 3, 0.75),
)  # fmt: skip
DEFAULT_PROFILE = EventProfile(
    "GENERIC", (), Priority.RECOMMENDED, Priority.RECOMMENDED, Priority.OPTIONAL,
    Priority.OPTIONAL, 2, 1.0,
)  # fmt: skip
