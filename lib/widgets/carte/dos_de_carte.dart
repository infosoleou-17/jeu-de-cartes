import 'package:jeu_de_cartes/l10n/l10n.dart';
import 'package:jeu_de_cartes/theme/couleurs.dart';
import 'package:jeu_de_cartes/widgets/fanzine.dart';
import 'package:material_ui/material_ui.dart';

/// Dos de carte : noir à trame rose, mégaphone, nom du jeu sur un autocollant.
class DosDeCarte extends StatelessWidget {
  const DosDeCarte({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.l10n.dosDeCarte,
    excludeSemantics: true,
    child: DecoratedBox(
      decoration: Fanzine.boite(fond: Couleurs.encre),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Fanzine.rayon - 1),
        child: Stack(
          fit: StackFit.expand,
          children: [
            const Trame(
              couleur: Couleurs.rose,
              opacite: 0.55,
              pas: 9,
              decalageRose: false,
            ),
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: Fanzine.boite(fond: Couleurs.rose, ombre: 5),
                    child: const Icon(
                      Icons.campaign,
                      size: 64,
                      color: Couleurs.encre,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Autocollant(texte: context.l10n.nomDuJeu, taille: 20),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
