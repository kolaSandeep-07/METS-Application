import 'package:material_ui/material_ui.dart';

import 'models.dart';
import 'ui.dart';

Future<bool?> openVisit(
  BuildContext context,
  FieldForceData data,
  Visit visit,
) => openPage<bool>(
  context,
  visit.status == VisitStatus.pending
      ? VisitDetailPage(data: data, visit: visit)
      : VisitOutcomePage(visit: visit),
);

class ReviewList extends StatelessWidget {
  const ReviewList({
    super.key,
    required this.data,
    required this.status,
    required this.onStatus,
    required this.onClearEmployee,
    this.employee,
  });
  final FieldForceData data;
  final VisitStatus status;
  final Employee? employee;
  final ValueChanged<VisitStatus> onStatus;
  final VoidCallback onClearEmployee;

  @override
  Widget build(BuildContext context) {
    final visits = data.visits.where(
      (visit) =>
          visit.status == status &&
          (employee == null || visit.employee == employee),
    );
    final pending = data.count(VisitStatus.pending, employee: employee);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ColoredBox(
          color: surface,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 0, 9),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                title('Visit reviews', size: 24),
                const SizedBox(height: 7),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final option in VisitStatus.values)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(
                              option == VisitStatus.pending
                                  ? 'Pending · $pending'
                                  : option.label,
                              style: const TextStyle(fontSize: 12),
                            ),
                            showCheckmark: false,
                            selected: status == option,
                            selectedColor: blue,
                            onSelected: (_) => onStatus(option),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: PageList(
            children: [
              if (employee != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: InputChip(
                    avatar: const Icon(Icons.person_outline, size: 17),
                    label: Text(employee!.name),
                    onDeleted: onClearEmployee,
                    deleteButtonTooltipMessage: 'Show all employees',
                  ),
                ),
              Caption(
                status == VisitStatus.pending
                    ? 'TODAY'
                    : status.label.toUpperCase(),
                bold: true,
              ),
              if (visits.isEmpty)
                EmptyMessage('No ${status.name} visits to display.'),
              for (final visit in visits)
                Panel(
                  onTap: () => openVisit(context, data, visit),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: title(visit.fullOutlet, size: 14)),
                          if (!visit.needsAttention) ...[
                            const SizedBox(width: 6),
                            StatusPill.visit(visit.status),
                          ],
                        ],
                      ),
                      if (visit.needsAttention) ...[
                        const SizedBox(height: 5),
                        StatusPill.mismatch,
                      ],
                      const SizedBox(height: 5),
                      Caption(
                        '${visit.employee.name} · ${visit.start} · ${visit.photos.length} ${visit.photos.length == 1 ? 'photo' : 'photos'}',
                      ),
                    ],
                  ),
                ),
              const Note(
                'You can see only visits from employees assigned to you.',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class VisitDetailPage extends StatefulWidget {
  const VisitDetailPage({super.key, required this.data, required this.visit});
  final FieldForceData data;
  final Visit visit;

  @override
  State<VisitDetailPage> createState() => _VisitDetailPageState();
}

class _VisitDetailPageState extends State<VisitDetailPage> {
  Visit get visit => widget.visit;
  bool _navigating = false;

  Future<void> _outcome() async {
    if (_navigating) return;
    _navigating = true;
    await openPage<bool>(context, VisitOutcomePage(visit: visit));
    if (mounted) Navigator.of(context).pop(true);
  }

  Future<void> _decisionForm(VisitStatus status) async {
    if (_navigating) return;
    _navigating = true;
    final submitted = await openPage<bool>(
      context,
      _DecisionForm(data: widget.data, visit: visit, status: status),
    );
    if (!mounted) return;
    _navigating = false;
    if (submitted == true) _outcome();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: pageBar('Visit #${visit.id}'),
    body: PageList(
      children: [
        if (visit.needsAttention)
          const Panel(
            color: Color(0xFF47251B),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.warning_amber_rounded, color: salmon, size: 18),
                    SizedBox(width: 6),
                    Expanded(
                      child: Caption(
                        'Location mismatch',
                        color: salmon,
                        bold: true,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 4),
                Caption(
                  'The photo was taken 1.8 km from the outlet.',
                  color: textMain,
                ),
              ],
            ),
          ),
        _VisitHeader(visit: visit, detail: true),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              title('Photos', size: 14),
              const SizedBox(height: 9),
              Row(
                children: [
                  for (final evidence in visit.photos)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(right: 5),
                        child: _EvidenceTile(evidence: evidence),
                      ),
                    ),
                  for (var i = visit.photos.length; i < 3; i++) const Spacer(),
                ],
              ),
            ],
          ),
        ),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              title('Location', size: 14),
              const SizedBox(height: 8),
              SchematicMap(
                height: 130,
                markers: visit.mismatch
                    ? const [
                        MapMarker('Outlet', -.63, -.32, lightBlue),
                        MapMarker('Photo', .60, .43, salmon),
                      ]
                    : const [MapMarker('Visit', .05, .06, lightBlue)],
              ),
              const SizedBox(height: 8),
              Caption(visit.coordinates, color: textMain, bold: true),
              Caption('${visit.area} · ${visit.distance}'),
            ],
          ),
        ),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              title('Timestamps', size: 14),
              TextRow('Visit started', visit.start),
              TextRow(
                visit.photos.length == 1 ? 'Photo taken' : 'Photos taken',
                visit.photos.length == 1
                    ? visit.photos.first.time
                    : '${visit.photos.first.time} – ${visit.photos.last.time}',
                divider: true,
              ),
              TextRow('Submitted', visit.submitted, divider: true),
            ],
          ),
        ),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              title('Description', size: 14),
              const SizedBox(height: 5),
              Caption(visit.description, color: textMain),
            ],
          ),
        ),
        Note(
          visit.mismatch
              ? 'This visit is on hold until its location mismatch is resolved.'
              : 'If approved, this visit counts towards eligible field visits and sales value.',
          icon: Icons.info_outline,
        ),
      ],
    ),
    bottomNavigationBar: ActionBar(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (visit.mismatch)
            primary(
              'Escalate to Admin',
              () => _decisionForm(VisitStatus.escalated),
              color: orange,
            )
          else
            primary('Approve', () {
              if (!_navigating &&
                  widget.data.decide(visit, VisitStatus.approved))
                _outcome();
            }),
          const SizedBox(height: 7),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _decisionForm(VisitStatus.correction),
                  child: const Text(
                    'Request correction',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  style: _rejectStyle(),
                  onPressed: () => _decisionForm(VisitStatus.rejected),
                  child: const Text('Reject'),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

ButtonStyle _rejectStyle() => OutlinedButton.styleFrom(
  foregroundColor: salmon,
  side: const BorderSide(color: Color(0xFF824C3B)),
);

class _EvidenceTile extends StatelessWidget {
  const _EvidenceTile({required this.evidence});
  final Evidence evidence;

  @override
  Widget build(BuildContext context) => Panel(
    color: evidence.color,
    padding: const EdgeInsets.all(8),
    onTap: () => showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(evidence.label),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(evidence.icon, size: 70, color: lightBlue),
            const SizedBox(height: 12),
            Caption('Sample evidence · ${evidence.time}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Close'),
          ),
        ],
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(evidence.icon, size: 19),
        const SizedBox(height: 11),
        Text(
          evidence.label,
          maxLines: 2,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
        ),
        Caption(evidence.time),
      ],
    ),
  );
}

class _VisitHeader extends StatelessWidget {
  const _VisitHeader({
    required this.visit,
    this.detail = false,
    this.subtitle,
    this.flagged = false,
  });
  final Visit visit;
  final bool detail, flagged;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: title(visit.outlet, size: 15)),
            const SizedBox(width: 6),
            if (flagged)
              StatusPill.mismatch
            else
              StatusPill.visit(visit.status),
          ],
        ),
        const SizedBox(height: 4),
        Caption(
          subtitle ??
              (detail
                  ? visit.summary
                  : 'Visit #${visit.id} · ${visit.employee.name}'),
        ),
        if (detail) ...[
          const SizedBox(height: 10),
          const Divider(height: 1, color: line),
          const SizedBox(height: 10),
          Row(
            children: [
              Initials(visit.employee.initials, size: 34),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    title(visit.employee.name, size: 13),
                    const Caption('Market Executive'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ],
    ),
  );
}

class _DecisionForm extends StatefulWidget {
  const _DecisionForm({
    required this.data,
    required this.visit,
    required this.status,
  });
  final FieldForceData data;
  final Visit visit;
  final VisitStatus status;

  @override
  State<_DecisionForm> createState() => _DecisionFormState();
}

class _DecisionFormState extends State<_DecisionForm> {
  final _form = GlobalKey<FormState>();
  final _notes = TextEditingController();
  String? _reason;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final saved = await widget.data.decide(
      widget.visit,
      widget.status,
      reason: _reason,
      notes: _notes.text,
    );
    if (!mounted) return;
    if (saved) {
      Navigator.of(context).pop(true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(widget.data.loadError ?? 'The review could not be saved.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final visit = widget.visit;
    final status = widget.status;
    final (
      pageTitle,
      groupLabel,
      choices,
      fieldLabel,
      placeholder,
      button,
    ) = switch (status) {
      VisitStatus.correction => (
        'Request correction',
        'Reason *',
        [
          'Photo is unclear',
          'Photo is missing',
          'Visit details are wrong',
          'Other',
        ],
        'What should ${visit.employee.firstName} fix? *',
        'The invoice photo is blurred. Please take it again.',
        'Send back to ${visit.employee.firstName}',
      ),
      VisitStatus.rejected => (
        'Reject visit',
        'Reason *',
        [
          'Outside assigned area',
          'Duplicate visit',
          'Visit could not be verified',
          'Other',
        ],
        'Explain your decision *',
        'Same order was already submitted on Tue 1 Dec.',
        'Reject visit',
      ),
      VisitStatus.escalated => (
        'Escalate to Admin',
        'What is the problem? *',
        [
          'Location does not match',
          'Photo looks suspicious',
          'Employee disputes a decision',
          'Other',
        ],
        'Details *',
        'Photo location is 1.8 km from the outlet.',
        'Send to Admin',
      ),
      _ => throw StateError('A decision form requires a reason.'),
    };
    return Scaffold(
      appBar: pageBar(pageTitle),
      body: Form(
        key: _form,
        child: PageList(
          children: [
            _VisitHeader(
              visit: visit,
              flagged: status == VisitStatus.escalated,
            ),
            title(groupLabel, size: 14),
            FormField<String>(
              validator: (value) => value == null ? 'Select a reason.' : null,
              builder: (field) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Panel(
                    padding: EdgeInsets.zero,
                    child: RadioGroup<String>(
                      groupValue: _reason,
                      onChanged: (value) {
                        field.didChange(value);
                        setState(() => _reason = value);
                      },
                      child: Column(
                        children: [
                          for (final reason in choices)
                            RadioListTile<String>(
                              value: reason,
                              title: Text(
                                reason,
                                style: const TextStyle(fontSize: 14),
                              ),
                              dense: true,
                              visualDensity: VisualDensity.compact,
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (field.hasError)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Caption(field.errorText!, color: salmon),
                    ),
                ],
              ),
            ),
            Caption(fieldLabel, color: textMain),
            TextFormField(
              controller: _notes,
              minLines: 3,
              maxLines: 6,
              maxLength: 500,
              decoration: InputDecoration(hintText: placeholder),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Add details for this decision.'
                  : null,
            ),
            if (status == VisitStatus.escalated)
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    title('Sent with this report', size: 14),
                    const Caption(
                      'Sample photo evidence, GPS coordinates, timestamps and audit history.',
                    ),
                  ],
                ),
              )
            else
              Note(
                status == VisitStatus.correction
                    ? 'The employee can resubmit after making the requested correction.'
                    : 'A rejected visit cannot be resubmitted in this workflow.',
              ),
          ],
        ),
      ),
      bottomNavigationBar: ActionBar(
        child: status == VisitStatus.rejected
            ? SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  style: _rejectStyle(),
                  onPressed: _submit,
                  child: Text(button),
                ),
              )
            : primary(
                button,
                _submit,
                color: status == VisitStatus.escalated ? orange : null,
              ),
      ),
    );
  }
}

class VisitOutcomePage extends StatelessWidget {
  const VisitOutcomePage({super.key, required this.visit});
  final Visit visit;

  @override
  Widget build(BuildContext context) {
    final decision = visit.decision!;
    final (
      heading,
      helper,
      effect,
      action,
      icon,
      color,
    ) = switch (decision.status) {
      VisitStatus.approved => (
        'Visit approved',
        'Decision recorded for ${visit.employee.firstName}.',
        'Counts towards eligible field visits and sales value.',
        'Approved',
        Icons.check_circle_outline,
        green,
      ),
      VisitStatus.correction => (
        'Sent back to ${visit.employee.firstName}',
        'The visit can return after resubmission.',
        'Does not count towards targets until approved.',
        'Correction requested',
        Icons.check_circle_outline,
        salmon,
      ),
      VisitStatus.rejected => (
        'Visit rejected',
        'Decision recorded for ${visit.employee.firstName}.',
        'Does not count towards targets.',
        'Rejected',
        Icons.cancel_outlined,
        muted,
      ),
      VisitStatus.escalated => (
        'Sent to Admin',
        'Escalation recorded for Admin review.',
        'On hold. Does not count towards targets.',
        'Escalated to Admin',
        Icons.check_circle_outline,
        lightBlue,
      ),
      _ => throw StateError('An outcome screen requires a recorded decision.'),
    };
    final time = MaterialLocalizations.of(context)
        .formatTimeOfDay(TimeOfDay.fromDateTime(decision.time));
    return Scaffold(
      appBar: pageBar('Visit #${visit.id}'),
      body: PageList(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 15),
            child: Column(
              children: [
                Icon(icon, color: color, size: 44),
                const SizedBox(height: 8),
                title(heading, size: 20),
                const SizedBox(height: 4),
                Caption(helper),
              ],
            ),
          ),
          _VisitHeader(visit: visit, subtitle: effect),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                title('Audit history'),
                const SizedBox(height: 12),
                _AuditItem(
                  action,
                  'Priya Sharma (TL-2041) · $time',
                  color: color,
                  stages: [
                    StatusPill.visit(VisitStatus.pending),
                    const Caption('→'),
                    StatusPill.visit(decision.status),
                  ],
                  note: decision.reason == null
                      ? null
                      : '${decision.reason}: ${decision.notes}',
                ),
                _AuditItem(
                  'Submitted for approval',
                  '${visit.employee.name} (${visit.employee.id}) · ${visit.submitted}',
                  color: yellow,
                  stages: [
                    const StatusPill('Draft', muted, line),
                    const Caption('→'),
                    StatusPill.visit(VisitStatus.pending),
                  ],
                ),
                _AuditItem(
                  'Visit created',
                  '${visit.employee.name} (${visit.employee.id}) · ${visit.start}',
                  color: muted,
                  stages: const [StatusPill('Draft', muted, line)],
                ),
              ],
            ),
          ),
          const Note(
            'Audit entries are read-only during this prototype session.',
          ),
        ],
      ),
      bottomNavigationBar: ActionBar(
        child: primary(
          'Back to reviews',
          () => Navigator.of(context).pop(true),
        ),
      ),
    );
  }
}

class _AuditItem extends StatelessWidget {
  const _AuditItem(
    this.label,
    this.actor, {
    required this.color,
    required this.stages,
    this.note,
  });
  final String label, actor;
  final Color color;
  final List<Widget> stages;
  final String? note;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 11),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Icon(Icons.circle, color: color, size: 9),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              title(label, size: 13),
              Caption(actor),
              const SizedBox(height: 5),
              Wrap(
                spacing: 5,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: stages,
              ),
              if (note != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Caption(note!, color: textMain),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}
