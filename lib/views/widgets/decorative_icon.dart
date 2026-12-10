import 'package:flutter/material.dart';

/// An icon whose meaning is already supplied by nearby text or its control.
class DecorativeIcon extends StatelessWidget {
  const DecorativeIcon(this.icon, {super.key, this.color, this.size});

  final IconData icon;
  final Color? color;
  final double? size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Icon(icon, color: color, size: size),
  );
}
