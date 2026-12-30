import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/services/cloud_property_repository.dart';
import '../../../core/constants/app_colors.dart';

import '../../../core/services/property_draft_repository.dart';
import '../../../widgets/dashboard_components.dart';
import '../property_form/property_form_view.dart';
import 'property_draft.dart';

class OwnerPropertiesView extends StatefulWidget {
  const OwnerPropertiesView({
    super.key,
    required this.repository,
    this.locationReader,
  });
  final PropertyDraftRepository repository;
  final PropertyLocationReader? locationReader;

  @override
  State<OwnerPropertiesView> createState() => _OwnerPropertiesViewState();
}

class _OwnerPropertiesViewState extends State<OwnerPropertiesView> {
  late Future<List<PropertyDraft>> _drafts;
  bool _changing = false;
  final _search = TextEditingController();
  String _query = '';
  String _filter = 'Semua';
  StreamSubscription<void>? _syncSubscription;
  CloudPropertyRepository? get _cloud =>
      widget.repository is CloudPropertyRepository
      ? widget.repository as CloudPropertyRepository
      : null;
  String? _storageMessage;
  bool _storageMessageIsError = false;

  bool get _needsReload => _storageMessageIsError;

  @override
  void initState() {
    super.initState();
    _drafts = widget.repository.list();
    _syncSubscription = _cloud?.changes.listen((_) {
      if (mounted) {
        setState(() {
          if (!_changing && _cloud?.busy == false) {
            _drafts = widget.repository.list();
          }
        });
      }
    });
  }

  @override
  void dispose() {
    unawaited(_syncSubscription?.cancel() ?? Future<void>.value());
    _search.dispose();
    super.dispose();
  }

  Future<void> _resolveConflicts() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Gunakan versi server?'),
        content: const Text(
          'Perubahan lokal yang konflik (termasuk penghapusan tertunda) akan diganti dengan versi server. Perubahan lokal itu tidak dapat dikembalikan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Gunakan versi server'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await _cloud?.sync(useServerForConflicts: true);
    }
  }

  void _reload() => setState(() {
    _storageMessage = null;
    _storageMessageIsError = false;
    _drafts = widget.repository.list();
  });

  Future<void> _edit([PropertyDraft? draft]) async {
    if (_changing || _needsReload) {
      return;
    }
    setState(() {
      _changing = true;
      _storageMessage = null;
      _storageMessageIsError = false;
    });
    int? committedId;
    try {
      final routeResult = await Navigator.of(context).push<int>(
        MaterialPageRoute<int>(
          builder: (_) => PropertyFormView(
            repository: widget.repository,
            draft: draft,
            locationReader: widget.locationReader,
            onSaved: (id) {
              committedId = id;
            },
          ),
        ),
      );
      if (!mounted) {
        return;
      }
      final savedId = committedId ?? routeResult;
      // Always reload from SQLite after returning, even after cancellation.
      final future = widget.repository.list();
      setState(() {
        _drafts = future;
      });
      final rows = await future;
      if (!mounted || savedId == null) {
        return;
      }
      if (!rows.any((row) => row.id == savedId)) {
        setState(() {
          _storageMessageIsError = true;
          _storageMessage = _cloud != null
              ? 'Kost belum ditemukan. Muat ulang sebelum membuat data lagi.'
              : 'Kost belum ditemukan saat membaca ulang SQLite. Tekan Muat ulang sebelum membuat data lagi.';
        });
        return;
      }
      // Keep verification visible on the dashboard instead of relying on a
      // transient SnackBar during a route transition.
      setState(() {
        _storageMessageIsError = false;
        _storageMessage = 'Kost tersimpan.';
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _storageMessageIsError = true;
          _storageMessage = _cloud != null
              ? 'Data belum dapat dimuat. Tekan Muat ulang sebelum menambah kost yang sama.'
              : 'Gagal membaca ulang SQLite (${error.runtimeType}). Tekan Muat ulang; jangan menambah data yang sama dahulu.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _changing = false);
      }
    }
  }

  Future<void> _delete(PropertyDraft draft) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus draft?'),
        content: Text(
          _cloud != null
              ? 'Hapus kost dari katalog setelah sinkronisasi?'
              : 'Draft "${draft.name}" dan fotonya akan dihapus dari perangkat.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true || draft.id == null) {
      return;
    }
    setState(() {
      _changing = true;
      _storageMessage = null;
      _storageMessageIsError = false;
    });
    try {
      await widget.repository.delete(draft.id!);
      if (mounted) {
        _reload();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Draft gagal dihapus. Coba lagi.')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _changing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(_cloud == null ? 'Kost saya · Lokal' : 'Kost saya'),
      actions: [
        IconButton(
          onPressed: _changing
              ? null
              : () {
                  _reload();
                  unawaited(_cloud?.sync() ?? Future<void>.value());
                },
          icon: const Icon(Icons.refresh),
          tooltip: 'Muat ulang',
        ),
      ],
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1200),
        child: FutureBuilder<List<PropertyDraft>>(
          future: _drafts,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.error_outline, size: 40),
                      const SizedBox(height: 12),
                      const Text('Penyimpanan lokal tidak dapat dibuka.'),
                      Text(
                        _storageMessage ??
                            'Periksa setup SQLite dan coba lagi.',
                      ),
                      Text('Jenis kesalahan: ${snapshot.error.runtimeType}'),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: _reload,
                        child: const Text('Coba lagi'),
                      ),
                    ],
                  ),
                ),
              );
            }
            final drafts = snapshot.data!;
            final total = drafts.fold<int>(0, (sum, d) => sum + d.totalRooms);
            final available = drafts.fold<int>(
              0,
              (sum, d) => sum + d.availableRooms,
            );
            final visible = drafts
                .where(
                  (d) =>
                      ('${d.name} ${d.area} ${d.address}'
                          .toLowerCase()
                          .contains(_query.toLowerCase().trim())) &&
                      (_filter == 'Semua' ||
                          (_filter == 'Publikasi' && d.listedLocally) ||
                          (_filter == 'Draft' && !d.listedLocally)),
                )
                .toList();
            return SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    padding: const EdgeInsets.all(22),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Kelola properti',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 26,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: 6),
                        Text(
                          'Ringkasan properti dan ketersediaan kamar Anda.',
                          style: TextStyle(color: Color(0xFFD6E8C1)),
                        ),
                      ],
                    ),
                  ),
                  if (_cloud != null) ...[
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              _cloud!.busy
                                  ? 'Menyinkronkan…'
                                  : _cloud!.errorMessage ??
                                        (_cloud!.pendingCount > 0
                                            ? 'Ada perubahan yang belum dikirim.'
                                            : 'Sinkronisasi selesai'),
                            ),
                            Text(
                              '${_cloud!.pendingCount} perubahan menunggu · ${_cloud!.conflictCount} konflik',
                            ),
                            OutlinedButton.icon(
                              onPressed: _cloud!.busy || _changing
                                  ? null
                                  : () => unawaited(_cloud!.sync()),
                              icon: const Icon(Icons.cloud_sync_outlined),
                              label: const Text('Sinkronkan'),
                            ),
                            if (_cloud!.conflictCount > 0)
                              TextButton(
                                onPressed: _cloud!.busy || _changing
                                    ? null
                                    : _resolveConflicts,
                                child: const Text('Selesaikan konflik'),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (_storageMessage != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Semantics(
                        liveRegion: true,
                        child: Container(
                          key: const ValueKey('property-save-status'),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: _storageMessageIsError
                                ? Theme.of(context).colorScheme.errorContainer
                                : Theme.of(context)
                                      .colorScheme
                                      .primaryContainer,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                _storageMessageIsError
                                    ? Icons.error_outline
                                    : Icons.check_circle_outline,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _storageMessage!,
                                  style: TextStyle(
                                    color: _storageMessageIsError
                                        ? Theme.of(context)
                                              .colorScheme
                                              .onErrorContainer
                                        : Theme.of(context)
                                              .colorScheme
                                              .onPrimaryContainer,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  DashboardGrid(
                    minWidth: 140,
                    children: [
                      DashboardMetric(
                        label: 'Total properti',
                        value: '${drafts.length}',
                        icon: Icons.apartment,
                      ),
                      DashboardMetric(
                        label: 'Total kamar',
                        value: '$total',
                        icon: Icons.bed_outlined,
                      ),
                      DashboardMetric(
                        label: 'Kamar tersedia',
                        value: '$available',
                        icon: Icons.meeting_room_outlined,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    key: const ValueKey('add-property'),
                    onPressed: _changing || _needsReload ? null : () => _edit(),
                    icon: const Icon(Icons.add),
                    label: const Text('Tambah kost'),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _search,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      hintText: 'Cari properti',
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Hapus pencarian properti',
                              icon: const Icon(Icons.close),
                              onPressed: () => setState(() {
                                _search.clear();
                                _query = '';
                              }),
                            ),
                    ),
                    onChanged: (v) => setState(() => _query = v),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final filter in ['Semua', 'Publikasi', 'Draft'])
                        ChoiceChip(
                          label: Text(filter),
                          selected: filter == _filter,
                          onSelected: (_) => setState(() => _filter = filter),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (drafts.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Column(
                          children: [
                            Icon(Icons.apartment_outlined, size: 48),
                            SizedBox(height: 12),
                            Text('Belum ada kost'),
                            Text('Tambahkan properti pertama untuk memulai.'),
                          ],
                        ),
                      ),
                    )
                  else if (visible.isEmpty)
                    const Center(child: Text('Tidak ada properti yang cocok.'))
                  else
                    DashboardGrid(
                      minWidth: 280,
                      maxColumns: 3,
                      children: [
                        for (final draft in visible)
                          Card(
                            color: Colors.white,
                            clipBehavior: Clip.antiAlias,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                AspectRatio(
                                  aspectRatio: 16 / 10,
                                  child: draft.photos.isEmpty
                                      ? ColoredBox(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .primaryContainer,
                                          child: const Center(
                                            child: Icon(
                                              Icons.apartment_outlined,
                                              size: 44,
                                            ),
                                          ),
                                        )
                                      : Image.memory(
                                          draft.photos.first,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, _, _) =>
                                              const Center(
                                                child: Icon(
                                                  Icons.broken_image_outlined,
                                                ),
                                              ),
                                        ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Chip(
                                        label: Text(
                                          _cloud != null
                                              ? (draft.syncConflict
                                                    ? 'Konflik data'
                                                    : !draft.isSynced
                                                    ? 'Menunggu sinkronisasi'
                                                    : draft.listedLocally
                                                    ? 'Dipublikasikan'
                                                    : 'Draft privat')
                                              : draft.listedLocally
                                              ? 'Katalog lokal'
                                              : 'Draft lokal',
                                        ),
                                      ),
                                      if (_cloud == null)
                                        const Text(
                                          'Hanya tersimpan di perangkat ini',
                                        ),
                                      Text(
                                        draft.name,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium,
                                      ),
                                      Text('${draft.area} · ${draft.type}'),
                                      Text(
                                        draft.address,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        '${formatDraftPrice(draft.monthlyPrice)}/bulan',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleLarge
                                            ?.copyWith(
                                              color: AppColors.primary,
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                      Text(
                                        '${draft.availableRooms} dari ${draft.totalRooms} kamar tersedia',
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        'Fasilitas',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleSmall,
                                      ),
                                      const SizedBox(height: 6),
                                      if (draft.facilities.isEmpty)
                                        const Text(
                                          'Belum ada fasilitas yang ditambahkan.',
                                        )
                                      else
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 6,
                                          children: [
                                            for (final facility
                                                in draft.facilities)
                                              Chip(
                                                label: Text(facility),
                                                visualDensity:
                                                    VisualDensity.compact,
                                              ),
                                          ],
                                        ),
                                      const SizedBox(height: 12),
                                      Wrap(
                                        spacing: 8,
                                        children: [
                                          OutlinedButton(
                                            onPressed:
                                                _changing ||
                                                    _needsReload ||
                                                    draft.syncConflict
                                                ? null
                                                : () => _edit(draft),
                                            child: const Text('Edit'),
                                          ),
                                          TextButton(
                                            onPressed:
                                                _changing ||
                                                    _needsReload ||
                                                    draft.syncConflict
                                                ? null
                                                : () => _delete(draft),
                                            child: const Text('Hapus'),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            );
          },
        ),
      ),
    ),
  );
}
