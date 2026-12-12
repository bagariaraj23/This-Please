import 'package:material_ui/material_ui.dart';

enum UphaarBrandPreset { editorial, minimal, festive, christmas }

@immutable
class UphaarPalette extends ThemeExtension<UphaarPalette> {
  const UphaarPalette({
    required this.preset,
    required this.name,
    required this.tagline,
    required this.scaffold,
    required this.card,
    required this.surfaceTint,
    required this.border,
    required this.primary,
    required this.onPrimary,
    required this.primarySoft,
    required this.ink,
    required this.muted,
    required this.deep,
    required this.onDeep,
    required this.deepAccent,
    required this.sage,
    required this.onSage,
    required this.splashBg,
    required this.splashText,
    required this.splashMuted,
    required this.splashGlow,
  });

  final UphaarBrandPreset preset;
  final String name;
  final String tagline;
  final Color scaffold;
  final Color card;
  final Color surfaceTint;
  final Color border;
  final Color primary;
  final Color onPrimary;
  final Color primarySoft;
  final Color ink;
  final Color muted;
  final Color deep;
  final Color onDeep;
  final Color deepAccent;
  final Color sage;
  final Color onSage;
  final Color splashBg;
  final Color splashText;
  final Color splashMuted;
  final Color splashGlow;

  static UphaarPalette of(BuildContext context) {
    return Theme.of(context).extension<UphaarPalette>() ?? editorial;
  }

  static UphaarPalette forPreset(UphaarBrandPreset preset) {
    switch (preset) {
      case UphaarBrandPreset.editorial:
        return editorial;
      case UphaarBrandPreset.minimal:
        return minimal;
      case UphaarBrandPreset.festive:
        return festive;
      case UphaarBrandPreset.christmas:
        return christmas;
    }
  }

  static const editorial = UphaarPalette(
    preset: UphaarBrandPreset.editorial,
    name: 'Warm Editorial',
    tagline: 'Terracotta clay & handmade paper',
    scaffold: Color(0xFFF7F3EC),
    card: Color(0xFFFFFBF6),
    surfaceTint: Color(0xFFF0E8DC),
    border: Color(0xFFE5DBCD),
    primary: Color(0xFF9A4632),
    onPrimary: Color(0xFFFFF8F2),
    primarySoft: Color(0xFFF3DFD7),
    ink: Color(0xFF24312C),
    muted: Color(0xFF606D66),
    deep: Color(0xFF2C3154),
    onDeep: Color(0xFFF6F1E8),
    deepAccent: Color(0xFFF2CDB7),
    sage: Color(0xFFDCEADF),
    onSage: Color(0xFF24382F),
    splashBg: Color(0xFFF7F3EC),
    splashText: Color(0xFF24312C),
    splashMuted: Color(0xFF647069),
    splashGlow: Color(0x229A4632),
  );

  static const minimal = UphaarPalette(
    preset: UphaarBrandPreset.minimal,
    name: 'Minimal Monogram',
    tagline: 'Alabaster ivory & crisp linework',
    scaffold: Color(0xFFFAF9F6),
    card: Color(0xFFFFFFFF),
    surfaceTint: Color(0xFFF2EFE9),
    border: Color(0xFFE5E2DA),
    primary: Color(0xFF8C3F2D),
    onPrimary: Color(0xFFFFFFFF),
    primarySoft: Color(0xFFF2E7E3),
    ink: Color(0xFF1B201E),
    muted: Color(0xFF6B706C),
    deep: Color(0xFF1E2522),
    onDeep: Color(0xFFF4F3F0),
    deepAccent: Color(0xFFE8E2D7),
    sage: Color(0xFFE8EFEA),
    onSage: Color(0xFF1F3027),
    splashBg: Color(0xFFFAF9F6),
    splashText: Color(0xFF1B201E),
    splashMuted: Color(0xFF6B706C),
    splashGlow: Color(0x141E2522),
  );

  static const festive = UphaarPalette(
    preset: UphaarBrandPreset.festive,
    name: 'Festive Marigold',
    tagline: 'Saffron warmth & celebration indigo',
    scaffold: Color(0xFFFDF7EE),
    card: Color(0xFFFFFDF9),
    surfaceTint: Color(0xFFF7EBDC),
    border: Color(0xFFEADBCB),
    primary: Color(0xFFB8531A),
    onPrimary: Color(0xFFFFFDF9),
    primarySoft: Color(0xFFFCE8D5),
    ink: Color(0xFF241E29),
    muted: Color(0xFF665E6F),
    deep: Color(0xFF24294A),
    onDeep: Color(0xFFFDF7EE),
    deepAccent: Color(0xFFF9C97B),
    sage: Color(0xFFDFECE2),
    onSage: Color(0xFF21382B),
    splashBg: Color(0xFF24294A),
    splashText: Color(0xFFFDF7EE),
    splashMuted: Color(0xFFF9C97B),
    splashGlow: Color(0x2EE58B2B),
  );

  static const christmas = UphaarPalette(
    preset: UphaarBrandPreset.christmas,
    name: 'Christmas Cheer',
    tagline: 'Pine green, cranberry & a little gold',
    scaffold: Color(0xFFFBF6F0),
    card: Color(0xFFFFFCF8),
    surfaceTint: Color(0xFFF4E8DD),
    border: Color(0xFFE6D6C9),
    primary: Color(0xFFB3202A),
    onPrimary: Color(0xFFFFF8F2),
    primarySoft: Color(0xFFFBE0DD),
    ink: Color(0xFF1F2A24),
    muted: Color(0xFF5B6A62),
    deep: Color(0xFF0F4D36),
    onDeep: Color(0xFFFFF8F0),
    deepAccent: Color(0xFFF2C75C),
    sage: Color(0xFFDDEEE2),
    onSage: Color(0xFF1D3A2A),
    splashBg: Color(0xFF0F4D36),
    splashText: Color(0xFFFFF8F0),
    splashMuted: Color(0xFFF2C75C),
    splashGlow: Color(0x33F2C75C),
  );

  static const christmasDark = UphaarPalette(
    preset: UphaarBrandPreset.christmas,
    name: 'Christmas Cheer',
    tagline: 'Pine green, cranberry & a little gold',
    scaffold: Color(0xFF0E1A14),
    card: Color(0xFF15251C),
    surfaceTint: Color(0xFF1D3226),
    border: Color(0xFF2C4637),
    primary: Color(0xFFF27A80),
    onPrimary: Color(0xFF3A0A0E),
    primarySoft: Color(0xFF3A1E22),
    ink: Color(0xFFF5EFE6),
    muted: Color(0xFFA8B8AE),
    deep: Color(0xFF14573D),
    onDeep: Color(0xFFFFF8F0),
    deepAccent: Color(0xFFF2C75C),
    sage: Color(0xFF1D3A2A),
    onSage: Color(0xFFCFE8D8),
    splashBg: Color(0xFF0E1A14),
    splashText: Color(0xFFF5EFE6),
    splashMuted: Color(0xFFF2C75C),
    splashGlow: Color(0x33F27A80),
  );

  /// Night variants. Same brand hues, lifted so text and accents keep contrast.
  static const editorialDark = UphaarPalette(
    preset: UphaarBrandPreset.editorial,
    name: 'Warm Editorial',
    tagline: 'Terracotta clay & handmade paper',
    scaffold: Color(0xFF16130F),
    card: Color(0xFF211C17),
    surfaceTint: Color(0xFF2A241D),
    border: Color(0xFF3A322A),
    primary: Color(0xFFE08A70),
    onPrimary: Color(0xFF2A100A),
    primarySoft: Color(0xFF3B2620),
    ink: Color(0xFFF2EBE0),
    muted: Color(0xFFA9A398),
    deep: Color(0xFF2C3154),
    onDeep: Color(0xFFF6F1E8),
    deepAccent: Color(0xFFF2CDB7),
    sage: Color(0xFF22332A),
    onSage: Color(0xFFCFE6D6),
    splashBg: Color(0xFF16130F),
    splashText: Color(0xFFF2EBE0),
    splashMuted: Color(0xFFA9A398),
    splashGlow: Color(0x33E08A70),
  );

  static const minimalDark = UphaarPalette(
    preset: UphaarBrandPreset.minimal,
    name: 'Minimal Monogram',
    tagline: 'Alabaster ivory & crisp linework',
    scaffold: Color(0xFF111312),
    card: Color(0xFF1A1D1B),
    surfaceTint: Color(0xFF232624),
    border: Color(0xFF32363A),
    primary: Color(0xFFE0937E),
    onPrimary: Color(0xFF2B120B),
    primarySoft: Color(0xFF33231F),
    ink: Color(0xFFF1F0EC),
    muted: Color(0xFF9EA39F),
    deep: Color(0xFF262B28),
    onDeep: Color(0xFFF4F3F0),
    deepAccent: Color(0xFFE8E2D7),
    sage: Color(0xFF1F2D25),
    onSage: Color(0xFFD3E8DA),
    splashBg: Color(0xFF111312),
    splashText: Color(0xFFF1F0EC),
    splashMuted: Color(0xFF9EA39F),
    splashGlow: Color(0x22E0937E),
  );

  static const festiveDark = UphaarPalette(
    preset: UphaarBrandPreset.festive,
    name: 'Festive Marigold',
    tagline: 'Saffron warmth & celebration indigo',
    scaffold: Color(0xFF14152A),
    card: Color(0xFF1D1F3A),
    surfaceTint: Color(0xFF262948),
    border: Color(0xFF363A63),
    primary: Color(0xFFF08A47),
    onPrimary: Color(0xFF2A1203),
    primarySoft: Color(0xFF3A2A33),
    ink: Color(0xFFFDF7EE),
    muted: Color(0xFFB0ADC4),
    deep: Color(0xFF2E3466),
    onDeep: Color(0xFFFDF7EE),
    deepAccent: Color(0xFFF9C97B),
    sage: Color(0xFF1F3329),
    onSage: Color(0xFFD3EBDB),
    splashBg: Color(0xFF14152A),
    splashText: Color(0xFFFDF7EE),
    splashMuted: Color(0xFFF9C97B),
    splashGlow: Color(0x33E58B2B),
  );

  static UphaarPalette forPresetBrightness(
    UphaarBrandPreset preset,
    Brightness brightness,
  ) {
    if (brightness == Brightness.light) return forPreset(preset);
    switch (preset) {
      case UphaarBrandPreset.editorial:
        return editorialDark;
      case UphaarBrandPreset.minimal:
        return minimalDark;
      case UphaarBrandPreset.festive:
        return festiveDark;
      case UphaarBrandPreset.christmas:
        return christmasDark;
    }
  }

  @override
  UphaarPalette copyWith({
    UphaarBrandPreset? preset,
    String? name,
    String? tagline,
    Color? scaffold,
    Color? card,
    Color? surfaceTint,
    Color? border,
    Color? primary,
    Color? onPrimary,
    Color? primarySoft,
    Color? ink,
    Color? muted,
    Color? deep,
    Color? onDeep,
    Color? deepAccent,
    Color? sage,
    Color? onSage,
    Color? splashBg,
    Color? splashText,
    Color? splashMuted,
    Color? splashGlow,
  }) {
    return UphaarPalette(
      preset: preset ?? this.preset,
      name: name ?? this.name,
      tagline: tagline ?? this.tagline,
      scaffold: scaffold ?? this.scaffold,
      card: card ?? this.card,
      surfaceTint: surfaceTint ?? this.surfaceTint,
      border: border ?? this.border,
      primary: primary ?? this.primary,
      onPrimary: onPrimary ?? this.onPrimary,
      primarySoft: primarySoft ?? this.primarySoft,
      ink: ink ?? this.ink,
      muted: muted ?? this.muted,
      deep: deep ?? this.deep,
      onDeep: onDeep ?? this.onDeep,
      deepAccent: deepAccent ?? this.deepAccent,
      sage: sage ?? this.sage,
      onSage: onSage ?? this.onSage,
      splashBg: splashBg ?? this.splashBg,
      splashText: splashText ?? this.splashText,
      splashMuted: splashMuted ?? this.splashMuted,
      splashGlow: splashGlow ?? this.splashGlow,
    );
  }

  @override
  UphaarPalette lerp(ThemeExtension<UphaarPalette>? other, double t) {
    if (other is! UphaarPalette) return this;
    return UphaarPalette(
      preset: t < 0.5 ? preset : other.preset,
      name: t < 0.5 ? name : other.name,
      tagline: t < 0.5 ? tagline : other.tagline,
      scaffold: Color.lerp(scaffold, other.scaffold, t) ?? scaffold,
      card: Color.lerp(card, other.card, t) ?? card,
      surfaceTint: Color.lerp(surfaceTint, other.surfaceTint, t) ?? surfaceTint,
      border: Color.lerp(border, other.border, t) ?? border,
      primary: Color.lerp(primary, other.primary, t) ?? primary,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t) ?? onPrimary,
      primarySoft: Color.lerp(primarySoft, other.primarySoft, t) ?? primarySoft,
      ink: Color.lerp(ink, other.ink, t) ?? ink,
      muted: Color.lerp(muted, other.muted, t) ?? muted,
      deep: Color.lerp(deep, other.deep, t) ?? deep,
      onDeep: Color.lerp(onDeep, other.onDeep, t) ?? onDeep,
      deepAccent: Color.lerp(deepAccent, other.deepAccent, t) ?? deepAccent,
      sage: Color.lerp(sage, other.sage, t) ?? sage,
      onSage: Color.lerp(onSage, other.onSage, t) ?? onSage,
      splashBg: Color.lerp(splashBg, other.splashBg, t) ?? splashBg,
      splashText: Color.lerp(splashText, other.splashText, t) ?? splashText,
      splashMuted: Color.lerp(splashMuted, other.splashMuted, t) ?? splashMuted,
      splashGlow: Color.lerp(splashGlow, other.splashGlow, t) ?? splashGlow,
    );
  }
}

ThemeData buildUphaarTheme(
  UphaarBrandPreset preset,
  TargetPlatform platform, {
  Brightness brightness = Brightness.light,
}) {
  final p = UphaarPalette.forPresetBrightness(preset, brightness);
  final scheme =
      ColorScheme.fromSeed(
        seedColor: p.primary,
        brightness: brightness,
      ).copyWith(
        surface: p.scaffold,
        onSurface: p.ink,
        primary: p.primary,
        onPrimary: p.onPrimary,
        secondary: p.deep,
        onSecondary: p.onDeep,
        outline: p.border,
        outlineVariant: p.border,
      );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: p.scaffold,
    visualDensity: VisualDensity.standard,
    extensions: [p],
    appBarTheme: AppBarTheme(
      centerTitle: platform == TargetPlatform.iOS,
      backgroundColor: p.scaffold,
      foregroundColor: p.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(
        color: p.ink,
        fontSize: 19,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.3,
      ),
    ),
    cardTheme: CardThemeData(
      color: p.card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: p.border),
      ),
    ),
    dividerTheme: DividerThemeData(color: p.border, thickness: 1, space: 1),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.card,
      surfaceTintColor: Colors.transparent,
      indicatorColor: p.primarySoft,
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(color: selected ? p.primary : p.muted);
      }),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          fontSize: 12,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          color: selected ? p.ink : p.muted,
        );
      }),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.card,
      hintStyle: TextStyle(color: p.muted.withValues(alpha: 0.7)),
      labelStyle: TextStyle(color: p.muted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
      floatingLabelBehavior: FloatingLabelBehavior.auto,
      border: OutlineInputBorder(
        borderRadius: const BorderRadius.all(Radius.circular(14)),
        borderSide: BorderSide(color: p.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: const BorderRadius.all(Radius.circular(14)),
        borderSide: BorderSide(color: p.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: const BorderRadius.all(Radius.circular(14)),
        borderSide: BorderSide(color: p.primary, width: 1.5),
      ),
    ),
    textTheme: TextTheme(
      headlineLarge: TextStyle(
        color: p.ink,
        fontSize: 36,
        fontWeight: FontWeight.w600,
        height: 1.05,
        letterSpacing: -0.9,
      ),
      headlineMedium: TextStyle(
        color: p.ink,
        fontSize: 28,
        fontWeight: FontWeight.w600,
        height: 1.12,
        letterSpacing: -0.5,
      ),
      titleLarge: TextStyle(
        color: p.ink,
        fontSize: 20,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.3,
      ),
      titleMedium: TextStyle(
        color: p.ink,
        fontSize: 16,
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: TextStyle(color: p.ink, fontSize: 15, height: 1.5),
      bodyMedium: TextStyle(color: p.ink, fontSize: 14, height: 1.45),
      bodySmall: TextStyle(color: p.muted, fontSize: 12.5, height: 1.4),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.primary,
        foregroundColor: p.onPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        minimumSize: const Size(0, 52),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.ink,
        side: BorderSide(color: p.border),
        backgroundColor: p.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        minimumSize: const Size(0, 50),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.primary,
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.scaffold,
      showDragHandle: true,
      dragHandleColor: p.border,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: p.deep,
      contentTextStyle: TextStyle(color: p.onDeep, fontSize: 14),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}
