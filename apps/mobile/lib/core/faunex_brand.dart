import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class FaunexMark extends StatelessWidget {
  const FaunexMark({super.key, this.dark = false, this.width = 34});
  final bool dark;
  final double width;

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      dark ? 'assets/brand/nexus-dark.svg' : 'assets/brand/nexus-light.svg',
      width: width,
      excludeFromSemantics: true,
    );
  }
}
