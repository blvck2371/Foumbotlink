import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../controllers/jobs_controller.dart';
import '../../models/job_offer.dart';
import '../../theme/app_colors.dart';
import '../../theme/theme_controller.dart';
import '../../widgets/foumbot_app_bar.dart';
import '../../widgets/foumbot_loader.dart';
import 'job_widgets.dart';

/// Rubrique Emploi : les offres et appels à candidatures des structures,
/// dans un ordre aléatoire différent à chaque visite, chargés au fil du
/// défilement.
class JobsScreen extends GetView<JobsController> {
  const JobsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final themeController = Get.find<ThemeController>();

    return Obx(() {
      final isDark = themeController.isDarkMode;
      final ink = isDark ? AppColors.white : AppColors.black;
      final muted = isDark ? AppColors.whiteMuted : AppColors.gray;
      final loading = controller.isLoading.value;
      final error = controller.error.value;
      final items = controller.visible;
      final canPublish = controller.canPublish;

      return Scaffold(
        backgroundColor: isDark ? AppColors.black : AppColors.white,
        appBar: FoumbotAppBar(
          isDark: isDark,
          title: 'Emploi',
          actions: [
            if (canPublish)
              IconButton(
                tooltip: 'Mes offres',
                icon: const Icon(Icons.work_history_outlined),
                onPressed: controller.openMine,
              ),
          ],
        ),
        floatingActionButton: canPublish
            ? FloatingActionButton.extended(
                onPressed: controller.openCompose,
                backgroundColor: AppColors.orange,
                foregroundColor: AppColors.white,
                icon: const Icon(Icons.add),
                label: Text(
                  'Publier une offre',
                  style: GoogleFonts.manrope(fontWeight: FontWeight.w700),
                ),
              )
            : null,
        body: RefreshIndicator(
          color: AppColors.orange,
          onRefresh: controller.load,
          child: NotificationListener<ScrollNotification>(
            // Défilement infini : la page suivante part quand il reste
            // moins d'un écran et demi à lire.
            onNotification: (n) {
              if (n.metrics.extentAfter < n.metrics.viewportDimension * 1.5) {
                controller.loadMore();
              }
              return false;
            },
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              slivers: [
                SliverToBoxAdapter(
                  child: _Header(
                    isDark: isDark,
                    ink: ink,
                    muted: muted,
                    pending: controller.isPendingStructure,
                  ),
                ),
                if (loading)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(child: FoumbotLoader()),
                  )
                else if (error != null)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: JobEmpty(
                      icon: Icons.cloud_off,
                      title: 'Offres indisponibles',
                      body: error,
                      ink: ink,
                      muted: muted,
                    ),
                  )
                else if (items.isEmpty && !controller.hasMore.value)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: JobEmpty(
                      icon: Icons.work_outline,
                      title: controller.items.isEmpty
                          ? 'Aucune offre pour le moment'
                          : 'Rien dans cette catégorie',
                      body: controller.items.isEmpty
                          ? 'Les offres d’emploi et appels à candidatures '
                                'des structures de la commune apparaîtront '
                                'ici.'
                          : 'Essayez l’autre catégorie.',
                      ink: ink,
                      muted: muted,
                    ),
                  )
                else ...[
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                    sliver: SliverList.separated(
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, i) => JobCard(
                        job: items[i],
                        isDark: isDark,
                        onTap: () => controller.openDetail(items[i]),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 18, 16, 110),
                      child: Center(
                        child: controller.hasMore.value
                            ? const FoumbotLoader()
                            : Text(
                                'Vous avez vu toutes les offres',
                                style: GoogleFonts.manrope(
                                  fontSize: 13,
                                  color: muted,
                                ),
                              ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    });
  }
}

class _Header extends GetView<JobsController> {
  const _Header({
    required this.isDark,
    required this.ink,
    required this.muted,
    required this.pending,
  });

  final bool isDark;
  final Color ink;
  final Color muted;
  final bool pending;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'COMMUNE DE FOUMBOT',
            style: GoogleFonts.manrope(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
              color: AppColors.orange,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Offres d’emploi',
            style: GoogleFonts.spaceGrotesk(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              color: ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Les postes et appels à candidatures publiés par les structures '
            'certifiées de la commune.',
            style: GoogleFonts.manrope(fontSize: 14, height: 1.4, color: muted),
          ),
          if (pending) ...[
            const SizedBox(height: 10),
            Text(
              'Votre structure pourra publier des offres une fois certifiée.',
              style: GoogleFonts.manrope(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.blue,
              ),
            ),
          ],
          const SizedBox(height: 14),
          Obx(() {
            final k = controller.kindFilter.value;
            return Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Tout'),
                  selected: k == null,
                  onSelected: (_) => controller.setKind(null),
                ),
                for (final kind in JobKind.values)
                  ChoiceChip(
                    label: Text(kind.label),
                    selected: k == kind,
                    onSelected: (_) => controller.setKind(kind),
                  ),
              ],
            );
          }),
        ],
      ),
    );
  }
}
