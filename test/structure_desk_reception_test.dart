import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:foumbotlik/controllers/structure_desk_controller.dart';
import 'package:foumbotlik/models/demarche.dart';
import 'package:foumbotlik/models/dossier.dart';
import 'package:foumbotlik/models/user_profile.dart';
import 'package:foumbotlik/screens/demarches/structure_desk_screen.dart';
import 'package:foumbotlik/services/auth_service.dart';
import 'package:foumbotlik/services/demarche_service.dart';
import 'package:foumbotlik/services/dossier_service.dart';
import 'package:foumbotlik/services/user_profile_service.dart';
import 'package:foumbotlik/theme/theme_controller.dart';

/// Guichet : le bouton « Enregistrer la réception » doit s'activer dès
/// que l'habitant est reconnu et que la démarche est renseignée — il
/// restait grisé, la carte de réception n'étant pas réactive.

StreamSubscription<QuerySnapshot<Map<String, dynamic>>> _idle() =>
    const Stream<QuerySnapshot<Map<String, dynamic>>>.empty().listen(null);

class _FakeDossiers implements DossierService {
  final received = <String>[];

  @override
  Stream<CodeLookup> watchCode(String raw) =>
      Stream.value(const CodeFound(uid: 'habitant', displayName: 'Awa'));

  @override
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>> watchStructure({
    required String structureUid,
    required void Function(List<Dossier>) onData,
    void Function(Object error)? onError,
  }) {
    scheduleMicrotask(() => onData(const []));
    return _idle();
  }

  @override
  Future<Dossier> receiveDossier({
    required String ownerUid,
    required String ownerName,
    required String trackingCode,
    required String structureUid,
    required String structureName,
    required String title,
    String? demarcheId,
    String? reference,
    List<String> steps = const [],
  }) async {
    received.add(title);
    return Dossier(
      id: 'd1',
      ownerUid: ownerUid,
      ownerName: ownerName,
      trackingCode: trackingCode,
      structureUid: structureUid,
      structureName: structureName,
      title: title,
      status: DossierStatus.receptionne,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
      events: const [],
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeDemarches implements DemarcheService {
  _FakeDemarches(this.list);
  final List<Demarche> list;

  @override
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>> watchByStructure({
    required String structureUid,
    required void Function(List<Demarche>) onData,
    void Function(Object error)? onError,
  }) {
    scheduleMicrotask(() => onData(list));
    return _idle();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAuth extends GetxService implements AuthService {
  @override
  String get uid => 'structure';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeProfiles extends GetxService implements UserProfileService {
  @override
  final profile = Rxn<UserProfile>();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final _demarche = Demarche(
  id: 'acte',
  structureUid: 'structure',
  structureName: 'Mairie',
  category: DemarcheCategory.values.first,
  title: 'Acte de naissance',
  description: '',
  documents: [],
  lieu: '',
  cout: '',
  delai: '',
  etapes: ['Reçu', 'Signé'],
);

Future<_FakeDossiers> _pumpDesk(
  WidgetTester tester, {
  List<Demarche> demarches = const [],
}) async {
  final dossiers = _FakeDossiers();
  Get.put<DossierService>(dossiers);
  Get.put<DemarcheService>(_FakeDemarches(demarches));
  Get.put<AuthService>(_FakeAuth());
  Get.put<UserProfileService>(_FakeProfiles());
  Get.put(ThemeController());
  Get.put(StructureDeskController());

  tester.view.physicalSize = const Size(1200, 2600);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(const GetMaterialApp(home: StructureDeskScreen()));
  await tester.pump();

  await tester.enterText(find.byType(TextField).first, 'ABC2345');
  await tester.pump();
  await tester.pump();
  return dossiers;
}

ElevatedButton _receiveButton(WidgetTester tester) => tester.widget(
  find.ancestor(
    of: find.text('Enregistrer la réception'),
    matching: find.byType(ElevatedButton),
  ),
);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    GoogleFonts.config.allowRuntimeFetching = false;
  });
  tearDown(Get.reset);

  testWidgets('intitulé libre : le bouton s’active à la saisie', (
    tester,
  ) async {
    final dossiers = await _pumpDesk(tester);

    expect(find.text('Awa'), findsOneWidget);
    expect(_receiveButton(tester).onPressed, isNull);

    await tester.enterText(
      find.widgetWithText(TextField, 'Intitulé de la démarche'),
      'Certificat de résidence',
    );
    await tester.pump();

    expect(_receiveButton(tester).onPressed, isNotNull);
    await tester.tap(find.text('Enregistrer la réception'));
    await tester.pump();
    expect(dossiers.received, ['Certificat de résidence']);
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('démarche choisie dans la liste : le bouton s’active', (
    tester,
  ) async {
    final dossiers = await _pumpDesk(tester, demarches: [_demarche]);

    expect(_receiveButton(tester).onPressed, isNull);

    await tester.tap(find.text('Autre (saisie libre)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Acte de naissance').last);
    await tester.pumpAndSettle();

    expect(_receiveButton(tester).onPressed, isNotNull);
    await tester.tap(find.text('Enregistrer la réception'));
    await tester.pump();
    expect(dossiers.received, ['Acte de naissance']);
    await tester.pump(const Duration(seconds: 4));
  });
}
