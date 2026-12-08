"""Bayesian average so a single 5-star review cannot outrank a long, strong track record."""

from app.constants import MATCH_BAYESIAN_MIN_REVIEWS, MATCH_BAYESIAN_PRIOR_MEAN, MATCH_MAX_RATING


def bayesian_rating(
    rating: float,
    review_count: int,
    prior_mean: float = MATCH_BAYESIAN_PRIOR_MEAN,
    min_reviews: int = MATCH_BAYESIAN_MIN_REVIEWS,
) -> float:
    """Return the weighted rating normalized to 0..1."""
    weighted = (review_count * rating + min_reviews * prior_mean) / (review_count + min_reviews)
    return weighted / MATCH_MAX_RATING
