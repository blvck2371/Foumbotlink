import 'dart:developer' as developer;

import 'package:get/get.dart';

import '../models/job_offer.dart';
import '../routes/app_routes.dart';
import '../services/auth_service.dart';
import '../services/job_service.dart';
import '../services/user_profile_service.dart';

/// Rubrique Emploi : offres et appels à candidatures des structures, dans
/// un ordre aléatoire tiré à chaque visite, chargés au fil du défilement.
class JobsController extends GetxController {
  JobsController({JobService? service}) : _service = service ?? JobService();

  final JobService _service;
  JobService get service => _service;

  static const pageSize = 10;

  final items = <JobOffer>[].obs;
  final isLoading = true.obs;
  final isLoadingMore = false.obs;
  final hasMore = true.obs;
  final error = RxnString();

  /// Filtre « offres d'emploi » / « appels à candidatures » ; `null` :
  /// tout. Appliqué à l'affichage — le parcours aléatoire reste le même.
  final kindFilter = Rxn<JobKind>();

  late JobCursor _cursor;

  UserProfileService get _profiles => Get.find<UserProfileService>();

  /// Seules les structures certifiées publient (les règles Firestore
  /// refusent les autres).
  bool get canPublish {
    final p = _profiles.profile.value;
    return p != null && p.accountType.canPublishOfficialContent && p.verified;
  }

  /// Structure pas encore certifiée : on lui explique pourquoi le bouton
  /// manque, au lieu de le cacher sans mot.
  bool get isPendingStructure {
    final p = _profiles.profile.value;
    return p != null && p.accountType.canPublishOfficialContent && !p.verified;
  }

  String? get myUid {
    final auth = Get.find<AuthService>();
    return auth.isSignedIn ? auth.uid : null;
  }

  List<JobOffer> get visible {
    final k = kindFilter.value;
    return k == null ? items : items.where((j) => j.kind == k).toList();
  }

  @override
  void onInit() {
    super.onInit();
    load();
  }

  /// Nouveau tirage : autre ordre, depuis le début.
  Future<void> load() async {
    _cursor = _service.newCursor();
    error.value = null;
    hasMore.value = true;
    isLoading.value = items.isEmpty;
    try {
      final page = await _service.nextPage(_cursor, size: pageSize);
      items.assignAll(page);
      hasMore.value = !_cursor.done;
      _fillIfShort();
    } catch (e) {
      developer.log('Chargement', name: 'JobsController', error: e);
      if (items.isEmpty) {
        error.value = 'Vérifiez votre connexion et réessayez.';
      }
    } finally {
      isLoading.value = false;
    }
  }

  /// Page suivante, appelée quand on approche du bas de la liste.
  Future<void> loadMore() async {
    if (isLoading.value || isLoadingMore.value || !hasMore.value) return;
    isLoadingMore.value = true;
    try {
      final page = await _service.nextPage(_cursor, size: pageSize);
      items.addAll(page);
      hasMore.value = !_cursor.done;
      _fillIfShort();
    } catch (e) {
      developer.log('Page suivante', name: 'JobsController', error: e);
    } finally {
      isLoadingMore.value = false;
    }
  }

  void setKind(JobKind? kind) {
    kindFilter.value = kind;
    _fillIfShort();
  }

  /// Avec un filtre, une page peut ne rien apporter à l'écran ; sans
  /// contenu à faire défiler, le défilement infini ne se déclencherait
  /// plus. On charge donc la suite tant que l'écran est presque vide.
  void _fillIfShort() {
    if (visible.length < 6 && hasMore.value) {
      Future.microtask(loadMore);
    }
  }

  void openDetail(JobOffer job) =>
      Get.toNamed(AppRoutes.jobDetail, arguments: job);

  Future<void> openCompose() async {
    final published = await Get.toNamed(AppRoutes.jobCompose);
    if (published == true) await load();
  }

  void openMine() => Get.toNamed(AppRoutes.jobMine);

  /// Retire une offre de la liste affichée après clôture ou suppression.
  void forget(String id) => items.removeWhere((j) => j.id == id);
}
