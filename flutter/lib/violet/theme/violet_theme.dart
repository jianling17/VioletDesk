import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/desktop/widgets/tabbar_widget.dart';

@immutable
class VioletPalette extends ThemeExtension<VioletPalette> {
  const VioletPalette({
    required this.background,
    required this.surface,
    required this.surfaceElevated,
    required this.inputFill,
    required this.borderSubtle,
    required this.textPrimary,
    required this.textMuted,
    required this.accent,
    required this.accentHover,
    required this.accentSoft,
    required this.statusOnline,
    required this.statusWarning,
    required this.statusOffline,
    required this.toastBackground,
    required this.toastForeground,
  });

  final Color background;
  final Color surface;
  final Color surfaceElevated;
  final Color inputFill;
  final Color borderSubtle;
  final Color textPrimary;
  final Color textMuted;
  final Color accent;
  final Color accentHover;
  final Color accentSoft;
  final Color statusOnline;
  final Color statusWarning;
  final Color statusOffline;
  final Color toastBackground;
  final Color toastForeground;

  LinearGradient get accentGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [accent, accentHover],
      );

  static const dark = VioletPalette(
    background: Color(0xFF101016),
    surface: Color(0xFF1A1924),
    surfaceElevated: Color(0xFF232131),
    inputFill: Color(0xFF242233),
    borderSubtle: Color(0x18FFFFFF),
    textPrimary: Color(0xFFF4F3FA),
    textMuted: Color(0xFF9E9BB2),
    accent: Color(0xFF7C5CFF),
    accentHover: Color(0xFF9B7DFF),
    accentSoft: Color(0x267C5CFF),
    statusOnline: Color(0xFF34D399),
    statusWarning: Color(0xFFFBBF24),
    statusOffline: Color(0xFFF87171),
    toastBackground: Color(0xF0262338),
    toastForeground: Color(0xFFF4F3FA),
  );

  static const light = VioletPalette(
    background: Color(0xFFF4F3FA),
    surface: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFECEAF7),
    inputFill: Color(0xFFEFEDF8),
    borderSubtle: Color(0x141B1926),
    textPrimary: Color(0xFF181624),
    textMuted: Color(0xFF6A6680),
    accent: Color(0xFF6C4DFF),
    accentHover: Color(0xFF8A6FFF),
    accentSoft: Color(0x1A6C4DFF),
    statusOnline: Color(0xFF059669),
    statusWarning: Color(0xFFD97706),
    statusOffline: Color(0xFFDC2626),
    toastBackground: Color(0xEE1E1B2E),
    toastForeground: Color(0xFFFFFFFF),
  );

  @override
  VioletPalette copyWith({
    Color? background,
    Color? surface,
    Color? surfaceElevated,
    Color? inputFill,
    Color? borderSubtle,
    Color? textPrimary,
    Color? textMuted,
    Color? accent,
    Color? accentHover,
    Color? accentSoft,
    Color? statusOnline,
    Color? statusWarning,
    Color? statusOffline,
    Color? toastBackground,
    Color? toastForeground,
  }) {
    return VioletPalette(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      inputFill: inputFill ?? this.inputFill,
      borderSubtle: borderSubtle ?? this.borderSubtle,
      textPrimary: textPrimary ?? this.textPrimary,
      textMuted: textMuted ?? this.textMuted,
      accent: accent ?? this.accent,
      accentHover: accentHover ?? this.accentHover,
      accentSoft: accentSoft ?? this.accentSoft,
      statusOnline: statusOnline ?? this.statusOnline,
      statusWarning: statusWarning ?? this.statusWarning,
      statusOffline: statusOffline ?? this.statusOffline,
      toastBackground: toastBackground ?? this.toastBackground,
      toastForeground: toastForeground ?? this.toastForeground,
    );
  }

  @override
  VioletPalette lerp(covariant ThemeExtension<VioletPalette>? other, double t) {
    if (other is! VioletPalette) return this;
    return VioletPalette(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      inputFill: Color.lerp(inputFill, other.inputFill, t)!,
      borderSubtle: Color.lerp(borderSubtle, other.borderSubtle, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentHover: Color.lerp(accentHover, other.accentHover, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      statusOnline: Color.lerp(statusOnline, other.statusOnline, t)!,
      statusWarning: Color.lerp(statusWarning, other.statusWarning, t)!,
      statusOffline: Color.lerp(statusOffline, other.statusOffline, t)!,
      toastBackground: Color.lerp(toastBackground, other.toastBackground, t)!,
      toastForeground: Color.lerp(toastForeground, other.toastForeground, t)!,
    );
  }
}

class VioletTheme {
  VioletTheme._();

  static const double cardRadius = 20;
  static const double inputRadius = 16;
  static const double dialogRadius = 22;
  static const double pillRadius = 999;

  static VioletPalette palette(BuildContext context) {
    final ext = Theme.of(context).extension<VioletPalette>();
    if (ext != null) return ext;
    return Theme.of(context).brightness == Brightness.dark
        ? VioletPalette.dark
        : VioletPalette.light;
  }

  static ThemeData get light => _build(
        brightness: Brightness.light,
        palette: VioletPalette.light,
        colorExtension: ColorThemeExtension.light.copyWith(
          border: VioletPalette.light.borderSubtle,
          border2: VioletPalette.light.accentSoft,
          border3: VioletPalette.light.borderSubtle,
          highlight: VioletPalette.light.surfaceElevated,
          toastBg: VioletPalette.light.toastBackground,
          toastText: VioletPalette.light.toastForeground,
          divider: VioletPalette.light.borderSubtle,
        ),
        tabbarTheme: TabbarTheme.light.copyWith(
          selectedTabIconColor: VioletPalette.light.accent,
          selectedTextColor: VioletPalette.light.textPrimary,
          unSelectedTextColor: VioletPalette.light.textMuted,
          dividerColor: VioletPalette.light.borderSubtle,
        ),
      );

  static ThemeData get dark => _build(
        brightness: Brightness.dark,
        palette: VioletPalette.dark,
        colorExtension: ColorThemeExtension.dark.copyWith(
          border: VioletPalette.dark.borderSubtle,
          border2: VioletPalette.dark.accentSoft,
          border3: VioletPalette.dark.borderSubtle,
          highlight: VioletPalette.dark.surfaceElevated,
          toastBg: VioletPalette.dark.toastBackground,
          toastText: VioletPalette.dark.toastForeground,
          divider: VioletPalette.dark.borderSubtle,
        ),
        tabbarTheme: TabbarTheme.dark.copyWith(
          selectedTabIconColor: VioletPalette.dark.accent,
          selectedTextColor: VioletPalette.dark.textPrimary,
          unSelectedTextColor: VioletPalette.dark.textMuted,
          dividerColor: VioletPalette.dark.borderSubtle,
        ),
      );

  static ThemeData _build({
    required Brightness brightness,
    required VioletPalette palette,
    required ThemeExtension<ColorThemeExtension> colorExtension,
    required ThemeExtension<TabbarTheme> tabbarTheme,
  }) {
    final isDark = brightness == Brightness.dark;
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: palette.accent,
      onPrimary: Colors.white,
      secondary: palette.accentHover,
      onSecondary: Colors.white,
      error: palette.statusOffline,
      onError: Colors.white,
      surface: palette.surface,
      onSurface: palette.textPrimary,
    );

    final scrollbarThumb =
        isDark ? Colors.white.withOpacity(0.24) : Colors.black.withOpacity(0.2);

    return ThemeData(
      useMaterial3: false,
      brightness: brightness,
      primaryColor: palette.accent,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: palette.background,
      canvasColor: palette.background,
      cardColor: palette.surface,
      dialogBackgroundColor: palette.surface,
      dividerColor: palette.borderSubtle,
      hintColor: palette.textMuted,
      hoverColor: palette.surfaceElevated,
      splashColor: palette.accentSoft,
      highlightColor: palette.accentSoft.withOpacity(0.12),
      visualDensity: VisualDensity.adaptivePlatformDensity,
      appBarTheme: AppBarTheme(
        elevation: 0,
        shadowColor: Colors.transparent,
        backgroundColor: palette.background,
        foregroundColor: palette.textPrimary,
        iconTheme: IconThemeData(color: palette.textPrimary),
        titleTextStyle: TextStyle(
          color: palette.textPrimary,
          fontSize: 19,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
        systemOverlayStyle:
            isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      ),
      cardTheme: CardTheme(
        color: palette.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cardRadius),
          side: BorderSide(color: palette.borderSubtle, width: 1),
        ),
      ),
      dialogTheme: DialogTheme(
        backgroundColor: palette.surface,
        elevation: 18,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(dialogRadius),
          side: BorderSide(color: palette.borderSubtle, width: 1),
        ),
        titleTextStyle: TextStyle(
          color: palette.textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
        contentTextStyle: TextStyle(
          color: palette.textMuted,
          fontSize: 14,
          height: 1.45,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.inputFill,
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        hintStyle: TextStyle(color: palette.textMuted.withOpacity(0.8)),
        labelStyle: TextStyle(color: palette.textMuted),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(inputRadius),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(inputRadius),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(inputRadius),
          borderSide: BorderSide(
            color: palette.accent.withOpacity(0.75),
            width: 1.4,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(inputRadius),
          borderSide: BorderSide(color: palette.statusOffline, width: 1.2),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: palette.accent,
          foregroundColor: Colors.white,
          disabledBackgroundColor: palette.surfaceElevated,
          disabledForegroundColor: palette.textMuted.withOpacity(0.6),
          elevation: 0,
          shadowColor: Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(inputRadius),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: palette.surfaceElevated,
          foregroundColor: palette.textPrimary,
          side: BorderSide(color: palette.borderSubtle, width: 1),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(inputRadius),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: palette.accentHover,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: palette.surface,
        selectedItemColor: palette.accent,
        unselectedItemColor: palette.textMuted,
        elevation: 0,
        type: BottomNavigationBarType.fixed,
        selectedLabelStyle: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelStyle: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: palette.surfaceElevated,
        selectedColor: palette.accentSoft,
        disabledColor: palette.surfaceElevated.withOpacity(0.5),
        labelStyle: TextStyle(
          color: palette.textPrimary,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
        secondaryLabelStyle: TextStyle(
          color: palette.accent,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        side: BorderSide(color: palette.borderSubtle),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: palette.surfaceElevated,
        elevation: 10,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: palette.borderSubtle),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: palette.toastBackground,
        contentTextStyle: TextStyle(
          color: palette.toastForeground,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(pillRadius),
        ),
      ),
      scrollbarTheme: ScrollbarThemeData(
        thickness: WidgetStateProperty.all(5),
        thumbColor: WidgetStateProperty.all(scrollbarThumb),
        radius: const Radius.circular(pillRadius),
      ),
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        iconColor: palette.textMuted,
        textColor: palette.textPrimary,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          return palette.textMuted;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return palette.accent;
          return palette.surfaceElevated;
        }),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return palette.accent;
          return palette.textMuted;
        }),
      ),
      checkboxTheme: CheckboxThemeData(
        splashRadius: 0,
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return palette.accent;
          return Colors.transparent;
        }),
        checkColor: WidgetStateProperty.all(Colors.white),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
        ),
      ),
      textTheme: TextTheme(
        headlineSmall: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w700,
          color: palette.textPrimary,
          letterSpacing: -0.4,
        ),
        titleLarge: TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.w700,
          color: palette.textPrimary,
        ),
        titleMedium: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: palette.textPrimary,
        ),
        titleSmall: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: palette.textPrimary,
        ),
        bodyMedium: TextStyle(
          fontSize: 14,
          height: 1.35,
          color: palette.textPrimary,
        ),
        bodySmall: TextStyle(
          fontSize: 12,
          height: 1.35,
          color: palette.textMuted,
        ),
        labelLarge: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: palette.accent,
        ),
      ),
      tooltipTheme: const TooltipThemeData(
        waitDuration: Duration(milliseconds: 800),
      ),
      extensions: <ThemeExtension<dynamic>>[
        palette,
        colorExtension,
        tabbarTheme,
      ],
    );
  }
}

Future<T?> showVioletDialog<T>(
  BuildContext context, {
  required String title,
  required Widget content,
  List<Widget> actions = const [],
  IconData? icon,
}) {
  final p = VioletTheme.palette(context);
  return showDialog<T>(
    context: context,
    barrierColor: Colors.black.withOpacity(0.56),
    builder: (ctx) => AlertDialog(
      backgroundColor: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(VioletTheme.dialogRadius),
        side: BorderSide(color: p.borderSubtle, width: 1),
      ),
      titlePadding: const EdgeInsets.fromLTRB(22, 22, 22, 10),
      contentPadding: const EdgeInsets.fromLTRB(22, 0, 22, 18),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      title: Row(
        children: [
          if (icon != null) ...[
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: p.accentSoft,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, size: 19, color: p.accent),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                color: p.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      content: content,
      actions: actions,
    ),
  );
}

void showVioletToast(
  BuildContext context,
  String message, {
  IconData icon = Icons.check_circle_rounded,
  bool isError = false,
  Duration duration = const Duration(seconds: 2),
}) {
  final p = VioletTheme.palette(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger != null) {
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        duration: duration,
        behavior: SnackBarBehavior.floating,
        elevation: 8,
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        backgroundColor: p.toastBackground,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(VioletTheme.pillRadius),
          side: BorderSide(
            color: isError
                ? p.statusOffline.withOpacity(0.55)
                : p.accent.withOpacity(0.45),
            width: 0.9,
          ),
        ),
        content: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isError ? Icons.error_outline_rounded : icon,
              size: 18,
              color: isError ? p.statusOffline : p.accentHover,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  color: p.toastForeground,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return;
  }
  showToast(message, timeout: duration);
}
