import 'material.dart';

/// The website's taxonomy icons (lucide names in `AdminCategoryItem.iconName`)
/// as Material icons, and the `#RRGGBB` color the Super Admin picked.
const categoryIcons = <String, IconData>{
  'Cpu': Icons.memory,
  'Briefcase': Icons.work_outline,
  'Music': Icons.music_note_outlined,
  'Palette': Icons.palette_outlined,
  'GraduationCap': Icons.school_outlined,
  'Heart': Icons.favorite_border,
  'Volume2': Icons.volume_up_outlined,
  'Sun': Icons.wb_sunny_outlined,
  'Monitor': Icons.desktop_windows_outlined,
  'Layers': Icons.layers_outlined,
  'ShieldCheck': Icons.verified_user_outlined,
  'Coffee': Icons.coffee_outlined,
  'Tag': Icons.sell_outlined,
};

IconData categoryIcon(String name) => categoryIcons[name] ?? Icons.sell_outlined;

/// The swatches the "Add category" sheet offers (the website's taxonomy colors).
const categoryColors = ['#2563EB', '#0F172A', '#7C3AED', '#DB2777', '#EA580C', '#059669', '#D97706', '#4F46E5', '#0D9488', '#DC2626', '#9333EA'];

/// `#RRGGBB` -> a color; anything unreadable falls back to the brand blue.
Color parseHexColor(String hex) {
  final h = hex.replaceFirst('#', '');
  final v = h.length == 6 ? int.tryParse('FF$h', radix: 16) : null;
  return Color(v ?? 4281545523); // 0xFF2563EB
}
