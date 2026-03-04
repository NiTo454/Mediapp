import 'package:flutter/material.dart';
import 'package:mediapp/components/my_app_bar.dart';
import 'package:mediapp/di/dependencia_injection.dart';
import 'package:mediapp/services/auth_service.dart';
import 'package:mediapp/ui/configuracion/opciones/enviados_pendientes/enviados.dart';
import 'package:mediapp/ui/configuracion/opciones/enviados_pendientes/pendientes.dart';

class EnviadosPendientesScreen extends StatefulWidget {
  final int initialIndex;
  const EnviadosPendientesScreen({super.key, this.initialIndex = 0});

  @override
  State<EnviadosPendientesScreen> createState() =>
      _EnviadosPendientesScreenState();
}

class _EnviadosPendientesScreenState extends State<EnviadosPendientesScreen> {
  final AuthService _authService = getIt<AuthService>();

  @override
  void initState() {
    super.initState();
    _authService.addListener(_onAuthChanged);
  }

  @override
  void dispose() {
    _authService.removeListener(_onAuthChanged);
    super.dispose();
  }

  void _onAuthChanged() => setState(() {});

  @override
  Widget build(BuildContext context) {
    // Esta versión está pensada para cuando la pantalla se inserta dentro de otro Scaffold (p.ej. desde menu.dart).
    // Pintamos la cabecera como widget y el contenido en un Expanded para evitar "ocultamiento" por appBar padre.
    return DefaultTabController(
      initialIndex: widget.initialIndex,
      length: 2,
      child: Column(
        children: [
          SafeArea(
            bottom: false,
            child: PreferredSize(
              preferredSize: const Size.fromHeight(kToolbarHeight + 48),
              child: MyAppBar(
                title: 'Mis Envíos',
                userName: _authService.userName ?? 'Usuario',
                userStatus: _authService.ConnectionStatus,
                // MyAppBar debe aceptar `bottom` o envolverlo con PreferredSize si no lo hace.
                bottom: TabBar(
                  indicatorColor: Theme.of(context).colorScheme.onPrimary,
                  labelColor: Theme.of(context).colorScheme.onPrimary,
                  unselectedLabelColor:
                      Theme.of(context).colorScheme.onPrimary.withOpacity(0.7),
                  tabs: const [
                    Tab(icon: Icon(Icons.cloud_upload_outlined), text: 'PENDIENTES'),
                    Tab(icon: Icon(Icons.cloud_done_outlined), text: 'ENVIADOS'),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: TabBarView(
              // NO const para que los hijos puedan usar el contexto dinámico
              children: [
                const PendientesScreen(),
                const EnviadosScreen(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
