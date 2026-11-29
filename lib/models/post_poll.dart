import 'package:cloud_firestore/cloud_firestore.dart';

/// Sondage attaché à une publication — réservé aux structures certifiées
/// (vérifié aussi par firestore.rules). La question est le titre de la
/// publication ; ce modèle porte les choix, la date de clôture et le
/// décompte.
///
/// Le décompte n'est écrit que par le serveur (`onPollVote` dans
/// functions/polls.js), à partir des bulletins
/// `posts/{postId}/votes/{uid}` : un client ne peut pas gonfler un choix.
class PostPoll {
  const PostPoll({
    required this.options,
    required this.endsAt,
    this.counts = const {},
    this.totalVotes = 0,
  });

  static const minOptions = 2;
  static const maxOptions = 6;
  static const maxOptionLength = 80;

  /// Durées proposées à la création.
  static const durations = <(String, Duration)>[
    ('1 jour', Duration(days: 1)),
    ('3 jours', Duration(days: 3)),
    ('1 semaine', Duration(days: 7)),
    ('1 mois', Duration(days: 30)),
  ];

  final List<PollOption> options;
  final DateTime endsAt;

  /// Voix par identifiant de choix.
  final Map<String, int> counts;
  final int totalVotes;

  bool get isClosed => !DateTime.now().isBefore(endsAt);

  int countOf(String optionId) => counts[optionId] ?? 0;

  /// Part d'un choix, entre 0 et 1.
  double shareOf(String optionId) =>
      totalVotes == 0 ? 0 : countOf(optionId) / totalVotes;

  /// Identifiants des choix en tête (plusieurs en cas d'égalité) ; vide
  /// tant que personne n'a voté.
  Set<String> get leaders {
    if (totalVotes == 0) return const {};
    final best = counts.values.fold<int>(0, (a, b) => a > b ? a : b);
    return {
      for (final o in options)
        if (countOf(o.id) == best) o.id,
    };
  }

  /// « 2 jours restants », « 5 h restantes », « Terminé ».
  String get remainingLabel {
    final left = endsAt.difference(DateTime.now());
    if (left.isNegative || left == Duration.zero) return 'Terminé';
    if (left.inDays >= 1) {
      return '${left.inDays} jour${left.inDays > 1 ? 's' : ''} restant'
          '${left.inDays > 1 ? 's' : ''}';
    }
    if (left.inHours >= 1) {
      return '${left.inHours} h restante${left.inHours > 1 ? 's' : ''}';
    }
    final m = left.inMinutes < 1 ? 1 : left.inMinutes;
    return '$m min restante${m > 1 ? 's' : ''}';
  }

  String get votesLabel =>
      '$totalVotes vote${totalVotes > 1 ? 's' : ''}';

  PostPoll copyWith({Map<String, int>? counts, int? totalVotes}) => PostPoll(
    options: options,
    endsAt: endsAt,
    counts: counts ?? this.counts,
    totalVotes: totalVotes ?? this.totalVotes,
  );

  /// Lit le champ `poll` d'un document de publication ; `null` si absent
  /// ou illisible.
  static PostPoll? fromDoc(Map<String, dynamic> d) {
    final raw = d['poll'];
    if (raw is! Map) return null;
    final options = [
      for (final o in (raw['options'] as List? ?? const []))
        if (o is Map && o['id'] is String && o['text'] is String)
          PollOption(id: o['id'] as String, text: o['text'] as String),
    ];
    final endsAt = (raw['endsAt'] as Timestamp?)?.toDate();
    if (options.length < minOptions || endsAt == null) return null;
    final counts = <String, int>{};
    final rawCounts = raw['counts'];
    if (rawCounts is Map) {
      rawCounts.forEach((k, v) {
        if (k is String && v is num) counts[k] = v.toInt();
      });
    }
    return PostPoll(
      options: options,
      endsAt: endsAt,
      counts: counts,
      totalVotes: (raw['totalVotes'] as num?)?.toInt() ?? 0,
    );
  }

  /// Champ `poll` d'une nouvelle publication. `optionIds` double la liste
  /// des choix sous une forme que les règles Firestore savent tester
  /// (`optionId in poll.optionIds`). Pas de décompte : `counts` et
  /// `totalVotes` n'existent qu'une fois écrits par le serveur, et les
  /// règles refusent qu'un client les fournisse.
  static Map<String, dynamic> newDocField({
    required List<String> optionTexts,
    required DateTime endsAt,
  }) {
    final options = [
      for (var i = 0; i < optionTexts.length; i++)
        {'id': 'o$i', 'text': optionTexts[i].trim()},
    ];
    return {
      'options': options,
      'optionIds': [for (final o in options) o['id']],
      'endsAt': Timestamp.fromDate(endsAt),
    };
  }
}

class PollOption {
  const PollOption({required this.id, required this.text});

  final String id;
  final String text;
}

/// Sondage en cours de rédaction : les choix saisis et la durée.
class PollDraft {
  const PollDraft({required this.options, required this.duration});

  final List<String> options;
  final Duration duration;
}
