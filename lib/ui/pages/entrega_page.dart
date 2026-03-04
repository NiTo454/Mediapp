import 'package:flutter/material.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:mediapp/app_routes.dart';
import 'package:mediapp/components/my_app_bar.dart';
import 'package:mediapp/di/dependencia_injection.dart';
import 'package:mediapp/services/auth_service.dart';

class EntregaPage extends StatefulWidget {
  const EntregaPage({super.key});

  @override
  State<EntregaPage> createState() => _EntregaPageState();
}

class _EntregaPageState extends State<EntregaPage> {
  final AuthService authService = getIt<AuthService>();

  @override
  void initState() {
    super.initState();
    authService.addListener(_onAuthChanged);
  }

  void _onAuthChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    authService.removeListener(_onAuthChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: MyAppBar(
        title: "Modo de Entrega",
        userName: authService.userName ?? 'Usuario',
        userStatus: authService.ConnectionStatus,
      ),
      body: const Column(
        children: [
          _Header(),
          Expanded(child: _OptionsSection()),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 32),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            colorScheme.primary.withAlpha(26),
            colorScheme.primary.withAlpha(13)
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        border: Border(
          bottom: BorderSide(
            color: colorScheme.outline.withAlpha(51),
            width: 1,
          ),
        ),
      ),
      child: Column(
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: colorScheme.primary,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: colorScheme.primary.withAlpha(77),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: const Icon(
              Icons.qr_code_scanner,
              color: Color.fromARGB(255, 255, 255, 255),
              size: 40,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            "Sistema de Entrega",
            style: (textTheme.headlineMedium ?? const TextStyle(fontSize: 28))
                .copyWith(
              fontWeight: FontWeight.bold,
              color: colorScheme.onSurface,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          Text(
            "Seleccione el modo de entrega para comenzar",
            style:
                (textTheme.bodyLarge ?? const TextStyle(fontSize: 16)).copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _OptionsSection extends StatelessWidget {
  const _OptionsSection();

  @override
  Widget build(BuildContext context) {
    return AnimationLimiter(
      child: GridView.count(
        crossAxisCount: 1,
        mainAxisSpacing: 20,
        crossAxisSpacing: 20,
        padding: const EdgeInsets.all(24),
        childAspectRatio: 2.5,
        children: AnimationConfiguration.toStaggeredList(
          duration: const Duration(milliseconds: 500),
          childAnimationBuilder: (widget) => SlideAnimation(
            verticalOffset: 50.0,
            child: ScaleAnimation(
              child: FadeInAnimation(child: widget),
            ),
          ),
          children: [
            _OptionCard(
              icon: Icons.person_outline_rounded,
              title: "Entrega Individual",
              description: "Escaneo de un solo recibo a la vez",
              onTap: () =>
                  Navigator.of(context).pushNamed(AppRoutes.entregaIndividual),
            ),
            _OptionCard(
              icon: Icons.apartment_rounded,
              title: "Entrega en Edificio",
              description: "Escaneo múltiple de recibos en un lugar",
              onTap: () =>
                  Navigator.of(context).pushNamed(AppRoutes.entregaEdificio),
            ),
          ],
        ),
      ),
    );
  }
}

class _OptionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final VoidCallback onTap;

  const _OptionCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    return Card(
      elevation: 4,
      shadowColor: colorScheme.primary.withAlpha(51),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: colorScheme.primary.withAlpha(26),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  color: colorScheme.primary,
                  size: 32,
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      title,
                      style: (textTheme.titleLarge ??
                              const TextStyle(fontSize: 20))
                          .copyWith(
                        fontWeight: FontWeight.bold,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      description,
                      style: (textTheme.bodyMedium ??
                              const TextStyle(fontSize: 14))
                          .copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                color: colorScheme.onSurfaceVariant.withAlpha(153),
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
