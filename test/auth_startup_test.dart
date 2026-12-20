import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/testing.dart';
import 'package:http/http.dart' as http;
import 'package:kostku/app/routes/app_routes.dart';
import 'package:kostku/core/services/auth_api_service.dart';
import 'package:kostku/core/services/auth_repository.dart';
import 'package:kostku/core/services/auth_session_state.dart';
import 'package:kostku/main.dart';

import 'core/services/authentication_services_test.dart' show FakeTokenStorage;

void main() {
  late AuthApiService api;
  late FakeTokenStorage storage;

  setUp(() {
    Get.testMode = true;
    storage = FakeTokenStorage();
    api = AuthApiService(
      apiKey: 'test-key',
      client: MockClient((_) async => http.Response('{}', 500)),
    );
    Get.put<AuthRepository>(
      AuthRepository(apiService: api, tokenStorage: storage),
      permanent: true,
    );
    Get.put(AuthSessionState(isAuthenticated: false), permanent: true);
  });

  tearDown(() {
    api.close();
    Get.reset();
  });

  testWidgets('Splash tanpa token menuju onboarding dan Login', (tester) async {
    await tester.pumpWidget(const KostKuApp(initialRoute: AppRoutes.splash));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.text('Temukan kost nyaman'), findsOneWidget);
    expect(Get.find<AuthSessionState>().isAuthenticated, isFalse);
    await tester.tap(find.text('Lewati'));
    await tester.pumpAndSettle();
    expect(find.text('Masuk ke akun Anda'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Splash dengan token tersimpan melanjutkan sesi Home', (tester) async {
    storage.token = 'stored-token';
    await tester.pumpWidget(const KostKuApp(initialRoute: AppRoutes.splash));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.text('Selamat Datang di KostKu'), findsOneWidget);
    expect(Get.find<AuthSessionState>().isAuthenticated, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Onboarding dapat berpindah slide', (tester) async {
    await tester.pumpWidget(const KostKuApp(initialRoute: AppRoutes.onboarding));
    await tester.pumpAndSettle();
    expect(find.text('Temukan kost nyaman'), findsOneWidget);
    final next = find.byTooltip('Slide berikutnya');
    await tester.ensureVisible(next);
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(find.text('Booking lebih mudah'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
