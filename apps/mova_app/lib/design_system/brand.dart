import 'package:flutter/material.dart';

/// Brand artwork lives in `assets/branding` and is generated from the
/// designer's master file by `.tools/build-brand-assets.ps1`. Every export
/// carries an alpha ramp instead of a baked black plate, so the logo sits
/// cleanly on the ink canvas and on raised surfaces alike.
class MovaLogo extends StatelessWidget {
  const MovaLogo({super.key, this.height = 54});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/branding/logo_full.png',
      height: height,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      semanticLabel: 'MOVA',
    );
  }
}

/// The mark on its own, for headers that already name MOVA in words.
class MovaMark extends StatelessWidget {
  const MovaMark({super.key, this.width = 46});

  final double width;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/branding/logo_mark.png',
      width: width,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      excludeFromSemantics: true,
    );
  }
}
