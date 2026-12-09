import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarz_kitchen/core/media/media.dart';
import 'package:jarz_kitchen/core/sync/backend.dart';
import 'package:jarz_kitchen/core/widgets/person_chip.dart';

void main() {
  test('household accounts map to the people ids and hosted emails', () {
    expect(HouseholdAccount.abdelrahman.person, 'him');
    expect(HouseholdAccount.reem.person, 'her');
    expect(HouseholdAccount.abdelrahman.email, 'abdelrahman@kitchen.orderjarz.com');
    expect(HouseholdAccount.reem.key, 'reem');
  });

  test('auth failures get stable codes', () {
    expect(authFailureCode(const AuthFailure(AuthFailure.weak)), AuthFailure.weak);
    expect(authFailureCode(Exception('SocketException: Failed host lookup')), AuthFailure.offline);
    expect(authFailureCode(StateError('boom')), AuthFailure.other);
  });

  test('media URLs use the hosted default base', () {
    expect(mediaBaseUrl, 'https://erp.orderjarz.com/kitchen/media');
    expect(dishPhotoUrl('dish-a1'), 'https://erp.orderjarz.com/kitchen/media/dishes/dish-a1.webp');
    expect(exerciseDemoUrl('ex-goblet-squat'), 'https://erp.orderjarz.com/kitchen/media/exercises/ex-goblet-squat.gif');
  });

  testWidgets('dish photo shows the placeholder (no network in tests)', (t) async {
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: Center(child: SizedBox(width: 300, child: DishPhoto(dishId: 'dish-a1', proteinType: 'fish'))))));
    await t.pump();
    expect(find.byIcon(Icons.set_meal), findsOneWidget);
    expect(tester(t), isNull);
  });

  testWidgets('person chip shows names, not Him/Her', (t) async {
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: Column(children: [PersonChip('him'), PersonChip('her')]))));
    expect(find.text('Abdelrahman'), findsOneWidget);
    expect(find.text('Reem'), findsOneWidget);
    expect(find.text('Him'), findsNothing);
  });
}

Object? tester(WidgetTester t) => t.takeException();
