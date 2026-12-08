"""Interaction affinity from the user's booking history (category frequency)."""

from collections import Counter

from app.utils.arabic_preprocessor import normalize_arabic


def history_affinity(categories: list[str]) -> dict[str, float]:
    """Map normalized category -> 0..1 affinity (most-attended category = 1.0)."""
    counts = Counter(normalize_arabic(category) for category in categories if category)
    if not counts:
        return {}
    peak = max(counts.values())
    return {category: count / peak for category, count in counts.items()}
