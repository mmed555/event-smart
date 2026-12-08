"""Content-based score: TF-IDF cosine similarity between user interests and event text."""

from sklearn.feature_extraction.text import TfidfVectorizer
from sklearn.metrics.pairwise import cosine_similarity

from app.constants import REC_CATEGORY_MATCH_BONUS
from app.schemas.recommend import EventCandidate
from app.utils.arabic_preprocessor import normalize_arabic, tokenize


def _event_text(event: EventCandidate) -> str:
    return f"{event.title} {event.category} {event.description}"


def content_scores(events: list[EventCandidate], interests: list[str]) -> list[float]:
    """Return one 0..1 score per event (same order). Fitted once over all candidates."""
    if not events or not interests:
        return [0.0] * len(events)

    interest_keys = {normalize_arabic(interest) for interest in interests}
    similarities = [0.0] * len(events)

    try:
        vectorizer = TfidfVectorizer(tokenizer=tokenize, lowercase=False, token_pattern=None)
        matrix = vectorizer.fit_transform([" ".join(interests), *map(_event_text, events)])
        similarities = cosine_similarity(matrix[0:1], matrix[1:])[0].tolist()
    except ValueError:
        # Empty vocabulary (e.g. only stop-characters); rely on the category bonus alone.
        pass

    scores = []
    for event, similarity in zip(events, similarities, strict=True):
        bonus = (
            REC_CATEGORY_MATCH_BONUS if normalize_arabic(event.category) in interest_keys else 0.0
        )
        scores.append(min(1.0, float(similarity) + bonus))
    return scores
