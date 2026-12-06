import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Nexus lettering in the palette for the current theme.
class NexusWordmark extends StatelessWidget {
  const NexusWordmark({super.key, this.height = 22}) : _includesIcon = false;

  const NexusWordmark.withIcon({super.key, this.height = 32})
    : _includesIcon = true;

  final double height;
  final bool _includesIcon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).brightness == Brightness.dark
        ? 'dark'
        : 'light';
    final variant = _includesIcon ? 'logo' : 'wordmark';
    final aspectRatio = _includesIcon ? 252 / 72 : 170 / 53;
    return SvgPicture.asset(
      'docs/branding/nexus-$variant-$theme.svg',
      width: height * aspectRatio,
      height: height,
      semanticsLabel: 'Nexus',
    );
  }
}
