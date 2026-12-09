// Adapted from Cashew GPL-3.0, revision 9cfbe50, settingsContainers.dart and fadeIn.dart.
// Standard row and section header extracted; financial outlined variants omitted.
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'compat.dart';
import 'openBottomSheet.dart';
import 'tappable.dart';
import 'textWidgets.dart';
class SettingsContainer extends StatelessWidget {
  const SettingsContainer({
    Key? key,
    required this.title,
    this.description,
    this.icon,
    this.afterWidget,
    this.onTap,
    this.onLongPress,
    this.verticalPadding,
    this.horizontalPadding,
    this.iconSize,
    this.iconScale,
    this.isOutlined,
    this.isOutlinedColumn,
    this.enableBorderRadius = false,
    this.isWideOutlined,
    this.hasMoreOptionsIcon,
    this.descriptionColor,
    this.descriptionWidget,
    this.backgroundColor,
  }) : super(key: key);

  final String title;
  final String? description;
  final IconData? icon;
  final Widget? afterWidget;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double? verticalPadding;
  final double? horizontalPadding;
  final double? iconSize;
  final double? iconScale;
  final bool? isOutlined;
  final bool? isOutlinedColumn;
  final bool enableBorderRadius;
  final bool? isWideOutlined;
  final bool? hasMoreOptionsIcon;
  final Color? descriptionColor;
  final Widget? descriptionWidget;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadiusDirectional.circular(
          (enableBorderRadius || getIsFullScreen(context)) && isOutlined != true
              ? getPlatform() == PlatformOS.isIOS
                  ? 10
                  : 15
              : 0),
      child: Tappable(
              color: backgroundColor ?? Colors.transparent,
              onTap: onTap,
              onLongPress: onLongPress,
              child: Padding(
                padding: EdgeInsetsDirectional.symmetric(
                  horizontal: horizontalPadding ?? 18,
                  // (enableBorderRadius &&
                  //         getWidthNavigationSidebar(context) <= 0 &&
                  //         icon != null
                  //     ? 10
                  //     : 18),
                  vertical: verticalPadding ?? 11,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          icon == null
                              ? SizedBox.shrink()
                              : Padding(
                                  padding:
                                      const EdgeInsetsDirectional.only(end: 16),
                                  child: ScaledAnimatedSwitcher(
                                    keyToWatch: icon.toString(),
                                    child: Transform.scale(
                                      scale: iconScale ?? 1,
                                      child: Icon(
                                        icon,
                                        size: iconSize ?? 30,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .secondary,
                                      ),
                                    ),
                                  ),
                                ),
                          Expanded(
                            child: description == null &&
                                    descriptionWidget == null
                                ? TextFont(
                                    fixParagraphMargin: true,
                                    text: title,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    maxLines: 5,
                                  )
                                : Column(
                                    mainAxisAlignment: MainAxisAlignment.start,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      TextFont(
                                        fixParagraphMargin: true,
                                        text: title,
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        maxLines: 5,
                                      ),
                                      if (descriptionWidget != null)
                                        descriptionWidget!,
                                      if (description != null)
                                        Padding(
                                          padding:
                                              const EdgeInsetsDirectional.only(
                                                  top: 3),
                                          child: AnimatedSwitcher(duration: const Duration(milliseconds: 450),
                                            child: TextFont(
                                              key: ValueKey(
                                                  description.toString()),
                                              text: description ?? "",
                                              fontSize: 14,
                                              maxLines: 5,
                                              textColor: descriptionColor,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                          ),
                        ],
                      ),
                    ),
                    if(hasMoreOptionsIcon == true || afterWidget != null)const SizedBox(width:12),
                    hasMoreOptionsIcon == true
                        ? const Icon(Symbols.more_vert_rounded)
                        : SizedBox.shrink(),
                    afterWidget ?? SizedBox()
                  ],
                ),
              ),
            ),
    );
  }
}

class SettingsHeader extends StatelessWidget {
  const SettingsHeader({
    Key? key,
    required this.title,
  }) : super(key: key);
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsetsDirectional.only(
        start: 63,
        end: 63,
        top: 15,
        bottom: 7,
      ),
      child: TextFont(
        text: title,
        fontSize: 15,
        fontWeight: FontWeight.bold,
        textColor: Theme.of(context).colorScheme.primary,
      ),
    );
  }
}

class ScaledAnimatedSwitcher extends StatelessWidget {
  const ScaledAnimatedSwitcher({
    required this.keyToWatch,
    required this.child,
    this.duration = const Duration(milliseconds: 450),
    Key? key,
  }) : super(key: key);

  final String keyToWatch;
  final Widget child;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: duration,
      switchInCurve: Curves.easeInOutCubic,
      switchOutCurve: Curves.easeOut,
      transitionBuilder: (Widget child, Animation<double> animation) {
        final fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
          CurvedAnimation(
            parent: animation,
            curve: Interval(0.5, 1),
          ),
        );

        final scaleAnimation = Tween<double>(begin: 0, end: 1.0).animate(
          CurvedAnimation(
            parent: animation,
            curve: Interval(0, 1.0),
          ),
        );

        return FadeTransition(
          opacity: fadeAnimation,
          child: ScaleTransition(
            alignment: Alignment.center,
            scale: scaleAnimation,
            child: child,
          ),
        );
      },
      child: SizedBox(key: ValueKey(keyToWatch), child: child),
    );
  }
}

