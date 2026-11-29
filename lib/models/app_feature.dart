import 'package:flutter/material.dart';

/// Modules principaux de Foumbot Link.
enum AppFeatureId {
  venteAchat,
  annuaire,
  emploi,
  demarches,
  communaute,
  messages,
  lives,
  enregistres,
  notifications,
  profil,
  parametres,
}

/// Regroupement des modules dans le tiroir — pour que le menu ait une
/// hiérarchie lisible au lieu d'une liste plate mélangeant fil,
/// services municipaux et compte.
enum AppFeatureSection {
  /// Fil, échanges et vie communautaire.
  community,

  /// Démarches administratives portées par la mairie.
  municipalServices,

  /// Compte et préférences de l'utilisateur.
  account,
}

class AppFeature {
  const AppFeature({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.section,
  });

  final AppFeatureId id;
  final String title;
  final String subtitle;
  final IconData icon;
  final AppFeatureSection section;

  static const all = <AppFeature>[
    AppFeature(
      id: AppFeatureId.communaute,
      title: 'Communauté',
      subtitle: 'Échanger entre habitants',
      icon: Icons.people_outlined,
      section: AppFeatureSection.community,
    ),
    AppFeature(
      id: AppFeatureId.messages,
      title: 'Messages',
      subtitle: 'Discuter avec les membres',
      icon: Icons.chat_outlined,
      section: AppFeatureSection.community,
    ),
    AppFeature(
      id: AppFeatureId.lives,
      title: 'Lives',
      subtitle: 'Regarder ou lancer un direct',
      icon: Icons.live_tv_outlined,
      section: AppFeatureSection.community,
    ),
    AppFeature(
      id: AppFeatureId.enregistres,
      title: 'Enregistrés',
      subtitle: 'Vos publications mises de côté',
      icon: Icons.bookmark_border,
      section: AppFeatureSection.community,
    ),
    AppFeature(
      id: AppFeatureId.venteAchat,
      title: 'Vente & Achat',
      subtitle: 'Marché local entre habitants',
      icon: Icons.storefront_outlined,
      section: AppFeatureSection.community,
    ),
    AppFeature(
      id: AppFeatureId.annuaire,
      title: 'Annuaire',
      subtitle: 'Artisans et professionnels notés par les habitants',
      icon: Icons.contact_phone_outlined,
      section: AppFeatureSection.community,
    ),
    AppFeature(
      id: AppFeatureId.emploi,
      title: 'Emploi',
      subtitle: 'Offres et appels à candidatures des structures',
      icon: Icons.work_outline,
      section: AppFeatureSection.community,
    ),
    AppFeature(
      id: AppFeatureId.demarches,
      title: 'Démarches',
      subtitle: 'Services et formalités administratives',
      icon: Icons.assignment_outlined,
      section: AppFeatureSection.municipalServices,
    ),
    AppFeature(
      id: AppFeatureId.notifications,
      title: 'Notifications',
      subtitle: 'Alertes et messages reçus',
      icon: Icons.notifications_outlined,
      section: AppFeatureSection.account,
    ),
    AppFeature(
      id: AppFeatureId.profil,
      title: 'Profil',
      subtitle: 'Compte et informations personnelles',
      icon: Icons.person_outline,
      section: AppFeatureSection.account,
    ),
    AppFeature(
      id: AppFeatureId.parametres,
      title: 'Paramètres',
      subtitle: 'Préférences de l’application',
      icon: Icons.settings_outlined,
      section: AppFeatureSection.account,
    ),
  ];

  static AppFeature byId(AppFeatureId id) => all.firstWhere((f) => f.id == id);
}
