// Cashew GPL-3.0, revision 9cfbe50.
import 'package:flutter/material.dart';
class AnimatedScaleOpacity extends StatelessWidget {
  const AnimatedScaleOpacity(
      {required this.child,
      required this.animateIn,
      this.duration = const Duration(milliseconds: 500),
      this.durationOpacity = const Duration(milliseconds: 100),
      this.alignment = AlignmentDirectional.center,
      this.curve = Curves.easeInOutCubicEmphasized,
      super.key});
  final Widget child;
  final bool animateIn;
  final Duration duration;
  final Duration durationOpacity;
  final AlignmentDirectional alignment;
  final Curve curve;

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      duration: durationOpacity,
      opacity: animateIn ? 1 : 0,
      child: AnimatedScale(
        scale: animateIn ? 1 : 0,
        duration: duration,
        curve: curve,
        child: child,
        alignment: alignment.resolve(Directionality.of(context)),
      ),
    );
  }
}

