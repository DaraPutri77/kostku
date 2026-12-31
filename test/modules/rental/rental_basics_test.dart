import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kostku/core/services/rental_service.dart';
import 'package:kostku/modules/rental/rental_workspace_view.dart';

void main() {
  test('currency preserves rupiah and status is truthful', () {
    expect(rentalMoney(12000000), 'Rp12.000.000');
    expect(rentalStatus('pending'), 'Menunggu verifikasi');
    expect(rentalStatus('verified'), 'Terverifikasi');
    expect(rentalStatus(null), 'Status belum diketahui');
  });
  test('rejected payment does not block a new report', () {
    const snapshot = RentalSnapshot(
      rentals: [],
      invoices: [],
      threads: [],
      payments: [
        {'invoice_id': 'a', 'status': 'rejected'},
        {'invoice_id': 'b', 'status': 'pending'},
      ],
    );
    expect(snapshot.currentPayment('a'), isNull);
    expect(snapshot.currentPayment('b')?['status'], 'pending');
  });
  testWidgets('logout requires affirmative action', (tester) async {
    bool? confirmed;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                confirmed = await confirmKostKuLogout(context);
              },
              child: const Text('Uji keluar'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Uji keluar'));
    await tester.pumpAndSettle();
    expect(find.text('Apakah Anda yakin ingin keluar?'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(confirmed, false);
    await tester.tap(find.text('Uji keluar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keluar'));
    await tester.pumpAndSettle();
    expect(confirmed, true);
  });
}
