import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:jeu_de_cartes/theme/app_theme.dart';
import 'package:jeu_de_cartes/theme/couleurs.dart';
import 'package:material_ui/material_ui.dart';

/// Gros bouton au style fanzine : contour épais, ombre décalée qui s'écrase
/// quand on appuie.
class BoutonFanzine extends StatefulWidget {
  const BoutonFanzine({
    required this.libelle,
    required this.onPressed,
    this.fond = Couleurs.jaune,
    this.icone,
    this.compact = false,
    this.majuscules = true,
    super.key,
  });

  final String libelle;

  /// `null` désactive le bouton.
  final VoidCallback? onPressed;
  final Color fond;
  final IconData? icone;

  /// Bouton secondaire, moins haut (toujours au moins 56 px).
  final bool compact;

  /// Titre en capitales (police des titres) ; sinon phrase en police de texte.
  final bool majuscules;

  @override
  State<BoutonFanzine> createState() => _BoutonFanzineState();
}

class _BoutonFanzineState extends State<BoutonFanzine> {
  bool _enfonce = false;

  void _changer(bool valeur) {
    if (_enfonce != valeur) setState(() => _enfonce = valeur);
  }

  @override
  Widget build(BuildContext context) {
    final actif = widget.onPressed != null;
    final fond = actif ? widget.fond : const Color(0xFFD9D4C9);
    final encre = actif ? encreSur(fond) : Couleurs.encreDouce;
    final ombre = !actif ? 0.0 : (_enfonce ? 2.0 : Fanzine.ombre - 2);
    final decalage = !actif
        ? Fanzine.ombre - 2
        : (_enfonce ? Fanzine.ombre - 4 : 0.0);

    return Semantics(
      button: true,
      enabled: actif,
      label: widget.libelle,
      excludeSemantics: true,
      child: GestureDetector(
        onTapDown: actif ? (_) => _changer(true) : null,
        onTapCancel: () => _changer(false),
        onTapUp: actif ? (_) => _changer(false) : null,
        onTap: actif
            ? () {
                HapticFeedback.lightImpact().ignore();
                widget.onPressed!();
              }
            : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 70),
          transform: Matrix4.translationValues(decalage, decalage, 0),
          constraints: BoxConstraints(
            minHeight: widget.compact ? Fanzine.cibleMin : 68,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          decoration: Fanzine.boite(fond: fond, ombre: ombre),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (widget.icone != null) ...[
                Icon(widget.icone, color: encre, size: 26),
                const SizedBox(width: 10),
              ],
              Flexible(
                child: Text(
                  widget.majuscules
                      ? widget.libelle.toUpperCase()
                      : widget.libelle,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: widget.majuscules ? policeTitres : policeTextes,
                    fontWeight: FontWeight.w800,
                    fontSize: widget.majuscules
                        ? (widget.compact ? 18 : 22)
                        : 17,
                    color: encre,
                    height: widget.majuscules ? 1.1 : 1.25,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Trame de points façon impression ancienne, avec léger décalage rose.
class Trame extends StatelessWidget {
  const Trame({
    this.couleur = Couleurs.encre,
    this.opacite = 0.16,
    this.pas = 7,
    this.decalageRose = true,
    super.key,
  });

  final Color couleur;
  final double opacite;
  final double pas;
  final bool decalageRose;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipRect(
      child: CustomPaint(
        painter: _TramePainter(
          couleur: couleur.withValues(alpha: opacite),
          rose: decalageRose
              ? Couleurs.rose.withValues(alpha: opacite * 1.6)
              : null,
          pas: pas,
        ),
        size: Size.infinite,
      ),
    ),
  );
}

class _TramePainter extends CustomPainter {
  _TramePainter({required this.couleur, required this.rose, required this.pas});

  final Color couleur;
  final Color? rose;
  final double pas;

  @override
  void paint(Canvas canvas, Size size) {
    void points(Color c, Offset decalage) {
      final pinceau = Paint()..color = c;
      var ligne = 0;
      for (var y = 0.0; y < size.height + pas; y += pas, ligne++) {
        final debut = ligne.isOdd ? pas / 2 : 0.0;
        for (var x = debut; x < size.width + pas; x += pas) {
          // Les points grossissent vers le bas, comme une trame en dégradé.
          final r = pas * (0.16 + 0.16 * (y / math.max(size.height, 1)));
          canvas.drawCircle(Offset(x, y) + decalage, r, pinceau);
        }
      }
    }

    if (rose != null) points(rose!, const Offset(1.5, 1));
    points(couleur, Offset.zero);
  }

  @override
  bool shouldRepaint(_TramePainter old) =>
      old.couleur != couleur || old.rose != rose || old.pas != pas;
}

/// Étiquette légèrement penchée, comme un autocollant collé à la main.
class Autocollant extends StatelessWidget {
  const Autocollant({
    required this.texte,
    this.fond = Couleurs.jaune,
    this.angle = -0.04,
    this.taille = 18,
    super.key,
  });

  final String texte;
  final Color fond;
  final double angle;
  final double taille;

  @override
  Widget build(BuildContext context) => Transform.rotate(
    angle: angle,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: Fanzine.boite(fond: fond, ombre: 4),
      child: Text(
        texte.toUpperCase(),
        style: TextStyle(
          fontFamily: policeTitres,
          fontWeight: FontWeight.w800,
          fontSize: taille,
          color: encreSur(fond),
          height: 1.05,
        ),
      ),
    ),
  );
}

/// Largeur de contenu confortable sur grand écran (l'appli reste verticale).
class LargeurMobile extends StatelessWidget {
  const LargeurMobile({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 520),
      child: child,
    ),
  );
}
