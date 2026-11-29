import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../services/user_profile_service.dart';

import '../theme/app_colors.dart';

class VerifiedBadge extends StatelessWidget {
  const VerifiedBadge({super.key, this.size = 16.0});
  const VerifiedBadge.small({super.key}) : size = 14.0;

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.blue,
            Color(0xFF00BCD4),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: Color(0x401E88E5),
            blurRadius: 4,
            spreadRadius: 0.5,
          ),
        ],
      ),
      child: Icon(
        Icons.check,
        size: size * 0.65,
        color: AppColors.white,
      ),
    );
  }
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
