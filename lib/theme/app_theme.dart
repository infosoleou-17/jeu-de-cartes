import 'package:jeu_de_cartes/theme/couleurs.dart';
import 'package:material_ui/material_ui.dart';

/// Police des titres (toujours en capitales, graisse 800).
const String policeTitres = 'Bricolage';

/// Police des textes.
const String policeTextes = 'Inter';

ThemeData construireTheme() {
  const schema = ColorScheme(
    brightness: Brightness.light,
    primary: Couleurs.encre,
    onPrimary: Couleurs.jaune,
    secondary: Couleurs.rose,
    onSecondary: Couleurs.encre,
    tertiary: Couleurs.bleu,
    onTertiary: Couleurs.blanc,
    error: Couleurs.rouge,
    onError: Couleurs.encre,
    surface: Couleurs.papier,
    onSurface: Couleurs.encre,
  );

  const titre = TextStyle(
    fontFamily: policeTitres,
    fontWeight: FontWeight.w800,
    color: Couleurs.encre,
    height: 1.05,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: schema,
    scaffoldBackgroundColor: Couleurs.papier,
    fontFamily: policeTextes,
    textTheme:
        const TextTheme(
              displaySmall: TextStyle(fontSize: 40, letterSpacing: -0.5),
              headlineMedium: TextStyle(fontSize: 30),
              headlineSmall: TextStyle(fontSize: 24),
              titleLarge: TextStyle(fontSize: 20),
              titleMedium: TextStyle(
                fontFamily: policeTextes,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
              bodyLarge: TextStyle(fontSize: 17, height: 1.35),
              bodyMedium: TextStyle(fontSize: 15, height: 1.35),
              bodySmall: TextStyle(fontSize: 13, height: 1.3),
              labelLarge: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            )
            .apply(bodyColor: Couleurs.encre, displayColor: Couleurs.encre)
            .copyWith(
              displaySmall: titre.copyWith(fontSize: 40, letterSpacing: -0.5),
              headlineMedium: titre.copyWith(fontSize: 30),
              headlineSmall: titre.copyWith(fontSize: 24),
              titleLarge: titre.copyWith(fontSize: 20),
            ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Couleurs.papier,
      foregroundColor: Couleurs.encre,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: policeTitres,
        fontWeight: FontWeight.w800,
        fontSize: 22,
        color: Couleurs.encre,
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: Couleurs.encre,
      contentTextStyle: TextStyle(
        fontFamily: policeTextes,
        color: Couleurs.jaune,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}
