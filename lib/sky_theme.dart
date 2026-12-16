import 'package:material_ui/material_ui.dart';

const midnight = Color(0xFF041429);
const panel = Color(0xFF0C233C);
const moonlight = Color(0xFFFFF3DD);
const gold = Color(0xFFFFDB9D);
const jade = Color(0xFF8CD7CF);
const mist = Color(0xFFBFCFDE);
const goldLine = Color(0x46FFDB9D);
const glass = Color(0xCA071D35);
const starlight = [
  Shadow(blurRadius: 5, color: Color(0xBF03101C)),
  Shadow(blurRadius: 14, color: Color(0x9903101C)),
];

const moonAsset = 'assets/moon_star.png';
const inscription = TextStyle(
  fontFamily: 'XiaoWei',
  color: moonlight,
  fontSize: 18,
  letterSpacing: 2,
  shadows: starlight,
);

const clockStyle = TextStyle(
  fontFamily: 'Cormorant Garamond',
  fontFeatures: [FontFeature.liningFigures(), FontFeature.tabularFigures()],
  fontVariations: [FontVariation('wght', 400)],
  color: moonlight,
  height: 1.1,
);

// Keep hit targets and keyboard focus stationary while the artwork responds.
Widget _pressFeedback(
  BuildContext context,
  Set<WidgetState> states,
  Widget? child,
) {
  if (MediaQuery.disableAnimationsOf(context)) {
    return child ?? const SizedBox.shrink();
  }
  final down = states.contains(WidgetState.pressed);
  return AnimatedScale(
    scale: down ? .91 : 1,
    duration: Duration(milliseconds: down ? 80 : 240),
    curve: down ? Curves.easeOut : Curves.easeOutBack,
    child: child,
  );
}

ThemeData skyTheme() {
  const scheme = ColorScheme.dark(
    surface: panel,
    surfaceContainerHigh: panel,
    surfaceContainerHighest: Color(0xFF1A354E),
    onSurface: moonlight,
    onSurfaceVariant: mist,
    primary: gold,
    onPrimary: midnight,
    primaryContainer: Color(0xFF50412F),
    onPrimaryContainer: moonlight,
    secondary: jade,
    onSecondary: midnight,
    secondaryContainer: Color(0xFF15454F),
    onSecondaryContainer: moonlight,
    error: Color(0xFFFFB39F),
    outline: Color(0xBAE7CFA5),
    outlineVariant: goldLine,
  );
  final theme = ThemeData(colorScheme: scheme, brightness: Brightness.dark);
  const border = BorderSide(color: goldLine);
  final fieldBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: border,
  );
  return theme.copyWith(
    scaffoldBackgroundColor: midnight,
    textTheme: theme.textTheme
        .apply(bodyColor: moonlight, displayColor: moonlight)
        .copyWith(
          titleMedium: inscription.copyWith(shadows: [], letterSpacing: 1),
          labelLarge: inscription.copyWith(
            shadows: [],
            color: gold,
            fontSize: 16,
          ),
        ),
    dividerColor: goldLine,
    iconTheme: const IconThemeData(color: moonlight, size: 22),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundBuilder: _pressFeedback),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(foregroundColor: moonlight)
          .copyWith(foregroundBuilder: _pressFeedback),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        foregroundBuilder: _pressFeedback,
        backgroundColor: const Color(0xFF15505C),
        foregroundColor: moonlight,
        shape: BeveledRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: const BorderSide(color: Color(0xC9FDDA9E)),
        ),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: panel,
      surfaceTintColor: Colors.transparent,
      shape: BeveledRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: border,
      ),
      titleTextStyle: inscription.copyWith(fontSize: 22, color: gold),
      contentTextStyle: const TextStyle(fontSize: 15, height: 1.6, color: mist),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: panel,
      modalBackgroundColor: panel,
      modalBarrierColor: Color(0xAB010D20),
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: Color(0x88EACD96),
      dragHandleSize: Size(34, 3),
      shape: BeveledRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        side: border,
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: panel,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: border,
      ),
    ),
    listTileTheme: const ListTileThemeData(
      iconColor: gold,
      textColor: moonlight,
      selectedColor: gold,
      titleTextStyle: TextStyle(
        fontFamily: 'XiaoWei',
        fontSize: 17,
        letterSpacing: 1,
        color: moonlight,
      ),
      subtitleTextStyle: TextStyle(fontSize: 13, color: mist),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: const Color(0x6604162D),
      labelStyle: const TextStyle(color: mist),
      border: fieldBorder,
      enabledBorder: fieldBorder,
      focusedBorder: fieldBorder.copyWith(
        borderSide: const BorderSide(color: gold, width: 1.2),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: const Color(0xFA142E44),
      contentTextStyle: const TextStyle(color: moonlight, fontSize: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: border,
      ),
    ),
  );
}
