import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../widgets/app_card.dart';
import '../../widgets/section_header.dart';
import '../../widgets/status_chip.dart';

import '../../services_fs/vendor_service_fs.dart';
import '../../models/order.dart';

class VendorVerifyCodeTab extends StatefulWidget {
  const VendorVerifyCodeTab({super.key});

  @override
  State<VendorVerifyCodeTab> createState() => _VendorVerifyCodeTabState();
}

class _VendorVerifyCodeTabState extends State<VendorVerifyCodeTab> {
  final _code = TextEditingController();

  String? _error;
  String? _foundOrderId;
  bool _loading = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _search() async {
    setState(() {
      _loading = true;
      _error = null;
      _foundOrderId = null;
    });

    final vendorService = context.read<VendorServiceFS>();
    final stallId = await vendorService.currentStallId();
    if (stallId == null) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Not logged in';
      });
      return;
    }

    final code = _code.text.trim();
    if (code.length != 6) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Please enter a 6-digit code';
      });
      return;
    }

    final order = await vendorService.findReadyOrderByCodeForStall(
      stallId: stallId,
      pickupCode: code,
    );

    if (!mounted) return;
    setState(() {
      _loading = false;
      if (order == null) {
        _error = 'No matching ready order found for this stall';
      } else {
        _foundOrderId = order.orderId;
      }
    });
  }

  Future<void> _confirm() async {
    final id = _foundOrderId;
    if (id == null) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    final vendorService = context.read<VendorServiceFS>();
    final err = await vendorService.confirmCollection(id);

    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = err;
      if (err == null) _foundOrderId = null;
    });

    if (err == null) {
      _code.clear();
      _snack('Order collected successfully.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    Widget errorBanner() {
      if (_error == null) return const SizedBox.shrink();
      return AppCard(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.error_outline, color: scheme.error),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _error!,
                style: TextStyle(
                  color: scheme.error,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      );
    }

    Widget foundCard() {
      final id = _foundOrderId;
      if (id == null) return const SizedBox.shrink();

      return AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Order found',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Order ID: $id',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                const StatusChip(status: OrderStatus.ready),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Pickup Code: ${_code.text}',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _loading ? null : _confirm,
                icon: const Icon(Icons.verified),
                label: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    _loading ? 'Confirming...' : 'Confirm collection',
                    style: const TextStyle(fontWeight: FontWeight.w800),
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
        const SectionHeader(title: 'Enter pickup code'),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _code,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: '6-digit code',
                  hintText: 'e.g. 042391',
                  prefixIcon: Icon(Icons.password),
                ),
                onSubmitted: (_) => _loading ? null : _search(),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _loading ? null : _search,
                  icon: const Icon(Icons.search),
                  label: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      _loading ? 'Searching...' : 'Search order',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Only ready orders can be verified.',
                style: TextStyle(color: Colors.black54),
              ),
            ],
          ),
        ),
        errorBanner(),
        foundCard(),
        const SizedBox(height: 12),
      ],
    );
  }
}
