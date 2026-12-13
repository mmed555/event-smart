/// Category names shared with the team website.
///
/// Event categories: `EventCategory` in frontend/src/types/index.ts and
/// `MOCK_CATEGORIES` in frontend/src/mock/data.ts. Service categories: the
/// ones organizers see on the website (MarketplaceView, the RFQs and the AI
/// logistics planner in organizerData.ts). The admin taxonomy
/// (`INITIAL_ADMIN_CATEGORIES`) names them differently; see
/// docs/TEAM_CONTRACT_GAPS.md. The server's `GET /categories` is the real
/// list (phase1.md §4.3).
library;

import '../core/material.dart';

class Category {
  const Category(this.name, this.nameAr, {this.icon = Icons.groups_outlined, this.color = const Color(0xFF2563EB)});
  final String name;
  final String nameAr;

  /// The icon and color of the website's category tiles (`MOCK_CATEGORIES`).
  final IconData icon;
  final Color color;
}

const eventCategoryList = [
  Category('Technology', 'تكنولوجيا', icon: Icons.memory, color: Color(0xFF2563EB)),
  Category('Business & Entrepreneurship', 'ريادة الأعمال', icon: Icons.work_outline, color: Color(0xFF0F172A)),
  Category('Design & Creativity', 'تصميم وإبداع', icon: Icons.palette_outlined, color: Color(0xFFDB2777)),
  Category('Science & Research', 'علوم وبحث', icon: Icons.science_outlined, color: Color(0xFF0891B2)),
  Category('Music & Entertainment', 'موسيقى وترفيه', icon: Icons.music_note_outlined, color: Color(0xFF7C3AED)),
  Category('Health & Wellness', 'صحة ولياقة', icon: Icons.favorite_border, color: Color(0xFF10B981)),
  Category('Education & Training', 'تعليم وتدريب', icon: Icons.school_outlined, color: Color(0xFFEA580C)),
  Category('Networking & Community', 'تواصل مجتمعي', icon: Icons.groups_outlined, color: Color(0xFF4F46E5)),
];

const serviceCategoryList = [
  Category('Sound & Audio', 'الصوتيات والأنظمة الصوتية'),
  Category('Stage & Lighting', 'المسارح والإضاءة الاحترافية'),
  Category('Visual & LED Screens', 'الشاشات والعرض المرئي'),
  Category('Photography & Live Stream', 'التصوير والبث المباشر'),
  Category('Badges & Gate Registration', 'البطاقات ومكاتب التسجيل'),
  Category('Catering & Hospitality', 'الضيافة والبوفيه المفتوح'),
];

final eventCategories = [for (final c in eventCategoryList) c.name];
final serviceCategories = [for (final c in serviceCategoryList) c.name];

/// The category's name in [languageCode]; unknown names are shown as sent.
String categoryLabel(String name, String languageCode) {
  if (languageCode != 'ar') return name;
  for (final c in [...eventCategoryList, ...serviceCategoryList]) {
    if (c.name == name) return c.nameAr;
  }
  return name;
}

/// The cities the website offers in search and in vendor service areas.
const cities = ['Cairo', 'Giza', 'Alexandria'];

const _citiesAr = {'Cairo': 'القاهرة', 'Giza': 'الجيزة', 'Alexandria': 'الإسكندرية', 'Hurghada': 'الغردقة'};

/// The city's name in [languageCode]; unknown names are shown as sent.
String cityLabel(String name, String languageCode) => languageCode == 'ar' ? (_citiesAr[name] ?? name) : name;
