import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../models/job_offer.dart';
import '../../routes/app_routes.dart';
import '../../services/auth_service.dart';
import '../../services/job_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/theme_controller.dart';
import '../../widgets/foumbot_app_bar.dart';
import '../../widgets/foumbot_loader.dart';
import 'job_widgets.dart';

/// « Mes offres » : toutes les annonces de la structure connectée, en
/// cours ou clôturées, les plus récentes d'abord.
class JobMineScreen extends StatefulWidget {
  const JobMineScreen({super.key});

  @override
  State<JobMineScreen> createState() => _JobMineScreenState();
}

class _JobMineScreenState extends State<JobMineScreen> {
  final _service = JobService();
  late Future<List<JobOffer>> _future = _load();

  Future<List<JobOffer>> _load() =>
      _service.byAuthor(Get.find<AuthService>().uid);

  Future<void> _open(JobOffer job) async {
    final changed = await Get.toNamed(AppRoutes.jobDetail, arguments: job);
    if (changed == true && mounted) setState(() => _future = _load());
  }

  @override
  Widget build(BuildContext context) {
    final themeController = Get.find<ThemeController>();
    return Obx(() {
      final isDark = themeController.isDarkMode;
      final ink = isDark ? AppColors.white : AppColors.black;
      final muted = isDark ? AppColors.whiteMuted : AppColors.gray;
      return Scaffold(
        backgroundColor: isDark ? AppColors.black : AppColors.white,
        appBar: FoumbotAppBar(isDark: isDark, title: 'Mes offres'),
        body: FutureBuilder<List<JobOffer>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: FoumbotLoader());
            }
            if (snap.hasError) {
              return JobEmpty(
                icon: Icons.cloud_off,
                title: 'Offres indisponibles',
                body: 'Vérifiez votre connexion et réessayez.',
                ink: ink,
                muted: muted,
              );
            }
            final jobs = snap.data ?? const [];
            if (jobs.isEmpty) {
              return JobEmpty(
                icon: Icons.work_outline,
                title: 'Aucune offre publiée',
                body: 'Vos offres et appels à candidatures apparaîtront ici.',
                ink: ink,
                muted: muted,
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: jobs.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) => Opacity(
                opacity: jobs[i].isActive ? 1 : 0.55,
                child: JobCard(
                  job: jobs[i],
                  isDark: isDark,
                  onTap: () => _open(jobs[i]),
                ),
              ),
            );
          },
        ),
      );
    });
  }
}
