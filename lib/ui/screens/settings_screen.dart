import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/presets.dart';
import '../../core/store.dart';
import '../../services/android_bridge.dart';

class SettingsScreen extends StatefulWidget {
  final ExpenseStore store;

  const SettingsScreen({super.key, required this.store});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _notifAccess = false;

  @override
  void initState() {
    super.initState();
    _refreshStatus();
  }

  Future<void> _refreshStatus() async {
    final granted = await AndroidBridge.isNotificationAccessGranted();
    if (mounted) setState(() => _notifAccess = granted);
  }

  Future<void> _editBudget() async {
    final ctrl = TextEditingController(
      text: (widget.store.monthlyBudgetPaise ~/ 100).toString(),
    );
    final res = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Monthly Budget (₹)'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: const InputDecoration(prefixText: '₹ '),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, int.tryParse(ctrl.text.trim())),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (res != null && res > 0) {
      await widget.store.setMonthlyBudgetPaise(res * 100);
    }
  }

  Future<void> _exportCsv() async {
    final csv = widget.store.exportCsv();
    await Clipboard.setData(ClipboardData(text: csv));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Copied ${widget.store.transactions.length} transactions as CSV to clipboard!',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Text(
          'Privacy & Controls',
          style: Theme.of(context)
              .textTheme
              .headlineSmall
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),

        // Guided Notification Access card
        Card(
          color: _notifAccess ? cs.secondaryContainer : cs.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(_notifAccess
                        ? Icons.verified_user_rounded
                        : Icons.notifications_active_rounded),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _notifAccess
                            ? 'GPay / UPI Auto-Capture Active'
                            : 'Enable GPay / UPI Notification Access',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  '100% on-device parsing. Zero SMS permission, zero cloud uploads, and you choose exactly which apps can be read.',
                ),
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: () async {
                    await AndroidBridge.openNotificationAccessSettings();
                    await _refreshStatus();
                  },
                  child: Text(_notifAccess
                      ? 'Manage Android Access'
                      : 'Open Android Settings'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // General settings
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.savings_rounded),
                title: const Text('Monthly Budget Target'),
                subtitle: Text(formatInr(widget.store.monthlyBudgetPaise)),
                trailing: const Icon(Icons.edit_rounded),
                onTap: _editBudget,
              ),
              const Divider(height: 1),
              SwitchListTile(
                secondary: const Icon(Icons.visibility_off_rounded),
                title: const Text('Privacy Mode (Hide Balances)'),
                value: widget.store.hideBalances,
                onChanged: (_) => widget.store.toggleHideBalances(),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.download_rounded),
                title: const Text('Export CSV to Clipboard'),
                subtitle: const Text('Backup or open in Excel / Google Sheets'),
                onTap: _exportCsv,
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.restart_alt_rounded),
                title: const Text('Reset Demo Data'),
                subtitle: const Text('Reload sample UPI & Cash transactions'),
                onTap: () async {
                  await widget.store.resetDemoData();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Demo data restored.')),
                    );
                  }
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Allowed UPI/bank apps
        Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                child: Text(
                  'Monitored Payment Apps',
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              for (final app in AppPresets.defaultUpiApps)
                CheckboxListTile(
                  dense: true,
                  title: Text(app['label']!),
                  subtitle: Text(app['pkg']!, style: const TextStyle(fontSize: 11)),
                  value: widget.store.allowedPackages.contains(app['pkg']),
                  onChanged: (v) async {
                    await widget.store.togglePackage(app['pkg']!, v ?? false);
                    await AndroidBridge.updateAllowedPackages(
                      widget.store.allowedPackages.toList(),
                    );
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }
}
