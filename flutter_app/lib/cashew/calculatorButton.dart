// Cashew GPL-3.0, revision 9cfbe50. Extracted original CalculatorButton.
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'compat.dart';
import 'tappable.dart';
import 'textWidgets.dart';
class CalculatorButton extends StatelessWidget {
  CalculatorButton({
    Key? key,
    required this.label,
    required this.editAmount,
    this.onLongPress = null,
    this.disabled = false,
    this.height = 60,
  }) : super(key: key);
  final String label;
  final VoidCallback editAmount;
  final VoidCallback? onLongPress;
  final bool disabled;
  final double? height;
  @override
  Widget build(BuildContext context) {
    Color buttonColor = appStateSettings["materialYou"]
        ? Theme.of(context).colorScheme.secondaryContainer
        : Theme.of(context).brightness == Brightness.light
            ? getColor(context, "lightDarkAccentHeavy")
            : getColor(context, "lightDarkAccentHeavyLight");
    return Expanded(
      child: Transform.scale(
        scale: 1.01,
        child: AnimatedContainer(
          duration: Duration(milliseconds: 200),
          color: disabled
              ? dynamicPastel(context, buttonColor,
                  amountDark: 0.15, amountLight: 0.3)
              : buttonColor,
          child: AnimatedOpacity(
            duration: Duration(milliseconds: 200),
            opacity: disabled ? 0.5 : 1,
            child: IgnorePointer(
              ignoring: disabled,
              child: Tappable(
                color: Colors.transparent,
                onLongPress: onLongPress,
                onTap: editAmount,
                child: Container(
                  height: height,
                  child: Center(
                    child: label == "<"
                        ? Icon(Symbols.backspace_rounded)
                        : TextFont(
                            fontSize: 24,
                            text: label,
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

