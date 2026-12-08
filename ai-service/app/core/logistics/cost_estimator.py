"""Indicative cost ranges and totals."""

from app.schemas.logistics import CostRange, ResourceItem

Rate = tuple[float, float]


def price_range(quantity: int, rate: Rate, *, days: int = 1, per_day: bool = False) -> CostRange:
    multiplier = quantity * (days if per_day else 1)
    return CostRange(min=round(rate[0] * multiplier, 2), max=round(rate[1] * multiplier, 2))


def total_range(items: list[ResourceItem]) -> CostRange:
    return CostRange(
        min=round(sum(item.estimated_cost_range.min for item in items), 2),
        max=round(sum(item.estimated_cost_range.max for item in items), 2),
    )


def midpoint(cost: CostRange) -> float:
    return round((cost.min + cost.max) / 2, 2)
