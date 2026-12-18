import 'package:flutter/material.dart';

/// The Testora Pro controller mark, for colored backgrounds. The image is
/// made by `tool/make_logo.py`, together with the app icons.
class LogoMark extends StatelessWidget {
  const LogoMark({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/logo_mark.png',
    width: size,
    height: size,
    filterQuality: FilterQuality.medium,
    excludeFromSemantics: true,
  );
}
