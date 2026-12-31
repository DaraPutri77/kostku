import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/services/rental_service.dart';

Future<bool> confirmKostKuLogout(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Keluar dari akun?'),
        content: const Text('Apakah Anda yakin ingin keluar?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    ) ??
    false;

Future<bool> _confirm(
  BuildContext context,
  String title,
  String message,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Konfirmasi'),
          ),
        ],
      ),
    ) ??
    false;

String _shortDate(Object? value) =>
    value == null ? '—' : value.toString().split('T').first;

/// Single online workspace for both roles. Owner sees only their customers
/// and renter sees only their own records (enforced again on the server).
class RentalWorkspaceView extends StatefulWidget {
  const RentalWorkspaceView({
    super.key,
    required this.service,
    required this.owner,
    this.onBrowse,
  });
  final RentalService service;
  final bool owner;
  final VoidCallback? onBrowse;
  @override
  State<RentalWorkspaceView> createState() => _RentalWorkspaceViewState();
}

class _RentalWorkspaceViewState extends State<RentalWorkspaceView> {
  RentalSnapshot? _data;
  bool _loading = false, _acting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_reload());
  }

  Future<void> _reload() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await widget.service.load();
      if (mounted) setState(() => _data = result);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Data belum dapat dimuat. Periksa koneksi dan instalasi migrasi 003.',
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _act(
    String title,
    String description,
    Future<void> Function() operation,
  ) async {
    if (_acting || _loading) return;
    setState(() => _acting = true);
    try {
      if (!await _confirm(context, title, description) || !mounted) return;
      try {
        await operation();
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Perubahan tersimpan.')));
        }
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Perubahan belum terkonfirmasi. Muat ulang sebelum mencoba kembali.',
              ),
            ),
          );
        }
      }
      if (mounted) await _reload();
    } finally {
      if (mounted) setState(() => _acting = false);
    }
  }

  Widget _action(
    String label,
    String title,
    String detail,
    Future<void> Function() action,
  ) => OutlinedButton(
    onPressed: _acting || _loading || _error != null
        ? null
        : () => _act(title, detail, action),
    child: Text(label),
  );

  Widget _rows(
    List<Widget> records,
    String empty, {
    IconData icon = Icons.receipt_long_outlined,
    String? detail,
    bool browse = false,
  }) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 900),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (records.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 32,
                ),
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 30,
                      backgroundColor: Theme.of(context)
                          .colorScheme
                          .primaryContainer,
                      child: Icon(
                        icon,
                        size: 28,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      empty,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    if (detail != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        detail,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                    if (browse && widget.onBrowse != null) ...[
                      const SizedBox(height: 18),
                      FilledButton.icon(
                        onPressed: widget.onBrowse,
                        icon: Icon(
                          widget.owner
                              ? Icons.apartment_outlined
                              : Icons.search,
                        ),
                        label: Text(
                          widget.owner ? 'Lihat kost saya' : 'Cari kost',
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ...records,
        ],
      ),
    ),
  );

  Widget _summary(RentalSnapshot data) {
    final pending = data.rentals
        .where((row) => row['status'] == 'requested')
        .length;
    final active = data.rentals
        .where((row) => row['status'] == 'active')
        .length;
    final unpaid = data.invoices
        .where((row) => row['status'] == 'unpaid')
        .length;
    Widget item(IconData icon, String title, int number) => Padding(
      padding: const EdgeInsets.only(right: 10),
      child: Chip(avatar: Icon(icon, size: 18), label: Text('$title: $number')),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
      child: Wrap(
        runSpacing: 4,
        children: [
          item(Icons.hourglass_top, 'Pengajuan', pending),
          item(Icons.key_outlined, 'Sewa aktif', active),
          item(Icons.receipt_outlined, 'Belum lunas', unpaid),
        ],
      ),
    );
  }

  Widget _card(String title, String info, List<Widget> actions) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(info),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: actions),
          ],
        ],
      ),
    ),
  );

  Widget _rental(RentalRow r) {
    final id = r['id'] as String;
    final status = r['status'];
    final owner = widget.owner;
    final hasPendingPayment = _data!.invoices.any(
      (i) =>
          i['rental_id'] == id &&
          _data!.currentPayment(i['id'] as String) != null,
    );
    return _card(
      '${r['property_name']}',
      [
        if (owner) 'Pelanggan: ${r['tenant_name']}',
        rentalStatus(status),
        '${r['months']} bulan · ${rentalMoney(r['monthly_price'])}/bulan',
        'Pengajuan: ${_shortDate(r['created_at'])}',
        if (r['starts_on'] != null)
          'Masa sewa: ${r['starts_on']} s.d. ${r['ends_on']}',
      ].join('\n'),
      [
        if (owner && status == 'requested') ...[
          _action(
            'Setujui',
            'Setujui sewa?',
            'Satu kamar dicadangkan dan tagihan dibuat.',
            () => widget.service.changeRental(id, 'approve'),
          ),
          _action(
            'Tolak',
            'Tolak pengajuan?',
            'Penyewa dapat mengajukan kembali.',
            () => widget.service.changeRental(id, 'reject'),
          ),
        ],
        if ((!owner && status == 'requested') ||
            (status == 'awaiting_payment' && !hasPendingPayment))
          _action(
            'Batalkan',
            'Batalkan sewa?',
            'Tagihan yang belum dibayar akan dibatalkan dan kamar yang dicadangkan dilepas.',
            () => widget.service.changeRental(id, 'cancel'),
          ),
        if (owner && status == 'active')
          _action(
            'Selesaikan',
            'Selesaikan masa sewa?',
            'Hanya setelah tanggal akhir. Satu kamar dikembalikan ke ketersediaan.',
            () => widget.service.changeRental(id, 'complete'),
          ),
      ],
    );
  }

  Future<void> _payment(RentalRow invoice) async {
    if (_acting || _loading || _error != null) return;
    setState(() => _acting = true);
    try {
      final value = await showDialog<(String, String)>(
        context: context,
        builder: (_) => const _PaymentDialog(),
      );
      if (!mounted || value == null) return;
      try {
        await widget.service.submitPayment(
          invoice['id'] as String,
          value.$1,
          value.$2,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Laporan pembayaran dikirim, menunggu verifikasi pemilik.',
              ),
            ),
          );
        }
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Status pengiriman belum terkonfirmasi. Muat ulang sebelum mengirim ulang.',
              ),
            ),
          );
        }
      }
      if (mounted) await _reload();
    } finally {
      if (mounted) setState(() => _acting = false);
    }
  }

  Widget _invoice(RentalRow i) {
    final data = _data!;
    final r = data.rentalFor(i['rental_id'] as String);
    final payment = data.currentPayment(i['id'] as String);
    return _card(
      r?['property_name']?.toString() ?? 'Tagihan kost',
      [
        rentalMoney(i['amount']),
        rentalStatus(i['status']),
        'Jatuh tempo: ${i['due_on']} (WIB)',
        if (payment != null) rentalStatus(payment['status']),
        if (widget.owner && r != null) 'Pelanggan: ${r['tenant_name']}',
      ].join('\n'),
      [
        if (!widget.owner && i['status'] == 'unpaid' && payment == null)
          FilledButton(
            onPressed: _acting || _loading || _error != null
                ? null
                : () => _payment(i),
            child: const Text('Laporkan pembayaran'),
          ),
      ],
    );
  }

  Widget _transaction(RentalRow p) {
    final invoice = _data!.invoiceFor(p['invoice_id'] as String);
    final r = invoice == null
        ? null
        : _data!.rentalFor(invoice['rental_id'] as String);
    final pending = p['status'] == 'pending';
    final id = p['id'] as String;
    return _card(
      r?['property_name']?.toString() ?? 'Transaksi kost',
      [
        rentalMoney(p['amount']),
        p['method'] == 'cash' ? 'Tunai' : 'Transfer manual',
        rentalStatus(p['status']),
        'Dilaporkan: ${_shortDate(p['created_at'])}',
        if (p['reference']?.toString().isNotEmpty == true)
          'Referensi: ${p['reference']}',
        if (widget.owner && r != null) 'Pelanggan: ${r['tenant_name']}',
      ].join('\n'),
      [
        if (widget.owner && pending) ...[
          _action(
            'Verifikasi',
            'Pembayaran sudah diterima?',
            'Pastikan uang benar-benar diterima di luar aplikasi. Verifikasi mengaktifkan masa sewa.',
            () => widget.service.reviewPayment(id, true),
          ),
          _action(
            'Tolak',
            'Tolak laporan pembayaran?',
            'Tagihan tetap belum lunas; penyewa dapat melaporkan kembali.',
            () => widget.service.reviewPayment(id, false),
          ),
        ],
      ],
    );
  }

  Widget _customers(RentalSnapshot data) {
    final customers = <String, List<RentalRow>>{};
    for (final r in data.rentals) {
      (customers[r['tenant_id'] as String] ??= []).add(r);
    }
    return _rows(
      [
        for (final entries in customers.values)
          _card(
            '${entries.first['tenant_name']}',
            '${entries.length} pengajuan/sewa · ${entries.where((r) => r['status'] == 'active').length} aktif\n${entries.map((r) => r['property_name']).toSet().join(', ')}',
            [],
          ),
      ],
      'Belum ada pelanggan',
      icon: Icons.group_outlined,
      detail: 'Data pelanggan muncul setelah ada pengajuan sewa.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return DefaultTabController(
      length: widget.owner ? 5 : 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Aktivitas'),
          automaticallyImplyLeading: false,
          actions: [
            IconButton(
              onPressed: _loading || _acting ? null : _reload,
              icon: const Icon(Icons.refresh),
              tooltip: 'Muat ulang aktivitas',
            ),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabs: [
              const Tab(text: 'Sewa'),
              const Tab(text: 'Tagihan'),
              const Tab(text: 'Transaksi'),
              if (widget.owner) const Tab(text: 'Pelanggan'),
              const Tab(text: 'Chat'),
            ],
          ),
        ),
        body: Column(
          children: [
            if (_loading) const LinearProgressIndicator(),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            if (data != null && !_loading && _error == null) _summary(data),
            if (data == null)
              Expanded(
                child: Center(
                  child: _loading
                      ? const CircularProgressIndicator()
                      : OutlinedButton.icon(
                          onPressed: _reload,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Coba lagi'),
                        ),
                ),
              )
            else
              Expanded(
                child: TabBarView(
                  children: [
                    _rows(
                      data.rentals.map(_rental).toList(),
                      'Belum ada sewa',
                      icon: Icons.key_outlined,
                      detail: widget.owner
                          ? 'Pengajuan dari penyewa akan muncul di sini.'
                          : 'Ajukan sewa dari detail kost pilihanmu.',
                      browse: true,
                    ),
                    _rows(
                      data.invoices.map(_invoice).toList(),
                      'Belum ada tagihan',
                      icon: Icons.receipt_outlined,
                      detail: 'Tagihan muncul saat pengajuan sewa disetujui.',
                    ),
                    _rows(
                      data.payments.map(_transaction).toList(),
                      'Belum ada transaksi',
                      icon: Icons.payments_outlined,
                      detail: 'Riwayat pembayaran akan tercatat di sini.',
                    ),
                    if (widget.owner) _customers(data),
                    _rows(
                      data.threads
                          .map(
                            (t) => _card(
                              '${t['property_name']}',
                              widget.owner
                                  ? 'Penyewa: ${t['tenant_name']}'
                                  : 'Percakapan dengan pemilik kost',
                              [
                                OutlinedButton(
                                  onPressed: _acting || _error != null
                                      ? null
                                      : () => Navigator.push<void>(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) => RentalChatView(
                                              service: widget.service,
                                              thread: t['id'] as String,
                                              title:
                                                  t['property_name'] as String,
                                            ),
                                          ),
                                        ),
                                  child: const Text('Buka chat'),
                                ),
                              ],
                            ),
                          )
                          .toList(),
                      'Belum ada chat',
                      icon: Icons.chat_bubble_outline,
                      detail: widget.owner
                          ? 'Pesan dari calon penyewa akan muncul di sini.'
                          : 'Hubungi pemilik dari halaman detail kost.',
                      browse: !widget.owner,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PaymentDialog extends StatefulWidget {
  const _PaymentDialog();
  @override
  State<_PaymentDialog> createState() => _PaymentDialogState();
}

class _PaymentDialogState extends State<_PaymentDialog> {
  String _method = 'cash';
  final _reference = TextEditingController();
  String? _error;
  @override
  void dispose() {
    _reference.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Laporkan pembayaran manual'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Aplikasi tidak memindahkan dana. Bayar sesuai kesepakatan dengan pemilik, lalu laporkan pembayaran.',
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _method,
            items: const [
              DropdownMenuItem(value: 'cash', child: Text('Tunai')),
              DropdownMenuItem(
                value: 'manual_transfer',
                child: Text('Transfer manual'),
              ),
            ],
            onChanged: (v) => setState(() {
              _method = v ?? 'cash';
              _error = null;
            }),
          ),
          if (_method == 'manual_transfer')
            TextField(
              controller: _reference,
              maxLength: 120,
              decoration: InputDecoration(
                labelText: 'Referensi transfer',
                errorText: _error,
              ),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton(
        onPressed: () {
          final ref = _method == 'cash' ? '' : _reference.text.trim();
          if (_method == 'manual_transfer' && ref.isEmpty) {
            setState(() => _error = 'Isi referensi transfer.');
            return;
          }
          Navigator.pop(context, (_method, ref));
        },
        child: const Text('Kirim laporan'),
      ),
    ],
  );
}

class RentalChatView extends StatefulWidget {
  const RentalChatView({
    super.key,
    required this.service,
    required this.thread,
    required this.title,
  });
  final RentalService service;
  final String thread, title;
  @override
  State<RentalChatView> createState() => _RentalChatViewState();
}

class _RentalChatViewState extends State<RentalChatView> {
  final _text = TextEditingController();
  List<RentalRow> _messages = [];
  Timer? _timer;
  bool _loading = false, _sending = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    unawaited(_reload());
    _timer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => unawaited(_reload()),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _text.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    if (_loading) return;
    _loading = true;
    try {
      final rows = await widget.service.messages(widget.thread);
      if (mounted) {
        setState(() {
          _messages = rows;
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Pesan belum dapat diperbarui.');
    } finally {
      _loading = false;
    }
  }

  Future<void> _send() async {
    final text = _text.text.trim();
    if (_sending || text.isEmpty || text.length > 1000) return;
    setState(() => _sending = true);
    try {
      await widget.service.send(widget.thread, text);
      if (mounted) {
        _text.clear();
        await _reload();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Pengiriman belum terkonfirmasi. Periksa chat sebelum mengirim ulang.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.title),
      actions: [
        IconButton(
          onPressed: _reload,
          icon: const Icon(Icons.refresh),
          tooltip: 'Muat ulang pesan',
        ),
      ],
    ),
    body: SafeArea(
      child: Column(
        children: [
          if (_error != null)
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          Expanded(
            child: ListView.builder(
              reverse: true,
              padding: const EdgeInsets.all(12),
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                final m = _messages[_messages.length - 1 - index];
                final mine = m['sender_id'] == widget.service.userId;
                return Align(
                  alignment: mine
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 320),
                    child: Card(
                      color: mine
                          ? Theme.of(context).colorScheme.primaryContainer
                          : null,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(m['body'] as String),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _text,
                    enabled: !_sending,
                    maxLength: 1000,
                    minLines: 1,
                    maxLines: 3,
                    decoration: const InputDecoration(hintText: 'Tulis pesan'),
                  ),
                ),
                IconButton(
                  onPressed: _sending ? null : _send,
                  icon: const Icon(Icons.send),
                  tooltip: 'Kirim',
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
