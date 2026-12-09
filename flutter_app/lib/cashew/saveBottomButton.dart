// Cashew GPL-3.0, revision 9cfbe50. Extracted SaveBottomButton and AddGradientOnTop.
import 'package:flutter/material.dart';
import 'button.dart';
class SaveBottomButton extends StatelessWidget {
  const SaveBottomButton({
    super.key,
    required this.label,
    required this.onTap,
    this.disabled = false,
    this.color,
    this.labelColor,
  });

  final String label;
  final Function() onTap;
  final bool disabled;
  final Color? color;
  final Color? labelColor;

  @override
  Widget build(BuildContext context) {
    // print(getKeyboardHeight(context));
    return AddGradientOnTop(
      child: Padding(padding:const EdgeInsets.fromLTRB(18,4,18,12),child:Button(
        label: label,
        disabled: disabled,
        onTap: onTap,
        hasBottomExtraSafeArea: true,
        expandToFillBottomExtraSafeArea: false,
        color: color,
        textColor: labelColor,
        expandedLayout:true,
        borderRadius:16,
      )),
    );
  }
}

class AddGradientOnTop extends StatelessWidget {
  const AddGradientOnTop({
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    // print(getKeyboardHeight(context));
    return Container(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Transform.translate(
            offset: Offset(0, 1),
            child: Container(
              height: 12,
              foregroundDecoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Theme.of(context).scaffoldBackgroundColor.withOpacity(0),
                    Theme.of(context).scaffoldBackgroundColor,
                  ],
                  begin: AlignmentDirectional.topCenter,
                  end: AlignmentDirectional.bottomCenter,
                  stops: [0.1, 1],
                ),
              ),
            ),
          ),
          Container(
            color: Theme.of(context).scaffoldBackgroundColor,
            child: child,
          ),
        ],
      ),
    );
  }
}

