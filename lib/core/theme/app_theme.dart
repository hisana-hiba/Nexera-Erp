import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../model/entities.dart';

/// Palette: Nexera burgundy, from deep wine to blush, on a warm white.
/// Orange-red is reserved for errors, overdue work and destructive actions.
class AppColors {
  static const bg = Color(0xFFFBF6F7);
  static const fill = Color(0xFFF7EEF0);
  static const field = Color(0xFFF6ECEF);
  static const card = Colors.white;

  static const ink = Color(0xFF2B0A13);
  static const inkSoft = Color(0xFF5A3440);
  static const muted = Color(0xFF765761);
  static const hint = Color(0xFF85656F);
  static const line = Color(0xFFF0E1E5);
  static const lineStrong = Color(0xFFD8BDC5);

  static const primary = Color(0xFF8E2B44);
  static const primaryDark = Color(0xFF6D1D32);
  static const primaryLine = Color(0xFFE3B4C0);
  static const primaryDisabled = Color(0xFFC79FAA);
  static const soft = Color(0xFFFBE7EB);
  static const deep = Color(0xFF4B0F1E);
  static const header = Color(0xFF6D1D32);
  static const sage = Color(0xFFE07A94);
  static const accent = Color(0xFFF7D6DC);

  static const success = Color(0xFF2B7A4B);
  static const successSoft = Color(0xFFE0F2E3);
  static const warning = Color(0xFF8C5808);
  static const warningSoft = Color(0xFFF9ECD0);
  static const info = Color(0xFF2A6679);
  static const infoSoft = Color(0xFFE0EEEF);
  static const violet = Color(0xFF675489);
  static const violetSoft = Color(0xFFEEE9F3);
  static const danger = Color(0xFFC2321A);
  static const dangerSoft = Color(0xFFFDE8E1);
  static const rose = Color(0xFFB23C59);
  static const blush = Color(0xFFCC5671);

  /// Red of the Nexera logo. Use it for the logo only.
  static const brand = Color(0xFFF01410);
  static const forest = primary;
}

/// Shared corner radii.
class AppRadius {
  static const control = 16.0;
  static const button = 17.0;
  static const card = 24.0;
  static const sheet = 32.0;
}

/// Soft, low shadows tinted with the ink colour.
class AppShadows {
  static const card = [
    BoxShadow(color: Color(0x0F4B0F1E), blurRadius: 16, offset: Offset(0, 4)),
  ];
  static const raised = [
    BoxShadow(color: Color(0x244B0F1E), blurRadius: 28, offset: Offset(0, 12)),
  ];
}

class AppTheme {
  static const fontFamily = 'Figtree';

  /// Face used for page titles and headings.
  static const displayFont = 'Figtree';

  /// Keeps digits level, so codes such as SVC-1042 read evenly.
  static const lining = [FontFeature.liningFigures()];

  /// Shape shared by every text button in the app.
  static const buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(AppRadius.button)),
  );

  /// Soft rose light across the top of filled buttons.
  static Widget _sheen(
    BuildContext context,
    Set<WidgetState> states,
    Widget? child,
  ) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(AppRadius.button),
      gradient: states.contains(WidgetState.disabled)
          ? null
          : const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0x99CC5671), Color(0x00CC5671)],
            ),
    ),
    child: child,
  );

  static OutlineInputBorder _field(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.control),
        borderSide: BorderSide(color: color, width: width),
      );

  static ThemeData light() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: AppColors.bg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        primary: AppColors.primary,
        onPrimary: Colors.white,
        secondary: AppColors.accent,
        onSecondary: AppColors.deep,
        surface: Colors.white,
        onSurface: AppColors.ink,
        error: AppColors.danger,
      ),
      splashFactory: InkSparkle.splashFactory,
    );
    const buttonText = TextStyle(
      fontFamily: fontFamily,
      fontSize: 16,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.1,
    );
    return base.copyWith(
      iconTheme: const IconThemeData(color: AppColors.ink),
      textTheme: base.textTheme.apply(
        bodyColor: AppColors.ink,
        displayColor: AppColors.ink,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.header,
        foregroundColor: Colors.white,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleSpacing: 8,
        toolbarHeight: 76,
        titleTextStyle: TextStyle(
          fontFamily: displayFont,
          fontFeatures: lining,
          color: Colors.white,
          fontSize: 22,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.4,
        ),
      ),
      tabBarTheme: const TabBarThemeData(
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: Colors.transparent,
        labelColor: AppColors.ink,
        unselectedLabelColor: AppColors.muted,
        indicatorColor: AppColors.primary,
        labelStyle: TextStyle(
          fontFamily: fontFamily,
          fontWeight: FontWeight.w600,
          fontSize: 14,
        ),
        unselectedLabelStyle: TextStyle(
          fontFamily: fontFamily,
          fontWeight: FontWeight.w500,
          fontSize: 14,
        ),
      ),
      listTileTheme: const ListTileThemeData(
        tileColor: Colors.white,
        iconColor: AppColors.inkSoft,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(AppRadius.control)),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.accent,
        foregroundColor: AppColors.deep,
        elevation: 0,
        shape: StadiumBorder(),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: Colors.white,
        selectedColor: AppColors.primary,
        labelStyle: const TextStyle(
          fontFamily: fontFamily,
          color: AppColors.ink,
          fontWeight: FontWeight.w600,
        ),
        side: const BorderSide(color: AppColors.line),
        shape: const StadiumBorder(),
      ),
      dividerTheme: const DividerThemeData(color: AppColors.line, thickness: 1),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.primary,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: const WidgetStatePropertyAll(Colors.white),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.primary
              : AppColors.lineStrong,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.deep,
        contentTextStyle: const TextStyle(
          fontFamily: fontFamily,
          color: Colors.white,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.sheet),
          ),
        ),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(AppRadius.sheet)),
        ),
        titleTextStyle: TextStyle(
          fontFamily: displayFont,
          fontFeatures: lining,
          color: AppColors.ink,
          fontSize: 22,
          fontWeight: FontWeight.w600,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.field,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 17,
        ),
        hintStyle: const TextStyle(
          fontFamily: fontFamily,
          color: AppColors.hint,
          fontWeight: FontWeight.w400,
        ),
        labelStyle: const TextStyle(
          fontFamily: fontFamily,
          color: AppColors.muted,
          fontWeight: FontWeight.w500,
        ),
        prefixIconColor: AppColors.muted,
        suffixIconColor: AppColors.muted,
        border: _field(Colors.transparent),
        enabledBorder: _field(Colors.transparent),
        focusedBorder: _field(AppColors.primary, 1.6),
        errorBorder: _field(AppColors.danger),
        focusedErrorBorder: _field(AppColors.danger, 1.6),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primary,
          textStyle: buttonText.copyWith(fontSize: 14),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.deep,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppColors.primaryDisabled,
          disabledForegroundColor: Colors.white,
          minimumSize: const Size.fromHeight(54),
          elevation: 0,
          shape: buttonShape,
          textStyle: buttonText,
          backgroundBuilder: _sheen,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.ink,
          backgroundColor: Colors.white,
          minimumSize: const Size.fromHeight(54),
          side: const BorderSide(color: AppColors.lineStrong),
          shape: buttonShape,
          textStyle: buttonText,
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
        return AppColors.inkSoft;
      case DeviceStage.incoming:
        return AppColors.info;
      case DeviceStage.repair:
        return AppColors.primary;
      case DeviceStage.waitingSpare:
        return AppColors.warning;
      case DeviceStage.qualityCheck:
        return AppColors.violet;
      case DeviceStage.readyRack:
        return const Color(0xFF17727A);
      case DeviceStage.collectBill:
        return const Color(0xFF8A4B14);
      case DeviceStage.completed:
        return AppColors.success;
      case DeviceStage.cancelled:
        return AppColors.muted;
    }
  }

  static Color background(DeviceStage stage) =>
      color(stage).withValues(alpha: 0.12);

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
