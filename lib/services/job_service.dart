import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/job_offer.dart';

/// Accès à la collection `jobs` (rubrique Emploi).
class JobService {
  JobService({FirebaseFirestore? db})
    : _col = (db ?? FirebaseFirestore.instance).collection('jobs');

  final CollectionReference<Map<String, dynamic>> _col;
  final _rng = Random();

  /// Offres ouvertes dans l'ordre de leur nombre aléatoire. Index
  /// composite `open` + `random` (firestore.indexes.json).
  Query<Map<String, dynamic>> get _open =>
      _col.where('open', isEqualTo: true).orderBy('random');

  /// Une page d'offres ouvertes, dans l'ordre aléatoire de [cursor]. Le
  /// curseur avance tout seul : on parcourt d'abord de son point de départ
  /// jusqu'à 1, puis de 0 jusqu'au point de départ — chaque offre passe
  /// une fois, dans un ordre différent à chaque visite.
  Future<List<JobOffer>> nextPage(JobCursor cursor, {int size = 10}) async {
    final out = <JobOffer>[];
    while (out.length < size && !cursor.done) {
      var q = cursor.wrapped
          ? _open.where('random', isLessThan: cursor.pivot)
          : _open.where('random', isGreaterThanOrEqualTo: cursor.pivot);
      final last = cursor._last;
      if (last != null) q = q.startAfterDocument(last);
      final want = size - out.length;
      final snap = await q.limit(want).get();
      if (snap.docs.isNotEmpty) cursor._last = snap.docs.last;
      for (final doc in snap.docs) {
        final job = JobOffer.fromDoc(doc);
        // Échue mais pas encore fermée par la fonction horaire.
        if (job.isActive && cursor._seen.add(job.id)) out.add(job);
      }
      if (snap.docs.length < want) {
        if (cursor.wrapped) {
          cursor.done = true;
        } else {
          cursor.wrapped = true;
          cursor._last = null;
        }
      }
    }
    return out;
  }

  /// Nouveau parcours, au point de départ tiré au sort.
  JobCursor newCursor() => JobCursor._(_rng.nextDouble());

  /// Toutes les offres d'une structure, ouvertes ou non, les plus récentes
  /// d'abord.
  Future<List<JobOffer>> byAuthor(String uid) async {
    final snap = await _col
        .where('authorUid', isEqualTo: uid)
        .orderBy('createdAt', descending: true)
        .limit(100)
        .get();
    return snap.docs.map(JobOffer.fromDoc).toList();
  }

  Future<JobOffer?> byId(String id) async {
    final doc = await _col.doc(id).get();
    return doc.exists ? JobOffer.fromDoc(doc) : null;
  }

  Future<void> publish({
    required JobKind kind,
    required String title,
    required String description,
    required String howToApply,
    required String location,
    required JobContract? contract,
    required Duration duration,
    required String authorUid,
    required String authorName,
    String? authorPhotoUrl,
  }) {
    return _col.doc().set({
      'kind': kind.name,
      'title': title.trim(),
      'description': description.trim(),
      'howToApply': howToApply.trim(),
      'location': location.trim(),
      'contract': ?contract?.name,
      'authorUid': authorUid,
      'authorName': authorName,
      if (authorPhotoUrl != null && authorPhotoUrl.isNotEmpty)
        'authorPhotoUrl': authorPhotoUrl,
      'endsAt': Timestamp.fromDate(DateTime.now().add(duration)),
      'createdAt': FieldValue.serverTimestamp(),
      'random': _rng.nextDouble(),
      'open': true,
    });
  }

  /// Clôture avant l'échéance : l'offre disparaît de la liste.
  Future<void> close(String id) => _col.doc(id).update({'open': false});

  Future<void> delete(String id) => _col.doc(id).delete();
}

/// Où en est un parcours aléatoire de la liste.
class JobCursor {
  JobCursor._(this.pivot);

  final double pivot;
  bool wrapped = false;
  bool done = false;
  DocumentSnapshot<Map<String, dynamic>>? _last;
  final _seen = <String>{};
}
