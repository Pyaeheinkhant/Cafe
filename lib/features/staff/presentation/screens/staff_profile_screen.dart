import 'package:flutter/material.dart';

import 'package:cafe_ordering_app/features/staff/domain/staff_session.dart';

/// Profile tab: who is signed in, which café, and sign-out / exit.
class StaffProfileScreen extends StatelessWidget {
  const StaffProfileScreen({super.key, required this.session, required this.onExit, this.onSignOut});

  final StaffSession session;
  final VoidCallback onExit;

  /// Null in demo mode (there is no real account to sign out of).
  final Future<void> Function()? onSignOut;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(
          child: Column(children: [
            ListTile(leading: const Icon(Icons.person), title: Text(session.displayName), subtitle: const Text('Staff member')),
            if (session.email != null) ListTile(leading: const Icon(Icons.email_outlined), title: Text(session.email!)),
            ListTile(leading: const Icon(Icons.storefront), title: Text(session.cafeName), subtitle: Text('Café ID: ${session.cafeId}')),
            ListTile(
              leading: Icon(session.isDemo ? Icons.science_outlined : Icons.verified_user_outlined),
              title: Text(session.isDemo ? 'Demo session (no authentication)' : 'Signed in with Firebase Authentication'),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(onPressed: onExit, icon: const Icon(Icons.arrow_back), label: const Text('Exit staff module')),
        if (onSignOut != null) ...[
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () async {
              await onSignOut!();
              if (context.mounted) onExit();
            },
            icon: const Icon(Icons.logout),
            label: const Text('Sign out'),
          ),
        ],
      ]),
    );
  }
}
