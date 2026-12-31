import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/premium.dart';
import '../../../core/errors/app_exception.dart';
import '../data/report_location.dart';
import 'location_picker.dart';
import '../data/accident_draft_db.dart';
import 'accident_providers.dart';

class ReportAccidentScreen extends ConsumerStatefulWidget {
  const ReportAccidentScreen({super.key, required this.customerId});

  final String customerId;

  @override
  ConsumerState<ReportAccidentScreen> createState() =>
      _ReportAccidentScreenState();
}

class _ReportAccidentScreenState extends ConsumerState<ReportAccidentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _descCtrl = TextEditingController();
  final _location = ReportLocation();
  bool _expanded = false, _ready = false;
  final _picker = ImagePicker();

  DateTime _incidentAt = DateTime.now();
  final List<XFile> _photos = [];
  Timer? _draftDebounce;

  @override
  void initState() {
    super.initState();
    _descCtrl.addListener(_scheduleDraftSave);
    _location.addListener(_scheduleDraftSave);
    _checkDraftAndLocation();
  }

  @override
  void dispose() {
    _draftDebounce?.cancel();
    _descCtrl.dispose();
    _location.dispose();
    super.dispose();
  }

  Future<void> _checkDraftAndLocation() async {
    AccidentDraft? draft;
    try {
      draft = await ref
          .read(accidentDraftDbProvider)
          .loadDraft(widget.customerId)
          .timeout(const Duration(seconds: 5));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Saved draft unavailable.')),
        );
      }
    }
    if (!mounted) return;
    final saved = draft;
    if (saved != null) {
      final restore = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: const Text('Restore Saved Draft?'),
          content: const Text(
            'You have an unsaved accident report draft. Would you like to restore it?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Discard'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Restore'),
            ),
          ],
        ),
      );
      if (restore == null && mounted) {
        Navigator.of(context).pop();
        return;
      }
      if (restore == true && mounted) {
        setState(() {
          _descCtrl.text = saved.description;
          _incidentAt = DateTime.tryParse(saved.incidentAt) ?? DateTime.now();
          _location.select(LatLng(saved.lat, saved.lng), PinSource.draft);
          _photos
            ..clear()
            ..addAll(saved.photoPaths.map(XFile.new));
        });
      } else if (restore == false && mounted) {
        try {
          await ref
              .read(accidentDraftDbProvider)
              .deleteDraft(widget.customerId)
              .timeout(const Duration(seconds: 5));
        } catch (_) {}
      }
    }
    if (!mounted) return;
    setState(() => _ready = true);
    await _location.locate();
  }

  void _scheduleDraftSave() {
    _draftDebounce?.cancel();
    _draftDebounce = Timer(const Duration(milliseconds: 500), () {
      final pin = _location.pin;
      // Opening the screen alone should never create a draft.
      if (_location.source == PinSource.gps &&
          !_location.confirmed &&
          _descCtrl.text.trim().isEmpty &&
          _photos.isEmpty) {
        return;
      }
      if (!mounted ||
          pin == null ||
          ref.read(accidentControllerProvider).isLoading) {
        return;
      }
      ref
          .read(accidentDraftDbProvider)
          .saveDraft(
            AccidentDraft(
              customerId: widget.customerId,
              description: _descCtrl.text,
              incidentAt: _incidentAt.toIso8601String(),
              lat: pin.latitude,
              lng: pin.longitude,
              photoPaths: _photos.map((e) => e.path).toList(),
              updatedAt: DateTime.now().toIso8601String(),
            ),
          )
          .catchError((Object error) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Could not save the draft on this device.'),
                ),
              );
            }
          });
    });
  }

  Future<void> _pickPhotos() async {
    final remaining = 4 - _photos.length;
    if (remaining <= 0) return;

    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take Photo'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from Gallery'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;

    var picked = <XFile>[];
    try {
      if (source == ImageSource.camera) {
        final photo = await _picker.pickImage(
          source: ImageSource.camera,
          imageQuality: 80,
        );
        if (photo != null) picked = [photo];
      } else {
        final status = await Permission.photos.request();
        if (!mounted) return;
        if (!status.isGranted && !status.isLimited) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text(
                'Photo access is required to choose a photo.',
              ),
              action: status.isPermanentlyDenied
                  ? SnackBarAction(
                      label: 'Settings',
                      onPressed: openAppSettings,
                    )
                  : null,
            ),
          );
          return;
        }
        picked = await _picker.pickMultiImage(imageQuality: 80);
      }
    } on PlatformException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.code == 'camera_access_denied'
                ? 'Camera permission is required to take a photo.'
                : 'Could not open photos. Please try again.',
          ),
        ),
      );
      return;
    }
    if (picked.isEmpty || !mounted) return;

    setState(() {
      _photos.addAll(picked.take(remaining));
    });
    _scheduleDraftSave();
  }

  Future<void> _submit() async {
    if (ref.read(accidentControllerProvider).isLoading ||
        !_formKey.currentState!.validate()) {
      return;
    }
    if (_incidentAt.isAfter(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Incident time cannot be in the future.')),
      );
      return;
    }
    final selected = _location.submission;
    if (selected == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Confirm the accident location first.')),
      );
      return;
    }
    if (_photos.isEmpty) {
      final send = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Submit without photos?'),
          content: const Text(
            'Photos can help your insurer review the accident.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Submit anyway'),
            ),
          ],
        ),
      );
      if (send != true || !mounted) return;
    }
    _draftDebounce?.cancel();
    final id = await ref
        .read(accidentControllerProvider.notifier)
        .createAccident(
          customerId: widget.customerId,
          description: _descCtrl.text,
          incidentAt: _incidentAt.toUtc().toIso8601String(),
          lat: selected.lat,
          lng: selected.lng,
          address: selected.address,
          photos: _photos,
        );
    if (id != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Accident report submitted.')),
      );
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(accidentControllerProvider);
    final isLoading = state.isLoading;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(_expanded ? 'Accident location' : 'Report Accident'),
        leading: _expanded
            ? BackButton(onPressed: () => setState(() => _expanded = false))
            : null,
      ),
      body: !_ready
          ? const Center(child: CircularProgressIndicator())
          : PopScope(
              canPop: !_expanded,
              onPopInvokedWithResult: (didPop, _) {
                if (!didPop) setState(() => _expanded = false);
              },
              child: AbsorbPointer(
                absorbing: isLoading,
                child: SafeArea(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: _expanded ? double.infinity : 560,
                        ),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (!_expanded) ...[
                                const Brand(),
                                const SizedBox(height: 18),
                                Text(
                                  'Accident location',
                                  style: theme.textTheme.titleLarge,
                                ),
                                const SizedBox(height: 12),
                              ],
                              LocationPicker(
                                key: const ValueKey('picker'),
                                model: _location,
                                expanded: _expanded,
                                expand: () =>
                                    setState(() => _expanded = !_expanded),
                              ),
                              if (!_expanded) ...[
                                const SizedBox(height: 16),
                                Card(
                                  child: ListTile(
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),

                                    title: const Text('Incident date and time'),
                                    subtitle: Text(
                                      displayTime(
                                        context,
                                        _incidentAt.toIso8601String(),
                                      ),
                                    ),
                                    trailing: IconButton(
                                      tooltip: 'Change incident time',
                                      onPressed: () async {
                                        final date = await showDatePicker(
                                          context: context,
                                          initialDate: _incidentAt,
                                          firstDate: DateTime(2020),
                                          lastDate: DateTime.now(),
                                        );
                                        if (date == null || !context.mounted) {
                                          return;
                                        }
                                        final time = await showTimePicker(
                                          context: context,
                                          initialTime: TimeOfDay.fromDateTime(
                                            _incidentAt,
                                          ),
                                        );
                                        if (!mounted || !context.mounted || time == null) return;
                                        final selected = DateTime(
                                          date.year,
                                          date.month,
                                          date.day,
                                          time.hour,
                                          time.minute,
                                        );
                                        if (selected.isAfter(DateTime.now())) {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                                const SnackBar(
                                                  content: Text(
                                                    'Incident time cannot be in the future.',
                                                  ),
                                                ),
                                              );
                                          return;
                                        }
                                        setState(() {
                                          _incidentAt = selected;
                                        });
                                        _scheduleDraftSave();
                                      },
                                      icon: const Icon(
                                        Icons.edit_calendar_outlined,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                TextFormField(
                                  controller: _descCtrl,
                                  maxLines: 4,
                                  decoration: const InputDecoration(
                                    labelText: 'What happened?',
                                    hintText:
                                        'Describe the accident and damage...',
                                  ),
                                  validator: (v) =>
                                      (v == null || v.trim().length < 5)
                                      ? 'Please describe the accident'
                                      : null,
                                ),
                                const SizedBox(height: 14),
                                PhotoPicker(
                                  title: 'Accident photos',
                                  photos: _photos,
                                  add: _pickPhotos,
                                  remove: (i) {
                                    setState(() => _photos.removeAt(i));
                                    _scheduleDraftSave();
                                  },
                                ),
                                if (state.hasError) ...[
                                  const SizedBox(height: 12),
                                  Text(
                                    mapErrorToMessage(state.error!),
                                    style: TextStyle(
                                      color: theme.colorScheme.error,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 20),
                                PrimaryAction(
                                  'Submit accident report',
                                  busy: isLoading,
                                  onTap: _submit,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}
