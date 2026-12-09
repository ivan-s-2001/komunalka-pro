import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

// Cashew UI-only compatibility surface: no budget database or wallet state.
enum PlatformOS { isIOS, other }
enum AppAnimations { none, all }
final Map<String, dynamic> appStateSettings = {
  'materialYou': true,
  'batterySaver': false,
  'numberCountUpAnimation': true,
  'increaseTextContrast': true,
  'appAnimations': AppAnimations.all.index,
  'locale': 'ru',
  'font': 'Roboto',
  'forceSmallHeader': false,
  'outlinedIcons': false,
  'expandedNavigationSidebar': false,
  'closeNavigationHapticFeedback': true,
  'tabNavigationHapticFeedback': false,
};
PlatformOS getPlatform() => defaultTargetPlatform == TargetPlatform.iOS
    ? PlatformOS.isIOS : PlatformOS.other;
Future<T?> pushRoute<T>(BuildContext context, Widget page) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));

// Color blending semantics from Cashew colors.dart.
Color lightenPastel(Color c, {double amount = .1}) =>
    Color.alphaBlend(Colors.white.withOpacity(amount), c);
Color darkenPastel(Color c, {double amount = .1}) =>
    Color.alphaBlend(Colors.black.withOpacity(amount), c);
Color dynamicPastel(BuildContext context, Color color,
    {double amount = .1, bool inverse = false, double? amountLight, double? amountDark}) {
  final light = (amountLight ?? amount).clamp(0.0, 1.0).toDouble();
  final dark = (amountDark ?? amount).clamp(0.0, 1.0).toDouble();
  final isLight = Theme.of(context).brightness == Brightness.light;
  return (isLight != inverse) ? lightenPastel(color, amount: light)
      : darkenPastel(color, amount: dark);
}
Color getColor(BuildContext context, String name) {
  final theme = Theme.of(context);
  final light = theme.brightness == Brightness.light;
  final seed = Color(appStateSettings['accentColor'] as int? ?? 0xff1b447a);
  switch (name) {
    case 'shadowColorLight': return light ? const Color(0x2d5a5a5a) : Colors.transparent;
    case 'black': return light ? Colors.black : Colors.white;
    case 'white': return light ? Colors.white : Colors.black;
    case 'textLight': return (light ? Colors.black : Colors.white).withOpacity(light ? .7 : .65);
    case 'lightDarkAccent': return light ? lightenPastel(seed, amount: .6) : darkenPastel(seed, amount: .83);
    case 'lightDarkAccentHeavyLight': return light ? lightenPastel(seed, amount: .92) : darkenPastel(seed, amount: .8);
    case 'canvasContainer': return light ? const Color(0xffebebeb) : const Color(0xff242424);
    case 'lightDarkAccentHeavy': return light ? const Color(0xffebebeb) : const Color(0xff444444);
    case 'dividerColor': return light ? const Color(0x0f000000) : const Color(0x13ffffff);
    case 'standardContainerColor': return light ? lightenPastel(theme.colorScheme.secondaryContainer, amount: .3) : darkenPastel(theme.colorScheme.secondaryContainer, amount: .6);
    case 'expenseAmount': return light ? const Color(0xffca5a5a) : const Color(0xffda7272);
    case 'incomeAmount': return light ? const Color(0xff59a849) : const Color(0xff62ca77);
    default: throw ArgumentError('Unknown Cashew color: $name');
  }
}

// Layout adapter for the three-section utility shell.
double getWidthNavigationSidebar(BuildContext context) => MediaQuery.sizeOf(context).width >= 850 ? 80 : 0;
bool enableDoubleColumn(BuildContext context) => MediaQuery.sizeOf(context).width >= 1000;

List<BoxShadow> boxShadowGeneral(BuildContext context) => appStateSettings['disableShadows']==true ? [] : [BoxShadow(color:getColor(context,'shadowColorLight').withAlpha(30),blurRadius:20,spreadRadius:8)];
