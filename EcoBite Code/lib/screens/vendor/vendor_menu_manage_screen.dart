import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../models/menu_item.dart';
import '../../models/stall.dart';
import '../../repos/firestore/firestore_stall_repo.dart';
import '../../services/hf_image_gen_service.dart';
import '../../services/cloudinary_image_service.dart';
import '../../ui/app_styles.dart';
import '../../utils/time_utils.dart';
import '../../widgets/app_card.dart';
import '../../widgets/badge_pill.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/section_header.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

final String kCloudinaryCloudName = dotenv.env['CLOUDINARY_CLOUD_NAME'] ?? '';
final String kCloudinaryUnsignedPreset =
    dotenv.env['CLOUDINARY_UNSIGNED_PRESET'] ?? '';

String get _hfToken => (dotenv.env['HF_TOKEN'] ?? '').trim();
bool get _hasHfToken => _hfToken.isNotEmpty;

class VendorMenuManageScreen extends StatefulWidget {
  final String stallId;
  const VendorMenuManageScreen({super.key, required this.stallId});

  @override
  State<VendorMenuManageScreen> createState() => _VendorMenuManageScreenState();
}

class _VendorMenuManageScreenState extends State<VendorMenuManageScreen> {
  int _refreshTick = 0;

  Timer? _timer;
  int _timeTick = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (!mounted) return;
      setState(() => _timeTick++);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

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

  String _generateItemId() {
    final ts = DateTime.now().millisecondsSinceEpoch;
    final rand = ts % 10000;
    return 'item_$ts$rand';
  }

  CloudinaryImageService _cloud() {
    return CloudinaryImageService(
      cloudName: kCloudinaryCloudName,
      unsignedUploadPreset: kCloudinaryUnsignedPreset,
    );
  }

  String _cloudFolderForStall(String stallId) {
    return 'ecobite/stalls/$stallId/menuItems';
  }

  bool _hasValidSchedule(MenuItem m) {
    final s = m.surplusStartTime;
    return s != null && TimeUtils.isValidHHMM(s);
  }

  bool _scheduleReached(MenuItem m) {
    if (!_hasValidSchedule(m)) return false;
    return TimeUtils.nowMinutes() >=
        TimeUtils.hhmmToMinutes(m.surplusStartTime!);
  }

  bool _pastLastOrderCutoff(Stall stall) {
    if (!TimeUtils.isValidHHMM(stall.closeTime)) return false;
    final closeM = TimeUtils.hhmmToMinutes(stall.closeTime);
    final lastOrderM = closeM - stall.lastOrderCutoffMins;
    return TimeUtils.nowMinutes() >= lastOrderM;
  }

  DateTime? _scheduleTodayDateTime(MenuItem m) {
    if (!_hasValidSchedule(m)) return null;
    final now = DateTime.now();
    final parts = m.surplusStartTime!.split(':');
    final h = int.parse(parts[0]);
    final min = int.parse(parts[1]);
    return DateTime(now.year, now.month, now.day, h, min);
  }

  bool _vendorTouchedAfterScheduleToday(MenuItem m) {
    final schedToday = _scheduleTodayDateTime(m);
    if (schedToday == null) return false;

    final lastManual = m.surplusManualUpdatedAt;
    if (lastManual == null) return false;

    return lastManual.isAfter(schedToday);
  }

  bool _surplusEffectiveForVendorUi({
    required MenuItem item,
    required Stall stall,
  }) {
    if (_pastLastOrderCutoff(stall)) return false;
    if (item.isSurplusEnabled) return true;
    if (!_scheduleReached(item)) return false;
    if (_vendorTouchedAfterScheduleToday(item)) return false;
    return true;
  }

  Future<void> _applySurplusAutoHelper({
    required FirestoreStallRepo repo,
    required Stall stall,
    required List<MenuItem> items,
  }) async {
    final pastCutoff = _pastLastOrderCutoff(stall);
    final futures = <Future<void>>[];

    for (final m in items) {
      if (pastCutoff && m.isSurplusEnabled) {
        futures.add(
          repo.upsertMenuItem(
            widget.stallId,
            m.copyWith(isSurplusEnabled: false),
          ),
        );
        continue;
      }

      if (pastCutoff) continue;

      final shouldAutoEnable =
          !m.isSurplusEnabled &&
          _scheduleReached(m) &&
          !_vendorTouchedAfterScheduleToday(m);

      if (shouldAutoEnable) {
        futures.add(
          repo.upsertMenuItem(
            widget.stallId,
            m.copyWith(isSurplusEnabled: true),
          ),
        );
      }
    }

    if (futures.isEmpty) return;
    await Future.wait(futures);
  }

  Future<void> _toggleSurplus({
    required FirestoreStallRepo repo,
    required MenuItem item,
    required Stall stall,
  }) async {
    final effective = _surplusEffectiveForVendorUi(item: item, stall: stall);
    final nextEnabled = effective ? false : true;

    final updated = item.copyWith(
      isSurplusEnabled: nextEnabled,
      surplusManualUpdatedAt: DateTime.now(),
    );

    await repo.upsertMenuItem(widget.stallId, updated);
    if (!mounted) return;

    setState(() => _refreshTick++);
  }

  Future<void> _editItem(MenuItem item) async {
    final name = TextEditingController(text: item.name);
    final price = TextEditingController(text: item.price.toStringAsFixed(2));
    final prep = TextEditingController(text: item.prepMins.toString());
    final avail = ValueNotifier<bool>(item.isAvailable);

    final aiPrompt = TextEditingController(text: item.aiPrompt ?? '');

    final surplusPrice = TextEditingController(
      text: item.surplusPrice?.toStringAsFixed(2) ?? '',
    );
    final surplusStart = TextEditingController(
      text: item.surplusStartTime ?? '',
    );

    final veg = ValueNotifier<bool>(item.isVegetarian);
    final prefs = TextEditingController(
      text: item.preferenceOptions.join(', '),
    );

    final repo = context.read<FirestoreStallRepo>();
    final picker = ImagePicker();

    File? newImage;
    bool removeImage = false;

    Uint8List? generatedAiBytes;
    bool isGeneratingAi = false;

    await showDialog(
      context: context,
      builder: (context) {
        final scheme = Theme.of(context).colorScheme;

        return StatefulBuilder(
          builder: (context, setLocal) {
            Future<void> generateAi() async {
              final p = aiPrompt.text.trim();
              if (p.isEmpty) {
                _snack('Enter a prompt first');
                return;
              }

              setLocal(() {
                isGeneratingAi = true;
                generatedAiBytes = null;
              });

              try {
                if (!_hasHfToken) {
                  _snack('Missing HF_TOKEN in .env');
                  return;
                }

                final hf = HfImageGenService(token: _hfToken);
                final bytes = await hf.textToImage(prompt: p);

                setLocal(() {
                  generatedAiBytes = bytes;
                  removeImage = false;
                  newImage = null;
                });
              } catch (e) {
                _snack('AI generation failed: $e');
              } finally {
                setLocal(() => isGeneratingAi = false);
              }
            }

            Widget currentPreview() {
              if (removeImage) {
                return Text(
                  'Image will be removed',
                  style: AppText.muted.copyWith(color: Colors.red),
                );
              }

              if (newImage != null) {
                return ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Image.file(newImage!, fit: BoxFit.cover),
                  ),
                );
              }

              if (generatedAiBytes != null) {
                return ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Image.memory(generatedAiBytes!, fit: BoxFit.cover),
                  ),
                );
              }

              if (item.imageUrl != null && item.imageUrl!.isNotEmpty) {
                return ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Image.network(
                      item.imageUrl!,
                      key: ValueKey(item.imageUrl),
                      fit: BoxFit.cover,
                    ),
                  ),
                );
              }

              return Text('No image', style: AppText.muted);
            }

            return AlertDialog(
              backgroundColor: scheme.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadii.card),
              ),
              titlePadding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              contentPadding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
              actionsPadding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
              title: Row(
                children: [
                  Icon(Icons.edit, color: scheme.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Edit item',
                      style: AppText.title.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: name,
                      decoration: const InputDecoration(labelText: 'Name'),
                      textCapitalization: TextCapitalization.words,
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: price,
                      decoration: const InputDecoration(labelText: 'Price'),
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: prep,
                      decoration: const InputDecoration(labelText: 'Prep mins'),
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 6),
                    ValueListenableBuilder<bool>(
                      valueListenable: avail,
                      builder: (_, v, __) => SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Available'),
                        value: v,
                        onChanged: (x) => avail.value = x,
                      ),
                    ),
                    ValueListenableBuilder<bool>(
                      valueListenable: veg,
                      builder: (_, v, __) => SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Vegetarian'),
                        value: v,
                        onChanged: (x) => veg.value = x,
                      ),
                    ),
                    TextField(
                      controller: prefs,
                      decoration: const InputDecoration(
                        labelText: 'Preferences (comma-separated)',
                        hintText: 'e.g. Less spicy, No onions',
                      ),
                    ),
                    const SizedBox(height: 14),
                    Divider(
                      color: Colors.black12.withValues(alpha: 0.8),
                      height: 1,
                    ),
                    const SizedBox(height: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Item image',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 8),
                        currentPreview(),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            TextButton.icon(
                              onPressed: () async {
                                final x = await picker.pickImage(
                                  source: ImageSource.gallery,
                                  imageQuality: 82,
                                  maxWidth: 1200,
                                );
                                if (x == null) return;
                                setLocal(() {
                                  newImage = File(x.path);
                                  removeImage = false;
                                  generatedAiBytes = null;
                                });
                              },
                              icon: const Icon(Icons.photo),
                              label: const Text('Replace'),
                            ),
                            if ((item.imageUrl != null &&
                                    item.imageUrl!.isNotEmpty) ||
                                newImage != null ||
                                generatedAiBytes != null)
                              TextButton.icon(
                                onPressed: () {
                                  setLocal(() {
                                    removeImage = true;
                                    newImage = null;
                                    generatedAiBytes = null;
                                  });
                                },
                                icon: const Icon(Icons.delete),
                                label: const Text('Remove'),
                              ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Divider(
                      color: Colors.black12.withValues(alpha: 0.08),
                      height: 1,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'AI image',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: aiPrompt,
                      decoration: const InputDecoration(
                        labelText: 'Prompt',
                        hintText: 'e.g. Chicken chop with fries',
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        icon: const Icon(Icons.auto_awesome),
                        label: Text(
                          isGeneratingAi ? 'Generating...' : 'Generate',
                        ),
                        onPressed: isGeneratingAi ? null : generateAi,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Tip: Generate shows a preview. It only saves when you press Save.',
                      style: AppText.muted,
                    ),
                    const SizedBox(height: 14),
                    Divider(
                      color: Colors.black12.withValues(alpha: 0.08),
                      height: 1,
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: surplusPrice,
                      decoration: const InputDecoration(
                        labelText: 'Surplus Price',
                      ),
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: surplusStart,
                      decoration: const InputDecoration(
                        labelText: 'Surplus Time (HH:MM)',
                      ),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Schedule helps auto enable. You can still toggle anytime.',
                        style: AppText.muted,
                      ),
                    ),
                    const SizedBox(height: 6),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(
                    'Cancel',
                    style: TextStyle(color: scheme.onSurface),
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: scheme.primary,
                    foregroundColor: scheme.onPrimary,
                  ),
                  onPressed: () async {
                    final p = double.tryParse(price.text.trim());
                    final pm = int.tryParse(prep.text.trim());

                    if (p == null || p <= 0) {
                      _snack('Invalid price');
                      return;
                    }
                    if (pm == null || pm <= 0) {
                      _snack('Invalid prep mins');
                      return;
                    }

                    final spText = surplusPrice.text.trim();
                    final sp = spText.isEmpty ? null : double.tryParse(spText);
                    if (spText.isNotEmpty &&
                        (sp == null || sp <= 0 || sp >= p)) {
                      _snack('Surplus price must be > 0 and less than price');
                      return;
                    }

                    final st = surplusStart.text.trim();
                    final stVal = st.isEmpty ? null : st;
                    if (stVal != null && !TimeUtils.isValidHHMM(stVal)) {
                      _snack('Surplus start time must be HH:MM');
                      return;
                    }

                    final promptSaved = aiPrompt.text.trim();

                    final baseUpdated = item.copyWith(
                      name: name.text.trim(),
                      price: p,
                      prepMins: pm,
                      isAvailable: avail.value,
                      surplusPrice: sp,
                      surplusStartTime: stVal,
                      isVegetarian: veg.value,
                      preferenceOptions: prefs.text
                          .split(',')
                          .map((s) => s.trim())
                          .where((s) => s.isNotEmpty)
                          .toList(),
                      aiPrompt: promptSaved.isEmpty ? null : promptSaved,
                    );

                    await repo.upsertMenuItem(widget.stallId, baseUpdated);

                    final cloud = _cloud();
                    final folder = _cloudFolderForStall(item.stallId);

                    if (removeImage) {
                      await repo.upsertMenuItem(
                        widget.stallId,
                        baseUpdated.copyWith(
                          imageUrl: null,
                          imagePath: null,
                          imageSource: 'none',
                          imageStatus: 'none',
                        ),
                      );
                    } else if (newImage != null) {
                      try {
                        final result = await cloud.uploadFile(
                          file: newImage!,
                          folder: folder,
                        );
                        await repo.upsertMenuItem(
                          widget.stallId,
                          baseUpdated.copyWith(
                            imageUrl: result.$1,
                            imagePath: result.$2,
                            imageSource: 'upload',
                            imageStatus: 'ready',
                          ),
                        );
                      } catch (e) {
                        _snack('Image upload failed: $e');
                        return;
                      }
                    } else if (generatedAiBytes != null) {
                      try {
                        final result = await cloud.uploadJpegBytes(
                          bytes: generatedAiBytes!,
                          folder: folder,
                          filename: '${item.itemId}_ai.jpg',
                        );
                        await repo.upsertMenuItem(
                          widget.stallId,
                          baseUpdated.copyWith(
                            imageUrl: result.$1,
                            imagePath: result.$2,
                            imageSource: 'ai',
                            imageStatus: 'ready',
                          ),
                        );
                      } catch (e) {
                        _snack('AI upload failed: $e');
                        return;
                      }
                    }

                    if (!mounted) return;
                    Navigator.pop(context);
                    setState(() => _refreshTick++);
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _deleteItem(MenuItem item) async {
    final ok = await showDangerConfirmDialog(
      context: context,
      title: 'Delete menu item',
      message:
          'Are you sure you want to delete "${item.name}"...\n\nThis action cannot be undone.',
      confirmText: 'Delete',
    );

    if (ok != true) return;

    final repo = context.read<FirestoreStallRepo>();
    await repo.deleteMenuItem(widget.stallId, item.itemId);

    if (!mounted) return;
    _snack('Deleted ${item.name}');
    setState(() => _refreshTick++);
  }

  Future<void> _addItem() async {
    final repo = context.read<FirestoreStallRepo>();
    final name = TextEditingController();
    final price = TextEditingController();
    final prep = TextEditingController(text: '5');

    final picker = ImagePicker();
    File? pickedImage;

    await showDialog(
      context: context,
      builder: (context) {
        final scheme = Theme.of(context).colorScheme;

        return StatefulBuilder(
          builder: (context, setLocal) {
            return AlertDialog(
              backgroundColor: scheme.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadii.card),
              ),
              titlePadding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              contentPadding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
              actionsPadding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
              title: Row(
                children: [
                  Icon(Icons.add_circle_outline, color: scheme.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Add item',
                      style: AppText.title.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: name,
                      decoration: const InputDecoration(labelText: 'Name'),
                      textCapitalization: TextCapitalization.words,
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: price,
                      decoration: const InputDecoration(labelText: 'Price'),
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: prep,
                      decoration: const InputDecoration(labelText: 'Prep mins'),
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            pickedImage == null
                                ? 'No image selected'
                                : 'Image selected',
                            style: AppText.muted,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () async {
                            final x = await picker.pickImage(
                              source: ImageSource.gallery,
                              imageQuality: 82,
                              maxWidth: 1200,
                            );
                            if (x == null) return;
                            setLocal(() => pickedImage = File(x.path));
                          },
                          icon: const Icon(Icons.photo),
                          label: const Text('Choose'),
                        ),
                        if (pickedImage != null)
                          TextButton(
                            onPressed: () => setLocal(() => pickedImage = null),
                            child: const Text('Remove'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'You can edit surplus schedule and preferences after adding.',
                        style: AppText.muted,
                      ),
                    ),
                    const SizedBox(height: 6),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(
                    'Cancel',
                    style: TextStyle(color: scheme.onSurface),
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: scheme.primary,
                    foregroundColor: scheme.onPrimary,
                  ),
                  onPressed: () async {
                    final n = name.text.trim();
                    final p = double.tryParse(price.text.trim());
                    final pm = int.tryParse(prep.text.trim());

                    if (n.isEmpty) {
                      _snack('Missing item name');
                      return;
                    }
                    if (p == null || p <= 0) {
                      _snack('Invalid price');
                      return;
                    }
                    if (pm == null || pm <= 0) {
                      _snack('Invalid prep mins');
                      return;
                    }

                    final itemId = _generateItemId();

                    final base = MenuItem(
                      itemId: itemId,
                      stallId: widget.stallId,
                      name: n,
                      price: p,
                      prepMins: pm,
                      isAvailable: true,
                      isSurplusEnabled: false,
                      surplusPrice: null,
                      surplusStartTime: null,
                      surplusManualUpdatedAt: null,
                      isVegetarian: false,
                      preferenceOptions: const [],
                      imageSource: pickedImage == null ? 'none' : 'upload',
                      imageStatus: pickedImage == null ? 'none' : 'ready',
                    );

                    await repo.upsertMenuItem(widget.stallId, base);

                    if (pickedImage != null) {
                      try {
                        final cloud = _cloud();
                        final folder = _cloudFolderForStall(widget.stallId);

                        final result = await cloud.uploadFile(
                          file: pickedImage!,
                          folder: folder,
                        );

                        await repo.upsertMenuItem(
                          widget.stallId,
                          base.copyWith(
                            imageUrl: result.$1,
                            imagePath: result.$2,
                            imageSource: 'upload',
                            imageStatus: 'ready',
                          ),
                        );
                      } catch (_) {
                        _snack('Image upload failed');
                      }
                    }

                    if (!mounted) return;
                    Navigator.pop(context);
                    setState(() => _refreshTick++);
                  },
                  child: const Text('Add'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _panelCard({required Widget child}) {
    return AppCard(
      padding: const EdgeInsets.all(14),
      backgroundColor: Theme.of(context).colorScheme.surfaceVariant,
      borderColor: Colors.transparent,
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.read<FirestoreStallRepo>();
    final cs = Theme.of(context).colorScheme;

    // fixed widths for action icons to keep layout stable
    const actionBtn = 40.0; // IconButton visual width
    const actionGap = 2.0;

    return Scaffold(
      // IMPORTANT: no AppScaffold here (VendorShell already wraps)
      body: SafeArea(
        child: FutureBuilder(
          key: ValueKey(
            'vendor_menu_${widget.stallId}_${_refreshTick}_${_timeTick}',
          ),
          future: Future.wait([
            repo.getStall(widget.stallId),
            repo.menuForStall(widget.stallId),
          ]),
          builder: (context, snap) {
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            final data = snap.data as List;
            final Stall? stall = data[0] as Stall?;
            final items = (data[1] as List).cast<MenuItem>();

            if (stall == null) {
              return const Center(child: Text('Stall not found'));
            }

            // Fire and forget auto helper
            _applySurplusAutoHelper(repo: repo, stall: stall, items: items);

            items.sort(
              (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
            );

            final pastCutoff = _pastLastOrderCutoff(stall);
            final lastOrder = TimeUtils.lastOrderCutoffLabel(
              stall.closeTime,
              stall.lastOrderCutoffMins,
            );

            return RefreshIndicator(
              onRefresh: () async {
                if (!mounted) return;
                setState(() => _refreshTick++);
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(12),
                children: [
                  _panelCard(
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            pastCutoff
                                ? 'After last order ($lastOrder), surplus auto turns off'
                                : 'Last order: $lastOrder',
                            style: const TextStyle(fontWeight: FontWeight.w900),
                          ),
                        ),
                        BadgePill(
                          text: pastCutoff
                              ? 'Cutoff reached'
                              : 'Open for orders',
                          icon: pastCutoff ? Icons.lock_clock : Icons.schedule,
                          bg: cs.primary.withValues(alpha: 0.14),
                          fg: cs.primary,
                        ),
                      ],
                    ),
                  ),
                  _panelCard(
                    child: Row(
                      children: [
                        Icon(Icons.restaurant_menu, color: cs.primary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Total items: ${items.length}',
                            style: const TextStyle(fontWeight: FontWeight.w900),
                          ),
                        ),
                        ElevatedButton.icon(
                          onPressed: _addItem,
                          icon: const Icon(Icons.add),
                          label: const Text('Add'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  const SectionHeader(title: 'Menu items'),
                  const SizedBox(height: 6),
                  ...items.map((m) {
                    final effective = _surplusEffectiveForVendorUi(
                      item: m,
                      stall: stall,
                    );

                    final canShowDiscount =
                        effective &&
                        m.surplusPrice != null &&
                        m.surplusPrice! < m.price;

                    final hasSchedule = _hasValidSchedule(m);

                    final trailingW = (actionBtn * 3) + (actionGap * 2);

                    return AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Header row: name on the left, actions on a fixed-width column on the right
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        m.name,
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    BadgePill(
                                      text: effective
                                          ? 'Surplus on'
                                          : 'Surplus off',
                                      icon: Icons.local_offer,
                                      bg: effective
                                          ? Colors.green.withValues(alpha: 0.16)
                                          : cs.onSurface.withValues(
                                              alpha: 0.08,
                                            ),
                                      fg: effective
                                          ? Colors.green.shade900
                                          : cs.onSurface.withValues(
                                              alpha: 0.75,
                                            ),
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(width: 8),

                              SizedBox(
                                width: trailingW,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    SizedBox(
                                      width: actionBtn,
                                      child: IconButton(
                                        tooltip: effective
                                            ? 'Surplus on'
                                            : 'Surplus off',
                                        onPressed: () async => _toggleSurplus(
                                          repo: repo,
                                          item: m,
                                          stall: stall,
                                        ),
                                        icon: Icon(
                                          Icons.local_offer,
                                          color: effective
                                              ? Colors.green
                                              : null,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: actionGap),
                                    SizedBox(
                                      width: actionBtn,
                                      child: IconButton(
                                        tooltip: 'Edit',
                                        icon: const Icon(Icons.edit),
                                        onPressed: () async => _editItem(m),
                                      ),
                                    ),
                                    const SizedBox(width: actionGap),
                                    SizedBox(
                                      width: actionBtn,
                                      child: IconButton(
                                        tooltip: 'Delete',
                                        icon: const Icon(Icons.delete),
                                        onPressed: () async => _deleteItem(m),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 8),

                          if (m.imageUrl != null && m.imageUrl!.isNotEmpty) ...[
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.network(
                                m.imageUrl!,
                                key: ValueKey(m.imageUrl),
                                height: 110,
                                width: double.infinity,
                                fit: BoxFit.cover,
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],

                          if (!canShowDiscount)
                            Text(
                              'Price: S\$${m.price.toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            )
                          else
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Price: S\$${m.price.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                    decoration: TextDecoration.lineThrough,
                                    color: Colors.black54,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Surplus: S\$${m.surplusPrice!.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),

                          const SizedBox(height: 6),

                          Text(
                            'Prep: ${m.prepMins} min',
                            style: TextStyle(
                              color: cs.onSurface.withValues(alpha: 0.60),
                            ),
                          ),
                          Text(
                            'Available: ${m.isAvailable ? "Yes" : "No"}',
                            style: TextStyle(
                              color: cs.onSurface.withValues(alpha: 0.60),
                            ),
                          ),
                          Text(
                            'Vegetarian: ${m.isVegetarian ? "Yes" : "No"}',
                            style: TextStyle(
                              color: cs.onSurface.withValues(alpha: 0.60),
                            ),
                          ),

                          const SizedBox(height: 6),

                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.schedule,
                                size: 18,
                                color: cs.onSurface.withValues(alpha: 0.60),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Surplus start: ${hasSchedule ? m.surplusStartTime : "-"}',
                                  style: TextStyle(
                                    color: cs.onSurface.withValues(alpha: 0.60),
                                  ),
                                ),
                              ),
                              // Keep right edge stable even when nothing is there
                              SizedBox(width: trailingW),
                            ],
                          ),

                          if (m.preferenceOptions.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              'Prefs: ${m.preferenceOptions.join(", ")}',
                              style: TextStyle(
                                color: cs.onSurface.withValues(alpha: 0.60),
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  }).toList(),
                  const SizedBox(height: 12),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
