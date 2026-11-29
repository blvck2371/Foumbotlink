import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/job_offer.dart';
import '../../theme/app_colors.dart';
import '../../widgets/user_avatar.dart';
import '../../widgets/verified_badge.dart';

/// Couleur d'une catégorie : bleu pour les offres, orange pour les appels.
Color jobKindColor(JobKind kind) =>
    kind == JobKind.offer ? AppColors.blue : AppColors.orange;

/// Étiquette de catégorie (« OFFRE D'EMPLOI »).
class JobKindTag extends StatelessWidget {
  const JobKindTag({super.key, required this.kind});

  final JobKind kind;

  @override
  Widget build(BuildContext context) {
    final color = jobKindColor(kind);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        kind.label.toUpperCase(),
        style: GoogleFonts.manrope(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.6,
          color: color,
        ),
      ),
    );
  }
}

/// Une offre dans la liste.
class JobCard extends StatelessWidget {
  const JobCard({
    super.key,
    required this.job,
    required this.isDark,
    required this.onTap,
  });

  final JobOffer job;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ink = isDark ? AppColors.white : AppColors.black;
    final muted = isDark ? AppColors.whiteMuted : AppColors.gray;
    final facts = [
      if (job.contract != null) job.contract!.label,
      if (job.location.isNotEmpty) job.location,
    ];
    return Material(
      color: isDark ? AppColors.blackSoft : AppColors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDark ? AppColors.blackElevated : const Color(0xFFE8E8E8),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  JobKindTag(kind: job.kind),
                  const Spacer(),
                  Icon(Icons.schedule, size: 14, color: muted),
                  const SizedBox(width: 4),
                  Text(
                    job.deadlineLabel,
                    style: GoogleFonts.manrope(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: muted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                job.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                  color: ink,
                ),
              ),
              if (facts.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  facts.join(' · '),
                  style: GoogleFonts.manrope(fontSize: 13, color: muted),
                ),
              ],
              const SizedBox(height: 8),
              Text(
                job.description,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.manrope(
                  fontSize: 14,
                  height: 1.4,
                  color: muted,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  UserAvatar(
                    name: job.authorName,
                    photoUrl: job.authorPhotoUrl,
                    radius: 12,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: NameWithBadge(
                        name: job.authorName,
                        uid: job.authorUid,
                        hint: true,
                        badgeSize: 13,
                        style: GoogleFonts.manrope(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: ink,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class JobEmpty extends StatelessWidget {
  const JobEmpty({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    required this.ink,
    required this.muted,
  });

  final IconData icon;
  final String title;
  final String body;
  final Color ink;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 24, 32, 96),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 48, color: muted),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: GoogleFonts.spaceGrotesk(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            body,
            textAlign: TextAlign.center,
            style: GoogleFonts.manrope(fontSize: 14, height: 1.4, color: muted),
          ),
        ],
      ),
    );
  }
}
