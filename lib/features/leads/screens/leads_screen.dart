import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme.dart';
import '../providers/lead_form_provider.dart';
import '../providers/lead_list_provider.dart';
import '../widgets/lead_card.dart';
import '../widgets/lead_filter_sheet.dart';
import 'add_lead_screen.dart';
import 'lead_detail_screen.dart';

class LeadsScreen extends StatefulWidget {
  const LeadsScreen({super.key});

  @override
  State<LeadsScreen> createState() => _LeadsScreenState();
}

class _LeadsScreenState extends State<LeadsScreen>
    with WidgetsBindingObserver {
  final _searchCtrl = TextEditingController();
  bool _searchOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _init());
  }

  Future<void> _init() async {
    final listProvider = context.read<LeadListProvider>();
    final formProvider = context.read<LeadFormProvider>();
    // Load lookups in background (for filter sheet + form pre-population)
    formProvider.loadLookups();
    await listProvider.loadLeads(refresh: true);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final listProvider = context.read<LeadListProvider>();
      final formProvider = context.read<LeadFormProvider>();
      // Refresh lookups + sync drafts on foreground
      formProvider.loadLookups();
      listProvider.syncDrafts();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openAdd(BuildContext context) {
    final formProvider = context.read<LeadFormProvider>();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MultiProvider(
          providers: [
            ChangeNotifierProvider.value(
                value: context.read<LeadFormProvider>()),
            ChangeNotifierProvider.value(
                value: context.read<LeadListProvider>()),
          ],
          child: AddLeadScreen(
            defaultBranchId: formProvider.branches.isNotEmpty
                ? formProvider.branches.first.id
                : null,
          ),
        ),
      ),
    );
  }

  void _openDetail(BuildContext context, lead) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MultiProvider(
          providers: [
            ChangeNotifierProvider.value(
                value: context.read<LeadFormProvider>()),
            ChangeNotifierProvider.value(
                value: context.read<LeadListProvider>()),
          ],
          child: LeadDetailScreen(lead: lead),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bodyBg,
      appBar: AppBar(
        title: _searchOpen
            ? TextField(
                controller: _searchCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Search leads…',
                  border: InputBorder.none,
                  filled: false,
                  contentPadding: EdgeInsets.zero,
                ),
                onChanged: (q) =>
                    context.read<LeadListProvider>().setSearch(q),
              )
            : const Text('Leads'),
        actions: [
          IconButton(
            icon: Icon(_searchOpen ? Icons.close : Icons.search_rounded),
            onPressed: () {
              setState(() => _searchOpen = !_searchOpen);
              if (!_searchOpen) {
                _searchCtrl.clear();
                context.read<LeadListProvider>().setSearch('');
              }
            },
          ),
          Consumer2<LeadListProvider, LeadFormProvider>(
            builder: (_, list, form, _) => IconButton(
              icon: Stack(
                clipBehavior: Clip.none,
                children: [
                  const Icon(Icons.filter_list_rounded),
                  if (list.hasActiveFilters)
                    Positioned(
                      right: -2,
                      top: -2,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: AppColors.accentGreen,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              ),
              onPressed: () => showLeadFilterSheet(
                context,
                current: list.filters,
                sources: form.sources,
                statuses: form.statuses,
                onApply: list.applyFilters,
              ),
            ),
          ),
        ],
      ),
      body: Consumer<LeadListProvider>(
        builder: (context, prov, _) {
          if (prov.isLoading && prov.leads.isEmpty) {
            return const Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation(AppColors.accentGreen),
              ),
            );
          }

          if (prov.error != null && prov.leads.isEmpty) {
            return _ErrorView(
              message: prov.error!,
              onRetry: () => prov.loadLeads(refresh: true),
            );
          }

          return RepaintBoundary(
            child: RefreshIndicator(
              color: AppColors.accentGreen,
              onRefresh: () => prov.loadLeads(refresh: true),
              child: CustomScrollView(
                slivers: [
                  // Offline / draft banner
                  if (prov.pendingDrafts > 0)
                    SliverToBoxAdapter(
                      child: _OfflineBanner(
                        count: prov.pendingDrafts,
                        onSync: prov.syncDrafts,
                      ),
                    ),

                  // Offline indicator
                  if (prov.isOffline)
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
                        child: Row(
                          children: [
                            Icon(Icons.cloud_off_rounded,
                                size: 14, color: AppColors.textMuted),
                            SizedBox(width: 6),
                            Text('Showing cached data',
                                style: TextStyle(
                                    fontSize: 12, color: AppColors.textMuted)),
                          ],
                        ),
                      ),
                    ),

                  if (prov.leads.isEmpty)
                    const SliverFillRemaining(
                      child: _EmptyState(),
                    )
                  else ...[
                    SliverPadding(
                      padding: const EdgeInsets.only(top: 8, bottom: 4),
                      sliver: SliverList.builder(
                        itemCount: prov.leads.length,
                        itemBuilder: (ctx, i) {
                          final lead = prov.leads[i];
                          return LeadCard(
                            lead: lead,
                            onTap: lead.isDraft
                                ? null
                                : () => _openDetail(context, lead),
                          );
                        },
                      ),
                    ),

                    // Load more
                    if (prov.hasMore)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: Center(
                            child: prov.isLoading
                                ? const SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation(
                                          AppColors.accentGreen),
                                    ),
                                  )
                                : TextButton(
                                    onPressed: () => prov.loadLeads(),
                                    child: const Text('Load more'),
                                  ),
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openAdd(context),
        backgroundColor: AppColors.accentGreen,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Lead',
            style: TextStyle(fontWeight: FontWeight.w600)),
      ),
    );
  }
}

// ── Banner shown when there are pending offline drafts ─────────────────────

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner({required this.count, required this.onSync});

  final int count;
  final VoidCallback onSync;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onSync,
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFFEF3C7),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFD97706).withAlpha(60)),
        ),
        child: Row(
          children: [
            const Icon(Icons.cloud_upload_rounded,
                size: 18, color: Color(0xFFD97706)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '$count offline ${count == 1 ? 'lead' : 'leads'} pending sync — tap to sync now',
                style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF92400E),
                    fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Empty state ────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return const Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.leaderboard_outlined, size: 56, color: AppColors.textMuted),
        SizedBox(height: 12),
        Text(
          'No leads yet',
          style: TextStyle(
              fontSize: 16,
              color: AppColors.textMuted,
              fontWeight: FontWeight.w500),
        ),
        SizedBox(height: 6),
        Text(
          'Tap + Add Lead to create one',
          style: TextStyle(fontSize: 13, color: AppColors.textFaint),
        ),
      ],
    );
  }
}

// ── Error view ─────────────────────────────────────────────────────────────

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded,
                size: 48, color: AppColors.textMuted),
            const SizedBox(height: 12),
            Text(message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}
