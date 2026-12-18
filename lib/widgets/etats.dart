import 'package:jeu_de_cartes/l10n/l10n.dart';
import 'package:jeu_de_cartes/theme/couleurs.dart';
import 'package:jeu_de_cartes/widgets/fanzine.dart';
import 'package:material_ui/material_ui.dart';

/// Chargement des cartes (très court : le fichier est dans l'appli).
class EcranChargement extends StatelessWidget {
  const EcranChargement({super.key});

  @override
  Widget build(BuildContext context) => const Center(
    child: SizedBox(
      width: 40,
      height: 40,
      child: CircularProgressIndicator(color: Couleurs.encre, strokeWidth: 5),
    ),
  );
}

/// Erreur de chargement, avec un bouton pour réessayer.
class EcranErreur extends StatelessWidget {
  const EcranErreur({required this.onReessayer, super.key});

  final VoidCallback onReessayer;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            context.l10n.erreurChargement,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 20),
          BoutonFanzine(
            libelle: context.l10n.reessayer,
            onPressed: onReessayer,
          ),
        ],
      ),
    ),
  );
}

/// Message simple au centre de l'écran, avec un bouton de retour.
class EcranMessage extends StatelessWidget {
  const EcranMessage({
    required this.message,
    required this.libelleBouton,
    required this.onBouton,
    super.key,
  });

  final String message;
  final String libelleBouton;
  final VoidCallback onBouton;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: LargeurMobile(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 24),
            BoutonFanzine(libelle: libelleBouton, onPressed: onBouton),
          ],
        ),
      ),
    ),
  );
}
