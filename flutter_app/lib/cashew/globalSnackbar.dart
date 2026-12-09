// Adapted from Cashew GPL-3.0, revision 9cfbe50. Lifecycle, queue re-entry and timer disposal hardened.
import 'dart:async';
import 'compat.dart';
import 'tappable.dart';
import 'textWidgets.dart';
import 'package:flutter/material.dart';
import 'package:pausable_timer/pausable_timer.dart';

class GlobalSnackbar extends StatefulWidget {
  const GlobalSnackbar({Key? key}) : super(key: key);

  @override
  State<GlobalSnackbar> createState() => GlobalSnackbarState();
}

class SnackbarMessage {
  final String title;
  String? description;
  IconData? icon;
  Duration timeout;
  VoidCallback? onTap;

  SnackbarMessage({
    this.title = "",
    this.description,
    this.icon,
    this.timeout = const Duration(milliseconds: 3500),
    this.onTap,
  });
}

class GlobalSnackbarState extends State<GlobalSnackbar>
    with TickerProviderStateMixin {
  PausableTimer? currentTimeout;
  late AnimationController _animationControllerY;
  late AnimationController _animationControllerX;
  double totalMovedNegative = 0;
  List<SnackbarMessage> currentQueue = [];
  SnackbarMessage? currentMessage;
  bool exiting = false;
  Timer? nextTimer;
  int generation = 0;

  post(SnackbarMessage message, {bool postIfQueue = true}) {
    if (!mounted || ((currentQueue.isNotEmpty || exiting) && !postIfQueue)) return;
    currentQueue.add(message);
    if (currentQueue.length <= 1 && !exiting) animateIn(message);
  }

  animateIn(SnackbarMessage message) {
    if (!mounted) return;
    generation++;
    exiting = false;
    nextTimer?.cancel();
    currentTimeout?.cancel();
    setState(() {
      currentMessage = currentQueue[0];
    });
    _animationControllerX.value = 0.5;
    _animationControllerY.animateTo(0.5,
        curve: ElasticOutCurve(0.8),
        duration: Duration(
            milliseconds:
                ((_animationControllerY.value - 0.5).abs() * 800 + 900)
                    .toInt()));
    currentTimeout = PausableTimer(message.timeout, () {
      animateOut();
    });
    currentTimeout?.start();
  }

  void animateOut() {
    if (!mounted || exiting || currentMessage == null) return;
    exiting = true;
    final token = ++generation;
    currentTimeout?.cancel();
    currentTimeout = null;
    final animation = _animationControllerY.animateTo(0,
        curve: Curves.elasticOut,
        duration: Duration(milliseconds:
            ((_animationControllerY.value - 0.5).abs() * 800 + 2000).toInt()));
    if (currentQueue.isNotEmpty) currentQueue.removeAt(0);
    nextTimer?.cancel();
    nextTimer = Timer(const Duration(milliseconds: 150), () {
      if (!mounted || generation != token) return;
      if (currentQueue.isNotEmpty) animateIn(currentQueue.first);
    });
    animation.whenComplete(() {
      if (!mounted || generation != token) return;
      exiting = false;
      if (currentQueue.isNotEmpty) {
        animateIn(currentQueue.first);
      } else {
        setState(() => currentMessage = null);
      }
    });
  }

  @override
  void dispose() {
    generation++;
    currentTimeout?.cancel();
    nextTimer?.cancel();
    _animationControllerX.dispose();
    _animationControllerY.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();

    _animationControllerY = AnimationController(
        vsync: this, duration: Duration(milliseconds: 1000));
    _animationControllerX = AnimationController(
        vsync: this, duration: Duration(milliseconds: 1000));
  }

  _onPointerMove(PointerMoveEvent ptr) {
    if (exiting || currentMessage == null) return;
    if (ptr.delta.dy <= 0) {
      totalMovedNegative += ptr.delta.dy;
    }
    if (_animationControllerY.value <= 0.5) {
      _animationControllerY.value += ptr.delta.dy / 400;
    } else {
      _animationControllerY.value +=
          ptr.delta.dy / (2000 * _animationControllerY.value * 8);
    }
    _animationControllerX.value +=
        ptr.delta.dx / (1000 + (_animationControllerX.value - 0.5).abs() * 100);

    currentTimeout?.pause();
  }

  _onPointerUp(PointerUpEvent event) {
    if (exiting || currentMessage == null) return;
    if (totalMovedNegative <= -200) {
      // if user drags it around but has a net negative, swipe up
      animateOut();
    } else if (_animationControllerY.value <= 0.4) {
      // it is swiped up
      animateOut();
    } else {
      _animationControllerY.animateTo(0.5,
          curve: Curves.elasticOut,
          duration: Duration(
              milliseconds:
                  ((_animationControllerY.value - 0.5).abs() * 800 + 700)
                      .toInt()));

      currentTimeout?.start();
    }

    _animationControllerX.animateTo(0.5,
        curve: Curves.elasticOut,
        duration: Duration(
            milliseconds:
                ((_animationControllerX.value - 0.5).abs() * 800 + 700)
                    .toInt()));
    totalMovedNegative = 0;
  }

  @override
  Widget build(BuildContext context) {
    if (currentMessage == null) return const SizedBox.shrink();
    return AnimatedBuilder(
      animation: _animationControllerX,
      builder: (context, child) {
        return child!;
      },
      child: AnimatedBuilder(
        animation: _animationControllerY,
        builder: (context, child) {
          return Transform.translate(
            offset: Offset(
                (_animationControllerX.value - 0.5) * 100,
                (_animationControllerY.value - 0.5) * 400 +
                    MediaQuery.viewPaddingOf(context).top +
                    10),
            child: child,
          );
        },
        child: Listener(
          onPointerMove: (ptr) => {_onPointerMove(ptr)},
          onPointerUp: (ptr) => {_onPointerUp(ptr)},
          onPointerCancel: (_) { totalMovedNegative = 0; currentTimeout?.start(); },
          child: Center(
            child: Align(
              alignment: AlignmentDirectional.topCenter,
              child: Container(
                constraints: const BoxConstraints(maxWidth: 560),
                margin: EdgeInsetsDirectional.symmetric(horizontal: 15),
                decoration: BoxDecoration(boxShadow: [
                  BoxShadow(
                    color: Theme.of(context).brightness == Brightness.light
                        ? getColor(context, "shadowColorLight")
                        : Colors.black.withOpacity(0.1),
                    blurRadius: 15,
                    offset: Offset(0, 0),
                    spreadRadius: 2,
                  ),
                ]),
                child: Tappable(
                    hasOpacity: false,
                    onTap: () {
                      if (!exiting && currentMessage?.onTap != null) {
                        currentMessage?.onTap!();
                        animateOut();
                      }
                    },
                    borderRadius: 13,
                    color: appStateSettings["materialYou"]
                        ? dynamicPastel(context,
                            Theme.of(context).colorScheme.secondaryContainer,
                            amountLight: 1, amountDark: 0.4)
                        : getColor(context, "lightDarkAccent"),
                    child: Padding(
                      padding: EdgeInsetsDirectional.only(
                        start: 12,
                        end: currentMessage?.icon == null ? 12 : 17,
                        top: 8,
                        bottom: 8,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            mainAxisAlignment: MainAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              currentMessage?.icon == null
                                  ? SizedBox.shrink()
                                  : Padding(
                                      padding: const EdgeInsetsDirectional.only(
                                          end: 10),
                                      child: Icon(
                                        currentMessage?.icon,
                                        size: 33,
                                      ),
                                    ),
                              Flexible(
                                child: Column(
                                  crossAxisAlignment:
                                      currentMessage?.icon == null
                                          ? CrossAxisAlignment.center
                                          : CrossAxisAlignment.start,
                                  mainAxisAlignment:
                                      currentMessage?.icon == null
                                          ? MainAxisAlignment.center
                                          : MainAxisAlignment.start,
                                  children: [
                                    TextFont(
                                      text: currentMessage?.title ?? "",
                                      textAlign: currentMessage?.icon == null
                                          ? TextAlign.center
                                          : TextAlign.start,
                                      fontSize: 15,
                                      maxLines: 3,
                                    ),
                                    currentMessage?.description == null
                                        ? SizedBox.shrink()
                                        : TextFont(
                                            maxLines: 5,
                                            text: currentMessage?.description ??
                                                "",
                                            textAlign:
                                                currentMessage?.icon == null
                                                    ? TextAlign.center
                                                    : TextAlign.start,
                                            fontSize: 13,
                                          ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    )),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
