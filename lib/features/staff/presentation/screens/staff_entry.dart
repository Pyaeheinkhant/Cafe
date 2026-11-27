import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'package:cafe_ordering_app/features/staff/data/firestore_staff_repository.dart';
import 'package:cafe_ordering_app/features/staff/data/in_memory_staff_repository.dart';
import 'package:cafe_ordering_app/features/staff/domain/staff_models.dart';
import 'package:cafe_ordering_app/features/staff/domain/staff_session.dart';
import 'package:cafe_ordering_app/features/staff/presentation/screens/staff_shell.dart';
import 'package:cafe_ordering_app/features/staff/presentation/widgets/staff_widgets.dart';

/// The ONLY Staff Module widget referenced from the shared main.dart.
/// A card on the Customer profile page that opens the staff entry flow.
/// (Temporary integration point – replace with role-based routing after login.)
class StaffEntryTile extends StatelessWidget {
  const StaffEntryTile({super.key});

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          leading: const Icon(Icons.badge_outlined),
          title: const Text('Café staff'),
          subtitle: const Text('Open the Staff Module (staff accounts only)'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const StaffEntryPage())),
        ),
      );
}

bool _firebaseReady() {
  try {
    return Firebase.apps.isNotEmpty;
  } catch (_) {
    return false;
  }
}

/// Chooses between real (Firebase) mode and the development demo mode.
class StaffEntryPage extends StatelessWidget {
  const StaffEntryPage({super.key});

  @override
  Widget build(BuildContext context) {
    if (_firebaseReady()) return const _FirebaseGate();
    return Scaffold(
      appBar: AppBar(title: const Text('Staff Module')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const Card(
          color: Color(0xfffff3cd),
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Firebase is not initialised in this build, so staff sign-in and the live database are unavailable.\n\n'
              'You can open a DEVELOPMENT-ONLY demo that uses sample data held in memory. '
              'It has no authentication and saves nothing to Firebase.',
            ),
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          icon: const Icon(Icons.science_outlined),
          label: const Text('Open demo mode (development only)'),
          onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
            builder: (_) => StaffShell(
              repository: InMemoryStaffRepository.demo(),
              session: const StaffSession(uid: 'demo-staff', displayName: 'Demo Staff', cafeId: 'c1', cafeName: 'Brew & Bloom', isDemo: true),
            ),
          )),
        ),
      ]),
    );
  }
}

/// Signed-out -> login form. Signed-in -> verify role from Firestore.
class _FirebaseGate extends StatelessWidget {
  const _FirebaseGate();

  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(body: LoadingState());
          }
          final user = snapshot.data;
          if (user == null) return const _StaffLoginForm();
          return _RoleCheck(key: ValueKey(user.uid), user: user);
        },
      );
}

class _StaffLoginForm extends StatefulWidget {
  const _StaffLoginForm();
  @override
  State<_StaffLoginForm> createState() => _StaffLoginFormState();
}

class _StaffLoginFormState extends State<_StaffLoginForm> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(email: _email.text.trim(), password: _password.text);
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        setState(() => _error = e.code == 'network-request-failed'
            ? 'No internet connection.'
            : 'Sign-in failed. Check your email and password.');
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Sign-in failed. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Staff sign-in')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          TextField(controller: _email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          TextField(controller: _password, obscureText: true, decoration: const InputDecoration(labelText: 'Password', border: OutlineInputBorder())),
          if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: const TextStyle(color: Color(0xffb3261e)))),
          const SizedBox(height: 16),
          FilledButton(onPressed: _busy ? null : _signIn, child: Text(_busy ? 'Signing in…' : 'Sign in')),
        ]),
      );
}

/// Reads `users/{uid}` (trusted backend data) and only opens the shell when
/// role == 'staff' and a cafeId is assigned. The role is never taken from the UI.
class _RoleCheck extends StatefulWidget {
  const _RoleCheck({super.key, required this.user});
  final User user;
  @override
  State<_RoleCheck> createState() => _RoleCheckState();
}

class _RoleCheckState extends State<_RoleCheck> {
  late final Future<StaffSession> _session = _load();

  Future<StaffSession> _load() async {
    try {
      final db = FirebaseFirestore.instance;
      final userDoc = await db.collection('users').doc(widget.user.uid).get();
      final data = userDoc.data();
      if (data == null || data['role'] != 'staff') {
        throw const StaffException('This account does not have staff access.');
      }
      final cafeId = '${data['cafeId'] ?? ''}';
      if (cafeId.isEmpty) throw const StaffException('Your staff account is not assigned to a café yet.');
      final cafeDoc = await db.collection('cafes').doc(cafeId).get();
      return StaffSession(
        uid: widget.user.uid,
        displayName: '${data['displayName'] ?? data['name'] ?? widget.user.email ?? 'Staff'}',
        email: widget.user.email,
        cafeId: cafeId,
        cafeName: '${cafeDoc.data()?['name'] ?? cafeId}',
      );
    } on FirebaseException catch (e) {
      throw StaffException(e.code == 'permission-denied'
          ? 'You do not have permission to open the Staff Module.'
          : 'Could not verify your account. Check your connection and try again.');
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<StaffSession>(
        future: _session,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) return const Scaffold(body: LoadingState());
          if (snapshot.hasError) {
            return Scaffold(
              appBar: AppBar(title: const Text('Staff access')),
              body: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  ErrorState(message: describeError(snapshot.error)),
                  OutlinedButton(onPressed: () => FirebaseAuth.instance.signOut(), child: const Text('Sign out')),
                ]),
              ),
            );
          }
          return StaffShell(
            repository: FirestoreStaffRepository(FirebaseFirestore.instance),
            session: snapshot.data!,
            onSignOut: () => FirebaseAuth.instance.signOut(),
          );
        },
      );
}
