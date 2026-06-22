import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:searlo/main.dart';
import 'package:searlo/storage.dart';

void main() {
  testWidgets('Uygulama açılır ve arama kutusu görünür', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = await LocalStore.open();

    await tester.pumpWidget(SearloApp(store: store));

    expect(find.text('Searlo ile ara…'), findsOneWidget);
    expect(find.text('Web'), findsOneWidget);
    expect(find.text('Görseller'), findsOneWidget);
  });
}
