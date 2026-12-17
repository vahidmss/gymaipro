import 'package:flutter/widgets.dart';

/// Constrains long-form Persian prose to an optimal reading measure (`<= 65ch`).
class ReadingColumn extends StatelessWidget {
  const new({
    required this.child,
    this.maxWidth = 660,
    this.alignment = AlignmentDirectional.topCenter,
    super.key,
  });

  final Widget child;
  final double maxWidth;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}
