import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../customer/presentation/customer_page.dart';
import '../../owner/presentation/owner_page.dart';
import '../../staff/presentation/screens/staff_entry.dart';
import '../../../shared/presentation/error_page.dart';
import 'sign_in_page.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final Stream<User?> _authStream =
      FirebaseAuth.instance.authStateChanges();

  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
    stream: _authStream,
    builder: (context, auth) {
      if (auth.connectionState == ConnectionState.waiting) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      final user = auth.data;
      if (user == null) return const SignInPage();
      return _RoleGate(key: ValueKey(user.uid), user: user);
    },
  );
}

class _RoleGate extends StatefulWidget {
  const _RoleGate({super.key, required this.user});

  final User user;

  @override
  State<_RoleGate> createState() => _RoleGateState();
}

class _RoleGateState extends State<_RoleGate> {
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _profileStream =
      FirebaseFirestore.instance
          .collection('users')
          .doc(widget.user.uid)
          .snapshots();

  @override
  Widget build(BuildContext context) =>
      StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: _profileStream,
        builder: (context, profile) {
          if (profile.connectionState == ConnectionState.waiting) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          if (profile.hasError) {
            return ErrorPage(message: profile.error.toString());
          }
          if (!profile.hasData || !profile.data!.exists) {
            return const Scaffold(
              body: Center(child: Text('Setting up your account…')),
            );
          }
          final role = profile.data!.data()?['role'] as String? ?? 'customer';
          if (role == 'customer') {
            return CustomerPage(user: widget.user);
          }
          if (role == 'owner') return OwnerPage(user: widget.user);
          if (role == 'staff') {
            return const StaffEntryPage();
          }
          return const ErrorPage(message: 'Unknown account role.');
        },
      );
}
