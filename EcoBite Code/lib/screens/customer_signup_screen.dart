import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_router.dart';
import '../services_fs/auth_service_fs.dart';
import '../widgets/app_card.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/primary_button.dart';

class CustomerSignUpScreen extends StatefulWidget {
  const CustomerSignUpScreen({super.key});

  @override
  State<CustomerSignUpScreen> createState() => _CustomerSignUpScreenState();
}

class _CustomerSignUpScreenState extends State<CustomerSignUpScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _pw = TextEditingController();
  final _pw2 = TextEditingController();

  String? _error;
  bool _loading = false;

  bool _showPw = false;
  bool _showPw2 = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _pw.dispose();
    _pw2.dispose();
    super.dispose();
  }

  Future<void> _signup() async {
    final name = _name.text.trim();
    final email = _email.text.trim();
    final pw = _pw.text;
    final pw2 = _pw2.text;

    if (name.isEmpty || email.isEmpty || pw.isEmpty || pw2.isEmpty) {
      setState(() => _error = 'Please fill in all fields');
      return;
    }
    if (pw != pw2) {
      setState(() => _error = 'Passwords do not match');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    final auth = context.read<AuthServiceFS>();
    final err = await auth.signUpCustomer(
      name: name,
      email: email,
      password: pw,
    );

    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = err;
    });

    if (err == null && mounted) {
      Navigator.pushNamedAndRemoveUntil(
        context,
        AppRoutes.customerHome,
        (_) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Customer Sign Up',
      subtitle: 'Create an account to order and track',
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Create account',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 10),

                TextField(
                  controller: _name,
                  decoration: const InputDecoration(
                    labelText: 'Name',
                    prefixIcon: Icon(Icons.person),
                  ),
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 10),

                TextField(
                  controller: _email,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    prefixIcon: Icon(Icons.mail),
                  ),
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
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
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 10),

                TextField(
                  controller: _pw2,
                  decoration: InputDecoration(
                    labelText: 'Confirm password',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      onPressed: () => setState(() => _showPw2 = !_showPw2),
                      icon: Icon(
                        _showPw2 ? Icons.visibility_off : Icons.visibility,
                      ),
                    ),
                  ),
                  obscureText: !_showPw2,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _loading ? null : _signup(),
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
                  text: _loading ? 'Creating...' : 'Create account',
                  icon: Icons.person_add,
                  onPressed: _loading ? null : _signup,
                ),
              ],
            ),
          ),

          const SizedBox(height: 10),
          AppCard(
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Already have an account...',
                    style: TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.pushNamed(
                    context,
                    AppRoutes.login,
                    arguments: RouteArgsLogin(isVendor: false),
                  ),
                  child: const Text('Sign in'),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),
        ],
      ),
    );
  }
}
