import 'package:flutter/material.dart';

import '../design_system/tokens/tokens.dart';

/// Material [ThemeData] wired to the "Modern Atelier" design tokens.
///
/// Existing screens consume this implicitly — by switching scaffold/text/
/// input theming here, the look-and-feel of every screen improves without
/// touching any individual screen file.
///
/// Dark mode is intentionally deferred. When added, mirror this builder as
/// `darkTheme` and consume the dark-side palette in `DsColors` (tokens are
/// already named scale-suffixed so a swap layer is straightforward).
class AppTheme {
  AppTheme._();

  static ThemeData get lightTheme {
    final colorScheme = ColorScheme(
      brightness:    Brightness.light,
      primary:       DsColors.gold500,
      onPrimary:     DsColors.surface0,
      primaryContainer: DsColors.gold100,
      onPrimaryContainer: DsColors.gold800,
      secondary:     DsColors.ink700,
      onSecondary:   DsColors.surface0,
      secondaryContainer: DsColors.ink50,
      onSecondaryContainer: DsColors.ink700,
      error:         DsColors.danger,
      onError:       DsColors.surface0,
      errorContainer: DsColors.dangerSoft,
      onErrorContainer: DsColors.danger,
      surface:       DsColors.surface0,
      onSurface:     DsColors.ink700,
      surfaceContainerHighest: DsColors.surface2,
      outline:       DsColors.ink200,
      outlineVariant: DsColors.ink100,
      shadow:        DsColors.ink900,
      scrim:         DsColors.scrim,
      inverseSurface: DsColors.ink800,
      onInverseSurface: DsColors.onInkHigh,
      inversePrimary:   DsColors.gold300,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: DsColors.surface1,
      canvasColor: DsColors.surface1,
      dividerColor: DsColors.divider,
      splashColor: DsColors.gold500.withValues(alpha: .10),
      highlightColor: DsColors.gold500.withValues(alpha: .06),
      hoverColor: DsColors.ink900.withValues(alpha: .04),

      textTheme: DsType.materialTextTheme(),

      // ── AppBar ────────────────────────────────────────────────────────
      appBarTheme: AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: DsColors.surface0,
        foregroundColor: DsColors.ink700,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: DsType.h3(color: DsColors.ink700),
        iconTheme: const IconThemeData(color: DsColors.ink600, size: 20),
      ),

      // ── Inputs ────────────────────────────────────────────────────────
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: DsColors.surface0,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: DsSpacing.md,
          vertical: DsSpacing.md,
        ),
        hintStyle: DsType.body(color: DsColors.textDisabled),
        labelStyle: DsType.smallStrong(color: DsColors.textSecondary),
        floatingLabelStyle: DsType.smallStrong(color: DsColors.gold700),
        prefixIconColor: DsColors.ink400,
        suffixIconColor: DsColors.ink400,
        enabledBorder: OutlineInputBorder(
          borderRadius: DsRadius.mdR,
          borderSide: const BorderSide(color: DsColors.border, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: DsRadius.mdR,
          borderSide: const BorderSide(color: DsColors.gold500, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: DsRadius.mdR,
          borderSide: const BorderSide(color: DsColors.danger, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: DsRadius.mdR,
          borderSide: const BorderSide(color: DsColors.danger, width: 1.5),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: DsRadius.mdR,
          borderSide: const BorderSide(color: DsColors.ink100, width: 1),
        ),
        errorStyle: DsType.small(color: DsColors.danger),
      ),

      // ── Buttons ───────────────────────────────────────────────────────
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((s) {
            if (s.contains(WidgetState.disabled)) return DsColors.ink100;
            if (s.contains(WidgetState.hovered)) return DsColors.gold600;
            return DsColors.gold500;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((s) {
            if (s.contains(WidgetState.disabled)) return DsColors.ink300;
            return DsColors.ink900;
          }),
          textStyle: WidgetStateProperty.all(DsType.bodyStrong()),
          padding: WidgetStateProperty.all(const EdgeInsets.symmetric(
            horizontal: DsSpacing.lg,
            vertical: DsSpacing.md,
          )),
          elevation: WidgetStateProperty.all(0),
          shape: WidgetStateProperty.all(
            const RoundedRectangleBorder(borderRadius: DsRadius.mdR),
          ),
          overlayColor: WidgetStateProperty.all(
            DsColors.ink900.withValues(alpha: .06),
          ),
          minimumSize: WidgetStateProperty.all(const Size(0, 40)),
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.resolveWith((s) {
            if (s.contains(WidgetState.disabled)) return DsColors.ink300;
            return DsColors.ink700;
          }),
          side: WidgetStateProperty.resolveWith((s) {
            if (s.contains(WidgetState.disabled)) {
              return const BorderSide(color: DsColors.ink100, width: 1);
            }
            if (s.contains(WidgetState.hovered)) {
              return const BorderSide(color: DsColors.gold500, width: 1);
            }
            return const BorderSide(color: DsColors.border, width: 1);
          }),
          textStyle: WidgetStateProperty.all(DsType.bodyStrong()),
          padding: WidgetStateProperty.all(const EdgeInsets.symmetric(
            horizontal: DsSpacing.lg,
            vertical: DsSpacing.md,
          )),
          shape: WidgetStateProperty.all(
            const RoundedRectangleBorder(borderRadius: DsRadius.mdR),
          ),
          backgroundColor: WidgetStateProperty.resolveWith((s) {
            if (s.contains(WidgetState.hovered)) return DsColors.gold50;
            return DsColors.surface0;
          }),
          minimumSize: WidgetStateProperty.all(const Size(0, 40)),
        ),
      ),

      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.resolveWith((s) {
            if (s.contains(WidgetState.disabled)) return DsColors.ink300;
            return DsColors.gold700;
          }),
          textStyle: WidgetStateProperty.all(DsType.bodyStrong()),
          padding: WidgetStateProperty.all(const EdgeInsets.symmetric(
            horizontal: DsSpacing.md,
            vertical: DsSpacing.sm,
          )),
          shape: WidgetStateProperty.all(
            const RoundedRectangleBorder(borderRadius: DsRadius.mdR),
          ),
          overlayColor: WidgetStateProperty.all(
            DsColors.gold500.withValues(alpha: .08),
          ),
        ),
      ),

      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.resolveWith((s) {
            if (s.contains(WidgetState.disabled)) return DsColors.ink300;
            return DsColors.ink600;
          }),
          overlayColor: WidgetStateProperty.all(
            DsColors.ink900.withValues(alpha: .06),
          ),
          shape: WidgetStateProperty.all(
            const RoundedRectangleBorder(borderRadius: DsRadius.smR),
          ),
        ),
      ),

      // ── Containers ────────────────────────────────────────────────────
      cardTheme: CardThemeData(
        color: DsColors.surface0,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: DsRadius.lgR,
          side: const BorderSide(color: DsColors.border, width: 1),
        ),
      ),

      dialogTheme: DialogThemeData(
        backgroundColor: DsColors.surface0,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: const RoundedRectangleBorder(borderRadius: DsRadius.xlR),
        titleTextStyle: DsType.h2(),
        contentTextStyle: DsType.body(),
      ),

      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: DsColors.surface0,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(DsRadius.xl),
          ),
        ),
      ),

      snackBarTheme: SnackBarThemeData(
        backgroundColor: DsColors.ink800,
        contentTextStyle: DsType.body(color: DsColors.onInkHigh),
        actionTextColor: DsColors.gold300,
        behavior: SnackBarBehavior.floating,
        shape: const RoundedRectangleBorder(borderRadius: DsRadius.mdR),
        elevation: 0,
      ),

      // ── Lists / Menus ─────────────────────────────────────────────────
      dividerTheme: const DividerThemeData(
        color: DsColors.divider,
        thickness: 1,
        space: 1,
      ),

      listTileTheme: ListTileThemeData(
        iconColor: DsColors.ink500,
        textColor: DsColors.ink700,
        titleTextStyle: DsType.body(color: DsColors.ink700),
        subtitleTextStyle: DsType.small(color: DsColors.ink500),
        shape: const RoundedRectangleBorder(borderRadius: DsRadius.mdR),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: DsSpacing.md,
          vertical: DsSpacing.xs,
        ),
      ),

      checkboxTheme: CheckboxThemeData(
        side: const BorderSide(color: DsColors.borderStrong, width: 1.5),
        shape: const RoundedRectangleBorder(borderRadius: DsRadius.smR),
        fillColor: WidgetStateProperty.resolveWith((s) {
          if (s.contains(WidgetState.selected)) return DsColors.gold500;
          return DsColors.surface0;
        }),
        checkColor: WidgetStateProperty.all(DsColors.ink900),
      ),

      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) {
          if (s.contains(WidgetState.selected)) return DsColors.surface0;
          return DsColors.surface0;
        }),
        trackColor: WidgetStateProperty.resolveWith((s) {
          if (s.contains(WidgetState.selected)) return DsColors.gold500;
          return DsColors.ink200;
        }),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),

      chipTheme: ChipThemeData(
        backgroundColor: DsColors.surface2,
        selectedColor: DsColors.gold100,
        secondarySelectedColor: DsColors.gold500,
        disabledColor: DsColors.ink50,
        labelStyle: DsType.smallStrong(color: DsColors.ink700),
        secondaryLabelStyle: DsType.smallStrong(color: DsColors.gold800),
        padding: const EdgeInsets.symmetric(
          horizontal: DsSpacing.md,
          vertical: DsSpacing.xs,
        ),
        shape: const RoundedRectangleBorder(borderRadius: DsRadius.pillR),
        side: const BorderSide(color: DsColors.border, width: 1),
      ),

      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: DsColors.ink800,
          borderRadius: DsRadius.smR,
        ),
        textStyle: DsType.small(color: DsColors.onInkHigh),
        padding: const EdgeInsets.symmetric(
          horizontal: DsSpacing.sm,
          vertical: DsSpacing.xs,
        ),
        waitDuration: const Duration(milliseconds: 400),
      ),

      // ── Tables (DataTable still used across legacy screens) ──────────
      dataTableTheme: DataTableThemeData(
        headingRowColor:
            WidgetStateProperty.all(DsColors.surface2.withValues(alpha: .6)),
        headingTextStyle: DsType.label(color: DsColors.ink500),
        dataTextStyle: DsType.body(),
        dividerThickness: 1,
        horizontalMargin: DsSpacing.lg,
        columnSpacing: DsSpacing.xxl,
        headingRowHeight: 44,
        dataRowMinHeight: 44,
        dataRowMaxHeight: 56,
      ),

      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: DsColors.gold500,
        linearTrackColor: DsColors.ink100,
        circularTrackColor: DsColors.ink100,
        refreshBackgroundColor: DsColors.surface0,
      ),

      tabBarTheme: TabBarThemeData(
        labelColor: DsColors.ink900,
        unselectedLabelColor: DsColors.ink500,
        labelStyle: DsType.bodyStrong(),
        unselectedLabelStyle: DsType.body(color: DsColors.ink500),
        indicatorColor: DsColors.gold500,
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: DsColors.border,
      ),

      popupMenuTheme: PopupMenuThemeData(
        color: DsColors.surface0,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shadowColor: DsColors.ink900.withValues(alpha: .12),
        textStyle: DsType.body(),
        shape: const RoundedRectangleBorder(borderRadius: DsRadius.mdR),
      ),
    );
  }
}
