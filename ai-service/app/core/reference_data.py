"""Loads static reference dictionaries (categories, governorates) from app/data/*.json."""

import json
from dataclasses import dataclass
from functools import lru_cache
from pathlib import Path

from app.utils.arabic_preprocessor import normalize_arabic

DATA_DIR = Path(__file__).resolve().parent.parent / "data"


@dataclass(frozen=True)
class Category:
    slug: str
    name: str
    name_ar: str
    keywords: tuple[str, ...]


@dataclass(frozen=True)
class Governorate:
    name: str
    name_ar: str
    region: str
    keywords: tuple[str, ...]


def _read(filename: str) -> list[dict]:
    with (DATA_DIR / filename).open(encoding="utf-8") as handle:
        return json.load(handle)


def _normalized_keywords(entry: dict, *extra: str) -> tuple[str, ...]:
    values = [*entry["keywords"], *extra]
    return tuple(dict.fromkeys(normalize_arabic(value) for value in values if value))


@lru_cache
def load_categories() -> tuple[Category, ...]:
    return tuple(
        Category(
            slug=row["slug"],
            name=row["name"],
            name_ar=row["name_ar"],
            keywords=_normalized_keywords(row, row["name"], row["name_ar"]),
        )
        for row in _read("categories.json")
    )


@lru_cache
def load_governorates() -> tuple[Governorate, ...]:
    return tuple(
        Governorate(
            name=row["name"],
            name_ar=row["name_ar"],
            region=row["region"],
            keywords=_normalized_keywords(row, row["name"], row["name_ar"]),
        )
        for row in _read("governorates.json")
    )


def find_category(name: str | None) -> Category | None:
    """Look up a category by English name, Arabic name or slug (case-insensitive)."""
    if not name:
        return None
    needle = normalize_arabic(name)
    for category in load_categories():
        if needle in (
            normalize_arabic(category.name),
            normalize_arabic(category.name_ar),
            category.slug,
        ):
            return category
    return None


def find_governorate(name: str | None) -> Governorate | None:
    """Look up a governorate by English or Arabic name (case-insensitive)."""
    if not name:
        return None
    needle = normalize_arabic(name)
    for governorate in load_governorates():
        if needle in (normalize_arabic(governorate.name), normalize_arabic(governorate.name_ar)):
            return governorate
    return None


def region_of(city: str | None) -> str | None:
    governorate = find_governorate(city)
    return governorate.region if governorate else None
