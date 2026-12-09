// Adapted from Cashew GPL-3.0, revision 9cfbe50, PageFrameworkSliverAppBar and its helpers.
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'compat.dart';
import 'openBottomSheet.dart';
import 'animatedExpanded.dart';
import 'textWidgets.dart';
class PageFrameworkSliverAppBar extends StatelessWidget {
  const PageFrameworkSliverAppBar({
    Key? key,
    this.title = "",
    this.capitalizeTitle = true,
    this.titleWidget,
    this.appBarBackgroundColor,
    this.appBarBackgroundColorStart,
    this.backButton = true,
    this.subtitle = null,
    this.subtitleSize = null,
    this.subtitleAnimationSpeed,
    this.onBottomReached,
    this.pinned = true,
    this.subtitleAlignment = AlignmentDirectional.bottomCenter,
    // this.customTitleBuilder,
    this.animationControllerOpacity,
    this.animationControllerShift,
    this.actions,
    this.textColor,
    this.onBackButton,
    this.expandedHeight,
    this.bottom,
    this.centeredTitle,
    this.centeredTitleSmall,
    this.belowAppBarPaddingWhenCenteredTitleSmall,
    this.forceBackgroundColors = false,
  }) : super(key: key);

  final String title;
  final bool capitalizeTitle;
  final Widget? titleWidget;
  final Color? appBarBackgroundColor;
  final bool backButton;
  final Color? appBarBackgroundColorStart;
  final Widget? subtitle;
  final double? subtitleSize;
  final double? subtitleAnimationSpeed;
  final VoidCallback? onBottomReached;
  final bool pinned;
  final AlignmentGeometry subtitleAlignment;
  // final Function(AnimationController _animationController)? customTitleBuilder;
  final AnimationController? animationControllerOpacity;
  final AnimationController? animationControllerShift;
  final List<Widget>? actions;
  final Color? textColor;
  final VoidCallback? onBackButton;
  final double? expandedHeight;
  final double collapsedHeight = 56;
  final PreferredSizeWidget? bottom;
  final bool? centeredTitle;
  final bool? centeredTitleSmall;
  final double? belowAppBarPaddingWhenCenteredTitleSmall;
  final bool forceBackgroundColors;
  @override
  Widget build(BuildContext context) {
    bool backButtonEnabled =
        ModalRoute.of(context)?.isFirst == false && backButton;
    bool centeredTitleWithDefault = centeredTitle ??
        getCenteredTitle(
            context: context, backButtonEnabled: backButtonEnabled);
    bool centeredTitleSmallWithDefault = centeredTitleSmall ??
        getCenteredTitleSmall(
            context: context, backButtonEnabled: backButtonEnabled);

    if ((expandedHeight != null && expandedHeight! <= collapsedHeight) ||
        centeredTitleSmallWithDefault ||
        appStateSettings["forceSmallHeader"] == true) {
      final theme=Theme.of(context);
      return SliverAppBar(
        pinned:true, floating:false, snap:false,
        automaticallyImplyLeading:false, toolbarHeight:collapsedHeight,
        backgroundColor:appBarBackgroundColorStart??theme.scaffoldBackgroundColor,
        surfaceTintColor:Colors.transparent,
        elevation:0, scrolledUnderElevation:0,
        centerTitle:centeredTitleSmallWithDefault,
        titleSpacing:backButtonEnabled?0:18,
        leading:backButtonEnabled?IconButton(
          tooltip:'Назад',onPressed:(){
            if(appStateSettings["closeNavigationHapticFeedback"]==true)HapticFeedback.mediumImpact();
            if(onBackButton!=null){onBackButton!();}else{Navigator.maybePop(context);}
          },icon:Icon(getPlatform()==PlatformOS.isIOS?Symbols.chevron_left_rounded:Symbols.arrow_back_rounded),
        ):null,
        title:titleWidget??TextFont(text:title,fontSize:21,fontWeight:FontWeight.w600,maxLines:1,
          textColor:textColor??theme.colorScheme.onSurface),
        actions:actions, bottom:bottom,
      );
    }
    Widget appBar = SliverAppBar(
      surfaceTintColor: Colors.transparent,
      bottom: bottom,
      shadowColor: getPlatform() == PlatformOS.isIOS
          ? Colors.transparent
          : Theme.of(context).shadowColor.withAlpha(130),
      leading: backButtonEnabled == true && animationControllerOpacity != null
          ? FadeTransition(
              opacity: animationControllerOpacity!,
              child: IconButton(
                tooltip: 'Назад',
                onPressed: () {
                  if (appStateSettings["closeNavigationHapticFeedback"] ==
                      true) {
                    HapticFeedback.mediumImpact();
                  }

                  if (onBackButton != null)
                    onBackButton!();
                  else
                    Navigator.maybePop(context);
                },
                icon: Icon(
                  getPlatform() == PlatformOS.isIOS ? Symbols.chevron_left_rounded : Symbols.arrow_back_rounded,
                  color: getColor(context, "black"),
                ),
              ),
            )
          : null,
      automaticallyImplyLeading:false,
      elevation:0,scrolledUnderElevation:0,
      backgroundColor: calculateAppBarBGColor(
        context: context,
        appBarBackgroundColor: appBarBackgroundColor,
        centeredTitleSmall: centeredTitleSmallWithDefault,
      ),
      floating: false,
      pinned: enableDoubleColumn(context) ? true : pinned,
      expandedHeight: centeredTitleSmallWithDefault
          ? 0
          : getExpandedHeaderHeight(context, expandedHeight),
      collapsedHeight: collapsedHeight,
      actions: actions,
      flexibleSpace: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
        // print('constraints=' + constraints.toString());
        double expandedHeightCalculated =
            getExpandedHeaderHeight(context, expandedHeight);
        double percent = expandedHeightCalculated<=collapsedHeight?1:1 -
            (constraints.biggest.height -
                    collapsedHeight -
                    MediaQuery.paddingOf(context).top) /
                (expandedHeightCalculated - collapsedHeight);
        if (collapsedHeight == expandedHeightCalculated || centeredTitleSmallWithDefault) percent = 1;
        percent = percent.clamp(0.0,1.0).toDouble();
        String titleString = capitalizeTitle ? title : title;
        return FlexibleSpaceBar(
          expandedTitleScale:1.13,
          centerTitle: centeredTitleWithDefault,
          titlePadding: EdgeInsetsDirectional.only(start:18,end:18+(actions?.length??0)*48*percent,bottom:15),
          title: MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(1.0)),
            child: Transform.translate(
              offset: centeredTitleWithDefault
                  ? Offset(
                      0,
                      centeredTitleSmallWithDefault
                          ? (enableDoubleColumn(context) ? -1.3 : -3.3)
                          : 0)
                  //  Offset(0, -(1 - percent) * 40)
                  : Offset(
                      ((Directionality.of(context) == TextDirection.rtl ? -1 : 1)) *
                          (backButtonEnabled ? 46 * percent : 10 * percent),
                      -(subtitleSize ?? 0) * (1 - percent) + -0.5 * percent,
                    ),
              child: Transform.scale(
                scale: 1,
                child: titleWidget ??
                    AnimatedSizeSwitcher(
                      child: TextFont(
                        key: ValueKey(titleString),
                        text: titleString,
                        fontSize: centeredTitleSmallWithDefault
                            ? (enableDoubleColumn(context) ? 19 : 16)
                            : 22,
                        fontWeight: FontWeight.bold,
                        textColor: textColor == null
                            ? Theme.of(context).colorScheme.onSecondaryContainer
                            : textColor,
                        textAlign: centeredTitleWithDefault
                            ? TextAlign.center
                            : TextAlign.start,
                      ),
                    ),
              ),
            ),
          ),
          background: Stack(
            children: [
              ...getAppBarBackgroundColorLayers(
                // If it is collapsed - there is no percent!
                // we need to rely on the animation controller values
                animationControllerOpacity:
                    centeredTitleSmallWithDefault == false &&
                            centeredTitleWithDefault == false
                        ? null
                        : animationControllerOpacity,
                percent: percent,
                appBarBackgroundColor: appBarBackgroundColor,
                appBarBackgroundColorStart: appBarBackgroundColorStart,
                centeredTitle: centeredTitleWithDefault,
                centeredTitleSmall: centeredTitleSmallWithDefault,
                context: context,
                forceBackgroundColors: forceBackgroundColors,
              ),
              subtitle != null &&
                      centeredTitleSmallWithDefault == false &&
                      centeredTitleWithDefault == false
                  ? Builder(builder: (context) {
                      double expandedHeightHeaderPercent =
                          getExpandedHeaderHeight(context, expandedHeight);
                      expandedHeightHeaderPercent =
                          (expandedHeightHeaderPercent - 100) / 100;
                      // print(expandedHeightHeaderPercent * 150 + 50);
                      return Transform.translate(
                          offset: Offset(
                            0,
                            -(percent) *
                                (subtitleAnimationSpeed ?? 100) *
                                (expandedHeightHeaderPercent * 150 + 50) /
                                200,
                          ),
                          child: Align(
                            alignment: centeredTitleWithDefault
                                ? AlignmentDirectional.bottomCenter
                                : subtitleAlignment,
                            child: Opacity(
                              opacity: 1 - clampDouble(percent, 0, 0.5) * 2,
                              child: Padding(
                                padding: const EdgeInsetsDirectional.symmetric(
                                    horizontal: 20, vertical: 0),
                                child: Transform.translate(
                                  offset: Offset(0, -4),
                                  child: subtitle,
                                ),
                              ),
                            ),
                          ));
                    })
                  : SizedBox(),
            ],
          ),
        );
      }),
      // shape: RoundedRectangleBorder(
      //   borderRadius: BorderRadiusDirectional.vertical(
      //     bottom: getWidthNavigationSidebar(context) > 0
      //         ? Radius.circular(0)
      //         : Radius.circular(15),
      //   ),
      // ),
    );

    if (belowAppBarPaddingWhenCenteredTitleSmall == 0 ||
        belowAppBarPaddingWhenCenteredTitleSmall == null) {
      return appBar;
    }
    return SliverPadding(
      padding: EdgeInsetsDirectional.only(
          bottom: centeredTitleSmallWithDefault
              ? belowAppBarPaddingWhenCenteredTitleSmall ?? 10
              : 0),
      sliver: appBar,
    );
  }
}

Color calculateAppBarBGColor({
  required BuildContext context,
  required Color? appBarBackgroundColor,
  required bool centeredTitleSmall,
}) {
  Color appBarBGColorCalculated = appBarBackgroundColor == null
      ? Theme.of(context).colorScheme.secondaryContainer
      : appBarBackgroundColor;
  if (centeredTitleSmall && getPlatform() == PlatformOS.isIOS) {
    appBarBGColorCalculated =
        appBarBackgroundColor ?? Theme.of(context).colorScheme.background;
  }
  return appBarBGColorCalculated;
}

List<Widget> getAppBarBackgroundColorLayers({
  required BuildContext context,
  required Color? appBarBackgroundColor,
  required Color? appBarBackgroundColorStart,
  required bool centeredTitle,
  required bool centeredTitleSmall,
  // Supply one of (animationControllerOpacity or percent)
  required AnimationController? animationControllerOpacity,
  required double? percent,
  bool forceBackgroundColors = false,
}) {
  // animationControllerOpacity does from top:1 to bottom: 0
  // and to make it into a percent: we use (animationControllerOpacity.value - 0.5) / 0.5
  Color appBarBGColorCalculated = calculateAppBarBGColor(
    context: context,
    appBarBackgroundColor: appBarBackgroundColor,
    centeredTitleSmall: centeredTitleSmall,
  );
  return [
    Container(
      color: appBarBackgroundColor ?? Theme.of(context).colorScheme.background,
      // Fixes backdrop not fading correctly when using Impeller (iOS - Flutter v3.13)
      width: MediaQuery.sizeOf(context).width,
      height: MediaQuery.sizeOf(context).height - 1,
    ),
    centeredTitleSmall && appBarBackgroundColorStart == null
        ? SizedBox.shrink()
        : Container(
            // Fixes backdrop not fading correctly when using Impeller (iOS - Flutter v3.13)
            width: MediaQuery.sizeOf(context).width,
            height: MediaQuery.sizeOf(context).height - 1,

            color: appBarBackgroundColorStart == null
                ? Theme.of(context).colorScheme.background
                : appBarBackgroundColorStart,
          ),
    (animationControllerOpacity != null ||
                percent != null ||
                forceBackgroundColors) &&
            centeredTitleSmall
        ? Builder(
            builder: (context) {
              Widget container = Container(
                // Fixes backdrop not fading correctly when using Impeller (iOS - Flutter v3.13)
                width: MediaQuery.sizeOf(context).width,
                height: MediaQuery.sizeOf(context).height - 1,

                color: forceBackgroundColors || appBarBackgroundColor == null
                    ? dynamicPastel(
                        context,
                        Theme.of(context).colorScheme.secondaryContainer,
                        amount: appStateSettings["materialYou"] ? 0.4 : 0.55,
                      )
                    : appBarBackgroundColor,
              );
              return forceBackgroundColors
                  ? container
                  : animationControllerOpacity != null
                      ? AnimatedBuilder(
                          animation: animationControllerOpacity,
                          builder: (_, child) {
                            return Opacity(
                              opacity: clampDouble(
                                  (animationControllerOpacity.value - 0.5) /
                                      0.5,
                                  0,
                                  1),
                              child: child,
                            );
                          },
                          child: container,
                        )
                      : percent != null
                          ? Opacity(
                              opacity: clampDouble(percent, 0, 1),
                              child: container,
                            )
                          : SizedBox.shrink();
            },
          )
        : SizedBox.shrink(),
    (animationControllerOpacity != null ||
                percent != null ||
                forceBackgroundColors) &&
            centeredTitleSmall == false
        ? Builder(
            builder: (context) {
              Widget container = Container(
                // Fixes backdrop not fading correctly when using Impeller (iOS - Flutter v3.13)
                width: MediaQuery.sizeOf(context).width,
                height: MediaQuery.sizeOf(context).height - 1,

                color: appBarBGColorCalculated,
              );
              return forceBackgroundColors
                  ? container
                  : animationControllerOpacity != null
                      ? AnimatedBuilder(
                          animation: animationControllerOpacity,
                          builder: (_, child) {
                            return Opacity(
                              opacity: clampDouble(
                                (animationControllerOpacity.value - 0.5) / 0.5,
                                0,
                                1,
                              ),
                              child: child,
                            );
                          },
                          child: container,
                        )
                      : percent != null
                          ? Opacity(
                              opacity: clampDouble(percent, 0, 1),
                              child: container,
                            )
                          : SizedBox.shrink();
            },
          )
        : SizedBox.shrink(),
    (animationControllerOpacity != null ||
                percent != null ||
                forceBackgroundColors) &&
            centeredTitleSmall &&
            getPlatform() == PlatformOS.isIOS
        ? Builder(
            builder: (context) {
              Widget container = Align(
                alignment: AlignmentDirectional.bottomCenter,
                child: Container(
                  height: 1.2,
                  color: dynamicPastel(
                    context,
                    forceBackgroundColors || appBarBackgroundColor == null
                        ? dynamicPastel(context,
                            Theme.of(context).colorScheme.secondaryContainer,
                            amount:
                                appStateSettings["materialYou"] ? 0.4 : 0.55)
                        : appBarBackgroundColor,
                    inverse: true,
                    amount: 0.05,
                  ),
                ),
              );
              return forceBackgroundColors
                  ? container
                  : animationControllerOpacity != null
                      ? AnimatedBuilder(
                          animation: animationControllerOpacity,
                          builder: (_, child) {
                            return Opacity(
                              opacity: clampDouble(
                                  (animationControllerOpacity.value - 0.5) /
                                      0.5,
                                  0,
                                  1),
                              child: child,
                            );
                          },
                          child: container,
                        )
                      : percent != null
                          ? Opacity(
                              opacity: clampDouble(percent, 0, 1),
                              child: container,
                            )
                          : SizedBox.shrink();
            },
          )
        : SizedBox.shrink(),
  ];
}

List<Widget> pushActionsTogether(BuildContext context, List<Widget>? actions) {
  return (actions ?? []).asMap().entries.map((action) {
    int idx = action.key;
    int length = (actions ?? []).length;
    Widget widget = action.value;
    double offsetX = (length - 1 - idx) * 7;
    return Transform.translate(
      offset: Offset(Directionality.of(context) == TextDirection.rtl ? -offsetX : offsetX, 0),
      child: widget,
    );
  }).toList();
}

// Only blur if iOS
class BlurBehindAppBar extends StatelessWidget {
  const BlurBehindAppBar({required this.child, super.key});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (getPlatform() != PlatformOS.isIOS) return child;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
        child: child,
      ),
    );
  }
}

// Small blur, used behind popups on iOS
class BlurBehind extends StatelessWidget {
  const BlurBehind({required this.child, super.key});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (getPlatform() != PlatformOS.isIOS) return child;
    return ClipRRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 0.5, sigmaY: 0.5),
        child: child,
      ),
    );
  }
}

double MIN_HEIGHT_FOR_HEADER = 700;
double MAX_HEIGHT_FOR_HEADER = 855;

bool getCenteredTitle(
    {required BuildContext context, required bool backButtonEnabled}) {
  if (getCenteredTitleSmall(
          context: context, backButtonEnabled: backButtonEnabled) ==
      true) {
    return true;
  } else if (enableDoubleColumn(context)) {
    return true;
  }
  return false;
}

bool getCenteredTitleSmall(
    {required BuildContext context, required bool backButtonEnabled}) {
  if (backButtonEnabled &&
      (MediaQuery.sizeOf(context).height <= MIN_HEIGHT_FOR_HEADER ||
          appStateSettings["forceSmallHeader"] == true)) {
    return true;
  } else if (backButtonEnabled && getPlatform() == PlatformOS.isIOS) {
    return true;
  }
  return false;
}

double getExpandedHeaderHeight(
    BuildContext context, double? expandedHeightPassed,
    {bool? isHomePageSpace}) {
  if (expandedHeightPassed != null) return expandedHeightPassed;
  double height = MediaQuery.sizeOf(context).height;

  double minHeaderHeight = getPlatform() == PlatformOS.isIOS
      ? isHomePageSpace == true
          ? 0
          : 88
      : 88;
  double maxHeaderHeight = getPlatform() == PlatformOS.isIOS
      ? isHomePageSpace == true
          ? 0
          : 104
      : 104;

  if (height >= MAX_HEIGHT_FOR_HEADER &&
      appStateSettings["forceSmallHeader"] != true) {
    return maxHeaderHeight;
  } else if (height <= MIN_HEIGHT_FOR_HEADER ||
      appStateSettings["forceSmallHeader"] == true) {
    return minHeaderHeight;
  } else {
    double heightPercentage = (height - MIN_HEIGHT_FOR_HEADER) /
        (MAX_HEIGHT_FOR_HEADER - MIN_HEIGHT_FOR_HEADER);
    double expandedHeaderHeight = minHeaderHeight +
        heightPercentage * (maxHeaderHeight - minHeaderHeight);
    return expandedHeaderHeight;
  }
}
