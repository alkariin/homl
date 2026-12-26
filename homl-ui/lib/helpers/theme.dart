import 'package:material_ui/material_ui.dart';

import 'package:homl/helpers/colors.dart';

/// The colors the user picks in the appearance settings, on top of light or
/// dark: [plain] greys (the default) or [ivory], a warm off-white (a warm
/// charcoal in the dark). A preference of this device, like the brightness.
enum ColorTheme { plain, ivory }

/// The app's own colors, light and dark: what the widgets paint with instead
/// of white and black, read through [HomlColorsOf.homl].
@immutable
class HomlColors extends ThemeExtension<HomlColors> {
  /// Text, icons and the monochrome controls (buttons, focus, selection).
  final Color ink;

  /// Cards, sheets, dialogs, the app bar and the toasts.
  final Color card;

  /// Behind the cards.
  final Color background;

  /// The filled text fields.
  final Color field;

  /// The hairline around a card or a field.
  final Color hairline;

  /// The soft shadow under a card.
  final Color shadow;

  /// A quiet fill: the selected segment, the track of a switch turned off.
  final Color quiet;

  /// Thin rules and borders that must show (the app bar's bottom line).
  final Color rule;

  /// The gold-tinted panel that stands out of the list ("On this day"):
  /// opaque, a tint the background does not already have.
  final Color highlight;

  const HomlColors({
    required this.ink,
    required this.card,
    required this.background,
    required this.field,
    required this.hairline,
    required this.shadow,
    required this.quiet,
    required this.rule,
    required this.highlight,
  });

  static const light = HomlColors(
    ink: Color(0xFF000000),
    card: Color(0xFFFFFFFF),
    background: Color(0xFFFBFBFB),
    field: Color(0xFFF4F4F2),
    hairline: Color(0x0F000000),
    shadow: Color(0x0A000000),
    quiet: Color(0xFFE9E9E7),
    rule: Color(0xFFB7B7B7),
    // The gold at 11 % over the background.
    highlight: Color(0xFFF7F2E5),
  );

  /// Not black on white turned over: a soft white on deep greys, the cards
  /// a step above the background so they still read as cards.
  static const dark = HomlColors(
    ink: Color(0xFFECECEA),
    card: Color(0xFF1D1D1F),
    background: Color(0xFF121213),
    field: Color(0xFF29292B),
    hairline: Color(0x17FFFFFF),
    shadow: Color(0x40000000),
    quiet: Color(0xFF3A3A3C),
    rule: Color(0xFF4A4A4C),
    highlight: Color(0xFF272317),
  );

  /// [ColorTheme.ivory], light: the cards stay white on a warm off-white, so
  /// they stand out more. The plain gold tint of the "On this day" panel
  /// would melt into that background: here the panel is a near-white cream,
  /// lighter than the background.
  static const ivoryLight = HomlColors(
    ink: Color(0xFF000000),
    card: Color(0xFFFFFFFF),
    background: Color(0xFFF4F1E8),
    field: Color(0xFFF4F4F2),
    hairline: Color(0x0F000000),
    shadow: Color(0x0A000000),
    quiet: Color(0xFFE9E9E7),
    rule: Color(0xFFB7B7B7),
    highlight: Color(0xFFFFFBF0),
  );

  /// [ColorTheme.ivory], dark: a warm charcoal, the cards and fields warmed
  /// to match; the "On this day" panel is the gold at 16 % over a card.
  static const ivoryDark = HomlColors(
    ink: Color(0xFFECECEA),
    card: Color(0xFF211F1B),
    background: Color(0xFF15130F),
    field: Color(0xFF2D2A25),
    hairline: Color(0x17FFFFFF),
    shadow: Color(0x40000000),
    quiet: Color(0xFF3A3A3C),
    rule: Color(0xFF4A4A4C),
    highlight: Color(0xFF3D351F),
  );

  /// The colors of [theme] in [brightness].
  static HomlColors of(Brightness brightness, ColorTheme theme) =>
      switch ((theme, brightness)) {
        (ColorTheme.plain, Brightness.light) => light,
        (ColorTheme.plain, Brightness.dark) => dark,
        (ColorTheme.ivory, Brightness.light) => ivoryLight,
        (ColorTheme.ivory, Brightness.dark) => ivoryDark,
      };

  @override
  HomlColors copyWith({
    Color? ink,
    Color? card,
    Color? background,
    Color? field,
    Color? hairline,
    Color? shadow,
    Color? quiet,
    Color? rule,
    Color? highlight,
  }) =>
      HomlColors(
        ink: ink ?? this.ink,
        card: card ?? this.card,
        background: background ?? this.background,
        field: field ?? this.field,
        hairline: hairline ?? this.hairline,
        shadow: shadow ?? this.shadow,
        quiet: quiet ?? this.quiet,
        rule: rule ?? this.rule,
        highlight: highlight ?? this.highlight,
      );

  @override
  HomlColors lerp(HomlColors? other, double t) {
    if (other == null) return this;
    return HomlColors(
      ink: Color.lerp(ink, other.ink, t)!,
      card: Color.lerp(card, other.card, t)!,
      background: Color.lerp(background, other.background, t)!,
      field: Color.lerp(field, other.field, t)!,
      hairline: Color.lerp(hairline, other.hairline, t)!,
      shadow: Color.lerp(shadow, other.shadow, t)!,
      quiet: Color.lerp(quiet, other.quiet, t)!,
      rule: Color.lerp(rule, other.rule, t)!,
      highlight: Color.lerp(highlight, other.highlight, t)!,
    );
  }
}

extension HomlColorsOf on BuildContext {
  /// The app's colors for the current brightness; the light ones under a
  /// theme without them (a bare MaterialApp, in the tests).
  HomlColors get homl =>
      Theme.of(this).extension<HomlColors>() ?? HomlColors.light;
}

/// The ground of a category's tile and of its page's header: its color
/// ([hex]) over a card, dimmer in the dark so the ink still reads on it.
Color categoryGround(BuildContext context, String hex) => Color.alphaBlend(
    colorFromHex(hex).withValues(
        alpha: Theme.of(context).brightness == Brightness.dark ? 0.25 : 0.5),
    context.homl.card);

/// The hairline around [categoryGround].
Color categoryEdge(BuildContext context, String hex) {
  final color = colorFromHex(hex);
  return Theme.of(context).brightness == Brightness.dark
      ? color.withValues(alpha: 0.35)
      : darken(color, .3).withValues(alpha: 0.28);
}

/// Global theme of the app: Encode Sans, plain surfaces, monochrome ink
/// controls (focus, selection); the gold #D3A934 stays confined to the logo,
/// small accents and the main action buttons (pastel in the app, full on the
/// entrance screens). [brightness] and [colorTheme] pick the colors
/// ([HomlColors.of]); everything else is the same.
ThemeData homlTheme(
    {Brightness brightness = Brightness.light,
    ColorTheme colorTheme = ColorTheme.plain}) {
  const fontFamily = 'Encode Sans';
  final colors = HomlColors.of(brightness, colorTheme);
  final ink = colors.ink;

  final colorScheme = ColorScheme.fromSeed(
    seedColor: ink,
    brightness: brightness,
    primary: ink,
    onPrimary: colors.background,
    secondary: yellow,
    surface: colors.card,
    onSurface: ink,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    fontFamily: fontFamily,
    colorScheme: colorScheme,
    extensions: [colors],
    scaffoldBackgroundColor: colors.background,
    appBarTheme: AppBarTheme(
      backgroundColor: colors.card,
      foregroundColor: ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      shape: Border(bottom: BorderSide(color: colors.rule, width: 0.5)),
      titleTextStyle: TextStyle(
        fontFamily: fontFamily,
        fontSize: 18,
        fontWeight: FontWeight.w500,
        color: ink,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.field,
      labelStyle: TextStyle(color: ink.withValues(alpha: 0.45), fontSize: 14),
      // Under the floating label, a size below the typed text: an example,
      // not a value.
      hintStyle: TextStyle(color: ink.withValues(alpha: 0.35), fontSize: 14),
      floatingLabelStyle:
          TextStyle(color: ink, fontSize: 14, fontWeight: FontWeight.w500),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      // Hairline on the filled fields: they melt into the background
      // otherwise.
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: ink.withValues(alpha: 0.08)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: ink.withValues(alpha: 0.08)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: ink, width: 1.5),
      ),
    ),
    // The main action of a screen or a dialog wears the gold in pastel, the
    // tint of the Dates chips; the entrance screens (login, register) take
    // the full gold instead (entranceButtonStyle). Both are set apart from
    // the monochrome controls on purpose: the action is the one warm spot.
    elevatedButtonTheme:
        ElevatedButtonThemeData(style: _pastelButtonStyle(colors, brightness)),
    filledButtonTheme:
        FilledButtonThemeData(style: _pastelButtonStyle(colors, brightness)),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: ink,
        textStyle: const TextStyle(
          fontFamily: fontFamily,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    // Period picker of the insert form. Material 3 fills the selected segment
    // with the scheme's secondaryContainer, which the black seed turns into a
    // washed red — the only warm surface in the app. Back to the monochrome
    // ink of the other controls: the quiet grey of the switch track, under a
    // label the weight sets apart.
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected)
                ? colors.quiet
                : Colors.transparent),
        foregroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected)
                ? ink
                : ink.withValues(alpha: 0.55)),
        overlayColor: WidgetStatePropertyAll(ink.withValues(alpha: 0.06)),
        side: WidgetStatePropertyAll(
            BorderSide(color: ink.withValues(alpha: 0.12))),
        textStyle: const WidgetStatePropertyAll(TextStyle(
          fontFamily: fontFamily,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        )),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: colors.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      titleTextStyle: TextStyle(
        fontFamily: fontFamily,
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: ink,
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: colors.card,
      surfaceTintColor: Colors.transparent,
      elevation: 8,
      shadowColor: Colors.black.withValues(alpha: 0.25),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      textStyle: TextStyle(fontFamily: fontFamily, fontSize: 14, color: ink),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: colors.card,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: ink),
    dividerTheme: DividerThemeData(
      color: ink.withValues(alpha: 0.2),
      thickness: 0.5,
      space: 0.5,
    ),
    // Notifications as floating toasts on the card color. They are always
    // shown through `showToast` (lib/helpers/toast.dart), which owns the
    // durations and makes the whole surface tappable to dismiss.
    snackBarTheme: SnackBarThemeData(
      backgroundColor: colors.card,
      behavior: SnackBarBehavior.floating,
      elevation: 6,
      insetPadding: const EdgeInsets.fromLTRB(16, 5, 16, 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colors.hairline),
      ),
      contentTextStyle: TextStyle(
        fontFamily: fontFamily,
        fontSize: 14.5,
        fontWeight: FontWeight.w500,
        color: ink,
      ),
      actionTextColor: ink,
    ),
    switchTheme: SwitchThemeData(
      trackColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.selected) ? ink : colors.quiet),
      thumbColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.selected)
              ? colors.card
              : const Color(0xFF9A9A96)),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: ink.withValues(alpha: 0.65),
      titleTextStyle: TextStyle(
        fontFamily: fontFamily,
        fontSize: 15,
        fontWeight: FontWeight.w500,
        color: ink,
      ),
      subtitleTextStyle: TextStyle(
        fontFamily: fontFamily,
        fontSize: 12.5,
        color: ink.withValues(alpha: 0.45),
      ),
    ),
  );
}

const _buttonTextStyle = TextStyle(
  fontFamily: 'Encode Sans',
  fontSize: 16,
  fontWeight: FontWeight.w600,
);

const _buttonShape =
    RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14)));

/// The pastel gold of the main actions: [yellow] laid at 30 % over the card
/// (22 % in the dark theme, where more turns muddy). Opaque, so it reads the
/// same over any surface.
Color _pastelFill(HomlColors colors, Brightness brightness) => Color.alphaBlend(
    yellow.withValues(alpha: brightness == Brightness.dark ? 0.22 : 0.30),
    colors.card);

/// The gold hairline around [_pastelFill].
Color _pastelEdge(Brightness brightness) => brightness == Brightness.dark
    ? yellow.withValues(alpha: 0.55)
    : darken(yellow, .2).withValues(alpha: 0.55);

/// The main action of the app's screens and dialogs: [_pastelFill] inside
/// its gold hairline, the label in ink.
ButtonStyle _pastelButtonStyle(HomlColors colors, Brightness brightness) {
  return ElevatedButton.styleFrom(
    backgroundColor: _pastelFill(colors, brightness),
    foregroundColor: colors.ink,
    disabledBackgroundColor: colors.field,
    disabledForegroundColor: colors.ink.withValues(alpha: 0.38),
    elevation: 0,
    minimumSize: const Size(64, 52),
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
    shape: _buttonShape.copyWith(
      side: BorderSide(color: _pastelEdge(brightness)),
    ),
    textStyle: _buttonTextStyle,
  );
}

/// Dark ink on the full gold, in both themes: the gold is light enough for
/// it either way.
const _onYellow = Color(0xFF1C1A14);

/// The main action of the entrance screens (login, register, forgot
/// password, E2EE restore): the full gold of the logo, where the button is
/// about the only thing on screen. Set by `Button(entrance: true)`, or as
/// the `style` of a bare ElevatedButton.
ButtonStyle entranceButtonStyle(BuildContext context) {
  final colors = context.homl;
  return ElevatedButton.styleFrom(
    backgroundColor: yellow,
    foregroundColor: _onYellow,
    disabledBackgroundColor: colors.field,
    disabledForegroundColor: colors.ink.withValues(alpha: 0.38),
    elevation: 0,
    minimumSize: const Size(64, 52),
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
    shape: _buttonShape,
    textStyle: _buttonTextStyle,
  );
}
