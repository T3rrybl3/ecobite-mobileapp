import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/stall.dart';
import '../../repos/firestore/firestore_stall_repo.dart';
import '../../utils/time_utils.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_scaffold.dart';
import '../../widgets/badge_pill.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/section_header.dart';
import '../../widgets/confirm_dialog.dart';

class AdminManageStallsScreen extends StatefulWidget {
  const AdminManageStallsScreen({super.key});

  @override
  State<AdminManageStallsScreen> createState() =>
      _AdminManageStallsScreenState();
}

class _AdminManageStallsScreenState extends State<AdminManageStallsScreen> {
  int _tick = 0;

  void _refresh() => setState(() => _tick++);

  void _snack(String msg) {
    if (!mounted) return;

    final overlay = Overlay.of(context);

    final overlayEntry = OverlayEntry(
      builder: (context) => Positioned(
        top: MediaQuery.of(context).padding.top + 40,
        left: 20,
        right: 20,
        child: Material(
          color: Colors.transparent,
          child: AnimatedSlide(
            offset: const Offset(0, -1),
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
            child: _buildSnackBar(msg),
          ),
        ),
      ),
    );

    overlay.insert(overlayEntry);

    // Animate in
    Future.delayed(const Duration(milliseconds: 10), () {
      overlayEntry.markNeedsBuild();
    });

    // Auto-remove after 2 seconds
    Future.delayed(const Duration(seconds: 2), () {
      overlayEntry.remove();
    });
  }

  Widget _buildSnackBar(String msg) {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.black87,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          msg,
          style: const TextStyle(color: Colors.white, fontSize: 14),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }

  Future<void> _addOrEdit({Stall? existing}) async {
    final id = TextEditingController(text: existing?.stallId ?? '');
    final name = TextEditingController(text: existing?.name ?? '');
    final loc = TextEditingController(text: existing?.location ?? '');
    final open = TextEditingController(text: existing?.openTime ?? '09:00');
    final close = TextEditingController(text: existing?.closeTime ?? '18:00');
    final cutoff = TextEditingController(
      text: (existing?.lastOrderCutoffMins ?? 30).toString(),
    );

    bool isOpen = existing?.isOpen ?? true;
    bool halalRequested = existing?.halalRequested ?? false;
    bool halalApproved = existing?.halalApproved ?? false;

    final repo = context.read<FirestoreStallRepo>();

    await showDialog(
      context: context,
      builder: (_) {
        return StatefulBuilder(
          builder: (context, setLocal) {
            return AlertDialog(
              backgroundColor: Theme.of(context).colorScheme.surface,
              title: Text(existing == null ? 'Add stall' : 'Edit stall'),
              content: SingleChildScrollView(
                child: Column(
                  children: [
                    TextField(
                      controller: id,
                      decoration: const InputDecoration(labelText: 'Stall ID'),
                      enabled:
                          existing ==
                          null, // prevent changing primary key accidentally
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: name,
                      decoration: const InputDecoration(labelText: 'Name'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: loc,
                      decoration: const InputDecoration(labelText: 'Location'),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: open,
                            decoration: const InputDecoration(
                              labelText: 'Open (HH:MM)',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: close,
                            decoration: const InputDecoration(
                              labelText: 'Close (HH:MM)',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: cutoff,
                      decoration: const InputDecoration(
                        labelText: 'Last order cutoff (mins)',
                        helperText:
                            'e.g. 30 → last order is 30 min before closing',
                      ),
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 6),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Stall open'),
                      value: isOpen,
                      onChanged: (v) => setLocal(() => isOpen = v),
                    ),

                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Approve halal certification'),
                      subtitle: const Text(
                        'Only approved stalls show a halal badge to customers',
                      ),
                      value: halalApproved,
                      onChanged: (v) => setLocal(() => halalApproved = v),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                ElevatedButton.icon(
                  onPressed: () async {
                    if (id.text.trim().isEmpty)
                      return _snack('Missing stall ID');
                    if (name.text.trim().isEmpty) return _snack('Missing name');
                    if (loc.text.trim().isEmpty)
                      return _snack('Missing location');

                    if (!TimeUtils.isValidHHMM(open.text.trim()) ||
                        !TimeUtils.isValidHHMM(close.text.trim())) {
                      return _snack('Time must be HH:MM');
                    }

                    final cut = int.tryParse(cutoff.text.trim());
                    if (cut == null || cut < 0)
                      return _snack('Invalid cutoff mins');

                    final s = Stall(
                      stallId: id.text.trim(),
                      name: name.text.trim(),
                      location: loc.text.trim(),
                      openTime: open.text.trim(),
                      closeTime: close.text.trim(),
                      isOpen: isOpen,
                      lastOrderCutoffMins: cut,
                      halalRequested: halalRequested,
                      halalApproved: halalApproved,
                    );

                    if (existing == null) {
                      final stallId = s.stallId;

                      // 1) Check duplicate (same doc id)
                      final existingDoc = await repo.db
                          .collection('stalls')
                          .doc(stallId)
                          .get();

                      if (existingDoc.exists) {
                        return _snack('Stall ID "$stallId" already exists');
                      }

                      // 2) Create only if not exists
                      await repo.db
                          .collection('stalls')
                          .doc(stallId)
                          .set(s.toMap());
                    } else {
                      await repo.updateStall(s);
                    }

                    if (!mounted) return;
                    Navigator.pop(context);
                    _refresh();
                  },
                  icon: const Icon(Icons.save),
                  label: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _delete(Stall s) async {
    final ok = await showDangerConfirmDialog(
      context: context,
      title: 'Delete stall',
      message:
          'Are you sure you want to delete "${s.name}"...\n\nThis will remove the stall and affect all vendors and orders linked to it.',
      confirmText: 'Delete',
    );

    if (ok != true) return;

    final repo = context.read<FirestoreStallRepo>();
    await repo.db.collection('stalls').doc(s.stallId).delete();

    _snack('Deleted ${s.name}');
    setState(() => _tick++);
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.read<FirestoreStallRepo>();

    return AppScaffold(
      title: 'Manage stalls',
      subtitle: 'Create and maintain stall operating rules',
      actions: [
        IconButton(
          onPressed: _refresh,
          icon: const Icon(Icons.refresh),
          tooltip: 'Refresh',
        ),
      ],
      child: FutureBuilder<List<Stall>>(
        key: ValueKey(_tick),
        future: repo.allStalls(),
        builder: (_, snap) {
          if (!snap.hasData)
            return const Center(child: CircularProgressIndicator());
          final stalls = snap.data!;

          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              AppCard(
                child: Row(
                  children: [
                    const Icon(Icons.store_mall_directory),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Total stalls: ${stalls.length}',
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: () => _addOrEdit(),
                      icon: const Icon(Icons.add),
                      label: const Text('Add'),
                    ),
                  ],
                ),
              ),
              const SectionHeader(title: 'Stalls'),
              if (stalls.isEmpty)
                const EmptyState(
                  icon: Icons.store,
                  title: 'No stalls yet',
                  subtitle: 'Add a stall to begin.',
                )
              else
                ...stalls.map((s) {
                  final canAccept = TimeUtils.canAcceptOrders(
                    isOpen: s.isOpen,
                    openTime: s.openTime,
                    closeTime: s.closeTime,
                    lastOrderCutoffMins: s.lastOrderCutoffMins,
                  );

                  final lastOrder = TimeUtils.lastOrderCutoffLabel(
                    s.closeTime,
                    s.lastOrderCutoffMins,
                  );

                  return AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${s.name} (${s.stallId})',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                            BadgePill(
                              text: canAccept ? 'Accepting' : 'Closed',
                              icon: canAccept
                                  ? Icons.check_circle
                                  : Icons.cancel,
                              bg: canAccept
                                  ? Colors.green.withValues(alpha: 0.18)
                                  : Colors.red.withValues(alpha: 0.18),
                              fg: canAccept
                                  ? Colors.green.shade900
                                  : Colors.red.shade900,
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          s.location,
                          style: const TextStyle(color: Colors.black54),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            const Icon(Icons.schedule, size: 18),
                            const SizedBox(width: 6),
                            Text('${s.openTime} - ${s.closeTime}'),
                            const SizedBox(width: 14),
                            const Icon(Icons.lock_clock, size: 18),
                            const SizedBox(width: 6),
                            Text('Last order: $lastOrder'),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => _addOrEdit(existing: s),
                                icon: const Icon(Icons.edit),
                                label: const Text('Edit'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () => _delete(s),
                                icon: const Icon(Icons.delete),
                                label: const Text('Delete'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Theme.of(
                                    context,
                                  ).colorScheme.error,
                                  foregroundColor: Theme.of(
                                    context,
                                  ).colorScheme.onError,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                }),
              const SizedBox(height: 12),
            ],
          );
        },
      ),
    );
  }
}
