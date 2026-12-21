import 'package:flutter/widgets.dart';

/// A finite entrance effect. A new event key replays it, a rebuild does not.
class FeedbackPop extends StatelessWidget {
  const FeedbackPop({super.key, required this.child, this.celebrate = true});
  final Widget child;
  final bool celebrate;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeDisableAnimationsOf(context) == true) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: celebrate ? 300 : 210),
      builder: (_, t, child) => Opacity(
        opacity: Curves.easeOut.transform(t),
        child: Transform.scale(
          scale: celebrate ? .78 + .22 * Curves.easeOutBack.transform(t) : 1,
          child: child,
        ),
      ),
      child: child,
    );
  }
}
