import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mero_sahara_app/app.dart';
import 'package:mero_sahara_app/src/core/api_client.dart';
import 'package:mero_sahara_app/src/models/models.dart';

void main() {
  testWidgets('logged-out users see the welcome screen', (t) async {
    FlutterSecureStorage.setMockInitialValues({});
    await t.pumpWidget(const MeroSaharaApp(baseUrl: 'http://localhost:1'));
    await t.pump(const Duration(seconds: 3));
    await t.pumpAndSettle();
    expect(find.text('Log in'), findsOneWidget);
    expect(find.text('Create account'), findsOneWidget);
  });

  test('quotation buttons depend on permission and status', () {
    final req = ServiceRequest({'status': 'awaiting_approval', 'current_quotation': {'total': '100'}});
    final can = Parent({'my_permissions': [P.approveQuotation]});
    final cannot = Parent({'my_permissions': <String>[]});
    expect(req.canDecideQuotation(can), isTrue);
    expect(req.canDecideQuotation(cannot), isFalse);
  });

  test('empty page has no more', () {
    final e = Paged.from({'results': [], 'count': 0}, (j) => j);
    expect(e.hasMore, isFalse);
  });
}
