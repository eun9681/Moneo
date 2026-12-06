import 'package:flutter/material.dart';

class MoneoColors {
  MoneoColors._();

  static const primary = Color(0xFF880034);
  static const wine = Color(0xFF290111);
  static const background = Color(0xFFE9EFF5);
  static const sky = Color(0xFF7DB6DA); 
  static const navy = Color(0xFF152434); 
  static const surface = Colors.white;

  static const t70 = Color(0xB3152434); 
  static const t50 = Color(0x80152434);
  static const t30 = Color(0x4D152434);
  static const t25 = Color(0x40152434); 
  static const t10 = Color(0x1A152434);
  static const income = Color(0xFF3D7FA8);
  static const skyLight = Color(0xFF9FD0EE); 
  static const white75 = Color(0xBFFFFFFF);
}

class MoneoRadius {
  MoneoRadius._();

  static const card = 16.0;
  static const button = 12.0;
  static const input = 10.0;
}

// 텍스트 스타일
class MoneoText {
  MoneoText._();

  static const appBar = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    color: MoneoColors.wine,
  );
  static const t20 = TextStyle(fontSize: 20, fontWeight: FontWeight.w700);
  static const a28 = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w700,
    height: 36 / 28,
  );
  static const b16b = TextStyle(fontSize: 16, fontWeight: FontWeight.w700);
  static const b16 = TextStyle(fontSize: 16);
  static const b14b = TextStyle(fontSize: 14, fontWeight: FontWeight.w700);
  static const b14 = TextStyle(fontSize: 14, height: 20 / 14);
  static const c13 = TextStyle(fontSize: 13, height: 18 / 13);
  static const c12 = TextStyle(fontSize: 12, height: 16 / 12);
  static const c12b = TextStyle(fontSize: 12, fontWeight: FontWeight.w700);
}

ThemeData appTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: MoneoColors.primary,
    primary: MoneoColors.primary,
    secondary: MoneoColors.sky,
    surface: MoneoColors.surface,
    error: MoneoColors.primary,
  );
  return ThemeData(
    useMaterial3: true,
    fontFamily: 'Pretendard',
    colorScheme: scheme,
    scaffoldBackgroundColor: MoneoColors.background,
    textTheme: Typography.blackMountainView.apply(
      fontFamily: 'Pretendard',
      bodyColor: MoneoColors.navy,
      displayColor: MoneoColors.navy,
    ),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: MoneoColors.primary,
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: MoneoColors.navy,
      behavior: SnackBarBehavior.floating,
    ),
  );
}

// 카테고리에 붙인 이름으로 화면에 표시할 아이콘
IconData tagIcon(String? name) => switch (name) {
  'food' => Icons.restaurant_outlined,
  'cafe' => Icons.local_cafe_outlined,
  'bag' => Icons.shopping_bag_outlined,
  'bus' => Icons.directions_bus_outlined,
  'film' => Icons.movie_outlined,
  'home' => Icons.home_outlined,
  'cart' => Icons.shopping_cart_outlined,
  'health' => Icons.local_hospital_outlined,
  'book' => Icons.menu_book_outlined,
  'gift' => Icons.card_giftcard_outlined,
  'salary' => Icons.payments_outlined,
  'allowance' => Icons.account_balance_wallet_outlined,
  'side' => Icons.work_outline,
  'interest' => Icons.account_balance_outlined,
  _ => Icons.more_horiz,
};

// 고정지출 아이콘과 원 색
({IconData icon, Color background, Color color}) fixedStyle(String name) {
  bool has(List<String> words) => words.any(name.contains);
  if (has(['휴대폰', '통신', '인터넷', '전화'])) {
    return (
      icon: Icons.smartphone_outlined,
      background: const Color(0x1F152434),
      color: MoneoColors.navy,
    );
  }
  if (has(['넷플릭스', '티빙', '왓챠', '디즈니', '유튜브', 'TV', '영상'])) {
    return (
      icon: Icons.tv_outlined,
      background: const Color(0x1F880034),
      color: MoneoColors.primary,
    );
  }
  if (has(['음악', '멜론', '스포티파이', '지니', '벅스'])) {
    return (
      icon: Icons.music_note_outlined,
      background: const Color(0x1F290111),
      color: MoneoColors.wine,
    );
  }
  if (has(['클라우드', '저장공간', '드라이브', 'iCloud'])) {
    return (
      icon: Icons.cloud_outlined,
      background: const Color(0x597DB6DA),
      color: MoneoColors.navy,
    );
  }
  return (
    icon: Icons.repeat,
    background: const Color(0x597DB6DA),
    color: MoneoColors.navy,
  );
}

Color hexColor(String? hex) {
  if (hex == null || !RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(hex)) {
    return MoneoColors.navy;
  }
  return Color(int.parse('FF${hex.substring(1)}', radix: 16));
}

// 카테고리 원형 아이콘 색
({Color background, Color foreground}) tagColors(String? hex) {
  final c = hexColor(hex);
  if (c == MoneoColors.sky) {
    return (
      background: MoneoColors.sky.withValues(alpha: .35),
      foreground: MoneoColors.navy,
    );
  }
  return (background: c.withValues(alpha: .12), foreground: c);
}
