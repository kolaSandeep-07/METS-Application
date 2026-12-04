import 'package:flutter/services.dart'; // for FilteringTextInputFormatter
import 'package:material_ui/material_ui.dart';

import '../models/visit.dart';
import '../services/device_service.dart';
import '../services/mock_data.dart';
import '../services/visit_store.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/photo_tile.dart';

/// New field visit form (PDF page 5). Also used for "Fix & resubmit":
/// pass an existing visit as [editing] and the form opens pre-filled.
class NewVisitScreen extends StatefulWidget {
  const NewVisitScreen({super.key, this.editing});

  final Visit? editing; // null = creating a brand-new visit

  @override
  State<NewVisitScreen> createState() => _NewVisitScreenState();
}

class _NewVisitScreenState extends State<NewVisitScreen> with LocationLoader {
  // A GlobalKey lets us call validate() on the whole Form at once.
  final _formKey = GlobalKey<FormState>();

  // Controllers hold the text typed in each field.
  final _nameCtrl = TextEditingController();
  final _contactCtrl = TextEditingController();
  final _orderCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  String _outletType = MockData.outletTypes.first;
  String _purpose = MockData.purposes.first;
  List<VisitPhoto> _photos = [];
  bool _showPhotoError = false;

  // When the form was opened = the visit's auto-tagged time.
  final DateTime _openedAt = DateTime.now();

  static const _minPhotos = 1;
  static const _maxPhotos = 5;

  bool get _isEditing => widget.editing != null;

  /// An edited visit keeps the place where it happened. Only new visits, and
  /// drafts saved without a location, need a GPS reading.
  bool get _needsLocation => widget.editing?.location.isEmpty ?? true;

  /// initState runs once, when the screen is first created.
  /// Good place to fill the form when editing an existing visit.
  @override
  void initState() {
    super.initState();
    final v = widget.editing;
    if (v != null) {
      _nameCtrl.text = v.outletName;
      _contactCtrl.text = v.contactPerson;
      _orderCtrl.text = v.orderValue?.toString() ?? '';
      _notesCtrl.text = v.notes;
      if (MockData.outletTypes.contains(v.outletType)) {
        _outletType = v.outletType;
      }
      if (MockData.purposes.contains(v.purpose)) {
        _purpose = v.purpose;
      }
      _photos = List.of(v.photos);
    }
    if (_needsLocation) loadLocation();
  }

  /// dispose runs when the screen closes. Controllers must be disposed
  /// to free memory.
  @override
  void dispose() {
    _nameCtrl.dispose();
    _contactCtrl.dispose();
    _orderCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _addPhoto() async {
    final bytes = await takePhoto(context);
    if (bytes == null || !mounted) return; // cancelled, or form closed
    setState(() {
      _photos.add(VisitPhoto(formatTime(DateTime.now()), bytes: bytes));
      _showPhotoError = false;
    });
  }

  void _removePhoto(int index) => setState(() => _photos.removeAt(index));

  /// Build a Visit object from what is typed in the form.
  Visit _buildVisit(VisitStatus status) {
    final now = DateTime.now();
    final nowLabel = 'Today ${formatTime(now)}';
    final old = widget.editing;
    final gpsNote = geo == null ? null : 'GPS verified';

    final event = VisitEvent(
      title: switch (status) {
        VisitStatus.draft => 'Saved as draft',
        _ when old != null && old.status == VisitStatus.correction =>
          'Resubmitted for approval',
        _ => 'Submitted for approval',
      },
      by: 'You',
      time: nowLabel,
      status: status == VisitStatus.draft ? null : VisitStatus.pending,
      note: old == null ? null : gpsNote, // a draft that just got its location
    );

    // Order value: empty text -> null, otherwise a number
    final order = int.tryParse(_orderCtrl.text.replaceAll(',', ''));
    final name = _nameCtrl.text.trim().isEmpty
        ? 'Untitled outlet'
        : _nameCtrl.text.trim();

    if (old != null) {
      // Editing: keep id and time, change the rest, add a history entry on top.
      return old.copyWith(
        outletName: name,
        area: geo?.place, // null = keep the old value
        location: geo?.address,
        geo: geo,
        outletType: _outletType,
        purpose: _purpose,
        contactPerson: _contactCtrl.text.trim(),
        notes: _notesCtrl.text.trim(),
        photos: List.of(_photos),
        orderValue: order,
        clearOrderValue: order == null,
        status: status,
        clearComment:
            status == VisitStatus.pending, // comment handled -> remove it
        history: [event, ...old.history],
      );
    }

    final openedLabel = 'Today ${formatTime(_openedAt)}';
    return Visit(
      id: VisitStore.instance.newId(),
      outletName: name,
      area: geo?.place ?? '',
      outletType: _outletType,
      status: status,
      timeLabel: openedLabel,
      location: geo?.address ?? '',
      geo: geo,
      purpose: _purpose,
      contactPerson: _contactCtrl.text.trim(),
      notes: _notesCtrl.text.trim(),
      photos: List.of(_photos),
      orderValue: order,
      history: [
        if (status != VisitStatus.draft) event,
        VisitEvent(
          title: 'Visit created',
          by: 'You',
          time: openedLabel,
          note: gpsNote,
        ),
      ],
    );
  }

  void _save(VisitStatus status) {
    final isSubmit = status == VisitStatus.pending;

    if (isSubmit) {
      // validate() runs every field's validator and shows red error text.
      final fieldsOk = _formKey.currentState!.validate();
      final photosOk = _photos.length >= _minPhotos;
      setState(() => _showPhotoError = !photosOk);
      if (!fieldsOk || !photosOk) return;
      if (_needsLocation && geo == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              locationError ?? 'Still finding your location. Please wait.',
            ),
          ),
        );
        return;
      }
    } else if (_nameCtrl.text.trim().isEmpty) {
      _formKey.currentState!.validate(); // drafts still need an outlet name
      return;
    }

    final visit = _buildVisit(status);
    final store = VisitStore.instance;
    _isEditing ? store.update(visit) : store.add(visit);

    // Close the form and show a message on the screen underneath.
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          isSubmit ? 'Visit ${visit.id} sent to your Team Lead' : 'Draft saved',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        // An "X" instead of a back arrow, like the design
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          _isEditing ? 'Edit visit #${widget.editing!.id}' : 'New field visit',
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _AutoTagBanner(
              text: _needsLocation
                  ? (geo == null
                        ? locationError ?? 'Finding your location…'
                        : 'Auto-tagged: ${formatTime(_openedAt)} · '
                              '${geo!.place} (± ${geo!.accuracy} m)')
                  : 'Auto-tagged: ${widget.editing!.timeLabel} · '
                        '${widget.editing!.location}',
              onRetry: locationError == null ? null : loadLocation,
            ),
            const SizedBox(height: 16),

            const _Label('Customer / outlet name *'),
            TextFormField(
              controller: _nameCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                hintText: 'e.g. Sri Sai Traders',
              ),
              // A validator returns an error message, or null when the value is OK.
              validator: (value) => (value == null || value.trim().isEmpty)
                  ? 'Enter the outlet name'
                  : null,
            ),
            const SizedBox(height: 14),

            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _Dropdown(
                    label: 'Outlet type',
                    value: _outletType,
                    options: MockData.outletTypes,
                    onChanged: (v) => setState(() => _outletType = v),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _Dropdown(
                    label: 'Purpose',
                    value: _purpose,
                    options: MockData.purposes,
                    onChanged: (v) => setState(() => _purpose = v),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _Label('Contact person'),
                      TextFormField(
                        controller: _contactCtrl,
                        textCapitalization: TextCapitalization.words,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _Label('Order value (₹)'),
                      TextFormField(
                        controller: _orderCtrl,
                        keyboardType:
                            TextInputType.number, // number keypad on phones
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        validator: (value) {
                          if (_purpose == 'Order booking' &&
                              (value == null || value.isEmpty)) {
                            return 'Required for orders';
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            const _Label('Visit notes'),
            TextFormField(controller: _notesCtrl, minLines: 3, maxLines: 5),
            const SizedBox(height: 14),

            const _Label('Photos * (min 1, max 5)'),
            _PhotoGrid(
              photos: _photos,
              canAdd: _photos.length < _maxPhotos,
              onAdd: _addPhoto,
              onRemove: _removePhoto,
            ),
            if (_showPhotoError)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'Add at least 1 photo',
                  style: TextStyle(color: AppColors.correction, fontSize: 12),
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    foregroundColor: AppColors.textPrimary,
                    side: const BorderSide(color: AppColors.cardBorder),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => _save(VisitStatus.draft),
                  child: const Text('Save draft'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  // Smaller text + padding so the label fits on one line
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    textStyle: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onPressed: () => _save(VisitStatus.pending),
                  child: const Text('Submit for approval', maxLines: 1),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bar at the top: "Auto-tagged: 11:42 AM · KPHB Colony (± 8 m)".
/// Red with a Retry button when the location could not be found.
class _AutoTagBanner extends StatelessWidget {
  const _AutoTagBanner({required this.text, this.onRetry});

  final String text;
  final VoidCallback? onRetry; // only set after an error

  @override
  Widget build(BuildContext context) {
    final color = onRetry == null ? AppColors.approved : AppColors.correction;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(Icons.location_on_outlined, size: 16, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: TextStyle(color: color, fontSize: 13)),
          ),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}

/// Small grey label above a field.
class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
      ),
    );
  }
}

class _Dropdown extends StatelessWidget {
  const _Dropdown({
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final String value;
  final List<String> options;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Label(label),
        DropdownButtonFormField<String>(
          initialValue: value,
          isExpanded:
              true, // lets long text shrink with "..." instead of overflowing
          dropdownColor: AppColors.card,
          items: [
            for (final o in options) DropdownMenuItem(value: o, child: Text(o)),
          ],
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
        ),
      ],
    );
  }
}

class _PhotoGrid extends StatelessWidget {
  const _PhotoGrid({
    required this.photos,
    required this.canAdd,
    required this.onAdd,
    required this.onRemove,
  });

  final List<VisitPhoto> photos;
  final bool canAdd;
  final VoidCallback onAdd;
  final ValueChanged<int> onRemove;

  @override
  Widget build(BuildContext context) {
    // LayoutBuilder tells us how wide we are, so 3 tiles fit per row.
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 8.0;
        final size = (constraints.maxWidth - gap * 2) / 3;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (var i = 0; i < photos.length; i++)
              SizedBox(
                width: size,
                child: PhotoTile(
                  photo: photos[i],
                  index: i,
                  onRemove: () => onRemove(i),
                ),
              ),
            if (canAdd)
              SizedBox(
                width: size,
                child: PhotoSlot(
                  label: 'Camera',
                  icon: Icons.photo_camera_outlined,
                  onTap: onAdd,
                ),
              ),
          ],
        );
      },
    );
  }
}
