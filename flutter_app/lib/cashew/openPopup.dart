// Adapted from Cashew GPL-3.0, revision 9cfbe50, widgets/openPopup.dart.
import 'package:flutter/material.dart';
import 'compat.dart';
import 'button.dart';
import 'openBottomSheet.dart';
import 'textWidgets.dart';
Future<T?> openPopup<T extends Object?>(
  BuildContext context, {
  IconData? icon,
  double? iconScale,
  String? title,
  String? subtitle,
  String? description,
  Widget? descriptionWidget,
  Widget? beforeDescriptionWidget,
  String? onSubmitLabel,
  String? onCancelLabel,
  String? onExtraLabel,
  String? onExtraLabel2,
  VoidCallback? onSubmit,
  VoidCallback? onCancel,
  Function(BuildContext context)? onCancelWithBoxContext,
  VoidCallback? onExtra,
  VoidCallback? onExtra2,
  bool barrierDismissible = true,
}) {
  FocusScope.of(context).unfocus();
  return showGeneralDialog(
    context: context,
    useRootNavigator: false,
    barrierDismissible: barrierDismissible,
    barrierColor: Colors.black.withOpacity(0.4),
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    transitionBuilder: (_, anim, __, child) {
      Tween<double> tween;
      if (anim.status == AnimationStatus.reverse) {
        tween = Tween(begin: 0.9, end: 1);
      } else {
        tween = Tween(begin: 0.95, end: 1);
      }
      return ScaleTransition(
        scale: tween.animate(
            new CurvedAnimation(parent: anim, curve: Curves.easeInOutQuart)),
        child: FadeTransition(
          opacity: anim,
          child: child,
        ),
      );
    },
    transitionDuration: Duration(milliseconds: 200),
    pageBuilder: (_, __, ___) {
      double borderRadius = getPlatform() == PlatformOS.isIOS ? 10 : 25;
      Color tertiaryButtonColor = appStateSettings["materialYou"] == false &&
              Theme.of(context).brightness == Brightness.light
          ? dynamicPastel(context, Theme.of(context).colorScheme.tertiary,
              amount: 0.3)
          : appStateSettings["materialYou"]
              ? dynamicPastel(context, Theme.of(context).colorScheme.tertiary,
                  amount: 0.15)
              : dynamicPastel(
                  context, Theme.of(context).colorScheme.tertiaryContainer,
                  amount: 0.15);
      Color onTertiaryButtonColor = appStateSettings["materialYou"] ||
              Theme.of(context).brightness == Brightness.light
          ? dynamicPastel(context, Theme.of(context).colorScheme.onTertiary,
              amount: 0.25)
          : Theme.of(context).colorScheme.onTertiaryContainer;
      Color primaryButtonColor = appStateSettings["materialYou"] == false &&
              Theme.of(context).brightness == Brightness.light
          ? dynamicPastel(context, Theme.of(context).colorScheme.primary,
              amount: 0.3)
          : appStateSettings["materialYou"]
              ? dynamicPastel(context, Theme.of(context).colorScheme.primary,
                  amount: 0.15)
              : Theme.of(context).colorScheme.secondaryContainer;
      Color onPrimaryButtonColor = appStateSettings["materialYou"] ||
              Theme.of(context).brightness == Brightness.light
          ? dynamicPastel(
              context,
              Theme.of(context).colorScheme.onPrimary,
              amount: 0.25,
            )
          : Theme.of(context).colorScheme.onSecondaryContainer;
      return WillPopScope(
        //Stop back button
        onWillPop: () async => barrierDismissible,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: getWidthBottomSheet(context)),
            child: Container(
              margin: EdgeInsets.only(
                left: MediaQuery.paddingOf(context).left + 20,
                right: MediaQuery.paddingOf(context).right + 20,
                top: MediaQuery.paddingOf(context).top + 20,
                bottom: MediaQuery.paddingOf(context).bottom + 20,
              ),
              decoration: BoxDecoration(
                color: appStateSettings["materialYou"]
                    ? dynamicPastel(context,
                        Theme.of(context).colorScheme.secondaryContainer,
                        amount: 0.5)
                    : getColor(context, "lightDarkAccent"),
                borderRadius: BorderRadiusDirectional.circular(borderRadius),
                boxShadow: boxShadowGeneral(context),
              ),
              child: SingleChildScrollView(
                child: Builder(builder: (context) {
                  Widget content = Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding:
                            EdgeInsetsDirectional.symmetric(horizontal: 25),
                        child: Column(
                          children: [
                            SizedBox(height: 17),
                            if (icon != null)
                              Padding(
                                padding: const EdgeInsetsDirectional.symmetric(
                                    vertical: 8.0, horizontal: 10),
                                child: Transform.scale(
                                  scale: iconScale ?? 1,
                                  child: Icon(
                                    icon,
                                    size: 65,
                                    color:
                                        Theme.of(context).colorScheme.primary,
                                  ),
                                ),
                              ),
                            if (title != null)
                              Padding(
                                padding: const EdgeInsetsDirectional.symmetric(
                                    vertical: 8.0, horizontal: 10),
                                child: TextFont(
                                  textAlign: TextAlign.center,
                                  text: title,
                                  fontSize: 23,
                                  fontWeight: FontWeight.bold,
                                  maxLines: 5,
                                  textColor: Theme.of(context)
                                      .colorScheme
                                      .onPrimaryContainer,
                                ),
                              ),
                            if (subtitle != null)
                              Padding(
                                padding: const EdgeInsetsDirectional.symmetric(
                                    vertical: 8.0, horizontal: 10),
                                child: TextFont(
                                  textAlign: TextAlign.center,
                                  text: subtitle,
                                  fontSize: 21,
                                  fontWeight: FontWeight.bold,
                                  maxLines: 5,
                                  textColor: Theme.of(context)
                                      .colorScheme
                                      .onTertiaryContainer,
                                ),
                              ),
                            if (beforeDescriptionWidget != null)
                              beforeDescriptionWidget,
                            if (description != null)
                              Padding(
                                padding: const EdgeInsetsDirectional.symmetric(
                                    vertical: 8.0, horizontal: 10),
                                child: TextFont(
                                  textAlign: TextAlign.center,
                                  text: description,
                                  fontSize: 16.5,
                                  maxLines: 100,
                                ),
                              ),
                            if (descriptionWidget != null) descriptionWidget,
                            if (onSubmitLabel != null || onCancelLabel != null)
                              Padding(
                                padding: const EdgeInsetsDirectional.symmetric(
                                    vertical: 16.0),
                                child: Wrap(
                                  alignment: WrapAlignment.center,
                                  runSpacing: 10,
                                  children: [
                                    onCancelLabel != null
                                        ? IntrinsicWidth(
                                            child: Padding(
                                              padding:
                                                  const EdgeInsetsDirectional
                                                      .symmetric(
                                                      horizontal: 8.0),
                                              child: Builder(
                                                  builder: (boxContext) {
                                                return Button(
                                                  color: tertiaryButtonColor,
                                                  textColor:
                                                      onTertiaryButtonColor,
                                                  label: onCancelLabel,
                                                  onTap: () {
                                                    if (onCancel != null) {
                                                      onCancel();
                                                    }
                                                    if (onCancelWithBoxContext !=
                                                        null) {
                                                      onCancelWithBoxContext(
                                                          boxContext);
                                                    }
                                                  },
                                                );
                                              }),
                                            ),
                                          )
                                        : SizedBox.shrink(),
                                    onExtraLabel != null
                                        ? IntrinsicWidth(
                                            child: Padding(
                                              padding:
                                                  const EdgeInsetsDirectional
                                                      .symmetric(
                                                      horizontal: 8.0),
                                              child: Button(
                                                expandedLayout: true,
                                                color: primaryButtonColor,
                                                textColor: onPrimaryButtonColor,
                                                label: onExtraLabel,
                                                onTap: onExtra ?? () {},
                                              ),
                                            ),
                                          )
                                        : SizedBox.shrink(),
                                    onSubmitLabel != null
                                        ? IntrinsicWidth(
                                            child: Padding(
                                              padding:
                                                  const EdgeInsetsDirectional
                                                      .symmetric(
                                                      horizontal: 8.0),
                                              child: Button(
                                                color: primaryButtonColor,
                                                textColor: onPrimaryButtonColor,
                                                label: onSubmitLabel,
                                                onTap: onSubmit ?? () {},
                                              ),
                                            ),
                                          )
                                        : SizedBox.shrink(),
                                  ],
                                ),
                              ),
                            onExtraLabel2 == null
                                ? SizedBox(height: 17)
                                : SizedBox(height: 5),
                          ],
                        ),
                      ),
                      if (onExtraLabel2 != null)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(
                            start: 10,
                            end: 10,
                            bottom: 12,
                          ),
                          child: Button(
                            borderRadius: borderRadius,
                            expandedLayout: true,
                            color: tertiaryButtonColor,
                            textColor: onTertiaryButtonColor,
                            label: onExtraLabel2,
                            onTap: onExtra2 ?? () {},
                          ),
                        ),
                      // SizedBox(height: 16),
                    ],
                  );
                  // Only use intrinsic width if the content is controlled
                  if (onExtraLabel2 != null &&
                      descriptionWidget == null &&
                      beforeDescriptionWidget == null)
                    return IntrinsicWidth(child: content);
                  return content;
                }),
              ),
            ),
          ),
        ),
      );
    },
  );
}

