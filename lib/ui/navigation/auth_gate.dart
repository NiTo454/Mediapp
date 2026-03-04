import 'package:flutter/material.dart';
import 'package:mediapp/services/auth_service.dart';
import 'package:mediapp/ui/login_registro/login_ui.dart';
import 'package:mediapp/ui/login_registro/registro_ui.dart';
import 'package:mediapp/ui/navigation/main_navigator.dart';
import 'package:mediapp/ui/providers/bottom_nav_provider.dart';
import 'package:provider/provider.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final authService = context.watch<AuthService>();
    final navProvider = context.watch<BottomNavBarProvider>();

    if (authService.isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (!authService.isLoggedIn) {
      // AnimatedSwitcher para una transición suave entre Login y Registro
      return AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        transitionBuilder: (child, animation) {
          return FadeTransition(opacity: animation, child: child);
        },
        child: navProvider.showRegister
            ? PantallaRegistro(
                key: const ValueKey('RegisterScreen'), // Key para que AnimatedSwitcher funcione
                onLoginTap: () => navProvider.showLoginScreen(),
              )
            : PantallaLogin(
                key: const ValueKey('LoginScreen'), // Key para que AnimatedSwitcher funcione
                onRegisterTap: () => navProvider.showRegisterScreen(),
              ),
      );
    }

    // Si está logueado, muestra el navegador principal.
    return const MainNavigator();
  }
}