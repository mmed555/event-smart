from app.utils.arabic_preprocessor import normalize_arabic, preprocess_text, tokenize


def test_removes_diacritics_tatweel_and_unifies_letters():
    assert normalize_arabic("القَاهـرة") == "القاهره"
    assert normalize_arabic("إسكندرية أمل آية") == "اسكندريه امل ايه"
    assert normalize_arabic("مصطفى") == "مصطفي"


def test_converts_arabic_indic_digits_and_keeps_latin_case_lowered():
    assert normalize_arabic("٥٠٠ جنيه") == "500 جنيه"
    assert normalize_arabic("Technology 2026") == "technology 2026"


def test_collapses_whitespace_and_strips_punctuation():
    assert normalize_arabic("  مؤتمر ،   تقني؟ ") == "موتمر تقني"


def test_colloquial_terms_are_normalized():
    assert preprocess_text("عايز إيفنت") == "اريد فعاليه"
    assert preprocess_text("محتاج كونفرانس") == "اريد موتمر"


def test_tokenize_returns_words():
    assert tokenize("AI Summit, القاهرة!") == ["ai", "summit", "القاهره"]
