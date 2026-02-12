import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../repos/firestore/firestore_vendor_repo.dart';
import '../../repos/firestore/firestore_stall_repo.dart';
import '../../models/stall.dart';
import '../../models/vendor.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_scaffold.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/section_header.dart';
import '../../widgets/confirm_dialog.dart';

class AdminManageVendorsScreen extends StatefulWidget {
  const AdminManageVendorsScreen({super.key});

  @override
  State<AdminManageVendorsScreen> createState() =>
      _AdminManageVendorsScreenState();
}

class _AdminManageVendorsScreenState extends State<AdminManageVendorsScreen> {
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

  Future<List<Vendor>> _allVendors(FirestoreVendorRepo repo) async {
    final q = await repo.db.collection('vendors').get();
    return q.docs.map((d) => Vendor.fromMap(d.data())).toList();
  }

  String _normEmail(String s) => s.trim().toLowerCase();

  Future<bool> _emailInUseByAnotherVendor({
    required FirestoreVendorRepo repo,
    required String email,
    String? excludeUid, // allow same email for the vendor being edited
  }) async {
    final e = _normEmail(email);
    if (e.isEmpty) return false;

    final q = await repo.db
        .collection('vendors')
        .where('email', isEqualTo: e)
        .limit(1)
        .get();

    if (q.docs.isEmpty) return false;

    final hit = q.docs.first;
    // If we are editing, ignore the current vendor's own record
    if (excludeUid != null && hit.id == excludeUid) return false;

    return true;
  }

  Future<bool> _uidExists(FirestoreVendorRepo repo, String uid) async {
    final doc = await repo.db.collection('vendors').doc(uid.trim()).get();

    return doc.exists;
  }

  Future<void> _addOrEdit({
    Vendor? existing,
    required List<Stall> stalls,
  }) async {
    final uid = TextEditingController(text: existing?.uid ?? '');
    final name = TextEditingController(text: existing?.name ?? '');
    final email = TextEditingController(text: existing?.email ?? '');
    final password = TextEditingController(text: existing?.password ?? '');

    String stallId =
        existing?.stallId ?? (stalls.isNotEmpty ? stalls.first.stallId : '');

    final repo = context.read<FirestoreVendorRepo>();

    await showDialog(
      context: context,
      builder: (_) {
        return AlertDialog(
          backgroundColor: Theme.of(context).colorScheme.surface,
          title: Text(existing == null ? 'Add vendor' : 'Edit vendor'),
          content: SingleChildScrollView(
            child: Column(
              children: [
                TextField(
                  controller: uid,
                  decoration: const InputDecoration(labelText: 'Vendor UID'),
                  enabled: existing == null,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Name'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: email,
                  decoration: const InputDecoration(labelText: 'Email'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: password,
                  decoration: const InputDecoration(labelText: 'Password'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: stallId.isEmpty ? null : stallId,
                  items: stalls
                      .map(
                        (s) => DropdownMenuItem(
                          value: s.stallId,
                          child: Text('${s.name} (${s.stallId})'),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => stallId = v ?? stallId,
                  decoration: const InputDecoration(
                    labelText: 'Assigned stall',
                  ),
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
                if (uid.text.trim().isEmpty)
                  return _snack('Missing vendor UID');
                if (email.text.trim().isEmpty) return _snack('Missing email');
                if (password.text.isEmpty) return _snack('Missing password');
                if (stallId.isEmpty) return _snack('Pick a stall');

                // Prevent duplicate UID (ADD only)
                if (existing == null) {
                  final uidTaken = await _uidExists(repo, uid.text);
                  if (uidTaken) {
                    return _snack('Vendor UID already exists');
                  }
                }

                // Prevent duplicate emails (ADD + EDIT)
                final emailTaken = await _emailInUseByAnotherVendor(
                  repo: repo,
                  email: email.text,
                  excludeUid:
                      existing?.uid, // allow same email if editing yourself
                );
                if (emailTaken) {
                  return _snack('Email already exists, use a different email');
                }

                final v = Vendor(
                  uid: uid.text.trim(),
                  name: name.text.trim(),
                  email: _normEmail(email.text),
                  password: password.text,
                  stallId: stallId,
                  createdAt: existing?.createdAt ?? DateTime.now(),
                );

                await repo.insert(v);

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
  }

  Future<void> _deleteVendor(String uid) async {
    final ok = await showDangerConfirmDialog(
      context: context,
      title: 'Delete vendor',
      message:
          'Are you sure you want to delete this vendor account...\n\nThe vendor will no longer be able to log in.',
      confirmText: 'Delete',
    );

    if (ok != true) return;

    final repo = context.read<FirestoreVendorRepo>();
    await repo.db.collection('vendors').doc(uid).delete();

    _snack('Vendor deleted');
    setState(() => _tick++);
  }

  @override
  Widget build(BuildContext context) {
    final vendorRepo = context.read<FirestoreVendorRepo>();
    final stallRepo = context.read<FirestoreStallRepo>();

    return AppScaffold(
      title: 'Manage vendors',
      subtitle: 'Assign vendors to stalls',
      actions: [
        IconButton(
          onPressed: _refresh,
          icon: const Icon(Icons.refresh),
          tooltip: 'Refresh',
        ),
      ],
      child: FutureBuilder(
        key: ValueKey(_tick),
        future: Future.wait([stallRepo.allStalls(), _allVendors(vendorRepo)]),
        builder: (_, snap) {
          if (!snap.hasData)
            return const Center(child: CircularProgressIndicator());

          final stalls = (snap.data![0] as List<Stall>);
          final vendors = (snap.data![1] as List<Vendor>);

          // Helpful stall name lookup
          final stallNameById = <String, String>{
            for (final s in stalls) s.stallId: s.name,
          };

          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              AppCard(
                child: Row(
                  children: [
                    const Icon(Icons.badge),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Total vendors: ${vendors.length}',
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: stalls.isEmpty
                          ? null
                          : () => _addOrEdit(stalls: stalls),
                      icon: const Icon(Icons.add),
                      label: const Text('Add'),
                    ),
                  ],
                ),
              ),
              const SectionHeader(title: 'Vendors'),
              if (stalls.isEmpty)
                const EmptyState(
                  icon: Icons.store,
                  title: 'No stalls available',
                  subtitle:
                      'Create a stall first, then you can assign vendors.',
                )
              else if (vendors.isEmpty)
                const EmptyState(
                  icon: Icons.person_off,
                  title: 'No vendors yet',
                  subtitle: 'Add a vendor to begin.',
                )
              else
                ...vendors.map((v) {
                  final stallName = stallNameById[v.stallId] ?? v.stallId;

                  return AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${v.name} (${v.uid})',
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          v.email,
                          style: const TextStyle(color: Colors.black54),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(Icons.store, size: 18),
                            const SizedBox(width: 6),
                            Expanded(child: Text('Stall: $stallName')),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () =>
                                    _addOrEdit(existing: v, stalls: stalls),
                                icon: const Icon(Icons.edit),
                                label: const Text('Edit'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () => _deleteVendor(v.uid),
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
