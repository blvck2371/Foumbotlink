abstract class AppRoutes {
  static const splash = '/';
  static const onboarding = '/onboarding';
  static const home = '/home';
  static const feature = '/feature';
  static const feedPost = '/feed-post';
  static const savedPosts = '/saved-posts';
  static const search = '/search';
  static const compose = '/compose';
  static const auth = '/auth';
  static const market = '/market';
  static const marketDetail = '/market/detail';
  static const marketCompose = '/market/compose';
  static const marketAlerts = '/market/alerts';
  static const userProfile = '/user-profile';
  static const editProfile = '/user-profile/edit';
  static const community = '/community';

  /// Retrouver ses contacts du répertoire déjà présents sur l'app.
  static const contactSuggestions = '/community/contacts';
  static const conversations = '/conversations';
  static const chat = '/chat';
  static const call = '/call';
  static const demarches = '/demarches';
  static const demarcheDetail = '/demarches/detail';

  /// Suivi des dossiers déposés au guichet — la fonctionnalité centrale
  /// de l'app : mon code de suivi et l'état de mes démarches.
  static const dossiers = '/demarches/dossiers';
  static const dossierDetail = '/demarches/dossiers/detail';

  /// Guichet d'une structure validée : réception et avancement.
  static const structureDesk = '/demarches/guichet';

  /// Les démarches qu'une structure publie et tient à jour.
  static const structureDemarches = '/demarches/mes-demarches';
  static const notifications = '/notifications';
  static const settings = '/settings';
  static const moderation = '/moderation';

  /// Annuaire des professionnels, classés par note.
  static const directory = '/annuaire';

  /// Fiche d'un professionnel (`ProListing` ou son id).
  static const directoryDetail = '/annuaire/fiche';

  /// Créer ou modifier sa fiche pro.
  static const directoryEdit = '/annuaire/ma-fiche';

  /// Rubrique Emploi : offres et appels à candidatures des structures.
  static const jobs = '/emploi';

  /// Une offre (`JobOffer` en argument).
  static const jobDetail = '/emploi/offre';

  /// Publier une offre — structures certifiées.
  static const jobCompose = '/emploi/publier';

  /// Les offres de la structure connectée.
  static const jobMine = '/emploi/mes-offres';

  /// Menu Lives : lancer son direct ou entrer dans un live en cours.
  static const lives = '/lives';

  /// L'antenne de l'hôte.
  static const liveHost = '/lives/host';

  /// Regarder les lives en plein écran (`{'liveId': …}`).
  static const liveViewer = '/lives/watch';
}
