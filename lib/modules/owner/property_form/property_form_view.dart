import 'dart:ui' as ui;

import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../core/services/property_draft_repository.dart';
import '../../../core/services/cloud_property_repository.dart';
import '../properties/property_draft.dart';
import '../../../core/services/device_location_service.dart';
import '../../../core/services/place_search_service.dart';
import '../../tenant/location/location_view.dart';

class PropertyFormView extends StatefulWidget {
  const PropertyFormView({
    super.key,
    required this.repository,
    this.draft,
    this.locationReader,
    this.onSaved,
    this.pointPicker,
  });
  final PropertyDraftRepository repository;
  final PropertyDraft? draft;
  final PropertyLocationReader? locationReader;
  final Future<PlaceSelection?> Function()? pointPicker;

  /// Sends the committed row ID explicitly to the parent, independent of the
  /// route result. No notification is sent for validation/write failures.
  final ValueChanged<int>? onSaved;

  @override
  State<PropertyFormView> createState() => _PropertyFormViewState();
}

class _PropertyFormViewState extends State<PropertyFormView> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name,
      _area,
      _address,
      _price,
      _total,
      _available,
      _rules;
  late String _type;
  late Set<String> _facilities;
  late List<Uint8List> _photos;
  bool _busy = false;
  bool _listedLocally = false;
  bool _cameraSettings = false;
  double? _latitude, _longitude, _accuracy;
  String? _error;

  @override
  void initState() {
    super.initState();
    final d = widget.draft;
    _name = TextEditingController(text: d?.name ?? '');
    _area = TextEditingController(text: d?.area ?? '');
    _address = TextEditingController(text: d?.address ?? '');
    _price = TextEditingController(text: d?.monthlyPrice.toString() ?? '');
    _total = TextEditingController(text: d?.totalRooms.toString() ?? '');
    _available = TextEditingController(
      text: d?.availableRooms.toString() ?? '',
    );
    _rules = TextEditingController(text: d?.rules ?? '');
    _type = d?.type ?? 'Putri';
    _facilities = {...?d?.facilities};
    _photos = [...?d?.photos];
    _listedLocally = d?.listedLocally ?? false;
    _latitude = d?.latitude;
    _longitude = d?.longitude;
    _accuracy = d?.accuracy;
  }

  @override
  void dispose() {
    for (final controller in [
      _name,
      _area,
      _address,
      _price,
      _total,
      _available,
      _rules,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _pick(ImageSource source) async {
    if (_photos.length >= PropertyDraft.maxPhotos || _busy) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _cameraSettings = false;
    });
    try {
      if (source == ImageSource.camera &&
          !kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS)) {
        final permission = await Permission.camera.request();
        if (!mounted) {
          return;
        }
        if (!permission.isGranted) {
          setState(() {
            _cameraSettings = permission.isPermanentlyDenied;
            _error = permission.isPermanentlyDenied
                ? 'Izin kamera diblokir. Buka pengaturan atau pilih foto dari galeri.'
                : 'Izin kamera ditolak. Anda masih dapat memilih foto dari galeri.';
          });
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(_error!)));
          return;
        }
      }
      final image = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 80,
        requestFullMetadata: false,
      );
      if (image == null) {
        return;
      }
      if (await image.length() > PropertyDraft.maxPhotoBytes) {
        throw const FormatException('Foto terlalu besar. Maksimal 2 MB.');
      }
      final bytes = await image.readAsBytes();
      if (bytes.isEmpty || bytes.lengthInBytes > PropertyDraft.maxPhotoBytes) {
        throw const FormatException('Foto kosong atau terlalu besar.');
      }
      // Validate that Flutter can actually decode the selected file.
      final codec = await ui.instantiateImageCodec(bytes, targetWidth: 128);
      try {
        final frame = await codec.getNextFrame();
        frame.image.dispose();
      } finally {
        codec.dispose();
      }
      if (mounted) {
        setState(() => _photos.add(bytes));
      }
    } on FormatException catch (e) {
      if (mounted) {
        setState(() => _error = e.message);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Foto tidak dapat dibuka. Periksa izin kamera atau pilih foto lain.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _detectLocation() async {
    final reader = widget.locationReader;
    if (_busy || reader == null) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final location = await reader();
      if (!mounted) {
        return;
      }
      setState(() {
        _latitude = location.latitude;
        _longitude = location.longitude;
        _accuracy = location.accuracy;
        if (location.address?.trim().isNotEmpty ?? false) {
          _address.text = location.address!;
        }
        if (location.area?.trim().isNotEmpty ?? false) {
          _area.text = location.area!;
        }
        if (location.address == null) {
          _error = 'Koordinat diperoleh. Alamat belum tersedia; lengkapi alamat manual.';
        }
      });
    } on PropertyLocationException catch (e) {
      if (mounted) {
        setState(() => _error = e.message);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Lokasi gagal. Lengkapi alamat secara manual.');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _choosePropertyPoint() async {
    if (_busy) {
      return;
    }
    final pointPicker = widget.pointPicker;
    final result = pointPicker == null
        ? await Navigator.of(context).push<TenantSearchLocation>(
            MaterialPageRoute(
              builder: (_) => TenantLocationView(
                reader: DeviceLocationService(),
                initialArea: _area.text,
                initialPlace:
                    _latitude != null && _longitude != null && _accuracy == null
                    ? PlaceSelection(
                        name: 'Titik pilihan',
                        label: 'Titik properti',
                        latitude: _latitude!,
                        longitude: _longitude!,
                        manualPoint: true,
                        isArea: false,
                      )
                    : null,
              ),
            ),
          )
        : TenantSearchLocation(area: '', place: await pointPicker());
    if (!mounted || result == null) {
      return;
    }
    final point = result.place;
    if (point == null || !point.isValid || !point.manualPoint) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Pilih titik tepat letak kost pada peta, bukan hanya nama area.',
          ),
        ),
      );
      return;
    }
    setState(() {
      _latitude = point.latitude;
      _longitude = point.longitude;
      _accuracy = null;
      _error = null;
    });
  }

  void _showSaveError(String message) {
    if (!mounted) {
      return;
    }
    setState(() => _error = message);
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _save() async {
    if (_busy) {
      return;
    }
    FocusScope.of(context).unfocus();
    // Validate from the actual controllers, regardless of scroll position.
    final fieldsValid = _form.currentState?.validate() ?? false;
    final price = int.tryParse(_price.text.trim());
    final total = int.tryParse(_total.text.trim());
    final available = int.tryParse(_available.text.trim());
    final error = PropertyDraft.validate(
      name: _name.text,
      area: _area.text,
      address: _address.text,
      type: _type,
      monthlyPrice: price,
      totalRooms: total,
      availableRooms: available,
      photos: _photos,
      listedLocally: _listedLocally,
      latitude: _latitude,
      longitude: _longitude,
      accuracy: _accuracy,
    );
    if (!fieldsValid || error != null) {
      _showSaveError(
        error ?? 'Lengkapi seluruh kolom wajib sebelum menyimpan.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final savedId = await widget.repository.save(
        PropertyDraft(
          id: widget.draft?.id,
          cloudRevision: widget.draft?.cloudRevision ?? 0,
          name: _name.text,
          area: _area.text,
          address: _address.text,
          type: _type,
          monthlyPrice: price!,
          totalRooms: total!,
          availableRooms: available!,
          facilities: _facilities.toList(),
          rules: _rules.text,
          photos: _photos,
          listedLocally: _listedLocally,
          latitude: _latitude,
          longitude: _longitude,
          accuracy: _accuracy,
        ),
      );
      // The repository returns only after the SQLite transaction commits.
      if (!mounted) {
        return;
      }
      widget.onSaved?.call(savedId);
      setState(() => _busy = false);
      Navigator.pop<int>(context, savedId);
    } catch (error, stackTrace) {
      // Do not expose entered addresses/photos in the UI or console.
      assert(() {
        debugPrint('KostKu save transaction failed: ${error.runtimeType}');
        debugPrintStack(stackTrace: stackTrace);
        return true;
      }());
      _showSaveError(
        widget.repository is CloudPropertyRepository
            ? 'Kost belum tersimpan. Jika data berubah di perangkat lain, kembali dan muat ulang sebelum mengedit.'
            : 'Kost gagal disimpan ke SQLite (${error.runtimeType}). Data formulir masih tersedia. Coba lagi.',
      );
    } finally {
      if (mounted && _busy) {
        setState(() => _busy = false);
      }
    }
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    bool numeric = false,
    bool mandatory = true,
    int lines = 1,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextFormField(
      controller: controller,
      enabled: !_busy,
      maxLines: lines,
      keyboardType: numeric ? TextInputType.number : TextInputType.text,
      inputFormatters: numeric
          ? [FilteringTextInputFormatter.digitsOnly]
          : null,
      decoration: InputDecoration(labelText: label),
      validator: mandatory
          ? (value) =>
                value == null || value.trim().isEmpty ? 'Wajib diisi' : null
          : null,
    ),
  );

  @override
  Widget build(BuildContext context) => PopScope<int>(
    canPop: !_busy,
    child: Scaffold(
      appBar: AppBar(
        title: Text(widget.draft == null ? 'Tambah kost' : 'Edit kost'),
        automaticallyImplyLeading: false,
        leading: IconButton(
          tooltip: 'Kembali',
          onPressed: _busy ? null : () => Navigator.maybePop(context),
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              FilledButton.icon(
                key: const ValueKey('save-property'),
                onPressed: _busy ? null : _save,
                icon: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_outlined),
                label: Text(_busy ? 'Memproses...' : 'Simpan kost'),
              ),
            ],
          ),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 768),
          child: Form(
            key: _form,
            // Keep every field registered in FormState, even off-screen.
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    widget.repository is CloudPropertyRepository
                        ? 'Simpan kost dan publikasikan saat siap. Perubahan akan dikirim ketika koneksi tersedia.'
                        : 'Data disimpan pada perangkat ini. Katalog lokal hanya dapat dilihat pada perangkat yang sama.',
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Informasi properti',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  _field(_name, 'Nama kost *'),
                  _field(_area, 'Kota / kecamatan *'),
                  _field(_address, 'Alamat lengkap *', lines: 2),
                  if (widget.locationReader != null)
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _detectLocation,
                      icon: const Icon(Icons.my_location),
                      label: const Text('Gunakan lokasi properti'),
                    ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _choosePropertyPoint,
                    icon: const Icon(Icons.pin_drop_outlined),
                    label: const Text('Tentukan titik kost di peta'),
                  ),
                  const Text(
                    'Pilih titik bangunan kost secara manual jika Anda tidak sedang berada di sana.',
                  ),
                  if (_latitude != null && _longitude != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Titik properti: ${_latitude!.toStringAsFixed(6)}, ${_longitude!.toStringAsFixed(6)}',
                    ),
                    if (_accuracy != null)
                      Text(
                        'Akurasi sekitar ${_accuracy!.toStringAsFixed(0)} m',
                      ),
                    const Text(
                      'Pastikan titik berada tepat pada bangunan kost.',
                    ),
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => setState(() {
                              _latitude = null;
                              _longitude = null;
                              _accuracy = null;
                            }),
                      child: const Text('Hapus titik'),
                    ),
                  ],
                  const SizedBox(height: 12),
                  InputDecorator(
                    decoration: const InputDecoration(labelText: 'Tipe kost'),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _type,
                        isExpanded: true,
                        items: [
                          for (final type in PropertyDraft.types)
                            DropdownMenuItem(value: type, child: Text(type)),
                        ],
                        onChanged: _busy
                            ? null
                            : (v) => setState(() => _type = v ?? _type),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  _field(_price, 'Harga per bulan (Rp) *', numeric: true),
                  _field(_total, 'Total kamar *', numeric: true),
                  _field(_available, 'Kamar tersedia *', numeric: true),
                  Text(
                    'Fasilitas',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final item in PropertyDraft.facilityOptions)
                        FilterChip(
                          label: Text(item),
                          selected: _facilities.contains(item),
                          onSelected: _busy
                              ? null
                              : (enabled) => setState(() {
                                  if (enabled) {
                                    _facilities.add(item);
                                  } else {
                                    _facilities.remove(item);
                                  }
                                }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _field(
                    _rules,
                    'Peraturan kost (opsional)',
                    mandatory: false,
                    lines: 3,
                  ),
                  Text(
                    'Foto properti (${_photos.length}/${PropertyDraft.maxPhotos})',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Foto opsional untuk draft. Maksimal 2 MB per foto.',
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (var i = 0; i < _photos.length; i++)
                        SizedBox(
                          width: 116,
                          height: 116,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.memory(
                                  _photos[i],
                                  fit: BoxFit.cover,
                                ),
                              ),
                              Positioned(
                                top: 0,
                                right: 0,
                                child: IconButton.filled(
                                  tooltip: 'Hapus foto ${i + 1}',
                                  onPressed: _busy
                                      ? null
                                      : () =>
                                            setState(() => _photos.removeAt(i)),
                                  icon: const Icon(Icons.close),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed:
                            _busy || _photos.length >= PropertyDraft.maxPhotos
                            ? null
                            : () => _pick(ImageSource.gallery),
                        icon: const Icon(Icons.photo_library_outlined),
                        label: const Text('Pilih foto'),
                      ),
                      if (kIsWeb ||
                          defaultTargetPlatform == TargetPlatform.android ||
                          defaultTargetPlatform == TargetPlatform.iOS)
                        OutlinedButton.icon(
                          onPressed:
                              _busy || _photos.length >= PropertyDraft.maxPhotos
                              ? null
                              : () => _pick(ImageSource.camera),
                          icon: const Icon(Icons.photo_camera_outlined),
                          label: const Text('Kamera'),
                        ),
                    ],
                  ),
                  if (kIsWeb)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        'Kamera di browser bergantung pada perangkat; gunakan pilih foto jika tidak tersedia.',
                      ),
                    ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      widget.repository is CloudPropertyRepository
                          ? 'Publikasikan kost'
                          : 'Tampilkan di katalog lokal',
                    ),
                    subtitle: Text(
                      widget.repository is CloudPropertyRepository
                          ? 'Tampilkan kepada penyewa setelah sinkronisasi. Wajib minimal satu foto.'
                          : 'Bukan publikasi online. Wajib minimal satu foto.',
                    ),
                    value: _listedLocally,
                    onChanged: _busy
                        ? null
                        : (value) => setState(() => _listedLocally = value),
                  ),
                  if (_cameraSettings)
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () async {
                              try {
                                await openAppSettings();
                              } catch (_) {
                                if (mounted) {
                                  setState(
                                    () => _error = 'Pengaturan tidak dapat dibuka. Buka pengaturan perangkat secara manual.',
                                  );
                                }
                              }
                            },
                      child: const Text('Buka pengaturan izin kamera'),
                    ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
