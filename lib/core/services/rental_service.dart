import 'package:supabase_flutter/supabase_flutter.dart' as sb;

typedef RentalRow = Map<String, dynamic>;

class RentalSnapshot {
  const RentalSnapshot({
    required this.rentals,
    required this.invoices,
    required this.payments,
    required this.threads,
  });

  final List<RentalRow> rentals, invoices, payments, threads;

  RentalRow? rentalFor(String id) {
    for (final r in rentals) {
      if (r['id'] == id) return r;
    }
    return null;
  }

  RentalRow? invoiceFor(String id) {
    for (final i in invoices) {
      if (i['id'] == id) return i;
    }
    return null;
  }

  RentalRow? currentPayment(String invoiceId) {
    for (final p in payments) {
      if (p['invoice_id'] == invoiceId &&
          (p['status'] == 'pending' || p['status'] == 'verified')) {
        return p;
      }
    }
    return null;
  }
}

/// Deliberately online-only for writes. RLS and RPCs are the authorization
/// boundary, not this client. No payment gateway or card data is used.
class RentalService {
  RentalService(this.client, this.userId);
  final sb.SupabaseClient client;
  final String userId;
  static const _timeout = Duration(seconds: 20);

  void _checkSession() {
    if (client.auth.currentUser?.id != userId) {
      throw StateError('Sesi berubah. Masuk kembali.');
    }
  }

  Future<dynamic> _rpc(String name, Map<String, dynamic> params) async {
    _checkSession();
    final result = await client.rpc(name, params: params).timeout(_timeout);
    _checkSession();
    return result;
  }

  Future<List<RentalRow>> _rows(String table) async {
    _checkSession();
    final rows = await client
        .from(table)
        .select()
        .order('created_at', ascending: false)
        .limit(200)
        .timeout(_timeout);
    _checkSession();
    return List<RentalRow>.from(rows);
  }

  Future<RentalSnapshot> load() async {
    final values = await Future.wait([
      _rows('kostku_rentals'),
      _rows('kostku_invoices'),
      _rows('kostku_payments'),
      _rows('kostku_chat_threads'),
    ]);
    return RentalSnapshot(
      rentals: values[0],
      invoices: values[1],
      payments: values[2],
      threads: values[3],
    );
  }

  Future<String> request(int catalogId, int months, int price) async =>
      (await _rpc('kostku_request_rental', {
        'p_catalog_id': catalogId,
        'p_months': months,
        'p_expected_price': price,
      })) as String;

  Future<void> changeRental(String id, String action) async {
    await _rpc('kostku_change_rental', {'p_rental': id, 'p_action': action});
  }

  Future<void> submitPayment(
    String invoice,
    String method,
    String reference,
  ) async {
    await _rpc('kostku_submit_payment', {
      'p_invoice': invoice,
      'p_method': method,
      'p_reference': reference,
    });
  }

  Future<void> reviewPayment(String id, bool accept) async {
    await _rpc('kostku_review_payment', {'p_payment': id, 'p_accept': accept});
  }

  Future<String> openChat(int catalogId) async =>
      (await _rpc('kostku_open_chat', {'p_catalog_id': catalogId})) as String;

  Future<List<RentalRow>> messages(String thread) async {
    _checkSession();
    final rows = await client
        .from('kostku_chat_messages')
        .select()
        .eq('thread_id', thread)
        .order('id', ascending: false)
        .limit(100)
        .timeout(_timeout);
    _checkSession();
    return List<RentalRow>.from(rows.reversed);
  }

  Future<void> send(String thread, String text) async {
    await _rpc('kostku_send_chat', {'p_thread': thread, 'p_body': text});
  }

  Future<RentalRow> ownProfile() async {
    _checkSession();
    final profile = await client
        .from('kostku_profiles')
        .select('full_name')
        .eq('id', userId)
        .single()
        .timeout(_timeout);
    final details = await client
        .from('kostku_tenant_details')
        .select('phone,address')
        .eq('user_id', userId)
        .maybeSingle()
        .timeout(_timeout);
    _checkSession();
    return {
      ...profile,
      ...?details,
      'email': client.auth.currentUser?.email ?? '',
    };
  }

  Future<void> editProfile(String name, String phone, String address) async {
    await _rpc('kostku_edit_tenant_profile', {
      'p_name': name,
      'p_phone': phone,
      'p_address': address,
    });
  }
}

String rentalMoney(Object? amount) {
  final value = (amount as num?)?.toInt() ?? 0;
  final digits = value.toString();
  return 'Rp${digits.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.')}';
}

String rentalStatus(Object? status) => switch (status) {
  'requested' => 'Menunggu persetujuan',
  'awaiting_payment' => 'Menunggu pembayaran',
  'active' => 'Sewa aktif',
  'rejected' => 'Ditolak',
  'cancelled' => 'Dibatalkan',
  'completed' => 'Selesai',
  'unpaid' => 'Belum lunas',
  'paid' => 'Lunas',
  'pending' => 'Menunggu verifikasi',
  'verified' => 'Terverifikasi',
  _ => 'Status belum diketahui',
};
