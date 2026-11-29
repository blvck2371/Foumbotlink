import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../services/user_profile_service.dart';

import '../theme/app_colors.dart';

/// Badge « compte certifié » : rosette bleue à bords ondulés et coche
/// blanche — la forme que les gens reconnaissent sur les réseaux sociaux.
class VerifiedBadge extends StatelessWidget {
  const VerifiedBadge({super.key, this.size = 16.0});
  const VerifiedBadge.small({super.key}) : size = 14.0;

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: const CustomPaint(painter: _VerifiedBadgePainter()),
    );
  }
}

class _VerifiedBadgePainter extends CustomPainter {
  const _VerifiedBadgePainter();

  static const _blue = Color(0xFF0866FF);

  /// Nombre d'ondulations du contour.
  static const _lobes = 8;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;

    // Contour : un cercle légèrement ondulé, r(θ) = moyenne + amplitude ×
    // cos(n·θ), échantillonné finement pour rester lisse.
    final rosette = Path();
    const steps = 96;
    final mean = r * 0.9;
    final amp = r * 0.1;
    for (var i = 0; i <= steps; i++) {
      final t = i / steps * 2 * math.pi;
      final rr = mean + amp * math.cos(_lobes * t);
      final p = c + Offset(math.cos(t), math.sin(t)) * rr;
      i == 0 ? rosette.moveTo(p.dx, p.dy) : rosette.lineTo(p.dx, p.dy);
    }
    rosette.close();
    canvas.drawPath(rosette, Paint()..color = _blue..isAntiAlias = true);

    final check = Path()
      ..moveTo(c.dx - r * 0.38, c.dy + r * 0.02)
      ..lineTo(c.dx - r * 0.1, c.dy + r * 0.3)
      ..lineTo(c.dx + r * 0.4, c.dy - r * 0.28);
    canvas.drawPath(
      check,
      Paint()
        ..color = AppColors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Badge « certifié » d'un compte donné par son uid — affiché seulement
/// s'il est certifié, rien sinon. La source de vérité est
/// `users/{uid}.verified`, lue une fois par session et par compte
/// (lectures regroupées) : un compte certifié après coup a son badge
/// partout, même sur ce qu'il a écrit avant.
///
/// [hint] est la valeur éventuellement copiée sur le document affiché
/// (`authorVerified` d'un post…) : elle sert le temps de la lecture.
class VerifiedMark extends StatelessWidget {
  const VerifiedMark({
    super.key,
    required this.uid,
    this.size = 14,
    this.hint = false,
    this.gap = 4,
  });

  final String? uid;
  final double size;
  final bool hint;

  /// Espace laissé avant le badge, quand il s'affiche.
  final double gap;

  @override
  Widget build(BuildContext context) {
    final id = uid;
    if (id == null || id.isEmpty || !Get.isRegistered<UserProfileService>()) {
      return hint ? _badge() : const SizedBox.shrink();
    }
    final profiles = Get.find<UserProfileService>();
    return Obx(() {
      final known = profiles.verifiedOf(id);
      if (known == null) profiles.requestVerified(id);
      return (known ?? hint) ? _badge() : const SizedBox.shrink();
    });
  }

  Widget _badge() => Padding(
    padding: EdgeInsets.only(left: gap),
    child: Semantics(
      label: 'Compte certifié',
      child: VerifiedBadge(size: size),
    ),
  );
}

/// Un nom suivi du badge certifié de son compte. Le nom se coupe
/// proprement (…) sans jamais pousser le badge hors de la ligne.
class NameWithBadge extends StatelessWidget {
  const NameWithBadge({
    super.key,
    required this.name,
    required this.uid,
    this.style,
    this.badgeSize = 14,
    this.hint = false,
    this.maxLines = 1,
    this.textAlign,
    this.mainAxisAlignment = MainAxisAlignment.start,
  });

  final String name;
  final String? uid;
  final TextStyle? style;
  final double badgeSize;
  final bool hint;
  final int maxLines;
  final TextAlign? textAlign;
  final MainAxisAlignment mainAxisAlignment;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: mainAxisAlignment,
      children: [
        Flexible(
          child: Text(
            name,
            style: style,
            maxLines: maxLines,
            textAlign: textAlign,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        VerifiedMark(uid: uid, size: badgeSize, hint: hint),
      ],
    );
  }
}
