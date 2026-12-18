import 'package:jeu_de_cartes/data/modeles/effet_jeu.dart';
import 'package:jeu_de_cartes/features/combat/moteur/etat_combat.dart';
import 'package:jeu_de_cartes/l10n/app_localizations.dart';

/// Phrase du journal pour un événement de combat (null : rien à dire).
String? texteEvenement(AppLocalizations l10n, Evenement ev) => switch (ev) {
  EvCartePosee(:final camp, :final carte) => l10n.evPose(
    camp.name,
    carte.carte.nom,
  ),
  EvActuActivee(:final carte) => l10n.evActu(carte.nom),
  EvActuAnnulee() => l10n.evActuAnnulee,
  EvAttaque(
    :final attaquant,
    :final attaque,
    :final cible,
    :final issue,
    :final degats,
    :final combo,
  ) =>
    switch (issue) {
      Issue.touche =>
        l10n.evAttaque(
              attaquant.carte.nom,
              attaque.nom,
              cible.carte.nom,
              degats,
            ) +
            (combo ? ' ${l10n.evCombo}' : ''),
      Issue.rate => l10n.evAttaqueRatee(attaquant.carte.nom, attaque.nom),
      Issue.bloque => l10n.evAttaqueBloquee(attaquant.carte.nom, attaque.nom),
      Issue.renvoye => l10n.evRenvoi(cible.carte.nom),
    },
  EvKo(:final carte) => l10n.evKo(carte.nom),
  EvSoin(:final carte, :final valeur) => l10n.evSoin(carte.nom, valeur),
  EvDegatsZone(:final carte, :final valeur) => l10n.evZone(carte.nom, valeur),
  EvBouclier(:final camp) => l10n.evBouclier(camp.name),
  EvEtourdi(:final camp) => l10n.evEtourdi(camp.name),
  EvBudget(:final camp, :final soi, :final adversaire) => l10n.evBudget(
    _signe(camp == Camp.joueur ? soi : adversaire),
    _signe(camp == Camp.joueur ? adversaire : soi),
  ),
  EvRappel(:final carte) => l10n.evRappel(carte.carte.nom),
  EvNouveauTour(:final camp, :final budget) => l10n.evNouveauTour(
    camp.name,
    budget,
  ),
};

String _signe(int n) => n > 0 ? '+$n' : (n < 0 ? '−${-n}' : '0');

/// Description courte d'une règle Actu, construite depuis les données.
String texteRegle(AppLocalizations l10n, RegleActu regle) => regle.cout != 0
    ? l10n.combatRegleActuCout(regle.type, regle.cout)
    : l10n.combatRegleActuPv(
        regle.type,
        regle.pv > 0 ? '+' : '−',
        regle.pv.abs(),
      );
