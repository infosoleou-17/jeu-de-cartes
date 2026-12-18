import 'package:material_ui/material_ui.dart';

/// Couleurs de la direction artistique (cahier des charges).
abstract final class Couleurs {
  static const Color papier = Color(0xFFF3EFE6);
  static const Color encre = Color(0xFF111111);
  static const Color jaune = Color(0xFFD7FF3A);
  static const Color rose = Color(0xFFFF4FA0);
  static const Color bleu = Color(0xFF2D3BFF);
  static const Color rouge = Color(0xFFFF3B1F);
  static const Color blanc = Color(0xFFFFFFFF);

  /// Encre adoucie pour les textes secondaires (contraste 9:1 sur le papier).
  static const Color encreDouce = Color(0xFF3D3D3D);
}

/// Mesures du style : contours épais, ombre décalée pleine,
/// coins presque carrés.
abstract final class Fanzine {
  static const double contour = 3;
  static const double ombre = 7;
  static const double rayon = 4;

  /// Taille minimale d'une cible tactile.
  static const double cibleMin = 56;

  static BoxDecoration boite({
    Color fond = Couleurs.blanc,
    double ombre = Fanzine.ombre,
  }) => BoxDecoration(
    color: fond,
    borderRadius: BorderRadius.circular(rayon),
    border: Border.all(color: Couleurs.encre, width: contour),
    boxShadow: [
      if (ombre > 0)
        BoxShadow(color: Couleurs.encre, offset: Offset(ombre, ombre)),
    ],
  );
}

/// Couleur de fond associée à un type de combat, et l'encre lisible dessus.
({Color fond, Color texte}) couleursDuType(String type) => switch (type) {
  'Solidarité' => (fond: Couleurs.rose, texte: Couleurs.encre),
  'Budget' => (fond: Couleurs.jaune, texte: Couleurs.encre),
  'Institution' => (fond: Couleurs.bleu, texte: Couleurs.blanc),
  'Droits' => (fond: Couleurs.rouge, texte: Couleurs.encre),
  _ => (fond: Couleurs.papier, texte: Couleurs.encre),
};

/// Encre lisible (contraste ≥ 4,5:1) sur une couleur de fond donnée.
Color encreSur(Color fond) =>
    fond.computeLuminance() > 0.18 ? Couleurs.encre : Couleurs.blanc;
