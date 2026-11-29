import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foumbotlik/models/post_poll.dart';

void main() {
  final endsAt = DateTime.now().add(const Duration(days: 3));

  test('un nouveau sondage ne porte aucun décompte', () {
    final field = PostPoll.newDocField(
      optionTexts: [' Lundi ', 'Mardi'],
      endsAt: endsAt,
    );
    expect(field.keys, unorderedEquals(['options', 'optionIds', 'endsAt']));
    expect(field['optionIds'], ['o0', 'o1']);
    expect((field['options'] as List).first, {'id': 'o0', 'text': 'Lundi'});
  });

  test('relu sans décompte : zéro vote, aucun choix en tête', () {
    final poll = PostPoll.fromDoc({
      'poll': PostPoll.newDocField(optionTexts: ['A', 'B'], endsAt: endsAt),
    })!;
    expect(poll.totalVotes, 0);
    expect(poll.shareOf('o0'), 0);
    expect(poll.leaders, isEmpty);
    expect(poll.isClosed, isFalse);
  });

  test('parts et égalité en tête', () {
    final poll = PostPoll.fromDoc({
      'poll': {
        'options': [
          {'id': 'o0', 'text': 'A'},
          {'id': 'o1', 'text': 'B'},
          {'id': 'o2', 'text': 'C'},
        ],
        'endsAt': Timestamp.fromDate(endsAt),
        'counts': {'o0': 2, 'o1': 2},
        'totalVotes': 4,
      },
    })!;
    expect(poll.shareOf('o0'), 0.5);
    expect(poll.countOf('o2'), 0);
    expect(poll.leaders, {'o0', 'o1'});
    expect(poll.votesLabel, '4 votes');
  });

  test('sondage clos', () {
    final poll = PostPoll(
      options: const [
        PollOption(id: 'o0', text: 'A'),
        PollOption(id: 'o1', text: 'B'),
      ],
      endsAt: DateTime.now().subtract(const Duration(minutes: 1)),
    );
    expect(poll.isClosed, isTrue);
    expect(poll.remainingLabel, 'Terminé');
  });

  test('document sans sondage ou illisible', () {
    expect(PostPoll.fromDoc({}), isNull);
    expect(PostPoll.fromDoc({'poll': {'options': []}}), isNull);
  });
}
