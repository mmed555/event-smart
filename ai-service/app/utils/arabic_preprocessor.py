"""Arabic text normalization helpers (diacritics, letter variants, digits, colloquial terms)."""

import re

_DIACRITICS = re.compile(r"[\u064B-\u065F\u0670]")
_TATWEEL = "\u0640"
_PUNCTUATION = re.compile(r"[\u060C\u061B\u061F!\"'()\[\]{}]")
_WHITESPACE = re.compile(r"\s+")
_WORD_SPLIT = re.compile(r"[^\w]+", re.UNICODE)

_LETTER_MAP = str.maketrans(
    {
        "\u0623": "\u0627",  # أ -> ا
        "\u0625": "\u0627",  # إ -> ا
        "\u0622": "\u0627",  # آ -> ا
        "\u0671": "\u0627",  # ٱ -> ا
        "\u0649": "\u064a",  # ى -> ي
        "\u0629": "\u0647",  # ة -> ه
        "\u0624": "\u0648",  # ؤ -> و
        "\u0626": "\u064a",  # ئ -> ي
    }
)

# Arabic-Indic and Extended Arabic-Indic digits -> ASCII digits
_DIGIT_MAP = str.maketrans(
    "\u0660\u0661\u0662\u0663\u0664\u0665\u0666\u0667\u0668\u0669"
    "\u06f0\u06f1\u06f2\u06f3\u06f4\u06f5\u06f6\u06f7\u06f8\u06f9",
    "0123456789" * 2,
)

# Egyptian colloquial words (already in normalized spelling) -> neutral Modern Standard forms
_COLLOQUIAL_TERMS = {
    "عايز": "اريد",
    "عاوز": "اريد",
    "عايزه": "اريد",
    "عاوزه": "اريد",
    "عايزين": "اريد",
    "محتاج": "اريد",
    "نفسي": "اريد",
    "ايفنت": "فعاليه",
    "ايفنتات": "فعاليات",
    "كونفرانس": "موتمر",
    "فين": "اين",
    "امتي": "متي",
}


def normalize_arabic(text: str) -> str:
    """Lowercase, strip diacritics/tatweel/punctuation, unify letter variants and digits."""
    text = text.lower()
    text = _DIACRITICS.sub("", text)
    text = text.replace(_TATWEEL, "")
    text = text.translate(_LETTER_MAP).translate(_DIGIT_MAP)
    text = _PUNCTUATION.sub(" ", text)
    return _WHITESPACE.sub(" ", text).strip()


def normalize_colloquial(text: str) -> str:
    """Map selected Egyptian colloquial words to neutral forms (expects normalized text)."""
    return " ".join(_COLLOQUIAL_TERMS.get(word, word) for word in text.split())


def preprocess_text(text: str) -> str:
    """Full pipeline used by the NLP and recommendation engines."""
    return normalize_colloquial(normalize_arabic(text))


def tokenize(text: str) -> list[str]:
    """Normalize and split into word tokens (used for TF-IDF)."""
    return [token for token in _WORD_SPLIT.split(preprocess_text(text)) if token]
