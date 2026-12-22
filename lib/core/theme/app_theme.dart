import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../model/entities.dart';

class AppColors {
  static const bg = Color(0xFFF4F5F7);
  static const ink = Color(0xFF171A21);
  static const muted = Color(0xFF6B7280);
  static const line = Color(0xFFE6E8EE);
  static const primary = Color(0xFFE2185A);
  static const primaryDark = Color(0xFFB01048);
  static const soft = Color(0xFFFFE4EC);
  static const card = Colors.white;
  static const success = Color(0xFF16A34A);
  static const successSoft = Color(0xFFE8F8EE);
  static const warning = Color(0xFFD97706);
  static const warningSoft = Color(0xFFFFF4DE);
  static const info = Color(0xFF2563EB);
  static const infoSoft = Color(0xFFE8F1FF);
  static const violet = Color(0xFF7C3AED);
  static const violetSoft = Color(0xFFF3E8FF);
  static const danger = Color(0xFFE2185A);
  static const dangerSoft = Color(0xFFFFE8EE);
  static const forest = Color(0xFFE2185A);
}

class AppTheme {
  static ThemeData light() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: AppColors.bg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        primary: AppColors.primary,
        onPrimary: Colors.white,
        surface: Colors.white,
        error: AppColors.primaryDark,
      ),
      splashFactory: InkSparkle.splashFactory,
    );
    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: AppColors.ink,
        displayColor: AppColors.ink,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.bg,
        foregroundColor: AppColors.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleSpacing: 8,
        toolbarHeight: 64,
        titleTextStyle: TextStyle(
          color: AppColors.ink,
          fontSize: 22,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.6,
        ),
      ),
      tabBarTheme: const TabBarThemeData(
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: Colors.transparent,
        labelColor: AppColors.ink,
        unselectedLabelColor: AppColors.muted,
        indicatorColor: AppColors.primary,
        labelStyle: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
        unselectedLabelStyle: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      ),
      listTileTheme: const ListTileThemeData(
        tileColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(20)),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(999)),
          ),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: Colors.white,
        selectedColor: AppColors.primary,
        labelStyle: const TextStyle(fontWeight: FontWeight.w700),
        side: const BorderSide(color: AppColors.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      ),
      dividerTheme: const DividerThemeData(color: AppColors.line, thickness: 1),
      dialogTheme: const DialogThemeData(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(28)),
        ),
        titleTextStyle: TextStyle(
          color: AppColors.ink,
          fontSize: 20,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.4,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
        hintStyle: const TextStyle(color: Color(0xFF9AA1AE), fontWeight: FontWeight.w500),
        labelStyle: const TextStyle(
          color: AppColors.muted,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.primary),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(52),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.ink,
          backgroundColor: Colors.white,
          minimumSize: const Size.fromHeight(52),
          side: const BorderSide(color: AppColors.line),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
      ),
    );
  }
}

class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
  };
}

class StageStyle {
  static String label(DeviceStage stage) {
    switch (stage) {
      case DeviceStage.serviceEntry:
        return 'Service Entry';
      case DeviceStage.incoming:
        return 'Incoming';
      case DeviceStage.repair:
        return 'Repair';
      case DeviceStage.waitingSpare:
        return 'Waiting spare';
      case DeviceStage.qualityCheck:
        return 'Quality Check';
      case DeviceStage.readyRack:
        return 'Ready / Rack';
      case DeviceStage.collectBill:
        return 'Collect & Bill';
      case DeviceStage.completed:
        return 'Completed';
      case DeviceStage.cancelled:
        return 'Cancelled';
    }
  }

  static Color color(DeviceStage stage) {
    switch (stage) {
      case DeviceStage.serviceEntry:
        return const Color(0xFF475569);
      case DeviceStage.incoming:
        return AppColors.info;
      case DeviceStage.repair:
        return AppColors.primary;
      case DeviceStage.waitingSpare:
        return AppColors.warning;
      case DeviceStage.qualityCheck:
        return AppColors.violet;
      case DeviceStage.readyRack:
        return const Color(0xFF0F766E);
      case DeviceStage.collectBill:
        return const Color(0xFFB45309);
      case DeviceStage.completed:
        return AppColors.success;
      case DeviceStage.cancelled:
        return AppColors.muted;
    }
  }

  static Color background(DeviceStage stage) => color(stage).withValues(alpha: 0.12);

  static String entryLabel(EntryStatus status) {
    switch (status) {
      case EntryStatus.open:
        return 'Open';
      case EntryStatus.ready:
        return 'Ready';
      case EntryStatus.closed:
        return 'Closed';
      case EntryStatus.cancelled:
        return 'Cancelled';
    }
  }
}
