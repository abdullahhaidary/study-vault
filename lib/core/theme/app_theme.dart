import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_colors.dart';
import 'app_spacing.dart';

/// Material 3 theme for Study Vault — calm study workspace.
class AppTheme {
  AppTheme._();

  static ThemeData forDesktop(ThemeData theme) => theme.copyWith(
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.linux: _DesktopPageTransition(),
        TargetPlatform.macOS: _DesktopPageTransition(),
        TargetPlatform.windows: _DesktopPageTransition(),
      },
    ),
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    hoverColor: theme.colorScheme.onSurface.withValues(alpha: 0.05),
  );

  /// Day / light study workspace.
  static ThemeData get light {
    const primary = AppColors.forest;

    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: primary,
          brightness: Brightness.light,
          primary: primary,
          onPrimary: AppColors.ivory,
          primaryContainer: AppColors.forestSoft,
          onPrimaryContainer: AppColors.ink,
          secondary: AppColors.forestDark,
          // Darker than the brand gold so white text on it stays readable.
          tertiary: const Color(0xFF96690A),
          onTertiary: Colors.white,
          surface: AppColors.surface,
          onSurface: AppColors.ink,
          onSurfaceVariant: AppColors.onSurfaceMuted,
          outline: const Color(0xFF877F70),
          outlineVariant: AppColors.outlineSubtle,
          error: const Color(0xFFB3261E),
        ).copyWith(
          surfaceContainerLowest: AppColors.surface,
          surfaceContainerLow: AppColors.scaffold,
          surfaceContainer: AppColors.surfaceMuted,
          surfaceContainerHigh: const Color(0xFFEAE1D1),
          surfaceContainerHighest: const Color(0xFFE3D8C6),
          tertiaryContainer: AppColors.goldSoft,
          onTertiaryContainer: const Color(0xFF5A4100),
        );

    return _build(
      colorScheme: colorScheme,
      scaffoldBackground: AppColors.scaffold,
      primary: primary,
      systemOverlayStyle: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: AppColors.surface,
        systemNavigationBarIconBrightness: Brightness.dark,
        systemNavigationBarDividerColor: Colors.transparent,
      ),
    );
  }

  /// Night / dark study workspace.
  static ThemeData get dark {
    const primary = AppColors.forestLight;
    const gold = AppColors.gold;

    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.forest,
          brightness: Brightness.dark,
          primary: primary,
          onPrimary: AppColors.forestDark,
          primaryContainer: AppColors.forestSoftDark,
          onPrimaryContainer: const Color(0xFFDAEBD5),
          secondary: const Color(0xFFC1CBA7),
          tertiary: gold,
          onTertiary: const Color(0xFF1A1408),
          surface: AppColors.surfaceDark,
          onSurface: const Color(0xFFFFF4E0),
          onSurfaceVariant: AppColors.onSurfaceMutedDark,
          outline: const Color(0xFF8A9789),
          outlineVariant: AppColors.outlineSubtleDark,
          error: const Color(0xFFFFB4AB),
        ).copyWith(
          surfaceContainerLowest: AppColors.scaffoldDark,
          surfaceContainerLow: AppColors.surfaceDark,
          surfaceContainer: AppColors.surfaceMutedDark,
          surfaceContainerHigh: const Color(0xFF303F32),
          surfaceContainerHighest: const Color(0xFF3A493C),
          tertiaryContainer: AppColors.goldSoftDark,
          onTertiaryContainer: const Color(0xFFF1D488),
        );

    return _build(
      colorScheme: colorScheme,
      scaffoldBackground: AppColors.scaffoldDark,
      primary: primary,
      systemOverlayStyle: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: AppColors.surfaceDark,
        systemNavigationBarIconBrightness: Brightness.light,
        systemNavigationBarDividerColor: Colors.transparent,
      ),
    );
  }

  static ThemeData _build({
    required ColorScheme colorScheme,
    required Color scaffoldBackground,
    required Color primary,
    required SystemUiOverlayStyle systemOverlayStyle,
  }) {
    final textTheme = _textTheme(
      colorScheme.brightness == Brightness.dark
          ? ThemeData.dark().textTheme
          : ThemeData.light().textTheme,
    );
    final shape = RoundedRectangleBorder(borderRadius: AppRadii.mdAll);
    final subtleBorder = BorderSide(color: colorScheme.outlineVariant);
    final surface = colorScheme.surface;

    return ThemeData(
      useMaterial3: true,
      brightness: colorScheme.brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBackground,
      textTheme: textTheme,
      // Use platform fonts for body text and Persian/Arabic fallback.
      fontFamilyFallback: const [
        'Noto Sans Arabic',
        'Noto Naskh Arabic',
        'Noto Sans',
        'DejaVu Sans',
        'FreeSans',
        'Segoe UI',
        'Roboto',
      ],
      visualDensity: AppSpacing.isDesktopPlatform
          ? VisualDensity.compact
          : VisualDensity.standard,
      materialTapTargetSize: AppSpacing.isDesktopPlatform
          ? MaterialTapTargetSize.shrinkWrap
          : MaterialTapTargetSize.padded,
      dividerTheme: DividerThemeData(
        color: colorScheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: scaffoldBackground,
        foregroundColor: colorScheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        shadowColor: colorScheme.shadow.withValues(alpha: 0.06),
        // The base text theme has no sizes yet, so titles fell back to 14.
        titleTextStyle: textTheme.titleLarge?.copyWith(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: colorScheme.onSurface,
        ),
        systemOverlayStyle: systemOverlayStyle,
        iconTheme: IconThemeData(color: colorScheme.onSurface, size: 22),
        actionsIconTheme: IconThemeData(
          color: colorScheme.onSurfaceVariant,
          size: 22,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: surface,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.mdAll,
          side: subtleBorder,
        ),
        clipBehavior: Clip.antiAlias,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: colorScheme.onSurfaceVariant,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xxs,
        ),
        minVerticalPadding: AppSpacing.xs,
        shape: shape,
        titleTextStyle: textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w600,
          color: colorScheme.onSurface,
        ),
        subtitleTextStyle: textTheme.bodySmall?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        border: OutlineInputBorder(
          borderRadius: AppRadii.mdAll,
          borderSide: subtleBorder,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppRadii.mdAll,
          borderSide: subtleBorder,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppRadii.mdAll,
          borderSide: BorderSide(color: primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: AppRadii.mdAll,
          borderSide: BorderSide(color: colorScheme.error),
        ),
        hintStyle: textTheme.bodyMedium?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(AppTouch.min, AppTouch.min),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.sm,
          ),
          shape: shape,
          elevation: 0,
          textStyle: textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(AppTouch.min, AppTouch.min),
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: shape,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(AppTouch.min, AppTouch.min),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.sm,
          ),
          shape: shape,
          side: subtleBorder,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(AppTouch.min, AppTouch.min),
          shape: shape,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(AppTouch.min, AppTouch.min),
          foregroundColor: colorScheme.onSurfaceVariant,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: colorScheme.onPrimary,
        elevation: 1,
        focusElevation: 2,
        hoverElevation: 2,
        highlightElevation: 2,
        shape: RoundedRectangleBorder(borderRadius: AppRadii.mdAll),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: AppRadii.smAll),
        side: subtleBorder,
        backgroundColor: surface,
        selectedColor: primary.withValues(alpha: 0.12),
        labelStyle: textTheme.labelMedium!,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
        showCheckmark: false,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: AppRadii.mdAll),
        titleTextStyle: textTheme.titleLarge?.copyWith(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: colorScheme.onSurface,
        ),
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 1,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadii.md),
          ),
        ),
        showDragHandle: true,
        dragHandleColor: colorScheme.outlineVariant,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 68,
        indicatorColor: colorScheme.primaryContainer,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return textTheme.labelMedium?.copyWith(
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? primary : colorScheme.onSurfaceVariant,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected ? primary : colorScheme.onSurfaceVariant,
          );
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: surface,
        elevation: 0,
        indicatorColor: colorScheme.primaryContainer,
        selectedIconTheme: IconThemeData(color: primary, size: 22),
        unselectedIconTheme: IconThemeData(
          color: colorScheme.onSurfaceVariant,
          size: 22,
        ),
        selectedLabelTextStyle: textTheme.labelMedium?.copyWith(
          color: primary,
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelTextStyle: textTheme.labelMedium?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: primary,
        linearTrackColor: colorScheme.outlineVariant,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: AppRadii.smAll),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: AppRadii.smAll),
      ),
      tooltipTheme: TooltipThemeData(
        waitDuration: const Duration(milliseconds: 400),
        decoration: BoxDecoration(
          color: colorScheme.inverseSurface,
          borderRadius: AppRadii.smAll,
        ),
      ),
    );
  }

  static TextTheme _textTheme(TextTheme base) {
    return base.copyWith(
      displaySmall: base.displaySmall?.copyWith(
        fontFamily: 'Study Serif',
        fontWeight: FontWeight.bold,
        letterSpacing: -0.25,
        height: 1.2,
      ),
      headlineMedium: base.headlineMedium?.copyWith(
        fontFamily: 'Study Serif',
        fontWeight: FontWeight.bold,
        letterSpacing: -0.2,
        height: 1.25,
      ),
      headlineSmall: base.headlineSmall?.copyWith(
        fontFamily: 'Study Serif',
        fontWeight: FontWeight.bold,
        height: 1.3,
      ),
      titleLarge: base.titleLarge?.copyWith(
        fontFamily: 'Study Serif',
        fontWeight: FontWeight.bold,
        height: 1.3,
      ),
      titleMedium: base.titleMedium?.copyWith(
        fontWeight: FontWeight.w600,
        height: 1.35,
      ),
      titleSmall: base.titleSmall?.copyWith(
        fontWeight: FontWeight.w600,
        height: 1.35,
      ),
      bodyLarge: base.bodyLarge?.copyWith(height: 1.45),
      bodyMedium: base.bodyMedium?.copyWith(height: 1.45),
      bodySmall: base.bodySmall?.copyWith(height: 1.4),
      labelLarge: base.labelLarge?.copyWith(fontWeight: FontWeight.w600),
      labelMedium: base.labelMedium?.copyWith(fontWeight: FontWeight.w500),
    );
  }
}

class _DesktopPageTransition extends PageTransitionsBuilder {
  const _DesktopPageTransition();

  @override
  Duration get transitionDuration => Duration.zero;

  @override
  Duration get reverseTransitionDuration => Duration.zero;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => child;
}
