// Dans Flame, add() renvoie un FutureOr qu'on n'attend pas : le composant est
// chargé par le moteur à l'image suivante. C'est l'usage normal de Flame.
// ignore_for_file: discarded_futures

import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/effects.dart';
import 'package:flame/game.dart';
import 'package:flame/particles.dart';
import 'package:jeu_de_cartes/features/booster/booster_game.dart';
import 'package:jeu_de_cartes/theme/couleurs.dart';
import 'package:material_ui/material_ui.dart';

/// Couche d'effets posée par-dessus le plateau : onomatopées et confettis.
/// Elle ne capte aucun toucher.
class EffetsCombatGame extends FlameGame {
  EffetsCombatGame({this.animationsReduites = false});

  /// Respecte le réglage « réduire les animations » du téléphone.
  final bool animationsReduites;

  final math.Random _hasard = math.Random();

  @override
  Color backgroundColor() => const Color(0x00000000);

  /// Affiche une bulle d'onomatopée, avec des confettis pour un KO.
  void impact(String texte, {bool explosion = false, double hauteur = 0.5}) {
    if (!isMounted || size.x == 0) return;
    children.whereType<OnomatopeeComponent>().toList().forEach(
      (bulle) => bulle.removeFromParent(),
    );
    final position = Vector2(size.x / 2, size.y * hauteur);
    final echelle = math.min(1, size.x / 360).toDouble();
    final bulle = OnomatopeeComponent(texte: texte)
      ..position = position
      ..anchor = Anchor.center
      ..angle = (_hasard.nextDouble() - 0.5) * 0.25;

    if (animationsReduites) {
      bulle.scale = Vector2.all(echelle);
      add(
        bulle..add(
          SequenceEffect([
            ScaleEffect.to(
              Vector2.all(echelle),
              EffectController(duration: 0.8),
            ),
            RemoveEffect(),
          ]),
        ),
      );
      return;
    }

    bulle.scale = Vector2.zero();
    add(
      bulle..add(
        SequenceEffect([
          ScaleEffect.to(
            Vector2.all(echelle),
            EffectController(duration: 0.18, curve: Curves.easeOutBack),
          ),
          ScaleEffect.to(Vector2.all(echelle), EffectController(duration: 0.5)),
          ScaleEffect.to(Vector2.zero(), EffectController(duration: 0.14)),
          RemoveEffect(),
        ]),
      ),
    );
    if (explosion) _confettis(position);
  }

  void _confettis(Vector2 centre) {
    const couleurs = [
      Couleurs.rose,
      Couleurs.jaune,
      Couleurs.bleu,
      Couleurs.rouge,
    ];
    add(
      ParticleSystemComponent(
        position: centre,
        particle: Particle.generate(
          count: 30,
          lifespan: 0.9,
          generator: (i) {
            final angle = _hasard.nextDouble() * math.pi * 2;
            final vitesse = 160 + _hasard.nextDouble() * 240;
            final couleur = couleurs[i % couleurs.length];
            final cote = 7 + _hasard.nextDouble() * 9;
            return AcceleratedParticle(
              speed: Vector2(math.cos(angle), math.sin(angle)) * vitesse,
              acceleration: Vector2(0, 480),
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
  }
}
