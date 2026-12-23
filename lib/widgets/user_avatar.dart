import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Displays the user's Google profile picture (when connected/set) or a crisp initial avatar.
class UserAvatar extends StatelessWidget {
  final String name;
  final String photoUrl;
  final double size;

  const UserAvatar({
    super.key,
    required this.name,
    this.photoUrl = '',
    this.size = 32,
  });

  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : 'M';
    if (photoUrl.isNotEmpty) {
      return ClipOval(
        child: Image.network(
          photoUrl,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _FallbackAvatar(initial: initial, size: size),
        ),
      );
    }
    return _FallbackAvatar(initial: initial, size: size);
  }
}

class _FallbackAvatar extends StatelessWidget {
  final String initial;
  final double size;

  const _FallbackAvatar({required this.initial, required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [ArcColors.emerald, ArcColors.sky],
        ),
      ),
      child: Text(
        initial,
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.44,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
