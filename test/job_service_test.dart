import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foumbotlik/services/job_service.dart';

Future<void> _seed(FakeFirebaseFirestore db, int n, {int closed = 0}) async {
  for (var i = 0; i < n; i++) {
    await db.collection('jobs').doc('j$i').set({
      'kind': 'offer',
      'title': 'Poste $i',
      'description': 'Description du poste numéro $i.',
      'howToApply': 'Mairie',
      'location': '',
      'authorUid': 's',
      'authorName': 'Mairie',
      'endsAt': Timestamp.fromDate(
        DateTime.now().add(Duration(days: i < closed ? -1 : 10)),
      ),
      'createdAt': Timestamp.now(),
      'random': (i * 37 % n) / n,
      'open': true,
    });
  }
}

void main() {
  test('chaque offre ouverte passe exactement une fois, page après page',
      () async {
    final db = FakeFirebaseFirestore();
    await _seed(db, 23);
    final service = JobService(db: db);
    final cursor = service.newCursor();
    final ids = <String>[];
    var pages = 0;
    while (!cursor.done && pages < 10) {
      ids.addAll((await service.nextPage(cursor, size: 5)).map((j) => j.id));
      pages++;
    }
    expect(ids.length, 23);
    expect(ids.toSet().length, 23);
  });

  test('deux visites ne suivent pas le même ordre', () async {
    final db = FakeFirebaseFirestore();
    await _seed(db, 30);
    final service = JobService(db: db);
    Future<List<String>> firstPage() async =>
        (await service.nextPage(service.newCursor(), size: 30))
            .map((j) => j.id)
            .toList();
    final orders = {for (var i = 0; i < 6; i++) (await firstPage()).join()};
    expect(orders.length, greaterThan(1));
  });

  test('une offre échue n’est pas servie', () async {
    final db = FakeFirebaseFirestore();
    await _seed(db, 8, closed: 3);
    final service = JobService(db: db);
    final page = await service.nextPage(service.newCursor(), size: 50);
    expect(page.length, 5);
  });
}
