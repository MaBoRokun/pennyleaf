import 'package:material_ui/material_ui.dart';

/// Spacing scale. Everything sits on a 4-pixel grid.
abstract final class Space {
  static const xs = 4.0;
  static const s = 8.0;
  static const m = 16.0;
  static const l = 24.0;
  static const xl = 32.0;

  /// Keeps lines readable on tablets.
  static const contentWidth = 640.0;

  /// Lets the last list item scroll clear of the add button.
  static const belowFab = 96.0;
}

abstract final class Corner {
  static const small = Radius.circular(8);
  static const large = Radius.circular(16);
}

/// Colors and motion that Material's color scheme has no role for.
@immutable
final class Tokens extends ThemeExtension<Tokens> {
  const Tokens({
    required this.income,
    required this.spending,
    required this.warning,
    required this.danger,
    required this.muted,
    required this.line,
    required this.track,
    required this.categories,
    required this.changeDuration,
  });

  final Color income;
  final Color spending;
  final Color warning;
  final Color danger;

  /// Secondary text. Still at least 4.5:1 on every surface.
  final Color muted;
  final Color line;

  /// Unfilled part of a meter.
  final Color track;

  /// Chosen by index and stored with a category, so a category keeps its hue
  /// in both themes. The first eight are distinct for color-blind readers when
  /// adjacent; charts also label every mark.
  final List<Color> categories;

  /// How long a value takes to change on screen.
  final Duration changeDuration;

  static Tokens of(BuildContext context) =>
      Theme.of(context).extension<Tokens>()!;

  Color category(int index) => categories[index % categories.length];

  static const light = Tokens(
    income: Color(0xFF14663F),
    spending: Color(0xFF16211C),
    warning: Color(0xFF8A5200),
    danger: Color(0xFFB3261E),
    muted: Color(0xFF55635B),
    line: Color(0xFFDCE3DD),
    track: Color(0xFFDFE7E1),
    categories: [
      Color(0xFF257DE0),
      Color(0xFFF47230),
      Color(0xFF00B894),
      Color(0xFFF2A600),
      Color(0xFFEE7FAC),
      Color(0xFF008A17),
      Color(0xFF6A4CE2),
      Color(0xFFEC4647),
      Color(0xFF50617A),
      Color(0xFF8A938D),
    ],
    changeDuration: Duration(milliseconds: 320),
  );

  static const dark = Tokens(
    income: Color(0xFF7CCBA2),
    spending: Color(0xFFE7EEE9),
    warning: Color(0xFFF0B45C),
    danger: Color(0xFFFF9C92),
    muted: Color(0xFFA3B1A9),
    line: Color(0xFF2A352F),
    track: Color(0xFF2E3A34),
    categories: [
      Color(0xFF338CED),
      Color(0xFFE76624),
      Color(0xFF00A888),
      Color(0xFFD28E05),
      Color(0xFFE24D8B),
      Color(0xFF0AAC23),
      Color(0xFF9887EF),
      Color(0xFFEB6263),
      Color(0xFF7F90A9),
      Color(0xFF87918B),
    ],
    changeDuration: Duration(milliseconds: 320),
  );

  @override
  Tokens copyWith({Duration? changeDuration}) => Tokens(
    income: income,
    spending: spending,
    warning: warning,
    danger: danger,
    muted: muted,
    line: line,
    track: track,
    categories: categories,
    changeDuration: changeDuration ?? this.changeDuration,
  );

  @override
  Tokens lerp(Tokens? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return Tokens(
      income: mix(income, other.income),
      spending: mix(spending, other.spending),
      warning: mix(warning, other.warning),
      danger: mix(danger, other.danger),
      muted: mix(muted, other.muted),
      line: mix(line, other.line),
      track: mix(track, other.track),
      categories: [
        for (final (i, color) in categories.indexed)
          mix(color, other.categories[i]),
      ],
      changeDuration: t < 0.5 ? changeDuration : other.changeDuration,
    );
  }
}

const _lightScheme = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFF1B5E42),
  onPrimary: Color(0xFFFFFFFF),
  primaryContainer: Color(0xFFD3E8DB),
  onPrimaryContainer: Color(0xFF0B3B27),
  secondary: Color(0xFF3F5A4D),
  onSecondary: Color(0xFFFFFFFF),
  secondaryContainer: Color(0xFFDDE8E0),
  onSecondaryContainer: Color(0xFF1D2F27),
  error: Color(0xFFB3261E),
  onError: Color(0xFFFFFFFF),
  surface: Color(0xFFF5F7F4),
  onSurface: Color(0xFF16211C),
  onSurfaceVariant: Color(0xFF55635B),
  surfaceContainerLowest: Color(0xFFFFFFFF),
  surfaceContainerLow: Color(0xFFFFFFFF),
  surfaceContainer: Color(0xFFECF0EC),
  surfaceContainerHigh: Color(0xFFE6ECE7),
  surfaceContainerHighest: Color(0xFFDFE7E1),
  outline: Color(0xFF6F7D75),
  outlineVariant: Color(0xFFDCE3DD),
  inverseSurface: Color(0xFF24302A),
  onInverseSurface: Color(0xFFEDF3EF),
  inversePrimary: Color(0xFF8FD6B0),
);

const _darkScheme = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFF7CCBA2),
  onPrimary: Color(0xFF06281A),
  primaryContainer: Color(0xFF1F4734),
  onPrimaryContainer: Color(0xFFC6EBD6),
  secondary: Color(0xFFB4CABF),
  onSecondary: Color(0xFF1D2F27),
  secondaryContainer: Color(0xFF2B3B33),
  onSecondaryContainer: Color(0xFFDDE8E0),
  error: Color(0xFFFF9C92),
  onError: Color(0xFF4A0B06),
  surface: Color(0xFF0F1512),
  onSurface: Color(0xFFE7EEE9),
  onSurfaceVariant: Color(0xFFA3B1A9),
  surfaceContainerLowest: Color(0xFF0B100D),
  surfaceContainerLow: Color(0xFF161D19),
  surfaceContainer: Color(0xFF1A221E),
  surfaceContainerHigh: Color(0xFF212B26),
  surfaceContainerHighest: Color(0xFF2A352F),
  outline: Color(0xFF7F8E86),
  outlineVariant: Color(0xFF2A352F),
  inverseSurface: Color(0xFFE7EEE9),
  onInverseSurface: Color(0xFF16211C),
  inversePrimary: Color(0xFF1B5E42),
);

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = dark ? _darkScheme : _lightScheme;
  final tokens = dark ? Tokens.dark : Tokens.light;
  final base = ThemeData(colorScheme: scheme);
  // The theme's own text styles have no sizes until a locale is known, and
  // component themes below need complete styles.
  final sized = Typography.englishLike2021.merge(base.textTheme);
  final text = sized
      .copyWith(
        bodyLarge: sized.bodyLarge!.copyWith(letterSpacing: 0.1),
        bodyMedium: sized.bodyMedium!.copyWith(letterSpacing: 0.1),
        bodySmall: sized.bodySmall!.copyWith(letterSpacing: 0.1),
      )
      .apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface);
  const shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Corner.large),
  );
  return base.copyWith(
    extensions: [tokens],
    scaffoldBackgroundColor: scheme.surface,
    textTheme: text.copyWith(
      headlineMedium: text.headlineMedium!.copyWith(
        fontWeight: FontWeight.w600,
        letterSpacing: -0.5,
      ),
      titleLarge: text.titleLarge!.copyWith(fontWeight: FontWeight.w600),
      titleMedium: text.titleMedium!.copyWith(fontWeight: FontWeight.w600),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge!.copyWith(fontWeight: FontWeight.w600),
    ),
    dividerTheme: DividerThemeData(color: tokens.line, space: 1, thickness: 1),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerLow,
      border: const OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: const BorderRadius.all(Radius.circular(12)),
        borderSide: BorderSide(color: scheme.outline.withValues(alpha: 0.5)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(minimumSize: const Size(64, 48)),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      shape: shape,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Corner.large),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      indicatorColor: scheme.primaryContainer,
      height: 68,
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      indicatorColor: scheme.primaryContainer,
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: scheme.primary,
      foregroundColor: scheme.onPrimary,
      elevation: 2,
    ),
    listTileTheme: ListTileThemeData(
      minTileHeight: 56,
      iconColor: scheme.onSurfaceVariant,
      subtitleTextStyle: text.bodyMedium!.copyWith(color: tokens.muted),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

/// Digits of equal width, so that columns of amounts line up.
const tabularFigures = [FontFeature.tabularFigures()];
