import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../controllers/job_compose_controller.dart';
import '../../models/job_offer.dart';
import '../../theme/app_colors.dart';
import '../../theme/theme_controller.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/form_field_box.dart';
import '../../widgets/foumbot_app_bar.dart';
import '../../widgets/foumbot_loader.dart';

/// Publier une offre d'emploi ou un appel à candidatures.
class JobComposeScreen extends GetView<JobComposeController> {
  const JobComposeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final themeController = Get.find<ThemeController>();

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (!controller.hasDraft ||
            await confirmAction(
              title: 'Abandonner l’offre ?',
              message: 'Ce que vous avez écrit sera perdu.',
              confirmLabel: 'Abandonner',
            )) {
          Get.back();
        }
      },
      child: Obx(() {
        final isDark = themeController.isDarkMode;
        final ink = isDark ? AppColors.white : AppColors.black;
        final muted = isDark ? AppColors.whiteMuted : AppColors.gray;
        final problem = controller.problem;

        Widget label(String text) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            text,
            style: GoogleFonts.manrope(
              fontWeight: FontWeight.w700,
              color: ink,
            ),
          ),
        );

        Widget field(
          TextEditingController c, {
          required String hint,
          required int maxLength,
          int minLines = 1,
          int maxLines = 1,
        }) => FormFieldBox(
          isDark: isDark,
          child: TextField(
            controller: c,
            minLines: minLines,
            maxLines: maxLines,
            maxLength: maxLength,
            style: GoogleFonts.manrope(color: ink, height: 1.4),
            decoration: InputDecoration.collapsed(
              hintText: hint,
              hintStyle: GoogleFonts.manrope(color: muted),
            ).copyWith(counterText: ''),
          ),
        );

        return Scaffold(
          backgroundColor: isDark ? AppColors.black : AppColors.white,
          appBar: FoumbotAppBar(isDark: isDark, title: 'Publier une offre'),
          body: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                    children: [
                      label('Type d’annonce'),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final k in JobKind.values)
                            ChoiceChip(
                              label: Text(k.label),
                              selected: controller.kind.value == k,
                              onSelected: (_) => controller.kind.value = k,
                            ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      label('Intitulé'),
                      field(
                        controller.titleCtrl,
                        hint: controller.kind.value == JobKind.offer
                            ? 'Par exemple : Secrétaire comptable'
                            : 'Par exemple : Recrutement d’agents recenseurs',
                        maxLength: JobOffer.maxTitle,
                      ),
                      const SizedBox(height: 18),
                      label('Description'),
                      field(
                        controller.descriptionCtrl,
                        hint: 'Missions, profil recherché, conditions…',
                        maxLength: JobOffer.maxDescription,
                        minLines: 5,
                        maxLines: 12,
                      ),
                      const SizedBox(height: 18),
                      label('Comment postuler'),
                      field(
                        controller.howToApplyCtrl,
                        hint: 'Documents à fournir, où les déposer, numéro '
                            'ou e-mail à contacter…',
                        maxLength: JobOffer.maxHowToApply,
                        minLines: 3,
                        maxLines: 6,
                      ),
                      const SizedBox(height: 18),
                      label('Lieu (facultatif)'),
                      field(
                        controller.locationCtrl,
                        hint: 'Par exemple : Foumbot centre',
                        maxLength: JobOffer.maxLocation,
                      ),
                      const SizedBox(height: 18),
                      label('Type de contrat (facultatif)'),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final c in JobContract.values)
                            ChoiceChip(
                              label: Text(c.label),
                              selected: controller.contract.value == c,
                              onSelected: (on) =>
                                  controller.contract.value = on ? c : null,
                            ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      label('Durée de publication'),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final (text, d) in JobOffer.durations)
                            ChoiceChip(
                              label: Text(text),
                              selected: controller.duration.value == d,
                              onSelected: (_) => controller.duration.value = d,
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'À l’échéance, l’offre disparaît de la rubrique. Vous '
                        'pouvez aussi la clôturer avant.',
                        style: GoogleFonts.manrope(fontSize: 12, color: muted),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                  child: Column(
                    children: [
                      if (problem != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            problem,
                            style: GoogleFonts.manrope(
                              fontSize: 12,
                              color: muted,
                            ),
                          ),
                        ),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: controller.canSubmit
                              ? () async {
                                  if (await controller.submit()) {
                                    Get.back(result: true);
                                  }
                                }
                              : null,
                          child: controller.isPublishing.value
                              ? const FoumbotLoader.button()
                              : const Text('Publier'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }
}
