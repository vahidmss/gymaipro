import 'package:flutter/material.dart';
import 'package:gymaipro/auth/screens/smart_auth_screen.dart';

/// Compatibility entry point delegating to the unified [SmartAuthScreen].
class RegisterScreen extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) => const SmartAuthScreen();
}
