import 'package:flutter/material.dart';

/// Instant workspace wrapper for Dashboard sections (zero sluggish stagger lag).
class DashboardAnimatedSection extends StatelessWidget {
  const DashboardAnimatedSection({
    required this.child,
    super.key,
    this.index = 0,
  });

  final Widget child;
  final int index;

  @override
  Widget build(BuildContext context) => child;
}
