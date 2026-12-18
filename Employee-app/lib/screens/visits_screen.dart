
import 'package:material_ui/material_ui.dart';

import '../models/visit.dart';
import '../services/visit_store.dart';
import '../theme/app_theme.dart';
import '../widgets/pills.dart';
import '../widgets/status_chip.dart';
import 'new_visit_screen.dart';
import 'visit_detail_screen.dart';

class VisitsScreen extends StatefulWidget {
  const VisitsScreen({super.key});

  @override
  State<VisitsScreen> createState() => _VisitsScreenState();
}

class _VisitsScreenState extends State<VisitsScreen> {
  VisitStatus? _filter;

  static const _filters = <VisitStatus?>[
    null,
    VisitStatus.pending,
    VisitStatus.approved,
    VisitStatus.correction,
  ];

  @override
  void initState() {
    super.initState();
    VisitStore.instance.loadVisits();
  }

  void _openVisit(Visit visit) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => VisitDetailScreen(visitId: visit.id),
      ),
    );
  }

  void _newVisit() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const NewVisitScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = VisitStore.instance;

    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        return ValueListenableBuilder<List<Visit>>(
          valueListenable: store.visits,
          builder: (context, allVisits, _) {
            return _buildPage(allVisits, store);
          },
        );
      },
    );
  }

  Widget _buildPage(List<Visit> allVisits, VisitStore store) {
    final visits = _filter == null
        ? allVisits
        : allVisits.where((visit) => visit.status == _filter).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Field visits',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(52),
          child: _FilterBar(
            filters: _filters,
            selected: _filter,
            onSelected: (filter) {
              setState(() => _filter = filter);
            },
          ),
        ),
      ),
      body: _buildBody(visits, store),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _newVisit,
        backgroundColor: AppColors.accent,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text(
          'New visit',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  Widget _buildBody(List<Visit> visits, VisitStore store) {
    if (store.isLoading && visits.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (store.error != null && visits.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.cloud_off,
                size: 42,
                color: AppColors.textSecondary,
              ),
              const SizedBox(height: 12),
              const Text(
                'Unable to load visits',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                store.error!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () {
                  store.loadVisits(forceRefresh: true);
                },
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (visits.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => store.loadVisits(forceRefresh: true),
        child: ListView(
          children: const [
            SizedBox(height: 180),
            Center(
              child: Text(
                'No visits here',
                style: TextStyle(
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => store.loadVisits(forceRefresh: true),
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        itemCount: visits.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return const _SectionHeader('YOUR VISITS');
          }

          final visit = visits[index - 1];

          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _VisitCard(
              visit: visit,
              onTap: () => _openVisit(visit),
            ),
          );
        },
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.filters,
    required this.selected,
    required this.onSelected,
  });

  final List<VisitStatus?> filters;
  final VisitStatus? selected;
  final ValueChanged<VisitStatus?> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Row(
        children: [
          for (final filter in filters)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterPill(
                label: filter?.label ?? 'All',
                selected: filter == selected,
                onTap: () => onSelected(filter),
              ),
            ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(
        bottom: 8,
        top: 4,
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: AppColors.textSecondary,
          fontSize: 12,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

class _VisitCard extends StatelessWidget {
  const _VisitCard({
    required this.visit,
    required this.onTap,
  });

  final Visit visit;
  final VoidCallback onTap;

  String get _detail {
    if (visit.status == VisitStatus.rejected &&
        visit.teamLeadComment != null &&
        visit.teamLeadComment!.isNotEmpty) {
      return visit.teamLeadComment!;
    }

    if (visit.notes.isNotEmpty) {
      return visit.notes;
    }

    return visit.purpose;
  }

  @override
  Widget build(BuildContext context) {
    final parts = [
      visit.timeLabel,
      visit.outletType,
      if (visit.purpose.isNotEmpty) visit.purpose,
      if (_detail.isNotEmpty && _detail != visit.purpose) _detail,
    ];

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      visit.title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  StatusChip.forVisit(visit.status),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                parts.join(' · '),
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
