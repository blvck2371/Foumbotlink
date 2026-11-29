import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../controllers/jobs_controller.dart';
import '../../models/job_offer.dart';
import '../../routes/app_routes.dart';
import '../../services/auth_service.dart';
import '../../services/job_service.dart';
import '../../services/profile_gate.dart';
import '../../theme/app_colors.dart';
import '../../theme/theme_controller.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/foumbot_app_bar.dart';
import '../../widgets/user_avatar.dart';
import '../../widgets/verified_badge.dart';
import 'job_widgets.dart';

/// Une offre en entier : description, comment postuler, la structure.
/// Argument : la [JobOffer] à afficher.
class JobDetailScreen extends StatelessWidget {
  const JobDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final job = Get.arguments as JobOffer;
    final themeController = Get.find<ThemeController>();
    final auth = Get.find<AuthService>();
    final isMine = auth.isSignedIn && auth.uid == job.authorUid;

    return Obx(() {
      final isDark = themeController.isDarkMode;
      final ink = isDark ? AppColors.white : AppColors.black;
      final muted = isDark ? AppColors.whiteMuted : AppColors.gray;
      final panel = isDark ? AppColors.blackElevated : AppColors.whiteSoft;
      final facts = [
        if (job.contract != null) job.contract!.label,
        if (job.location.isNotEmpty) job.location,
      ];

      return Scaffold(
        backgroundColor: isDark ? AppColors.black : AppColors.white,
        appBar: FoumbotAppBar(
          isDark: isDark,
          title: job.kind.label,
          actions: [
            if (isMine)
              PopupMenuButton<String>(
                tooltip: 'Gérer l’offre',
                onSelected: (v) => v == 'close' ? _close(job) : _delete(job),
                itemBuilder: (_) => [
                  if (job.isActive)
                    const PopupMenuItem(
                      value: 'close',
                      child: Text('Clôturer maintenant'),
                    ),
                  const PopupMenuItem(value: 'delete', child: Text('Supprimer')),
                ],
              ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            Row(
              children: [
                JobKindTag(kind: job.kind),
                const SizedBox(width: 8),
                Text(
                  job.isActive ? job.deadlineDate : 'Clôturée',
                  style: GoogleFonts.manrope(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: muted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              job.title,
              style: GoogleFonts.spaceGrotesk(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                height: 1.15,
                color: ink,
              ),
            ),
            if (facts.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                facts.join(' · '),
                style: GoogleFonts.manrope(fontSize: 14, color: muted),
              ),
            ],
            const SizedBox(height: 16),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () =>
                  Get.toNamed(AppRoutes.userProfile, arguments: job.authorUid),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    UserAvatar(
                      name: job.authorName,
                      photoUrl: job.authorPhotoUrl,
                      radius: 18,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          NameWithBadge(
                            name: job.authorName,
                            uid: job.authorUid,
                            hint: true,
                            style: GoogleFonts.manrope(
                              fontWeight: FontWeight.w800,
                              color: ink,
                            ),
                          ),
                          Text(
                            'Voir la structure',
                            style: GoogleFonts.manrope(
                              fontSize: 12,
                              color: muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right, color: muted),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            SelectableText(
              job.description,
              style: GoogleFonts.manrope(
                fontSize: 15,
                height: 1.5,
                color: ink.withValues(alpha: 0.9),
              ),
            ),
            const SizedBox(height: 22),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: panel,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.how_to_reg_outlined,
                        size: 18,
                        color: AppColors.orange,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Comment postuler',
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: ink,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Copier',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(Icons.copy, size: 18, color: muted),
                        onPressed: () {
                          Clipboard.setData(
                            ClipboardData(text: job.howToApply),
                          );
                          Get.snackbar(
                            'Copié',
                            'Les consignes sont dans le presse-papiers.',
                            duration: const Duration(seconds: 2),
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  SelectableText(
                    job.howToApply,
                    style: GoogleFonts.manrope(
                      fontSize: 14,
                      height: 1.45,
                      color: ink,
                    ),
                  ),
                ],
              ),
            ),
            if (!isMine && job.isActive) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () => _message(job),
                icon: const Icon(Icons.chat_bubble_outline),
                label: const Text('Écrire à la structure'),
              ),
            ],
          ],
        ),
      );
    });
  }

  Future<void> _message(JobOffer job) async {
    final ok = await ProfileGate.ensure(reason: 'Pour écrire à la structure');
    if (!ok) return;
    Get.toNamed(
      AppRoutes.chat,
      arguments: {
        'otherUid': job.authorUid,
        'prefill': 'Bonjour, je vous écris au sujet de votre annonce '
            '« ${job.title} ».',
      },
    );
  }

  Future<void> _close(JobOffer job) async {
    final ok = await confirmAction(
      title: 'Clôturer l’offre ?',
      message: 'Elle disparaîtra de la rubrique Emploi. Vous la retrouverez '
          'dans « Mes offres ».',
      confirmLabel: 'Clôturer',
    );
    if (!ok) return;
    await _act(() => JobService().close(job.id), job.id, 'Offre clôturée');
  }

  Future<void> _delete(JobOffer job) async {
    final ok = await confirmAction(
      title: 'Supprimer l’offre ?',
      message: 'Elle sera effacée définitivement.',
    );
    if (!ok) return;
    await _act(() => JobService().delete(job.id), job.id, 'Offre supprimée');
  }

  Future<void> _act(
    Future<void> Function() action,
    String id,
    String done,
  ) async {
    try {
      await action();
      if (Get.isRegistered<JobsController>()) {
        Get.find<JobsController>().forget(id);
      }
      Get.back(result: true);
      Get.snackbar(done, '', duration: const Duration(seconds: 2));
    } catch (_) {
      Get.snackbar(
        'Action impossible',
        'Vérifiez votre connexion et réessayez.',
        duration: const Duration(seconds: 3),
      );
    }
  }
}
