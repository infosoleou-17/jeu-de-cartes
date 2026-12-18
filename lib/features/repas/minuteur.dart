import 'package:flutter/services.dart';
import 'package:jeu_de_cartes/l10n/l10n.dart';
import 'package:jeu_de_cartes/theme/app_theme.dart';
import 'package:jeu_de_cartes/theme/couleurs.dart';
import 'package:material_ui/material_ui.dart';

/// Format « 1:05 » d'une durée.
String formatMinuteur(Duration d) {
  final secondes = d.inSeconds;
  return '${secondes ~/ 60}:${(secondes % 60).toString().padLeft(2, '0')}';
}

/// Grand compte à rebours, lisible de loin. Un tap le met en pause.
///
/// Le temps qui passe est une information, pas une décoration : il continue
/// de défiler même quand les animations sont réduites sur le téléphone.
class Minuteur extends StatefulWidget {
  const Minuteur({required this.duree, this.onFini, super.key});

  final Duration duree;

  /// Appelé quand le temps est écoulé.
  final VoidCallback? onFini;

  @override
  State<Minuteur> createState() => _MinuteurState();
}

class _MinuteurState extends State<Minuteur>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controleur =
      AnimationController(vsync: this, duration: widget.duree)
        ..addStatusListener((statut) {
          if (statut == AnimationStatus.completed) {
            HapticFeedback.heavyImpact().ignore();
            widget.onFini?.call();
          }
        });

  @override
  void initState() {
    super.initState();
    _controleur.forward().ignore();
  }

  @override
  void dispose() {
    _controleur.dispose();
    super.dispose();
  }

  void _basculer() {
    setState(() {
      if (_controleur.isAnimating) {
        _controleur.stop();
      } else if (!_controleur.isCompleted) {
        _controleur.forward().ignore();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AnimatedBuilder(
      animation: _controleur,
      builder: (context, _) {
        final restant = widget.duree * (1 - _controleur.value);
        // Arrondi au-dessus : on affiche 0:01 jusqu'au dernier moment.
        final affiche = Duration(
          seconds: (restant.inMilliseconds / 1000).ceil(),
        );
        final fini = _controleur.isCompleted;
        final enPause = !_controleur.isAnimating && !fini;
        final urgent = !fini && affiche.inSeconds <= 10;
        final fond = fini
            ? Couleurs.rouge
            : (urgent ? Couleurs.rose : Couleurs.blanc);

        return Semantics(
          button: !fini,
          label: fini
              ? l10n.repasTempsEcoule
              : l10n.repasMinuteurRestant(formatMinuteur(affiche)),
          hint: fini
              ? null
              : (enPause
                    ? l10n.repasMinuteurReprendre
                    : l10n.repasMinuteurPause),
          excludeSemantics: true,
          child: GestureDetector(
            onTap: fini ? null : _basculer,
            child: Container(
              constraints: const BoxConstraints(minHeight: Fanzine.cibleMin),
              decoration: Fanzine.boite(fond: fond, ombre: 5),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(Fanzine.rayon - 1),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 8, 14, 6),
                      child: Row(
                        children: [
                          Icon(
                            fini
                                ? Icons.alarm
                                : (enPause ? Icons.play_arrow : Icons.pause),
                            size: 30,
                            color: Couleurs.encre,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              fini
                                  ? l10n.repasTempsEcoule.toUpperCase()
                                  : (enPause
                                        ? l10n.repasMinuteurEnPause
                                              .toUpperCase()
                                        : l10n.repasMinuteur.toUpperCase()),
                              style: const TextStyle(
                                fontFamily: policeTitres,
                                fontWeight: FontWeight.w800,
                                fontSize: 17,
                                color: Couleurs.encre,
                              ),
                            ),
                          ),
                          if (!fini)
                            Text(
                              formatMinuteur(affiche),
                              style: const TextStyle(
                                fontFamily: policeTitres,
                                fontWeight: FontWeight.w800,
                                fontSize: 40,
                                height: 1,
                                color: Couleurs.encre,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (!fini)
                      SizedBox(
                        height: 8,
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: FractionallySizedBox(
                            widthFactor: 1 - _controleur.value,
                            heightFactor: 1,
                            child: const ColoredBox(color: Couleurs.encre),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
