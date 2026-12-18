// Dans Flame, add() renvoie un FutureOr qu'on n'attend pas : le composant est
// chargé par le moteur à l'image suivante. C'est l'usage normal de Flame.
// ignore_for_file: discarded_futures, unawaited_futures

import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/effects.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flame/particles.dart';
import 'package:flame/text.dart';
import 'package:jeu_de_cartes/theme/app_theme.dart';
import 'package:jeu_de_cartes/theme/couleurs.dart';
import 'package:material_ui/material_ui.dart';

/// Animation d'ouverture du booster, dessinée avec le moteur de jeu Flame :
/// le paquet se dandine, tremble quand on le touche, puis explose en confettis.
class BoosterGame extends FlameGame {
  BoosterGame({
    required this.onTouche,
    required this.onOuvert,
    required this.texteSticker,
    required this.onomatopee,
    this.animationsReduites = false,
  });

  /// Le joueur a touché le paquet (avant l'animation).
  final VoidCallback onTouche;

  /// L'animation d'ouverture est terminée.
  final VoidCallback onOuvert;

  final String texteSticker;
  final String onomatopee;

  /// Animations réduites dans les réglages du téléphone : pas d'explosion.
  final bool animationsReduites;

  late final PaquetComponent _paquet;
  bool _ouvert = false;

  @override
  Color backgroundColor() => const Color(0x00000000);

  @override
  Future<void> onLoad() async {
    _paquet = PaquetComponent(texte: texteSticker, onTap: ouvrir)
      ..anchor = Anchor.center;
    _placerPaquet(size);
    await add(_paquet);
    if (!animationsReduites) {
      _paquet
        ..angle = -0.03
        ..add(
          RotateEffect.by(
            0.06,
            EffectController(
              duration: 0.9,
              reverseDuration: 0.9,
              infinite: true,
              curve: Curves.easeInOut,
            ),
          ),
        );
    }
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    if (isLoaded) _placerPaquet(size);
  }

  void _placerPaquet(Vector2 taille) {
    final largeur = math.min(taille.x * 0.6, taille.y * 0.62 * 0.72);
    _paquet
      ..size = Vector2(largeur, largeur / 0.72)
      ..position = taille / 2;
  }

  /// Ouvre le paquet (toucher, ou action d'accessibilité).
  void ouvrir() {
    if (_ouvert) return;
    _ouvert = true;
    onTouche();
    if (animationsReduites) {
      onOuvert();
      return;
    }
    _paquet.children.whereType<Effect>().toList().forEach(
      (effet) => effet.removeFromParent(),
    );
    _paquet
      ..angle = 0
      ..add(
        SequenceEffect([
          for (var i = 0; i < 6; i++)
            RotateEffect.by(
              i.isEven ? 0.14 : -0.14,
              EffectController(duration: 0.05),
            ),
          ScaleEffect.to(Vector2.all(1.15), EffectController(duration: 0.12)),
          ScaleEffect.to(Vector2.zero(), EffectController(duration: 0.14)),
          RemoveEffect(),
        ], onComplete: _exploser),
      );
  }

  void _exploser() {
    final centre = size / 2;
    final hasard = math.Random();
    const couleurs = [
      Couleurs.rose,
      Couleurs.jaune,
      Couleurs.bleu,
      Couleurs.rouge,
      Couleurs.blanc,
    ];
    add(
      ParticleSystemComponent(
        position: centre,
        particle: Particle.generate(
          count: 46,
          lifespan: 1.1,
          generator: (i) {
            final angle = hasard.nextDouble() * math.pi * 2;
            final vitesse = 220 + hasard.nextDouble() * 320;
            final couleur = couleurs[i % couleurs.length];
            final cote = 8 + hasard.nextDouble() * 12;
            return AcceleratedParticle(
              speed: Vector2(math.cos(angle), math.sin(angle)) * vitesse,
              acceleration: Vector2(0, 520),
              child: ComputedParticle(
                renderer: (canvas, particule) {
                  canvas
                    ..save()
                    ..rotate(particule.progress * 6 + i);
                  final rect = Rect.fromCenter(
                    center: Offset.zero,
                    width: cote,
                    height: cote * 0.6,
                  );
                  canvas
                    ..drawRect(rect, Paint()..color = couleur)
                    ..drawRect(
                      rect,
                      Paint()
                        ..color = Couleurs.encre
                        ..style = PaintingStyle.stroke
                        ..strokeWidth = 2,
                    )
                    ..restore();
                },
              ),
            );
          },
        ),
      ),
    );

    final bulle = OnomatopeeComponent(texte: onomatopee)
      ..position = centre
      ..anchor = Anchor.center
      ..scale = Vector2.zero();
    add(
      bulle..add(
        SequenceEffect([
          ScaleEffect.to(
            Vector2.all(1),
            EffectController(duration: 0.22, curve: Curves.easeOutBack),
          ),
          ScaleEffect.to(Vector2.all(1), EffectController(duration: 0.4)),
        ], onComplete: onOuvert),
      ),
    );
  }
}

/// Le paquet de booster : rose tramé, dentelure, autocollant.
class PaquetComponent extends PositionComponent with TapCallbacks {
  PaquetComponent({required this.texte, required this.onTap});

  final String texte;
  final VoidCallback onTap;

  static const double _contour = 4;
  static const double _ombre = 9;

  @override
  void onTapDown(TapDownEvent event) => onTap();

  @override
  void render(Canvas canvas) {
    final rect = size.toRect();
    final encre = Paint()..color = Couleurs.encre;

    canvas
      ..drawRect(rect.shift(const Offset(_ombre, _ombre)), encre)
      ..drawRect(rect, Paint()..color = Couleurs.rose);

    // Trame de points.
    final points = Paint()..color = const Color(0x33111111);
    final pas = size.x / 14;
    var ligne = 0;
    for (var y = pas; y < size.y; y += pas, ligne++) {
      for (var x = ligne.isOdd ? pas : pas / 2; x < size.x; x += pas) {
        canvas.drawCircle(
          Offset(x, y),
          pas * (0.14 + 0.14 * y / size.y),
          points,
        );
      }
    }

    // Dentelures en haut et en bas, comme un sachet scellé.
    for (final haut in [true, false]) {
      final chemin = Path();
      final y0 = haut ? 0.0 : size.y;
      final dent = size.x / 16;
      chemin.moveTo(0, y0);
      for (var x = 0.0; x < size.x; x += dent) {
        chemin
          ..lineTo(x + dent / 2, y0 + (haut ? dent : -dent))
          ..lineTo(x + dent, y0);
      }
      chemin.close();
      canvas.drawPath(chemin, encre);
    }

    canvas
      ..drawRect(
        rect,
        Paint()
          ..color = Couleurs.encre
          ..style = PaintingStyle.stroke
          ..strokeWidth = _contour,
      )
      // Autocollant penché au centre.
      ..save()
      ..translate(size.x / 2, size.y * 0.55)
      ..rotate(-0.08);
    final peintre = TextPaint(
      style: TextStyle(
        fontFamily: policeTitres,
        fontWeight: FontWeight.w800,
        fontSize: size.x * 0.13,
        color: Couleurs.encre,
        height: 1,
      ),
    );
    final mesure = peintre.getLineMetrics(texte);
    final largeur = mesure.width + size.x * 0.12;
    final hauteur = mesure.height + size.x * 0.08;
    final sticker = Rect.fromCenter(
      center: Offset.zero,
      width: largeur,
      height: hauteur,
    );
    canvas
      ..drawRect(sticker.shift(const Offset(5, 5)), encre)
      ..drawRect(sticker, Paint()..color = Couleurs.jaune)
      ..drawRect(
        sticker,
        Paint()
          ..color = Couleurs.encre
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    peintre.render(canvas, texte, Vector2.zero(), anchor: Anchor.center);
    canvas.restore();

    // Mégaphone stylisé au-dessus de l'autocollant.
    final cx = size.x / 2;
    final cy = size.y * 0.3;
    final t = size.x * 0.09;
    final megaphone = Path()
      ..moveTo(cx - t * 1.4, cy - t * 0.45)
      ..lineTo(cx + t * 0.8, cy - t * 1.2)
      ..lineTo(cx + t * 0.8, cy + t * 1.2)
      ..lineTo(cx - t * 1.4, cy + t * 0.45)
      ..close();
    canvas
      ..drawPath(megaphone, Paint()..color = Couleurs.jaune)
      ..drawPath(
        megaphone,
        Paint()
          ..color = Couleurs.encre
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    final trait = Paint()
      ..color = Couleurs.encre
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    for (final dy in [-0.9, 0.0, 0.9]) {
      canvas.drawLine(
        Offset(cx + t * 1.3, cy + t * dy),
        Offset(cx + t * 2.1, cy + t * dy * 1.6),
        trait,
      );
    }
  }
}

/// Onomatopée dans une bulle jaune, au moment où le paquet éclate.
class OnomatopeeComponent extends PositionComponent {
  OnomatopeeComponent({required this.texte}) : super(size: Vector2(260, 110));

  final String texte;

  @override
  void render(Canvas canvas) {
    final centre = (size / 2).toOffset();
    final rayon = size.y / 2;
    final etoile = Path();
    const branches = 14;
    for (var i = 0; i <= branches * 2; i++) {
      final a = i * math.pi / branches;
      final r = i.isEven ? 1.0 : 0.72;
      final p = Offset(
        centre.dx + math.cos(a) * rayon * 2.2 * r,
        centre.dy + math.sin(a) * rayon * r,
      );
      i == 0 ? etoile.moveTo(p.dx, p.dy) : etoile.lineTo(p.dx, p.dy);
    }
    etoile.close();
    canvas
      ..drawPath(
        etoile.shift(const Offset(6, 6)),
        Paint()..color = Couleurs.encre,
      )
      ..drawPath(etoile, Paint()..color = Couleurs.jaune)
      ..drawPath(
        etoile,
        Paint()
          ..color = Couleurs.encre
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4,
      );
    TextPaint(
      style: const TextStyle(
        fontFamily: policeTitres,
        fontWeight: FontWeight.w800,
        fontSize: 40,
        color: Couleurs.encre,
      ),
    ).render(canvas, texte, size / 2, anchor: Anchor.center);
  }
}
