import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:jeu_de_cartes/data/donnees_providers.dart';
import 'package:jeu_de_cartes/data/modeles/carte.dart';
import 'package:jeu_de_cartes/features/collection/collection_notifier.dart';
import 'package:jeu_de_cartes/features/compte/compte_notifier.dart';
import 'package:jeu_de_cartes/features/compte/compte_screen.dart';
import 'package:jeu_de_cartes/l10n/l10n.dart';
import 'package:jeu_de_cartes/routing/routes.dart';
import 'package:jeu_de_cartes/theme/couleurs.dart';
import 'package:jeu_de_cartes/widgets/etats.dart';
import 'package:jeu_de_cartes/widgets/fanzine.dart';
import 'package:material_ui/material_ui.dart';

/// Proposer un échange à un ami : un de mes doubles contre un des siens.
class EchangeScreen extends ConsumerStatefulWidget {
  const EchangeScreen({required this.amiId, super.key});

  final String amiId;

  @override
  ConsumerState<EchangeScreen> createState() => _EchangeScreenState();
}

class _EchangeScreenState extends ConsumerState<EchangeScreen> {
  String? _donnee;
  String? _demandee;

  /// Doubles de l'ami, lus sur le serveur à l'ouverture de l'écran.
  late final Future<Map<String, int>> _doublesAmi = ref
      .read(compteProvider.notifier)
      .doublesDe(widget.amiId);

  Future<void> _proposer(String donnee, String demandee) async {
    final erreur = await ref
        .read(compteProvider.notifier)
        .proposerEchange(
          amiId: widget.amiId,
          carteDonnee: donnee,
          carteDemandee: demandee,
        );
    if (!mounted) return;
    final messager = ScaffoldMessenger.of(context);
    final texte = erreur == null
        ? context.l10n.echangePropose
        : texteErreur(context.l10n, erreur);
    if (erreur != null) {
      HapticFeedback.heavyImpact().ignore();
      messager.showSnackBar(SnackBar(content: Text(texte)));
      return;
    }
    messager.showSnackBar(SnackBar(content: Text(texte)));
    context.canPop() ? context.pop() : context.go(Routes.compte);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textes = Theme.of(context).textTheme;
    final compte = ref.watch(compteProvider);
    final catalogue = ref.watch(catalogueProvider).value;
    final ami = compte.amis.where((a) => a.id == widget.amiId).firstOrNull;
    final mesDoubles = ref.watch(collectionProvider).doubles;

    Widget corps() {
      if (catalogue == null) return const EcranChargement();
      if (ami == null) {
        return EcranMessage(
          message: l10n.echangeAmiIntrouvable,
          libelleBouton: l10n.compteTitre,
          onBouton: () => context.go(Routes.compte),
        );
      }
      final donnee = _donnee;
      final demandee = _demandee;
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 27, 40),
        child: LargeurMobile(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.echangeAvec(ami.pseudo), style: textes.headlineSmall),
              const SizedBox(height: 8),
              Text(l10n.echangeRegle, style: textes.bodyMedium),
              const SizedBox(height: 22),
              Semantics(
                header: true,
                child: Text(l10n.echangeTuDonnes, style: textes.titleLarge),
              ),
              const SizedBox(height: 10),
              _ChoixCartes(
                catalogue: catalogue,
                cartes: mesDoubles,
                choisie: donnee,
                vide: l10n.echangeAucunDoubleToi,
                onChoisir: (id) => setState(() => _donnee = id),
              ),
              const SizedBox(height: 26),
              Semantics(
                header: true,
                child: Text(
                  l10n.echangeTuDemandes(ami.pseudo),
                  style: textes.titleLarge,
                ),
              ),
              const SizedBox(height: 10),
              FutureBuilder(
                future: _doublesAmi,
                builder: (context, instantane) => switch (instantane) {
                  AsyncSnapshot(:final data?) => _ChoixCartes(
                    catalogue: catalogue,
                    cartes: data,
                    choisie: demandee,
                    vide: l10n.echangeAucunDoubleAmi(ami.pseudo),
                    onChoisir: (id) => setState(() => _demandee = id),
                  ),
                  AsyncSnapshot(hasError: true) => Text(l10n.erreurHorsLigne),
                  _ => const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                },
              ),
              const SizedBox(height: 28),
              if (donnee != null && demandee != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: Fanzine.boite(fond: Couleurs.jaune, ombre: 3),
                  child: Text(
                    l10n.echangeResume(
                      catalogue.carte(donnee)?.nom ?? donnee,
                      catalogue.carte(demandee)?.nom ?? demandee,
                    ),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              BoutonFanzine(
                libelle: l10n.echangeProposer,
                icone: Icons.swap_horiz,
                fond: Couleurs.rose,
                onPressed: donnee != null && demandee != null && !compte.occupe
                    ? () => _proposer(donnee, demandee)
                    : null,
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.echangeTitre.toUpperCase()),
        leading: IconButton(
          tooltip: l10n.compteTitre,
          icon: const Icon(Icons.arrow_back, size: 30),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(Routes.compte),
        ),
      ),
      body: SafeArea(top: false, child: corps()),
    );
  }
}

/// Liste de cartes à choisir (une seule à la fois).
class _ChoixCartes extends StatelessWidget {
  const _ChoixCartes({
    required this.catalogue,
    required this.cartes,
    required this.choisie,
    required this.vide,
    required this.onChoisir,
  });

  final Catalogue catalogue;
  final Map<String, int> cartes;
  final String? choisie;
  final String vide;
  final ValueChanged<String> onChoisir;

  @override
  Widget build(BuildContext context) {
    if (cartes.isEmpty) {
      return Text(vide, style: Theme.of(context).textTheme.bodyMedium);
    }
    final ids = cartes.keys.toList()..sort();
    return Wrap(
      spacing: 10,
      runSpacing: 12,
      children: [
        for (final id in ids)
          if (catalogue.carte(id) case final carte?)
            _Pastille(
              carte: carte,
              famille: catalogue.famille(carte.famille),
              nombre: cartes[id]!,
              choisie: choisie == id,
              onTap: () => onChoisir(id),
            ),
      ],
    );
  }
}

class _Pastille extends StatelessWidget {
  const _Pastille({
    required this.carte,
    required this.famille,
    required this.nombre,
    required this.choisie,
    required this.onTap,
  });

  final Carte carte;
  final Famille? famille;
  final int nombre;
  final bool choisie;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final teinte = famille == null ? Couleurs.papier : Color(famille!.couleur);
    return Semantics(
      button: true,
      selected: choisie,
      label: '${carte.nom}, ${context.l10n.echangeExemplaires(nombre)}',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick().ignore();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          constraints: const BoxConstraints(
            minHeight: Fanzine.cibleMin,
            maxWidth: 220,
          ),
          padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
          decoration: Fanzine.boite(
            fond: choisie ? Couleurs.jaune : Couleurs.blanc,
            ombre: choisie ? 5 : 2,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 10,
                height: 34,
                decoration: BoxDecoration(
                  color: teinte,
                  border: Border.all(width: 2),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  carte.nom,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                context.l10n.echangeExemplaires(nombre),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              if (choisie) ...[
                const SizedBox(width: 6),
                const Icon(Icons.check_circle, size: 20),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
