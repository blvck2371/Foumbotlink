import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../models/job_offer.dart';
import '../services/auth_service.dart';
import '../services/job_service.dart';
import '../services/upload_failure.dart';
import '../services/user_profile_service.dart';

/// Publication d'une offre d'emploi ou d'un appel à candidatures, par une
/// structure certifiée.
class JobComposeController extends GetxController {
  JobComposeController({JobService? service})
    : _service = service ?? JobService();

  final JobService _service;

  final kind = JobKind.offer.obs;
  final contract = Rxn<JobContract>();
  final duration = JobOffer.durations[2].$2.obs;
  final isPublishing = false.obs;
  final _tick = 0.obs;

  final titleCtrl = TextEditingController();
  final descriptionCtrl = TextEditingController();
  final howToApplyCtrl = TextEditingController();
  final locationCtrl = TextEditingController();

  UserProfileService get _profiles => Get.find<UserProfileService>();

  @override
  void onInit() {
    super.onInit();
    for (final c in [titleCtrl, descriptionCtrl, howToApplyCtrl]) {
      c.addListener(() => _tick.value++);
    }
  }

  /// Ce qui manque pour publier, ou `null` si tout est prêt.
  String? get problem {
    _tick.value;
    if (titleCtrl.text.trim().isEmpty) return 'Donnez un intitulé au poste.';
    if (descriptionCtrl.text.trim().length < 20) {
      return 'Décrivez le poste ou l’appel en quelques lignes.';
    }
    if (howToApplyCtrl.text.trim().isEmpty) {
      return 'Indiquez comment postuler.';
    }
    return null;
  }

  bool get canSubmit => problem == null && !isPublishing.value;

  bool get hasDraft =>
      titleCtrl.text.trim().isNotEmpty ||
      descriptionCtrl.text.trim().isNotEmpty ||
      howToApplyCtrl.text.trim().isNotEmpty;

  Future<bool> submit() async {
    if (!canSubmit) return false;
    final profile = _profiles.profile.value;
    if (profile == null) return false;
    isPublishing.value = true;
    try {
      await _service.publish(
        kind: kind.value,
        title: titleCtrl.text,
        description: descriptionCtrl.text,
        howToApply: howToApplyCtrl.text,
        location: locationCtrl.text,
        contract: contract.value,
        duration: duration.value,
        authorUid: Get.find<AuthService>().uid,
        authorName: profile.displayName,
        authorPhotoUrl: profile.photoUrl,
      );
      return true;
    } catch (e) {
      developer.log('Publication', name: 'JobComposeController', error: e);
      Get.snackbar(
        'Publication impossible',
        uploadFailureMessage(e),
        duration: const Duration(seconds: 4),
      );
      return false;
    } finally {
      isPublishing.value = false;
    }
  }

  @override
  void onClose() {
    titleCtrl.dispose();
    descriptionCtrl.dispose();
    howToApplyCtrl.dispose();
    locationCtrl.dispose();
    super.onClose();
  }
}
