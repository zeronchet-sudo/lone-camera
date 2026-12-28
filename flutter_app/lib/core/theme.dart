import 'package:flutter/material.dart';

/// lone 极简暗黑摄影视觉主题
/// 主色：深黑 (#0A0A0A) / 暗炭 (#141414)
/// 辅助色：米白 (#F2EFE9) / 暖灰 (#8C8881)
/// 风格：克制、无渐变、低圆角、发丝线分隔
class AppTheme {
  AppTheme._();

  // 基础色板
  static const Color primaryColor = Color(0xFFF2EFE9); // 米白主色
  static const Color backgroundColor = Color(0xFF0A0A0A); // 深黑背景
  static const Color surfaceColor = Color(0xFF141414); // 暗炭层级
  static const Color warmGray = Color(0xFF8C8881); // 暖灰辅助文字/图标
  static const Color hairlineColor = Color(0xFF2A2926); // 极细分隔线
  static const Color accentColor = Color(0xFFD9B99B); // 克制暖沙点缀
  static const Color alertColor = Color(0xFFB85D43); // 暗橙红（日期戳/警示）

  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: backgroundColor,
      dividerColor: hairlineColor,
      splashColor: Colors.transparent,
      highlightColor: const Color(0x14F2EFE9),
      colorScheme: const ColorScheme.dark(
        primary: primaryColor,
        onPrimary: backgroundColor,
        surface: surfaceColor,
        onSurface: primaryColor,
        secondary: warmGray,
        onSecondary: backgroundColor,
        outline: hairlineColor,
        error: alertColor,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: backgroundColor,
        foregroundColor: primaryColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: primaryColor,
          fontSize: 16,
          fontWeight: FontWeight.w500,
          letterSpacing: 1.2,
        ),
        iconTheme: IconThemeData(color: primaryColor, size: 20),
      ),
      textTheme: const TextTheme(
        headlineMedium: TextStyle(
          color: primaryColor,
          fontSize: 22,
          fontWeight: FontWeight.w400,
          letterSpacing: 2.0,
        ),
        titleMedium: TextStyle(
          color: primaryColor,
          fontSize: 15,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.4,
        ),
        bodyMedium: TextStyle(
          color: primaryColor,
          fontSize: 14,
          height: 1.45,
        ),
        bodySmall: TextStyle(
          color: warmGray,
          fontSize: 12,
          height: 1.4,
        ),
        labelSmall: TextStyle(
          color: warmGray,
          fontSize: 10,
          letterSpacing: 1.1,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryColor,
          foregroundColor: backgroundColor,
          elevation: 0,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(2)),
          ),
          textStyle: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.2,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primaryColor,
          side: const BorderSide(color: hairlineColor, width: 1),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(2)),
          ),
          textStyle: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.8,
          ),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: hairlineColor,
        thickness: 0.6,
        space: 0.6,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surfaceColor,
        modalBackgroundColor: surfaceColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(4)),
        ),
      ),
    );
  }
}
