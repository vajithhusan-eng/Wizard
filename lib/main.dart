import 'dart:collection';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() => runApp(const SpamAlertApp());

class SpamAlertApp extends StatelessWidget {
  const SpamAlertApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Spam Alert',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFD7263D)),
        scaffoldBackgroundColor: const Color(0xFFF7F8FC),
        useMaterial3: true,
        cardTheme: CardThemeData(
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      home: const SpamMobileShell(),
    );
  }
}

enum AppTab { home, alerts, report, helpline, settings }

enum AlertChannel { all, call, sms, email }

enum RiskLevel { low, medium, high }

enum AlertSort { newest, highestRisk, source }

extension AlertChannelX on AlertChannel {
  String get label => switch (this) {
    AlertChannel.all => 'All',
    AlertChannel.call => 'Calls',
    AlertChannel.sms => 'SMS',
    AlertChannel.email => 'Email',
  };

  IconData get icon => switch (this) {
    AlertChannel.all => Icons.shield,
    AlertChannel.call => Icons.call,
    AlertChannel.sms => Icons.sms,
    AlertChannel.email => Icons.email,
  };
}

extension RiskLevelX on RiskLevel {
  String get label => switch (this) {
    RiskLevel.low => 'Low',
    RiskLevel.medium => 'Medium',
    RiskLevel.high => 'High',
  };

  int get score => switch (this) {
    RiskLevel.low => 1,
    RiskLevel.medium => 2,
    RiskLevel.high => 3,
  };
}

class SpamAlertItem {
  const SpamAlertItem({
    required this.id,
    required this.source,
    required this.preview,
    required this.channel,
    required this.risk,
    required this.detectedAt,
    required this.blocked,
    required this.reported,
    required this.trusted,
  });

  final String id;
  final String source;
  final String preview;
  final AlertChannel channel;
  final RiskLevel risk;
  final DateTime detectedAt;
  final bool blocked;
  final bool reported;
  final bool trusted;

  SpamAlertItem copyWith({bool? blocked, bool? reported, bool? trusted}) {
    return SpamAlertItem(
      id: id,
      source: source,
      preview: preview,
      channel: channel,
      risk: risk,
      detectedAt: detectedAt,
      blocked: blocked ?? this.blocked,
      reported: reported ?? this.reported,
      trusted: trusted ?? this.trusted,
    );
  }
}

class ReportRecord {
  const ReportRecord({
    required this.category,
    required this.summary,
    required this.createdAt,
  });
  final String category;
  final String summary;
  final DateTime createdAt;
}

class SpamAlertStore {
  SpamAlertStore(this._items);
  final List<SpamAlertItem> _items;

  UnmodifiableListView<SpamAlertItem> get items => UnmodifiableListView(_items);

  List<SpamAlertItem> query({
    required AlertChannel channel,
    required String search,
    required bool highRiskOnly,
    required AlertSort sort,
  }) {
    Iterable<SpamAlertItem> out = _items;
    if (channel != AlertChannel.all)
      out = out.where((i) => i.channel == channel);
    if (highRiskOnly) out = out.where((i) => i.risk == RiskLevel.high);

    final q = search.trim().toLowerCase();
    if (q.isNotEmpty) {
      out = out.where(
        (i) =>
            i.source.toLowerCase().contains(q) ||
            i.preview.toLowerCase().contains(q),
      );
    }

    final list = out.toList();
    if (sort == AlertSort.newest)
      list.sort((a, b) => b.detectedAt.compareTo(a.detectedAt));
    if (sort == AlertSort.highestRisk) {
      list.sort((a, b) {
        final risk = b.risk.score.compareTo(a.risk.score);
        return risk != 0 ? risk : b.detectedAt.compareTo(a.detectedAt);
      });
    }
    if (sort == AlertSort.source)
      list.sort((a, b) => a.source.compareTo(b.source));
    return list;
  }

  void toggleBlock(String id) =>
      _replace(id, (i) => i.copyWith(blocked: !i.blocked));
  void toggleTrusted(String id) =>
      _replace(id, (i) => i.copyWith(trusted: !i.trusted));
  void markReported(String id) =>
      _replace(id, (i) => i.copyWith(reported: true));

  void blockHighRisk() {
    for (var i = 0; i < _items.length; i++) {
      if (_items[i].risk == RiskLevel.high)
        _items[i] = _items[i].copyWith(blocked: true);
    }
  }

  void unblockAll() {
    for (var i = 0; i < _items.length; i++) {
      _items[i] = _items[i].copyWith(blocked: false);
    }
  }

  void _replace(String id, SpamAlertItem Function(SpamAlertItem) f) {
    final i = _items.indexWhere((e) => e.id == id);
    if (i >= 0) _items[i] = f(_items[i]);
  }

  static List<SpamAlertItem> seed() {
    final now = DateTime.now();
    return [
      SpamAlertItem(
        id: 'a1',
        source: '+1 404 555 0199',
        preview: 'Prize scam call asking for bank verification.',
        channel: AlertChannel.call,
        risk: RiskLevel.high,
        detectedAt: now.subtract(const Duration(minutes: 3)),
        blocked: true,
        reported: false,
        trusted: false,
      ),
      SpamAlertItem(
        id: 'a2',
        source: 'Unknown SMS Sender',
        preview: 'Urgent link to claim shipment refund.',
        channel: AlertChannel.sms,
        risk: RiskLevel.medium,
        detectedAt: now.subtract(const Duration(minutes: 18)),
        blocked: false,
        reported: false,
        trusted: false,
      ),
      SpamAlertItem(
        id: 'a3',
        source: 'promo@fakebank-alert.com',
        preview: 'Account suspended warning with suspicious URL.',
        channel: AlertChannel.email,
        risk: RiskLevel.high,
        detectedAt: now.subtract(const Duration(minutes: 38)),
        blocked: true,
        reported: true,
        trusted: false,
      ),
      SpamAlertItem(
        id: 'a4',
        source: '+1 929 555 0121',
        preview: 'Telemarketing follow-up with no fraud signals.',
        channel: AlertChannel.call,
        risk: RiskLevel.low,
        detectedAt: now.subtract(const Duration(hours: 1)),
        blocked: false,
        reported: false,
        trusted: true,
      ),
      SpamAlertItem(
        id: 'a5',
        source: 'billing-security@secure-pay-now.net',
        preview: 'Payment failure notice requesting OTP.',
        channel: AlertChannel.email,
        risk: RiskLevel.high,
        detectedAt: now.subtract(const Duration(hours: 2)),
        blocked: false,
        reported: false,
        trusted: false,
      ),
    ];
  }
}

class SpamMobileShell extends StatefulWidget {
  const SpamMobileShell({super.key});

  @override
  State<SpamMobileShell> createState() => _SpamMobileShellState();
}

class _SpamMobileShellState extends State<SpamMobileShell> {
  final _store = SpamAlertStore(SpamAlertStore.seed());
  final _searchC = TextEditingController();
  final _reportC = TextEditingController();

  AppTab _tab = AppTab.home;
  AlertChannel _channel = AlertChannel.all;
  AlertSort _sort = AlertSort.newest;
  bool _highRiskOnly = false;
  bool _smartShield = true;
  bool _realtimeAlerts = true;
  bool _autoBlock = false;
  String _reportCategory = 'Spam Call';
  String? _reportTarget;
  final List<ReportRecord> _reports = [];

  @override
  void dispose() {
    _searchC.dispose();
    _reportC.dispose();
    super.dispose();
  }

  List<SpamAlertItem> get _filtered => _store.query(
    channel: _channel,
    search: _searchC.text,
    highRiskOnly: _highRiskOnly,
    sort: _sort,
  );

  @override
  Widget build(BuildContext context) {
    final alerts = _filtered;
    final blocked = alerts.where((a) => a.blocked).length;
    final high = alerts.where((a) => a.risk == RiskLevel.high).length;
    final reported = alerts.where((a) => a.reported).length;

    return Scaffold(
      appBar: AppBar(title: Text(_titleForTab(_tab))),
      body: SafeArea(
        child: IndexedStack(
          index: _tab.index,
          children: [
            _HomeTab(
              total: alerts.length,
              blocked: blocked,
              high: high,
              reported: reported,
              topAlerts: alerts.take(3).toList(),
              onBlockHighRisk: _onBlockHighRisk,
              onUnblockAll: _onUnblockAll,
              onOpenAlerts: () => setState(() => _tab = AppTab.alerts),
              onOpenReport: () => setState(() => _tab = AppTab.report),
              onOpenHelpline: () => setState(() => _tab = AppTab.helpline),
              onToggleBlock: _onToggleBlock,
              onToggleTrusted: _onToggleTrusted,
              onReport: _prefillReport,
            ),
            _AlertsTab(
              searchController: _searchC,
              selectedChannel: _channel,
              selectedSort: _sort,
              highRiskOnly: _highRiskOnly,
              alerts: alerts,
              onSearch: (_) => setState(() {}),
              onChannel: (v) => setState(() => _channel = v),
              onSort: (v) => setState(() => _sort = v),
              onHighRiskOnly: (v) => setState(() => _highRiskOnly = v),
              onToggleBlock: _onToggleBlock,
              onToggleTrusted: _onToggleTrusted,
              onReport: _prefillReport,
            ),
            _ReportTab(
              category: _reportCategory,
              target: _reportTarget,
              reportController: _reportC,
              history: _reports,
              alerts: _store.items,
              onCategory: (v) => setState(() => _reportCategory = v),
              onTarget: (v) => setState(() => _reportTarget = v),
              onSubmit: _submitReport,
              onClear: () {
                _reportC.clear();
                _toast('Report form cleared');
              },
            ),
            _HelplineTab(
              onCopy: _copyNumber,
              onOpenReport: () => setState(() => _tab = AppTab.report),
            ),
            _SettingsTab(
              smartShield: _smartShield,
              realtimeAlerts: _realtimeAlerts,
              autoBlock: _autoBlock,
              onSmartShield: (v) => setState(() => _smartShield = v),
              onRealtimeAlerts: (v) => setState(() => _realtimeAlerts = v),
              onAutoBlock: (v) => setState(() => _autoBlock = v),
              onResetFilters: _resetFilters,
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab.index,
        onDestinationSelected: (i) => setState(() => _tab = AppTab.values[i]),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Home'),
          NavigationDestination(
            icon: Icon(Icons.warning_amber),
            label: 'Alerts',
          ),
          NavigationDestination(
            icon: Icon(Icons.description_outlined),
            label: 'Report',
          ),
          NavigationDestination(
            icon: Icon(Icons.support_agent),
            label: 'Helpline',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            label: 'Settings',
          ),
        ],
      ),
    );
  }

  String _titleForTab(AppTab t) => switch (t) {
    AppTab.home => 'Spam Alert',
    AppTab.alerts => 'Alert Center',
    AppTab.report => 'Report Hub',
    AppTab.helpline => 'Helpline',
    AppTab.settings => 'Settings',
  };

  void _onToggleBlock(SpamAlertItem item) {
    setState(() => _store.toggleBlock(item.id));
    _toast(item.blocked ? 'Sender unblocked' : 'Sender blocked');
  }

  void _onToggleTrusted(SpamAlertItem item) {
    setState(() => _store.toggleTrusted(item.id));
    _toast(item.trusted ? 'Trusted source removed' : 'Marked as trusted');
  }

  void _onBlockHighRisk() {
    setState(() => _store.blockHighRisk());
    _toast('All high-risk senders blocked');
  }

  void _onUnblockAll() {
    setState(() => _store.unblockAll());
    _toast('All senders unblocked');
  }

  void _prefillReport(SpamAlertItem item) {
    setState(() {
      _store.markReported(item.id);
      _reportTarget = item.id;
      _reportCategory = item.channel.label;
      _reportC.text =
          'Source: ${item.source}\nRisk: ${item.risk.label}\nNotes: ${item.preview}\n';
      _tab = AppTab.report;
    });
    _toast('Report form prefilled');
  }

  void _submitReport() {
    final details = _reportC.text.trim();
    if (details.isEmpty) {
      _toast('Please enter report details');
      return;
    }
    if (_reportTarget != null) _store.markReported(_reportTarget!);

    setState(() {
      _reports.insert(
        0,
        ReportRecord(
          category: _reportCategory,
          summary: details.split('\n').first,
          createdAt: DateTime.now(),
        ),
      );
      _reportC.clear();
    });
    _toast('Report submitted');
  }

  Future<void> _copyNumber(String label, String number) async {
    await Clipboard.setData(ClipboardData(text: number));
    _toast('$label copied: $number');
  }

  void _resetFilters() {
    setState(() {
      _channel = AlertChannel.all;
      _sort = AlertSort.newest;
      _highRiskOnly = false;
      _searchC.clear();
    });
    _toast('Filters reset');
  }

  void _toast(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

class _HomeTab extends StatelessWidget {
  const _HomeTab({
    required this.total,
    required this.blocked,
    required this.high,
    required this.reported,
    required this.topAlerts,
    required this.onBlockHighRisk,
    required this.onUnblockAll,
    required this.onOpenAlerts,
    required this.onOpenReport,
    required this.onOpenHelpline,
    required this.onToggleBlock,
    required this.onToggleTrusted,
    required this.onReport,
  });

  final int total;
  final int blocked;
  final int high;
  final int reported;
  final List<SpamAlertItem> topAlerts;
  final VoidCallback onBlockHighRisk;
  final VoidCallback onUnblockAll;
  final VoidCallback onOpenAlerts;
  final VoidCallback onOpenReport;
  final VoidCallback onOpenHelpline;
  final ValueChanged<SpamAlertItem> onToggleBlock;
  final ValueChanged<SpamAlertItem> onToggleTrusted;
  final ValueChanged<SpamAlertItem> onReport;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _SectionCard(
          title: 'Threat Overview',
          subtitle: 'Dashboard template blocks for a production-style app.',
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(child: _StatCard('Detected', '$total')),
                  const SizedBox(width: 8),
                  Expanded(child: _StatCard('Blocked', '$blocked')),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: _StatCard('High Risk', '$high')),
                  const SizedBox(width: 8),
                  Expanded(child: _StatCard('Reported', '$reported')),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _SectionCard(
          title: 'Quick Actions',
          subtitle: 'Useful buttons for fast response.',
          child: Column(
            children: [
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: onBlockHighRisk,
                  icon: const Icon(Icons.gpp_bad),
                  label: const Text('Block All High-Risk'),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: onUnblockAll,
                  icon: const Icon(Icons.lock_open),
                  label: const Text('Unblock All'),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onOpenAlerts,
                      icon: const Icon(Icons.warning_amber),
                      label: const Text('Alert Center'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onOpenReport,
                      icon: const Icon(Icons.description_outlined),
                      label: const Text('Report Hub'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: onOpenHelpline,
                  icon: const Icon(Icons.support_agent),
                  label: const Text('Open Helpline'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _SectionCard(
          title: 'Priority Alerts',
          subtitle: 'Top alerts with direct action buttons.',
          child: _AlertList(
            alerts: topAlerts,
            onToggleBlock: onToggleBlock,
            onToggleTrusted: onToggleTrusted,
            onReport: onReport,
          ),
        ),
      ],
    );
  }
}

class _AlertsTab extends StatelessWidget {
  const _AlertsTab({
    required this.searchController,
    required this.selectedChannel,
    required this.selectedSort,
    required this.highRiskOnly,
    required this.alerts,
    required this.onSearch,
    required this.onChannel,
    required this.onSort,
    required this.onHighRiskOnly,
    required this.onToggleBlock,
    required this.onToggleTrusted,
    required this.onReport,
  });

  final TextEditingController searchController;
  final AlertChannel selectedChannel;
  final AlertSort selectedSort;
  final bool highRiskOnly;
  final List<SpamAlertItem> alerts;
  final ValueChanged<String> onSearch;
  final ValueChanged<AlertChannel> onChannel;
  final ValueChanged<AlertSort> onSort;
  final ValueChanged<bool> onHighRiskOnly;
  final ValueChanged<SpamAlertItem> onToggleBlock;
  final ValueChanged<SpamAlertItem> onToggleTrusted;
  final ValueChanged<SpamAlertItem> onReport;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _SectionCard(
          title: 'Search and Filters',
          subtitle: 'Upgrade template with sorting and risk filters.',
          child: Column(
            children: [
              TextField(
                controller: searchController,
                onChanged: onSearch,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Search source or preview',
                ),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final c in AlertChannel.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          label: Text(c.label),
                          selected: selectedChannel == c,
                          onSelected: (_) => onChannel(c),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<AlertSort>(
                      initialValue: selectedSort,
                      decoration: const InputDecoration(labelText: 'Sort by'),
                      items: const [
                        DropdownMenuItem(
                          value: AlertSort.newest,
                          child: Text('Newest first'),
                        ),
                        DropdownMenuItem(
                          value: AlertSort.highestRisk,
                          child: Text('Highest risk'),
                        ),
                        DropdownMenuItem(
                          value: AlertSort.source,
                          child: Text('Source name'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) onSort(v);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SwitchListTile(
                      value: highRiskOnly,
                      title: const Text('High Risk Only'),
                      contentPadding: EdgeInsets.zero,
                      onChanged: onHighRiskOnly,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _SectionCard(
          title: 'Alert Templates',
          subtitle: '${alerts.length} results',
          child: _AlertList(
            alerts: alerts,
            onToggleBlock: onToggleBlock,
            onToggleTrusted: onToggleTrusted,
            onReport: onReport,
          ),
        ),
      ],
    );
  }
}

class _ReportTab extends StatelessWidget {
  const _ReportTab({
    required this.category,
    required this.target,
    required this.reportController,
    required this.history,
    required this.alerts,
    required this.onCategory,
    required this.onTarget,
    required this.onSubmit,
    required this.onClear,
  });

  final String category;
  final String? target;
  final TextEditingController reportController;
  final List<ReportRecord> history;
  final List<SpamAlertItem> alerts;
  final ValueChanged<String> onCategory;
  final ValueChanged<String?> onTarget;
  final VoidCallback onSubmit;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _SectionCard(
          title: 'Create Report',
          subtitle: 'Report template with target alert and category.',
          child: Column(
            children: [
              DropdownButtonFormField<String?>(
                initialValue: target,
                decoration: const InputDecoration(
                  labelText: 'Related Alert (optional)',
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('None'),
                  ),
                  ...alerts.map(
                    (a) => DropdownMenuItem<String?>(
                      value: a.id,
                      child: Text(a.source),
                    ),
                  ),
                ],
                onChanged: onTarget,
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: category,
                decoration: const InputDecoration(labelText: 'Category'),
                items: const [
                  DropdownMenuItem(
                    value: 'Spam Call',
                    child: Text('Spam Call'),
                  ),
                  DropdownMenuItem(
                    value: 'Text Message',
                    child: Text('Text Message'),
                  ),
                  DropdownMenuItem(
                    value: 'Email Scam',
                    child: Text('Email Scam'),
                  ),
                  DropdownMenuItem(
                    value: 'Impersonation',
                    child: Text('Impersonation'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) onCategory(v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: reportController,
                minLines: 4,
                maxLines: 7,
                decoration: const InputDecoration(
                  hintText: 'Write report details and evidence notes',
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: onSubmit,
                  icon: const Icon(Icons.send),
                  label: const Text('Submit Report'),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: onClear,
                  icon: const Icon(Icons.clear),
                  label: const Text('Clear Form'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _SectionCard(
          title: 'Recent Reports',
          subtitle: 'Last ${history.length} submissions',
          child: history.isEmpty
              ? const Text('No reports submitted yet.')
              : Column(
                  children: [
                    for (final r in history.take(6))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          '${r.category}: ${r.summary} (${_timeAgo(r.createdAt)})',
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _HelplineTab extends StatelessWidget {
  const _HelplineTab({required this.onCopy, required this.onOpenReport});

  final Future<void> Function(String label, String number) onCopy;
  final VoidCallback onOpenReport;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _SectionCard(
          title: 'Emergency Contact Templates',
          subtitle: 'Copy and use important numbers quickly.',
          child: Column(
            children: [
              _HelplineCard(
                title: 'Emergency',
                number: '911',
                subtitle: 'Use for immediate safety threats.',
                onCopy: onCopy,
              ),
              const SizedBox(height: 10),
              _HelplineCard(
                title: 'FTC Fraud Line',
                number: '1-877-382-4357',
                subtitle: 'Report scam calls, texts, and online fraud.',
                onCopy: onCopy,
              ),
              const SizedBox(height: 10),
              _HelplineCard(
                title: 'Cybercrime Support',
                number: '1-800-555-1212',
                subtitle:
                    'Template support line for identity and phishing issues.',
                onCopy: onCopy,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: onOpenReport,
            icon: const Icon(Icons.description_outlined),
            label: const Text('Create Incident Report'),
          ),
        ),
      ],
    );
  }
}

class _SettingsTab extends StatelessWidget {
  const _SettingsTab({
    required this.smartShield,
    required this.realtimeAlerts,
    required this.autoBlock,
    required this.onSmartShield,
    required this.onRealtimeAlerts,
    required this.onAutoBlock,
    required this.onResetFilters,
  });

  final bool smartShield;
  final bool realtimeAlerts;
  final bool autoBlock;
  final ValueChanged<bool> onSmartShield;
  final ValueChanged<bool> onRealtimeAlerts;
  final ValueChanged<bool> onAutoBlock;
  final VoidCallback onResetFilters;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _SectionCard(
          title: 'Protection Settings',
          subtitle: 'Upgrade template with configurable features.',
          child: Column(
            children: [
              SwitchListTile(
                value: smartShield,
                onChanged: onSmartShield,
                title: const Text('Smart Shield'),
                subtitle: const Text(
                  'Analyze suspicious patterns in real time.',
                ),
                contentPadding: EdgeInsets.zero,
              ),
              SwitchListTile(
                value: realtimeAlerts,
                onChanged: onRealtimeAlerts,
                title: const Text('Realtime Alerts'),
                subtitle: const Text(
                  'Notify immediately when risk is detected.',
                ),
                contentPadding: EdgeInsets.zero,
              ),
              SwitchListTile(
                value: autoBlock,
                onChanged: onAutoBlock,
                title: const Text('Auto-block High Risk'),
                subtitle: const Text('Automatically block high-risk sources.'),
                contentPadding: EdgeInsets.zero,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: onResetFilters,
            icon: const Icon(Icons.refresh),
            label: const Text('Reset Alert Filters'),
          ),
        ),
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Theme.of(context).colorScheme.surfaceContainerLowest,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(height: 4),
            Text(value, style: Theme.of(context).textTheme.headlineSmall),
          ],
        ),
      ),
    );
  }
}

class _AlertList extends StatelessWidget {
  const _AlertList({
    required this.alerts,
    required this.onToggleBlock,
    required this.onToggleTrusted,
    required this.onReport,
  });

  final List<SpamAlertItem> alerts;
  final ValueChanged<SpamAlertItem> onToggleBlock;
  final ValueChanged<SpamAlertItem> onToggleTrusted;
  final ValueChanged<SpamAlertItem> onReport;

  @override
  Widget build(BuildContext context) {
    if (alerts.isEmpty)
      return const Text('No alerts found for current filters.');

    return Column(
      children: [
        for (int i = 0; i < alerts.length; i++) ...[
          _AlertTile(
            item: alerts[i],
            onToggleBlock: () => onToggleBlock(alerts[i]),
            onToggleTrusted: () => onToggleTrusted(alerts[i]),
            onReport: () => onReport(alerts[i]),
          ),
          if (i != alerts.length - 1) const Divider(height: 1),
        ],
      ],
    );
  }
}

class _AlertTile extends StatelessWidget {
  const _AlertTile({
    required this.item,
    required this.onToggleBlock,
    required this.onToggleTrusted,
    required this.onReport,
  });

  final SpamAlertItem item;
  final VoidCallback onToggleBlock;
  final VoidCallback onToggleTrusted;
  final VoidCallback onReport;

  @override
  Widget build(BuildContext context) {
    final badgeColor = item.risk == RiskLevel.high
        ? const Color(0xFFFFDADD)
        : item.risk == RiskLevel.medium
        ? const Color(0xFFFFEAC6)
        : const Color(0xFFDFF4E7);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: const Color(0xFFFFECEE),
                child: Icon(item.channel.icon, color: const Color(0xFFD7263D)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.source,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${item.channel.label} - ${_timeAgo(item.detectedAt)}',
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.preview,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Chip(label: Text(item.risk.label), backgroundColor: badgeColor),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onToggleBlock,
                  icon: Icon(item.blocked ? Icons.lock_open : Icons.block),
                  label: Text(item.blocked ? 'Unblock' : 'Block'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onToggleTrusted,
                  icon: Icon(
                    item.trusted ? Icons.verified_user : Icons.shield_outlined,
                  ),
                  label: Text(item.trusted ? 'Untrust' : 'Trust'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: onReport,
                  icon: const Icon(Icons.flag),
                  label: Text(item.reported ? 'Reported' : 'Report'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HelplineCard extends StatelessWidget {
  const _HelplineCard({
    required this.title,
    required this.number,
    required this.subtitle,
    required this.onCopy,
  });

  final String title;
  final String number;
  final String subtitle;
  final Future<void> Function(String label, String number) onCopy;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Theme.of(context).colorScheme.surfaceContainerLowest,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 2),
            Text(number, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 6),
            Text(subtitle),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => onCopy(title, number),
                icon: const Icon(Icons.copy),
                label: const Text('Copy Number'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _timeAgo(DateTime time) {
  final diff = DateTime.now().difference(time);
  if (diff.inMinutes < 1) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
  if (diff.inHours < 24) return '${diff.inHours} hr ago';
  return '${diff.inDays} day ago';
}
