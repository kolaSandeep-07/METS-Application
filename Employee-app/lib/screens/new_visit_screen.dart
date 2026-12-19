import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../services/api_service.dart';
import '../services/device_service.dart';
import '../services/visit_store.dart';
import '../theme/app_theme.dart';

class NewVisitScreen extends StatefulWidget {
  const NewVisitScreen({super.key, this.editing});
  final dynamic editing;

  @override
  State<NewVisitScreen> createState() => _NewVisitScreenState();
}

class _NewVisitScreenState extends State<NewVisitScreen> {
  final _formKey = GlobalKey<FormState>();
  final _notesController = TextEditingController();

  List<Map<String, dynamic>> _customers = [];
  List<Map<String, dynamic>> _retailers = [];
  int? _customerId;
  int? _retailerId;
  String _partyType = 'Retailer';
  String _purpose = 'Order booking';
  DateTime _visitDate = DateTime.now();
  final List<Uint8List> _photos = [];
  bool _loadingParties = true;
  bool _saving = false;
  int? _pendingVisitId;
  int _uploadedPhotoCount = 0;
  String? _loadError;

  static const _purposes = [
    'Order booking',
    'Product promotion',
    'Retailer product follow-up',
    'New outlet onboarding',
    'Payment collection',
    'Complaint resolution',
    'Other',
  ];

  @override
  void initState() {
    super.initState();
    _loadParties();
    final old = widget.editing;
    if (old != null) {
      _notesController.text = old.notes;
      _customerId = old.customerId;
      _retailerId = old.retailerId;
      _partyType = old.customerId != null ? 'Customer' : 'Retailer';
      _purpose = _purposes.contains(old.purpose) ? old.purpose : 'Other';
      _visitDate = old.visitDate ?? DateTime.now();
    }
  }

  Future<void> _loadParties() async {
    try {
      final results = await Future.wait([
        ApiService.instance.getCustomers(),
        ApiService.instance.getRetailers(),
      ]);
      if (!mounted) return;
      setState(() {
        _customers = results[0];
        _retailers = results[1];
        _loadingParties = false;
        _loadError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingParties = false;
        _loadError = e.toString();
      });
    }
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _addPhoto() async {
    if (_photos.length >= 5) return;
    final bytes = await takePhoto(context);
    if (bytes == null || !mounted) return;
    setState(() => _photos.add(bytes));
  }

  Future<void> _save({required bool submit}) async {
    if (!_formKey.currentState!.validate()) return;
    if (_customerId == null && _retailerId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select a customer or retailer.')),
      );
      return;
    }
    if (submit && _photos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add at least one visit photo.')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final api = ApiService.instance;
      final old = widget.editing;
      Map<String, dynamic> saved;

      final existingId = old == null
          ? _pendingVisitId
          : int.tryParse(old.id.toString());
      if (old == null && existingId == null) {
        saved = await api.createVisit(
          customerId: _partyType == 'Customer' ? _customerId : null,
          retailerId: _partyType == 'Retailer' ? _retailerId : null,
          visitDate: _visitDate,
          purpose: _purpose,
          notes: _notesController.text.trim(),
        );
      } else {
        final id = existingId;
        if (id == null) throw ApiException('Invalid visit ID.');
        saved = await api.updateVisit(
          visitId: id,
          visitDate: _visitDate,
          purpose: _purpose,
          notes: _notesController.text.trim(),
        );
      }

      final visitId = int.tryParse(saved['id'].toString()) ?? existingId;
      if (visitId == null) {
        throw ApiException('Server returned an invalid visit ID.');
      }
      _pendingVisitId = visitId;

      for (var i = _uploadedPhotoCount; i < _photos.length; i++) {
        await api.uploadVisitEvidence(
          visitId: visitId,
          bytes: _photos[i],
          fileName: 'visit_${visitId}_${i + 1}.jpg',
        );
        _uploadedPhotoCount = i + 1;
      }

      if (submit) {
        await api.submitVisit(visitId);
      }
      await VisitStore.instance.loadVisits(forceRefresh: true);

      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop(true);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            submit
                ? 'Visit #$visitId submitted for approval.'
                : 'Visit #$visitId saved as draft.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final parties = _partyType == 'Customer' ? _customers : _retailers;
    final selectedId = _partyType == 'Customer' ? _customerId : _retailerId;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
        ),
        title: Text(widget.editing == null ? 'New field visit' : 'Edit visit'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_loadingParties)
              const LinearProgressIndicator()
            else if (_loadError != null)
              Card(
                child: ListTile(
                  title: const Text('Could not load customers and retailers'),
                  subtitle: Text(_loadError!),
                  trailing: IconButton(
                    icon: const Icon(Icons.refresh),
                    onPressed: () {
                      setState(() => _loadingParties = true);
                      _loadParties();
                    },
                  ),
                ),
              ),
            const _FieldLabel('Visit date'),
            OutlinedButton.icon(
              onPressed: _saving
                  ? null
                  : () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _visitDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                      );
                      if (picked != null) setState(() => _visitDate = picked);
                    },
              icon: const Icon(Icons.calendar_today),
              label: Text(
                '${_visitDate.day.toString().padLeft(2, '0')}/${_visitDate.month.toString().padLeft(2, '0')}/${_visitDate.year}',
              ),
            ),
            const SizedBox(height: 14),
            const _FieldLabel('Party type'),
            DropdownButtonFormField<String>(
              initialValue: _partyType,
              items: const [
                DropdownMenuItem(value: 'Retailer', child: Text('Retailer')),
                DropdownMenuItem(value: 'Customer', child: Text('Customer')),
              ],
              onChanged: _saving || widget.editing != null
                  ? null
                  : (value) => setState(() {
                      _partyType = value!;
                      _customerId = null;
                      _retailerId = null;
                    }),
            ),
            const SizedBox(height: 14),
            _FieldLabel(_partyType),
            DropdownButtonFormField<int>(
              initialValue: parties.any((p) => p['id'] == selectedId)
                  ? selectedId
                  : null,
              isExpanded: true,
              hint: Text(
                _loadingParties
                    ? 'Loading...'
                    : 'Select ${_partyType.toLowerCase()}',
              ),
              items: parties
                  .map((party) {
                    final id = int.tryParse(party['id'].toString());
                    final label = _partyType == 'Customer'
                        ? party['name']?.toString() ?? 'Customer'
                        : party['shop_name']?.toString() ?? 'Retailer';
                    return DropdownMenuItem<int>(
                      value: id,
                      child: Text(label, overflow: TextOverflow.ellipsis),
                    );
                  })
                  .where((item) => item.value != null)
                  .toList(),
              onChanged: _saving || _loadingParties || widget.editing != null
                  ? null
                  : (value) {
                      setState(() {
                        if (_partyType == 'Customer') {
                          _customerId = value;
                          _retailerId = null;
                        } else {
                          _retailerId = value;
                          _customerId = null;
                        }
                      });
                    },
              validator: (_) => selectedId == null ? 'Select a party' : null,
            ),
            const SizedBox(height: 14),
            const _FieldLabel('Purpose'),
            DropdownButtonFormField<String>(
              initialValue: _purpose,
              isExpanded: true,
              items: _purposes
                  .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                  .toList(),
              onChanged: _saving
                  ? null
                  : (value) => setState(() => _purpose = value!),
            ),
            const SizedBox(height: 14),
            const SizedBox(height: 14),
            const _FieldLabel('Visit notes'),
            TextFormField(
              controller: _notesController,
              minLines: 3,
              maxLines: 5,
              maxLength: 2000,
              decoration: const InputDecoration(hintText: 'Add visit details'),
            ),
            const SizedBox(height: 14),
            const _FieldLabel('Visit photos (JPG/PNG, max 5 MB each)'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < _photos.length; i++)
                  Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.memory(
                          _photos[i],
                          width: 92,
                          height: 92,
                          fit: BoxFit.cover,
                        ),
                      ),
                      Positioned(
                        right: 0,
                        top: 0,
                        child: IconButton.filled(
                          visualDensity: VisualDensity.compact,
                          onPressed: _saving
                              ? null
                              : () => setState(() => _photos.removeAt(i)),
                          icon: const Icon(Icons.close, size: 16),
                        ),
                      ),
                    ],
                  ),
                if (_photos.length < 5)
                  InkWell(
                    onTap: _saving ? null : _addPhoto,
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      width: 92,
                      height: 92,
                      decoration: BoxDecoration(
                        border: Border.all(color: AppColors.cardBorder),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.add_a_photo_outlined),
                          SizedBox(height: 4),
                          Text('Add photo', style: TextStyle(fontSize: 11)),
                        ],
                      ),
                    ),
                  ),
              ],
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
                  onPressed: _saving ? null : () => _save(submit: false),
                  child: const Text('Save draft'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: _saving ? null : () => _save(submit: true),
                  child: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Submit for approval'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      text,
      style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
    ),
  );
}
