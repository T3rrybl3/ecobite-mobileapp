import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_router.dart';
import '../services_fs/auth_service_fs.dart';
import '../widgets/app_card.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/primary_button.dart';

class LoginScreen extends StatefulWidget {
  final bool isVendor;
  const LoginScreen({super.key, required this.isVendor});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _pw = TextEditingController();

  String? _error;
  bool _loading = false;
  bool _showPw = false;

  Future<void> _login() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    final auth = context.read<AuthServiceFS>();
    final email = _email.text.trim();
    final pw = _pw.text;

    String? err;
    if (widget.isVendor) {
      err = await auth.loginVendor(email, pw);
      if (err == null && mounted) {
        Navigator.pushNamedAndRemoveUntil(
          context,
          AppRoutes.vendorDashboard,
          (_) => false,
        );
      }
    } else {
      err = await auth.loginCustomer(email, pw);
      if (err == null && mounted) {
        Navigator.pushNamedAndRemoveUntil(
          context,
          AppRoutes.customerHome,
          (_) => false,
        );
      }
    }

    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = err;
    });
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.isVendor ? 'Vendor Login' : 'Customer Login';

    return AppScaffold(
      title: title,
      subtitle: widget.isVendor ? 'Queue management' : 'Order and track',
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Sign in',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _email,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    prefixIcon: Icon(Icons.mail),
                  ),
                  keyboardType: TextInputType.emailAddress,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _pw,
                  decoration: InputDecoration(
                    labelText: 'Password',
                    prefixIcon: const Icon(Icons.lock),
                    suffixIcon: IconButton(
                      onPressed: () => setState(() => _showPw = !_showPw),
                      icon: Icon(
                        _showPw ? Icons.visibility_off : Icons.visibility,
                      ),
                    ),
                  ),
                  obscureText: !_showPw,
                ),
                const SizedBox(height: 12),
                if (_error != null)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.error.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                PrimaryButton(
                  text: _loading ? 'Logging in...' : 'Login',
                  icon: Icons.login,
                  onPressed: _loading ? null : _login,
                ),
              ],
            ),
          ),
          if (!widget.isVendor) ...[
            const SizedBox(height: 10),
            AppCard(
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'New customer...',
                      style: TextStyle(fontWeight: FontWeight.w900),
                    ),
                  ),
                  TextButton(
                    onPressed: () =>
                        Navigator.pushNamed(context, AppRoutes.customerSignUp),
                    child: const Text('Create account'),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}
