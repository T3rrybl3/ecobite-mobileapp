import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../widgets/app_card.dart';
import '../../widgets/badge_pill.dart';
import '../../widgets/section_header.dart';
import '../../widgets/confirm_dialog.dart';

import '../../services_fs/vendor_service_fs.dart';
import '../../repos/firestore/firestore_stall_repo.dart';
import '../../utils/time_utils.dart';

class VendorSettingsTab extends StatefulWidget {
  const VendorSettingsTab({super.key});

  @override
  State<VendorSettingsTab> createState() => _VendorSettingsTabState();
}

class _VendorSettingsTabState extends State<VendorSettingsTab> {
  final _open = TextEditingController();
  final _close = TextEditingController();

  bool _isOpen = true;

  bool _halalRequested = false;
  bool _halalApproved = false;

  bool _loaded = false;
  bool _saving = false;

  @override
  void dispose() {
    _open.dispose();
    _close.dispose();
    super.dispose();
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _load() async {
    if (_loaded) return;

    final vendorService = context.read<VendorServiceFS>();
    final stallRepo = context.read<FirestoreStallRepo>();

    final stallId = await vendorService.currentStallId();
    if (stallId == null) return;

    final s = await stallRepo.getStall(stallId);
    if (s == null) return;

    _open.text = s.openTime;
    _close.text = s.closeTime;
    _isOpen = s.isOpen;

    _halalRequested = s.halalRequested;
    _halalApproved = s.halalApproved;

    if (!mounted) return;
    setState(() => _loaded = true);
  }

  Future<void> _save() async {
    final o = _open.text.trim();
    final c = _close.text.trim();

    if (!TimeUtils.isValidHHMM(o) || !TimeUtils.isValidHHMM(c)) {
      _snack('Time must be in HH:MM format');
      return;
    }

    final openM = TimeUtils.hhmmToMinutes(o);
    final closeM = TimeUtils.hhmmToMinutes(c);
    if (closeM <= openM) {
      _snack('Close time must be after open time');
      return;
    }

    setState(() => _saving = true);

    final vendorService = context.read<VendorServiceFS>();
    final stallId = await vendorService.currentStallId();
    if (stallId == null) {
      if (!mounted) return;
      setState(() => _saving = false);
      return;
    }

    await vendorService.updateOperatingHours(
      stallId: stallId,
      openTime: o,
      closeTime: c,
      isOpen: _isOpen,
    );

    if (!mounted) return;
    setState(() => _saving = false);
    _snack('Settings saved.');
  }

  Future<void> _requestHalal() async {
    final ok = await showConfirmDialog(
      context: context,
      title: 'Request halal certification',
      message:
          'This will notify the admin for approval.\n\nOnly request if your stall is halal certified.',
      confirmText: 'Request',
      icon: Icons.verified,
    );
    if (ok != true) return;

    final vendorService = context.read<VendorServiceFS>();
    await vendorService.requestHalalCertification();
    if (!mounted) return;

    _snack('Halal request submitted.');
    setState(() => _halalRequested = true);
  }

  @override
  Widget build(BuildContext context) {
    _load();

    final scheme = Theme.of(context).colorScheme;

    Widget halalCard() {
      if (_halalApproved) {
        return AppCard(
          child: Row(
            children: [
              BadgePill(
                text: 'Certified',
                icon: Icons.verified,
                bg: Colors.green.withValues(alpha: 0.14),
                fg: Colors.green.shade900,
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Halal certified',
                      style: TextStyle(fontWeight: FontWeight.w900),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Approved by admin',
                      style: TextStyle(color: Colors.black54),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      }

      if (_halalRequested) {
        return AppCard(
          child: Row(
            children: [
              BadgePill(
                text: 'Pending',
                icon: Icons.hourglass_top,
                bg: scheme.primary.withValues(alpha: 0.14),
                fg: scheme.primary,
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Halal request pending',
                      style: TextStyle(fontWeight: FontWeight.w900),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Waiting for admin approval',
                      style: TextStyle(color: Colors.black54),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      }

      return AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Halal certification',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
            ),
            const SizedBox(height: 6),
            const Text(
              'Request approval from admin to display the halal badge to customers.',
              style: TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _requestHalal,
                icon: const Icon(Icons.verified),
                label: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'Request halal certification',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        const SectionHeader(title: 'Operating hours'),
        AppCard(
          child: Column(
            children: [
              TextField(
                controller: _open,
                decoration: const InputDecoration(
                  labelText: 'Open time (HH:MM)',
                  hintText: 'e.g. 09:00',
                  prefixIcon: Icon(Icons.schedule),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _close,
                decoration: const InputDecoration(
                  labelText: 'Close time (HH:MM)',
                  hintText: 'e.g. 18:00',
                  prefixIcon: Icon(Icons.schedule),
                ),
              ),
              const SizedBox(height: 10),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Stall open',
                  style: TextStyle(fontWeight: FontWeight.w900),
                ),
                subtitle: const Text(
                  'Turn off to stop customers from ordering',
                  style: TextStyle(color: Colors.black54),
                ),
                value: _isOpen,
                onChanged: (v) => setState(() => _isOpen = v),
              ),
            ],
          ),
        ),
        const SectionHeader(title: 'Halal'),
        halalCard(),
        const SizedBox(height: 6),
        AppCard(
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _saving ? 'Saving...' : 'Save changes',
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
              ),
              ElevatedButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.save),
                label: const Text('Save'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}
