import 'package:flutter_svg/flutter_svg.dart';
import 'package:jeu_de_cartes/data/modeles/carte.dart';
import 'package:jeu_de_cartes/theme/couleurs.dart';
import 'package:jeu_de_cartes/widgets/carte/morceaux_carte.dart';
import 'package:jeu_de_cartes/widgets/fanzine.dart';
import 'package:material_ui/material_ui.dart';

/// Dossier des illustrations. L'illustrateur remplacera ces fichiers SVG
/// sans changer le code.
const String dossierIllustrations = 'assets/illustrations/';

/// Zone d'illustration : fond tramé à la couleur de la famille,
/// dessin au centre.
class IllustrationCarte extends StatelessWidget {
  const IllustrationCarte({
    required this.carte,
    required this.famille,
    this.avecEtiquettes = true,
    super.key,
  });

  final Carte carte;
  final Famille famille;

  /// Affiche la rareté et le type dans les coins.
  final bool avecEtiquettes;

  @override
  Widget build(BuildContext context) {
    final teinte = Color(famille.couleur);
    return AspectRatio(
      aspectRatio: 16 / 10,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Color.lerp(teinte, Couleurs.papier, 0.82),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Trame(couleur: teinte, opacite: 0.35),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
              child: ExcludeSemantics(
                child: SvgPicture.asset(
                  '$dossierIllustrations${carte.illustration}',
                  placeholderBuilder: (_) => const SizedBox.shrink(),
                  errorBuilder: (_, _, _) => const _IllustrationManquante(),
                ),
              ),
            ),
            // Contour du bas, dessiné par-dessus la trame.
            const PositionedDirectional(
              start: 0,
              end: 0,
              bottom: 0,
              height: Fanzine.contour,
              child: ColoredBox(color: Couleurs.encre),
            ),
            if (avecEtiquettes) ...[
              PositionedDirectional(
                top: 8,
                start: 8,
                child: PastilleRarete(rarete: carte.rarete),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _IllustrationManquante extends StatelessWidget {
  const _IllustrationManquante();

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: 72,
      height: 72,
      decoration: Fanzine.boite(fond: Couleurs.jaune, ombre: 4),
      child: const Icon(Icons.image_outlined, size: 36, color: Couleurs.encre),
    ),
  );
}
