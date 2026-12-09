// Extracted from Cashew GPL-3.0, revision 9cfbe50, widgets/budgetContainer.dart. Lifecycle guard added.
import 'package:flutter/material.dart';
import 'compat.dart';
class AnimatedProgress extends StatefulWidget {
  const AnimatedProgress({
    required this.percent,
    required this.large,
    required this.color,
    required this.getPercentText,
    this.otherPercent = 0,
    super.key,
  });

  final double percent;
  final bool large;
  final Color color;
  final Function(Color color)? getPercentText;
  final double otherPercent;

  @override
  State<AnimatedProgress> createState() => _AnimatedProgressState();
}

class _AnimatedProgressState extends State<AnimatedProgress> {
  bool animateIn = false;
  bool fadeIn = false;
  Future? _future;
  @override
  void initState() {
    Future.delayed(Duration.zero, () {
      if (!mounted) return;
      setState(() {
        animateIn = true;
      });
    });
    _future = Future.delayed(Duration(milliseconds: 500), () {
      if (mounted)
        setState(() {
          fadeIn = true;
        });
    });
    super.initState();
  }

  @override
  void dispose() {
    _future = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    double percent = widget.percent == double.infinity ||
            widget.percent == double.negativeInfinity ||
            widget.otherPercent == double.infinity ||
            widget.otherPercent == double.negativeInfinity ||
            widget.percent <= 0
        ? 0
        : widget.percent;
    return Stack(
      children: [
        AnimatedFractionallySizedBox(
          duration: Duration(milliseconds: 1500),
          curve: Curves.easeInOutCubic,
          heightFactor: 1,
          widthFactor: animateIn ? (percent > 100 ? 1 : percent / 100) : 0,
          child: Stack(
            children: [
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadiusDirectional.circular(0),
                  color: lightenPastel(widget.color, amount: 0.6),
                ),
              ),
              // there are no other shared category entries from other users - it is all by the current user
              AnimatedOpacity(
                opacity: widget.otherPercent >= 99.99999 ? 0 : 1,
                duration: Duration(milliseconds: 500),
                child: AnimatedFractionallySizedBox(
                  duration: Duration(milliseconds: 1500),
                  curve: Curves.easeInOutCubic,
                  heightFactor: 1,
                  widthFactor: animateIn
                      ? (widget.otherPercent > 100
                          ? 1
                          : widget.otherPercent / 100)
                      : 0,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadiusDirectional.circular(20),
                      color: dynamicPastel(context, widget.color,
                              amountDark: 0.1, amountLight: 0.3)
                          .withOpacity(0.8),
                    ),
                  ),
                ),
              ),
              if (widget.getPercentText != null)
                AnimatedOpacity(
                  opacity: percent > 40
                      ? fadeIn
                          ? 1
                          : 0
                      : 0,
                  duration: Duration(milliseconds: 500),
                  child: widget.getPercentText!(
                    darkenPastel(widget.color, amount: 0.6),
                  ),
                ),
            ],
          ),
        ),

        // This adds a rounded corner when the percent is small
        percent / 100 < 0.05
            ? AnimatedContainer(
                curve: Curves.easeInOutCubic,
                duration: Duration(milliseconds: 1500),
                width: animateIn
                    ? percent / 100 <= 0
                        ? 0
                        : widget.large
                            ? 15
                            : 10
                    : 0,
                color: lightenPastel(widget.color, amount: 0.6),
              )
            : SizedBox.shrink()
      ],
    );
  }
}

