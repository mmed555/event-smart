from datetime import timedelta

from app.core.recommendation.hybrid_scorer import recommend_events
from app.core.recommendation.popularity import min_max, urgency_score
from app.schemas.recommend import EventCandidate, HybridRecRequest


def _event(now, event_id, category, city, days, **kwargs):
    defaults = {
        "title": f"{category} Event {event_id}",
        "description": f"All about {category.lower()}",
        "price": 100,
        "avg_rating": 4.0,
        "views_count": 100,
        "bookings_count": 10,
    }
    defaults.update(kwargs)
    return EventCandidate(
        id=event_id, category=category, city=city, start_date=now + timedelta(days=days), **defaults
    )


def _request(events, **kwargs):
    params = {
        "user_id": 1,
        "user_interests": ["Technology"],
        "user_city": "Cairo",
        "booking_history_categories": ["Technology"],
        "candidate_events": events,
    }
    params.update(kwargs)
    return HybridRecRequest(**params)


def test_matching_event_ranks_first_with_reasons(now):
    events = [
        _event(now, 1, "Music", "Alexandria", 30, avg_rating=3.5, views_count=50),
        _event(now, 2, "Technology", "Cairo", 3, avg_rating=4.8, views_count=900),
    ]
    result = recommend_events(_request(events, locale="en"), now)
    assert [item.event_id for item in result] == [2, 1]
    assert result[0].score > result[1].score
    assert result[0].score_percentage == round(result[0].score * 100)
    assert "Matches your interests" in result[0].reasons
    assert "Takes place in your city (Cairo)" in result[0].reasons


def test_reasons_are_localized_to_arabic(now):
    result = recommend_events(_request([_event(now, 1, "Technology", "Cairo", 2)]), now)
    assert "مطابق لاهتماماتك" in result[0].reasons


def test_limit_and_empty_candidates(now):
    events = [_event(now, i, "Technology", "Cairo", i) for i in range(1, 6)]
    assert len(recommend_events(_request(events, limit=2), now)) == 2
    assert recommend_events(_request([]), now) == []


def test_no_interests_still_returns_ranked_results(now):
    events = [_event(now, 1, "Music", "Cairo", 5)]
    result = recommend_events(
        _request(events, user_interests=[], booking_history_categories=[]), now
    )
    assert len(result) == 1
    assert 0 <= result[0].score <= 1


def test_scores_are_bounded_and_ties_are_deterministic(now):
    events = [_event(now, 2, "Technology", "Cairo", 5), _event(now, 1, "Technology", "Cairo", 5)]
    result = recommend_events(_request(events), now)
    assert all(0 <= item.score <= 1 for item in result)
    assert [item.event_id for item in result] == [1, 2]


def test_urgency_and_min_max_helpers():
    assert urgency_score(-1) == 0
    assert urgency_score(20) == 0
    assert urgency_score(0) == 1
    assert urgency_score(3) > urgency_score(10)
    assert min_max([5, 5]) == [0.0, 0.0]
    assert min_max([0, 5, 10]) == [0.0, 0.5, 1.0]
