import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Retourne une carte en 3D entre [face] et [dos].
///
/// L'animation décore le changement : avec les animations désactivées dans le
/// téléphone, la carte change de face directement.
class CarteRetournable extends StatefulWidget {
  const CarteRetournable({
    required this.face,
    required this.dos,
    required this.montreFace,
    this.duree = const Duration(milliseconds: 520),
    super.key,
  });

  final Widget face;
  final Widget dos;

  /// `true` : la face est visible ; `false` : le dos.
  final bool montreFace;
  final Duration duree;

  @override
  State<CarteRetournable> createState() => _CarteRetournableState();
}

class _CarteRetournableState extends State<CarteRetournable>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controleur = AnimationController(
    vsync: this,
    duration: widget.duree,
    value: widget.montreFace ? 0 : 1,
  );

  @override
  void didUpdateWidget(CarteRetournable ancien) {
    super.didUpdateWidget(ancien);
    if (ancien.montreFace == widget.montreFace) return;
    final cible = widget.montreFace ? 0.0 : 1.0;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controleur.value = cible;
    } else {
      _controleur
          .animateTo(cible, curve: Curves.easeInOutCubic)
          .orCancel
          .ignore();
    }
  }

  @override
  void dispose() {
    _controleur.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controleur,
    builder: (context, _) {
      final angle = _controleur.value * math.pi;
      final premiereMoitie = angle <= math.pi / 2;
      final visible = premiereMoitie ? widget.face : widget.dos;
      return AnimatedSize(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
        alignment: Alignment.topCenter,
        child: Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0012)
            ..rotateY(premiereMoitie ? angle : angle - math.pi),
          child: visible,
        ),
      );
    },
  );
}

/// Reflet qui balaie la carte, pour les cartes rares et Actu.
class Brillance extends StatefulWidget {
  const Brillance({required this.child, this.active = true, super.key});

  final Widget child;
  final bool active;

  @override
  State<Brillance> createState() => _BrillanceState();
}

class _BrillanceState extends State<Brillance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controleur = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _mettreAJour();
  }

  @override
  void didUpdateWidget(Brillance ancien) {
    super.didUpdateWidget(ancien);
    _mettreAJour();
  }

  void _mettreAJour() {
    final doitBriller =
        widget.active && !MediaQuery.disableAnimationsOf(context);
    if (doitBriller && !_controleur.isAnimating) {
      _controleur.repeat().ignore();
    } else if (!doitBriller) {
      _controleur.stop();
    }
  }

  @override
  void dispose() {
    _controleur.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active) return widget.child;
    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _controleur,
              builder: (context, _) {
                // t va de -0,5 à 2 : le reflet traverse, puis une pause.
                final t = _controleur.value * 2.5 - 0.5;
                if (t < -0.15 || t > 1.15) return const SizedBox.expand();
                double borne(double v) => v.clamp(0, 1).toDouble();
                return DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      stops: [borne(t - 0.12), borne(t), borne(t + 0.12)],
                      colors: const [
                        Color(0x00FFFFFF),
                        Color(0x70FFFFFF),
                        Color(0x00FFFFFF),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
