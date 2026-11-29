import 'package:cloud_firestore/cloud_firestore.dart';

/// Offre d'emploi ou appel à candidatures — rubrique Emploi.
///
/// Seules les structures certifiées publient (vérifié par firestore.rules) ;
/// les habitants consultent. Une offre court jusqu'à [endsAt] : ensuite
/// elle n'est plus servie (`open` passe à faux, voir functions/jobs.js).
///
/// [random] est tiré à la création, une fois pour toutes : la liste est
/// parcourue dans l'ordre de ce nombre à partir d'un point de départ tiré
/// au sort à chaque visite, ce qui donne un ordre aléatoire paginable
/// (défilement infini) sans relire toute la collection.
class JobOffer {
  const JobOffer({
    required this.id,
    required this.kind,
    required this.title,
    required this.description,
    required this.howToApply,
    required this.authorUid,
    required this.authorName,
    required this.endsAt,
    required this.createdAt,
    required this.random,
    this.authorPhotoUrl,
    this.location = '',
    this.contract,
    this.open = true,
  });

  static const maxTitle = 100;
  static const maxDescription = 3000;
  static const maxHowToApply = 500;
  static const maxLocation = 80;

  /// Durées proposées à la publication.
  static const durations = <(String, Duration)>[
    ('1 semaine', Duration(days: 7)),
    ('2 semaines', Duration(days: 14)),
    ('1 mois', Duration(days: 30)),
    ('2 mois', Duration(days: 60)),
  ];

  final String id;
  final JobKind kind;
  final String title;
  final String description;

  /// Comment postuler : où déposer, qui appeler, quels documents.
  final String howToApply;
  final String authorUid;
  final String authorName;
  final String? authorPhotoUrl;
  final String location;
  final JobContract? contract;
  final DateTime endsAt;
  final DateTime createdAt;
  final double random;
  final bool open;

  bool get isExpired => !DateTime.now().isBefore(endsAt);

  /// Encore affichable : ouverte et pas échue (la fonction qui ferme les
  /// offres échues ne passe qu'une fois par heure).
  bool get isActive => open && !isExpired;

  /// « Plus que 3 jours », « Dernier jour », « Clôturée ».
  String get deadlineLabel {
    if (!isActive) return 'Clôturée';
    final left = endsAt.difference(DateTime.now());
    if (left.inDays >= 1) {
      final d = left.inDays + (left.inHours % 24 > 0 ? 1 : 0);
      return 'Plus que $d jour${d > 1 ? 's' : ''}';
    }
    return 'Dernier jour';
  }

  /// « jusqu'au 12/01/2027 ».
  String get deadlineDate {
    String two(int n) => n.toString().padLeft(2, '0');
    return "jusqu'au ${two(endsAt.day)}/${two(endsAt.month)}/${endsAt.year}";
  }

  factory JobOffer.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return JobOffer(
      id: doc.id,
      kind: JobKind.values.firstWhere(
        (k) => k.name == d['kind'],
        orElse: () => JobKind.offer,
      ),
      title: d['title'] as String? ?? '',
      description: d['description'] as String? ?? '',
      howToApply: d['howToApply'] as String? ?? '',
      authorUid: d['authorUid'] as String? ?? '',
      authorName: d['authorName'] as String? ?? '',
      authorPhotoUrl: d['authorPhotoUrl'] as String?,
      location: d['location'] as String? ?? '',
      contract: JobContract.values
          .where((c) => c.name == d['contract'])
          .firstOrNull,
      endsAt: (d['endsAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      random: (d['random'] as num?)?.toDouble() ?? 0,
      open: d['open'] as bool? ?? false,
    );
  }
}

enum JobKind {
  offer('Offre d’emploi'),
  call('Appel à candidatures');

  const JobKind(this.label);
  final String label;
}

enum JobContract {
  cdi('CDI'),
  cdd('CDD'),
  stage('Stage'),
  mission('Mission / prestation'),
  benevolat('Bénévolat'),
  autre('Autre');

  const JobContract(this.label);
  final String label;
}
