import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:jeu_de_cartes/data/donnees_providers.dart';
import 'package:jeu_de_cartes/data/en_ligne/compte_service.dart';
import 'package:jeu_de_cartes/data/en_ligne/duel_service.dart';
import 'package:jeu_de_cartes/features/compte/compte_notifier.dart';
import 'package:jeu_de_cartes/l10n/l10n.dart';
import 'package:jeu_de_cartes/routing/routes.dart';
import 'package:jeu_de_cartes/theme/app_theme.dart';
import 'package:jeu_de_cartes/theme/couleurs.dart';
import 'package:jeu_de_cartes/widgets/etats.dart';
import 'package:jeu_de_cartes/widgets/fanzine.dart';
import 'package:material_ui/material_ui.dart';

/// Texte à afficher pour une erreur du compte.
String texteErreur(AppLocalizations l10n, ErreurCompte erreur) =>
    switch (erreur) {
      ErreurCompte.horsLigne => l10n.erreurHorsLigne,
      ErreurCompte.pseudoInvalide => l10n.erreurPseudoInvalide,
      ErreurCompte.codeInconnu => l10n.erreurCodeInconnu,
      ErreurCompte.propreCode => l10n.erreurPropreCode,
      ErreurCompte.dejaCree => l10n.erreurDejaCree,
      ErreurCompte.pasUnDouble => l10n.erreurPasUnDouble,
      ErreurCompte.tropDePropositions => l10n.erreurTropDePropositions,
      ErreurCompte.tropDeDuels => l10n.erreurTropDeDuels,
      ErreurCompte.pasTonTour => l10n.erreurPasTonTour,
      ErreurCompte.duelIntrouvable => l10n.erreurDuelIntrouvable,
      ErreurCompte.inconnue => l10n.erreurInconnue,
    };

/// Affiche [erreur] dans un bandeau, ou [succes] si tout s'est bien passé.
void _signaler(BuildContext context, ErreurCompte? erreur, {String? succes}) {
  if (!context.mounted) return;
  final texte = erreur == null ? succes : texteErreur(context.l10n, erreur);
  if (texte == null) return;
  if (erreur != null) HapticFeedback.heavyImpact().ignore();
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(texte)));
}

/// « Mon compte » : pseudo, code ami, amis, code de sauvegarde.
class CompteScreen extends ConsumerWidget {
  const CompteScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final etat = ref.watch(compteProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.compteTitre.toUpperCase()),
        actions: [
          if (etat.connecte)
            IconButton(
              tooltip: l10n.compteRafraichir,
              icon: const Icon(Icons.refresh, size: 30),
              onPressed: etat.occupe
                  ? null
                  : () => ref.read(compteProvider.notifier).rafraichir(),
            ),
        ],
        leading: IconButton(
          tooltip: l10n.retourAccueil,
          icon: const Icon(Icons.arrow_back, size: 30),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(Routes.accueil),
        ),
      ),
      body: SafeArea(
        top: false,
        child: etat.chargement
            ? const EcranChargement()
            : SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 4, 27, 40),
                child: LargeurMobile(
                  child: etat.connecte
                      ? _Connecte(etat: etat)
                      : _SansCompte(occupe: etat.occupe),
                ),
              ),
      ),
    );
  }
}

/// Champ de texte au style fanzine.
class _Champ extends StatelessWidget {
  const _Champ({
    required this.controleur,
    required this.libelle,
    this.aide,
    this.majuscules = false,
    this.onValider,
  });

  final TextEditingController controleur;
  final String libelle;
  final String? aide;
  final bool majuscules;
  final VoidCallback? onValider;

  @override
  Widget build(BuildContext context) {
    const bord = OutlineInputBorder(borderSide: BorderSide(width: 3));
    return TextField(
      controller: controleur,
      autocorrect: false,
      enableSuggestions: false,
      textCapitalization: majuscules
          ? TextCapitalization.characters
          : TextCapitalization.none,
      onSubmitted: onValider == null ? null : (_) => onValider!(),
      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
      decoration: InputDecoration(
        labelText: libelle,
        helperText: aide,
        helperMaxLines: 3,
        filled: true,
        fillColor: Couleurs.blanc,
        border: bord,
        enabledBorder: bord,
        focusedBorder: bord.copyWith(
          borderSide: const BorderSide(width: 4, color: Couleurs.bleu),
        ),
      ),
    );
  }
}

class _Titre extends StatelessWidget {
  const _Titre(this.texte);

  final String texte;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      texte.toUpperCase(),
      style: Theme.of(context).textTheme.titleLarge,
    ),
  );
}

/// Pas encore de compte : en créer un, ou retrouver l'ancien.
class _SansCompte extends ConsumerStatefulWidget {
  const _SansCompte({required this.occupe});

  final bool occupe;

  @override
  ConsumerState<_SansCompte> createState() => _SansCompteState();
}

class _SansCompteState extends ConsumerState<_SansCompte> {
  final _pseudo = TextEditingController();
  final _code = TextEditingController();

  @override
  void dispose() {
    _pseudo.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _creer() async {
    final erreur = await ref.read(compteProvider.notifier).creer(_pseudo.text);
    if (mounted) _signaler(context, erreur);
  }

  Future<void> _retrouver() async {
    final erreur = await ref
        .read(compteProvider.notifier)
        .restaurer(_code.text);
    if (mounted) _signaler(context, erreur);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textes = Theme.of(context).textTheme;
    final actif = !widget.occupe;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.compteIntro, style: textes.bodyLarge),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: Fanzine.boite(fond: Couleurs.jaune, ombre: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.lock_outline, size: 26),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l10n.compteVieprivee,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 26),
        _Champ(
          controleur: _pseudo,
          libelle: l10n.comptePseudo,
          aide: l10n.comptePseudoAide,
          onValider: actif ? _creer : null,
        ),
        const SizedBox(height: 16),
        BoutonFanzine(
          libelle: l10n.compteCreer,
          icone: Icons.person_add,
          onPressed: actif ? _creer : null,
        ),
        const SizedBox(height: 36),
        _Titre(l10n.compteDejaUn),
        const SizedBox(height: 6),
        Text(l10n.compteDejaUnAide, style: textes.bodyMedium),
        const SizedBox(height: 14),
        _Champ(
          controleur: _code,
          libelle: l10n.compteCodeSauvegarde,
          majuscules: true,
          onValider: actif ? _retrouver : null,
        ),
        const SizedBox(height: 16),
        BoutonFanzine(
          libelle: l10n.compteRetrouver,
          icone: Icons.restore,
          compact: true,
          fond: Couleurs.blanc,
          onPressed: actif ? _retrouver : null,
        ),
      ],
    );
  }
}

/// Compte ouvert : code ami, amis, sauvegarde, suppression.
class _Connecte extends ConsumerStatefulWidget {
  const _Connecte({required this.etat});

  final EtatCompte etat;

  @override
  ConsumerState<_Connecte> createState() => _ConnecteState();
}

class _ConnecteState extends ConsumerState<_Connecte> {
  final _codeAmi = TextEditingController();

  @override
  void dispose() {
    _codeAmi.dispose();
    super.dispose();
  }

  CompteNotifier get _notifier => ref.read(compteProvider.notifier);

  Future<void> _ajouter() async {
    final erreur = await _notifier.ajouterAmi(_codeAmi.text);
    if (!mounted) return;
    if (erreur == null) _codeAmi.clear();
    _signaler(context, erreur, succes: context.l10n.compteAmiAjoute);
  }

  Future<bool> _confirmer(String question, String action) async {
    final l10n = context.l10n;
    final reponse = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Couleurs.papier,
        shape: const RoundedRectangleBorder(
          side: BorderSide(width: 3),
          borderRadius: BorderRadius.all(Radius.circular(Fanzine.rayon)),
        ),
        content: Text(
          question,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Couleurs.encre),
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.compteAnnuler),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Couleurs.rouge),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(
              action,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
    return reponse ?? false;
  }

  Future<void> _retirer(Ami ami) async {
    final l10n = context.l10n;
    if (!await _confirmer(
      l10n.compteRetirerConfirmer(ami.pseudo),
      l10n.compteRetirer,
    )) {
      return;
    }
    final erreur = await _notifier.retirerAmi(ami.id);
    if (mounted) _signaler(context, erreur);
  }

  Future<void> _defier(Ami ami) async {
    final erreur = await _notifier.defier(ami.id);
    if (mounted) {
      _signaler(context, erreur, succes: context.l10n.duelDefiEnvoyeOk);
    }
  }

  Future<void> _supprimer() async {
    final l10n = context.l10n;
    if (!await _confirmer(
      l10n.compteSupprimerConfirmer,
      l10n.compteSupprimer,
    )) {
      return;
    }
    final erreur = await _notifier.supprimer();
    if (mounted) _signaler(context, erreur, succes: l10n.compteSupprime);
  }

  Future<void> _copier(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (mounted) _signaler(context, null, succes: context.l10n.compteCopie);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textes = Theme.of(context).textTheme;
    final etat = widget.etat;
    final profil = etat.profil!;
    final actif = !etat.occupe;
    final code = etat.codeSauvegarde;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.compteBonjour(profil.pseudo), style: textes.headlineSmall),
        const SizedBox(height: 16),

        // Code ami
        Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 14),
          decoration: Fanzine.boite(fond: Couleurs.jaune),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.compteTonCodeAmi.toUpperCase(),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: SelectableText(
                      profil.codeAmi,
                      style: const TextStyle(
                        fontFamily: policeTitres,
                        fontWeight: FontWeight.w800,
                        fontSize: 34,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.compteCopier,
                    iconSize: 30,
                    icon: const Icon(Icons.copy),
                    onPressed: () => _copier(profil.codeAmi),
                  ),
                ],
              ),
              Text(l10n.compteCodeAmiAide),
            ],
          ),
        ),
        const SizedBox(height: 30),

        // Duels
        if (etat.duels.isNotEmpty) ...[
          _Titre(l10n.duelsTitre),
          const SizedBox(height: 10),
          for (final d in etat.duels) _LigneDuel(duel: d, actif: actif),
          const SizedBox(height: 26),
        ],

        // Amis
        if (etat.echanges.isNotEmpty) ...[
          _Titre(l10n.echangesTitre),
          const SizedBox(height: 10),
          for (final e in etat.echanges)
            _LigneEchange(echange: e, actif: actif),
          const SizedBox(height: 26),
        ],
        _Titre(l10n.compteAmis),
        const SizedBox(height: 10),
        if (etat.amis.isEmpty)
          Text(l10n.compteAucunAmi, style: textes.bodyMedium)
        else
          for (final ami in etat.amis)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
                decoration: Fanzine.boite(ombre: 3),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            ami.pseudo,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 18,
                            ),
                          ),
                          Text(
                            '${ami.codeAmi} · '
                            '${l10n.compteAmiCartes(ami.cartes)}',
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.compteDefier(ami.pseudo),
                      icon: const Icon(Icons.bolt, size: 30),
                      onPressed: actif ? () => _defier(ami) : null,
                    ),
                    IconButton(
                      tooltip: l10n.compteEchangerAvec(ami.pseudo),
                      icon: const Icon(Icons.swap_horiz, size: 28),
                      onPressed: actif
                          ? () => context.push(Routes.echange(ami.id))
                          : null,
                    ),
                    IconButton(
                      tooltip: l10n.compteRetirerAmi(ami.pseudo),
                      icon: const Icon(Icons.person_remove_outlined),
                      onPressed: actif ? () => _retirer(ami) : null,
                    ),
                  ],
                ),
              ),
            ),
        if (etat.amis.isNotEmpty && etat.duels.isEmpty) ...[
          const SizedBox(height: 4),
          Text(l10n.duelsAide, style: textes.bodyMedium),
        ],
        const SizedBox(height: 16),
        _Champ(
          controleur: _codeAmi,
          libelle: l10n.compteCodeAmiChamp,
          majuscules: true,
          onValider: actif ? _ajouter : null,
        ),
        const SizedBox(height: 12),
        BoutonFanzine(
          libelle: l10n.compteAjouterAmi,
          icone: Icons.group_add,
          compact: true,
          fond: Couleurs.rose,
          onPressed: actif ? _ajouter : null,
        ),
        const SizedBox(height: 36),

        // Code de sauvegarde
        _Titre(l10n.compteSauvegardeTitre),
        const SizedBox(height: 6),
        Text(l10n.compteSauvegardeAide, style: textes.bodyMedium),
        const SizedBox(height: 14),
        if (code != null)
          Semantics(
            liveRegion: true,
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: Fanzine.boite(fond: Couleurs.rose),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.compteSauvegardeVoici,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  SelectableText(
                    code,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: policeTitres,
                      fontWeight: FontWeight.w800,
                      fontSize: 28,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: 10),
                  BoutonFanzine(
                    libelle: l10n.compteSauvegardeNote,
                    icone: Icons.check,
                    compact: true,
                    fond: Couleurs.blanc,
                    onPressed: _notifier.masquerCodeSauvegarde,
                  ),
                ],
              ),
            ),
          )
        else
          BoutonFanzine(
            libelle: l10n.compteSauvegardeCreer,
            icone: Icons.key,
            compact: true,
            fond: Couleurs.blanc,
            onPressed: actif
                ? () async {
                    final erreur = await _notifier.genererCodeSauvegarde();
                    if (context.mounted) _signaler(context, erreur);
                  }
                : null,
          ),
        const SizedBox(height: 44),

        // Suppression
        _Titre(l10n.compteSupprimerTitre),
        const SizedBox(height: 6),
        Text(l10n.compteSupprimerAide, style: textes.bodyMedium),
        const SizedBox(height: 12),
        BoutonFanzine(
          libelle: l10n.compteSupprimer,
          icone: Icons.delete_forever,
          compact: true,
          fond: Couleurs.rouge,
          onPressed: actif ? _supprimer : null,
        ),
      ],
    );
  }
}

/// Un échange dans la liste : à accepter, en attente, ou terminé.
/// Un duel : défi reçu ou envoyé, partie en cours ou terminée.
class _LigneDuel extends ConsumerWidget {
  const _LigneDuel({required this.duel, required this.actif});

  final ResumeDuel duel;
  final bool actif;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final d = duel;
    final notifier = ref.read(compteProvider.notifier);
    final recu = d.statut == StatutDuel.propose && d.role == RoleDuel.b;
    final texte = switch (d.statut) {
      StatutDuel.propose when recu => l10n.duelDefiRecu(d.pseudo),
      StatutDuel.propose => l10n.duelDefiEnvoye(d.pseudo),
      StatutDuel.enCours when d.monTour => l10n.duelTonTour(d.pseudo),
      StatutDuel.enCours => l10n.duelSonTour(d.pseudo),
      StatutDuel.fini when d.abandon => l10n.duelAbandonFin(
        d.gagne ?? false ? 'oui' : 'non',
        d.pseudo,
      ),
      StatutDuel.fini when d.gagne ?? false => l10n.duelGagne(d.pseudo),
      StatutDuel.fini => l10n.duelPerdu(d.pseudo),
      StatutDuel.refuse => l10n.duelRefuseLigne(d.pseudo),
      StatutDuel.annule => l10n.duelAnnuleLigne(d.pseudo),
    };

    Future<void> ouvrir() async {
      await context.push(Routes.duel(d.id));
      await notifier.rafraichirDuels();
    }

    Future<void> accepter() async {
      final erreur = await notifier.accepterDuel(d.id);
      if (!context.mounted) return;
      if (erreur != null) {
        _signaler(context, erreur);
      } else {
        await ouvrir();
      }
    }

    Future<void> quitter() async {
      final erreur = await notifier.quitterDuel(d.id);
      if (context.mounted) _signaler(context, erreur);
    }

    final ouvert = d.statut.ouvert;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Opacity(
        opacity: ouvert ? 1 : 0.6,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          decoration: Fanzine.boite(
            fond: d.monTour ? Couleurs.jaune : Couleurs.blanc,
            ombre: ouvert ? 4 : 0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.bolt, size: 24),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      texte,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              if (recu) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: BoutonFanzine(
                        libelle: l10n.duelAccepter,
                        compact: true,
                        fond: Couleurs.blanc,
                        onPressed: actif ? accepter : null,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: BoutonFanzine(
                        libelle: l10n.duelRefuser,
                        compact: true,
                        fond: Couleurs.rose,
                        onPressed: actif ? quitter : null,
                      ),
                    ),
                  ],
                ),
              ] else if (d.statut == StatutDuel.propose)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: Couleurs.encre,
                      minimumSize: const Size(
                        Fanzine.cibleMin,
                        Fanzine.cibleMin,
                      ),
                    ),
                    onPressed: actif ? quitter : null,
                    child: Text(
                      l10n.duelAnnuler,
                      style: const TextStyle(
                        decoration: TextDecoration.underline,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                )
              else if (d.statut != StatutDuel.refuse &&
                  d.statut != StatutDuel.annule) ...[
                const SizedBox(height: 10),
                BoutonFanzine(
                  libelle: d.monTour ? l10n.duelJouer : l10n.duelVoir,
                  icone: d.monTour ? Icons.play_arrow : Icons.visibility,
                  compact: true,
                  fond: d.monTour ? Couleurs.rouge : Couleurs.papier,
                  onPressed: ouvrir,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _LigneEchange extends ConsumerWidget {
  const _LigneEchange({required this.echange, required this.actif});

  final Echange echange;
  final bool actif;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final catalogue = ref.watch(catalogueProvider).value;
    String nom(String id) => catalogue?.carte(id)?.nom ?? id;
    final e = echange;
    final notifier = ref.read(compteProvider.notifier);
    final texte = e.recu
        ? l10n.echangeRecu(e.pseudo, nom(e.carteDonnee), nom(e.carteDemandee))
        : l10n.echangeEnvoye(
            e.pseudo,
            nom(e.carteDonnee),
            nom(e.carteDemandee),
          );
    final statut = switch (e.statut) {
      StatutEchange.enAttente => null,
      StatutEchange.accepte => l10n.echangeStatutAccepte,
      StatutEchange.refuse => l10n.echangeStatutRefuse,
      StatutEchange.annule => l10n.echangeStatutAnnule,
      StatutEchange.impossible => l10n.echangeStatutImpossible,
    };

    Future<void> repondre({required bool accepter}) async {
      final erreur = await notifier.repondreEchange(e.id, accepter: accepter);
      if (!context.mounted) return;
      final accepte = ref
          .read(compteProvider)
          .echanges
          .any((x) => x.id == e.id && x.statut == StatutEchange.accepte);
      _signaler(context, erreur, succes: accepte ? l10n.echangeAccepte : null);
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Opacity(
        opacity: e.enAttente ? 1 : 0.6,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          decoration: Fanzine.boite(
            fond: e.enAttente && e.recu ? Couleurs.jaune : Couleurs.blanc,
            ombre: e.enAttente ? 4 : 0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(texte, style: const TextStyle(fontWeight: FontWeight.w700)),
              if (statut != null) ...[
                const SizedBox(height: 4),
                Text(
                  statut,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ],
              if (e.enAttente && e.recu) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: BoutonFanzine(
                        libelle: l10n.echangeAccepter,
                        compact: true,
                        fond: Couleurs.blanc,
                        onPressed: actif
                            ? () => repondre(accepter: true)
                            : null,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: BoutonFanzine(
                        libelle: l10n.echangeRefuser,
                        compact: true,
                        fond: Couleurs.rose,
                        onPressed: actif
                            ? () => repondre(accepter: false)
                            : null,
                      ),
                    ),
                  ],
                ),
              ],
              if (e.enAttente && !e.recu)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: Couleurs.encre,
                      minimumSize: const Size(
                        Fanzine.cibleMin,
                        Fanzine.cibleMin,
                      ),
                    ),
                    onPressed: actif
                        ? () => notifier.annulerEchange(e.id)
                        : null,
                    child: Text(
                      l10n.echangeAnnuler,
                      style: const TextStyle(
                        decoration: TextDecoration.underline,
                        fontWeight: FontWeight.w700,
                      ),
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
