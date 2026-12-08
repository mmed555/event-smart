"""Six-factor weighted vendor matching. Advisory only: the backend validates availability/KYC."""

from app.constants import (
    MATCH_REASON_RATING_THRESHOLD,
    MATCH_WEIGHT_AVAILABILITY,
    MATCH_WEIGHT_BUDGET,
    MATCH_WEIGHT_EXPERIENCE,
    MATCH_WEIGHT_LOCATION,
    MATCH_WEIGHT_RATING,
    MATCH_WEIGHT_SERVICE,
)
from app.core.matching import criteria_eval as criteria
from app.core.matching.bayesian_rating import bayesian_rating
from app.core.messages import translate
from app.schemas.matching import (
    FactorScores,
    VendorCandidate,
    VendorMatchItem,
    VendorMatchRequest,
)


def _score_vendor(vendor: VendorCandidate, request: VendorMatchRequest) -> FactorScores:
    return FactorScores(
        service_match=criteria.service_match(request.required_services, vendor.service_keys),
        availability=criteria.availability(vendor.has_conflicting_bookings),
        rating_score=bayesian_rating(vendor.avg_rating, vendor.total_reviews),
        location_proximity=criteria.location_proximity(vendor.city, request.event_city),
        experience=criteria.experience(vendor.completed_orders),
        budget_alignment=criteria.budget_alignment(vendor.estimated_base_rate, request.max_budget),
    ).rounded()


def _weighted_total(factors: FactorScores) -> float:
    return (
        MATCH_WEIGHT_SERVICE * factors.service_match
        + MATCH_WEIGHT_AVAILABILITY * factors.availability
        + MATCH_WEIGHT_RATING * factors.rating_score
        + MATCH_WEIGHT_LOCATION * factors.location_proximity
        + MATCH_WEIGHT_EXPERIENCE * factors.experience
        + MATCH_WEIGHT_BUDGET * factors.budget_alignment
    )


def _reasons(
    vendor: VendorCandidate, request: VendorMatchRequest, factors: FactorScores
) -> list[str]:
    locale = request.locale
    required = len({s for s in request.required_services if s})
    matched = criteria.matched_services(request.required_services, vendor.service_keys)
    reasons = [translate("match_services", locale, matched=matched, required=required)]
    reasons.append(
        translate("match_available" if factors.availability else "match_conflict", locale)
    )
    if vendor.avg_rating >= MATCH_REASON_RATING_THRESHOLD and vendor.total_reviews > 0:
        reasons.append(
            translate(
                "match_rating",
                locale,
                rating=f"{vendor.avg_rating:g}",
                reviews=vendor.total_reviews,
            )
        )
    if factors.location_proximity == 1.0:
        reasons.append(translate("match_same_city", locale, city=request.event_city))
    elif factors.location_proximity > 0:
        reasons.append(translate("match_same_region", locale))
    if vendor.completed_orders > 0:
        reasons.append(translate("match_experience", locale, orders=vendor.completed_orders))
    if request.max_budget > 0 and vendor.estimated_base_rate is not None:
        reasons.append(
            translate(
                "match_budget_ok" if factors.budget_alignment == 1.0 else "match_budget_over",
                locale,
            )
        )
    return reasons


def match_vendors(request: VendorMatchRequest) -> list[VendorMatchItem]:
    """Rank KYC-verified vendors offering at least one required service (best first)."""
    scored: list[tuple[float, VendorCandidate, FactorScores]] = []
    for vendor in request.candidate_vendors:
        if not vendor.verified_kyc:
            continue
        factors = _score_vendor(vendor, request)
        if factors.service_match == 0:
            continue
        scored.append((round(_weighted_total(factors), 4), vendor, factors))

    scored.sort(key=lambda row: (-row[0], -row[1].avg_rating, row[1].id))

    return [
        VendorMatchItem(
            vendor_id=vendor.id,
            company_name=vendor.company_name,
            match_score=score,
            match_percentage=round(score * 100),
            rank=rank,
            factor_scores=factors,
            reasons=_reasons(vendor, request, factors),
        )
        for rank, (score, vendor, factors) in enumerate(scored, start=1)
    ]
