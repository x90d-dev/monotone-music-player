import 'package:flutter/material.dart';
import '../models/track.dart';
import '../theme/monoton_theme.dart';

class ArtworkView extends StatelessWidget {
  final Track? track;
  final double size;
  final double borderRadius;

  const ArtworkView({
    super.key,
    required this.track,
    this.size = 52,
    this.borderRadius = 12,
  });

  @override
  Widget build(BuildContext context) {
    Widget child;
    if (track?.artworkBytes != null && track!.artworkBytes!.isNotEmpty) {
      child = Image.memory(
        track!.artworkBytes!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _fallbackLogo(),
      );
    } else if (track?.artworkUrl != null && track!.artworkUrl!.isNotEmpty) {
      child = Image.network(
        track!.artworkUrl!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _fallbackLogo(),
      );
    } else {
      child = _fallbackLogo();
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Container(
        width: size,
        height: size,
        color: MonotonTheme.cardLight,
        child: child,
      ),
    );
  }

  Widget _fallbackLogo() {
    return Image.asset(
      'assets/images/logo.png',
      width: size,
      height: size,
      fit: BoxFit.cover,
    );
  }
}
