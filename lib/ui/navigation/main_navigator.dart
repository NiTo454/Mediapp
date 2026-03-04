import 'package:flutter/material.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:mediapp/services/auth_service.dart';
import 'package:mediapp/ui/configuracion/menu.dart';
import 'package:mediapp/ui/configuracion/opciones/ayuda.dart';
import 'package:mediapp/ui/configuracion/opciones/enviados_pendientes/enviados.dart';
import 'package:mediapp/ui/configuracion/opciones/enviados_pendientes/pendientes.dart';
import 'package:mediapp/ui/configuracion/settings_pages.dart';
import 'package:mediapp/ui/navigation/app_bottom_navigation_bar.dart';
import 'package:mediapp/ui/navigation/page_index.dart';
import 'package:mediapp/ui/pages/adeudos.dart';
import 'package:mediapp/ui/pages/cortes.dart';
import 'package:mediapp/ui/pages/entrega_page.dart';
import 'package:mediapp/ui/pages/infraestructura.dart';
import 'package:mediapp/ui/pages/medidores.dart';
import 'package:mediapp/ui/pages/seguimiento_screen.dart';
import 'package:mediapp/ui/providers/bottom_nav_provider.dart';
import 'package:provider/provider.dart';

class MainNavigator extends StatefulWidget {
  const MainNavigator({super.key});

  @override
  State<MainNavigator> createState() => _MainNavigatorState();
}

class _MainNavigatorState extends State<MainNavigator> with WidgetsBindingObserver {
  // El PageController permite controlar el PageView programáticamente.
  late final PageController _pageController;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(
      initialPage: context.read<BottomNavBarProvider>().currentIndex.index,
    );
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    _pageController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    final service = FlutterBackgroundService();
    if (state == AppLifecycleState.resumed) {
      service.invoke('setAsForeground');
    } else if (state == AppLifecycleState.paused) {
      service.invoke('setAsBackground');
    }
  }

  /// Mapa que asocia cada PageIndex con su respectivo widget de pantalla.
  /// Esto centraliza la lógica de selección de pantalla.
  final Map<PageIndex, Widget> _screens = {
    PageIndex.medidor: const Medidores(datosQR: {}),
    PageIndex.cortes: const CortesFormWrapper(), // Usamos un Wrapper para el Provider
    PageIndex.infraestructura: const InfraestructuraFormWrapper(),
    PageIndex.recibos: const EntregaPage(),
    PageIndex.seguimiento: const SeguimientoScreen(),
    PageIndex.adeudos: const Adeudos(datosQR: {}),
    PageIndex.ayuda: const Ayudaconfiguracion(),
    PageIndex.pendientes: const PendientesScreen(),
    PageIndex.enviados: const EnviadosScreen(),
    // PageIndex.inicio y PageIndex.settings se manejan de forma especial.
  };

  @override
  Widget build(BuildContext context) {
    final authService = context.watch<AuthService>();
    final navProvider = context.watch<BottomNavBarProvider>();

    // El PageView es más eficiente para la navegación con BottomNavBar,
    // ya que mantiene el estado de las páginas.
    return Scaffold(
      body: PageView(
        controller: _pageController,
        // Deshabilitamos el deslizamiento para cambiar de página,
        // el control se hará exclusivamente desde la barra de navegación.
        physics: const NeverScrollableScrollPhysics(),
        children: [
          // El orden de las pantallas en esta lista debe coincidir con el
          // orden de los ítems en AppBottomNavigationBar.
          _getScreenForIndex(PageIndex.recibos, authService),
          _getScreenForIndex(PageIndex.medidor, authService),
          _getScreenForIndex(PageIndex.cortes, authService),
          _getScreenForIndex(PageIndex.adeudos, authService),
          _getScreenForIndex(PageIndex.inicio, authService),
          // Añadimos las pantallas que no están en la barra de navegación
          // para poder navegar a ellas mediante el provider.
          _getScreenForIndex(PageIndex.infraestructura, authService),
          _getScreenForIndex(PageIndex.seguimiento, authService),
          _getScreenForIndex(PageIndex.ayuda, authService),
          _getScreenForIndex(PageIndex.pendientes, authService),
          _getScreenForIndex(PageIndex.enviados, authService),
        ],
      ),
      bottomNavigationBar: AppBottomNavigationBar(
        currentIndex: navProvider.currentIndex,
        onTap: (index) {
          // Cuando se toca un ítem, actualizamos el provider y
          // animamos el PageView a la página correspondiente.
          navProvider.currentIndex = index;
          _pageController.jumpToPage(_getPageIndexInView(index));
        },
      ),
    );
  }

  /// Obtiene el índice correcto para el PageView basado en el PageIndex.
  int _getPageIndexInView(PageIndex index) {
    // Este orden debe coincidir con el PageView
    final pageOrder = [
      PageIndex.recibos,
      PageIndex.medidor,
      PageIndex.cortes,
      PageIndex.adeudos,
      PageIndex.inicio,
      PageIndex.infraestructura,
      PageIndex.seguimiento,
      PageIndex.ayuda,
      PageIndex.pendientes,
      PageIndex.enviados,
    ];
    return pageOrder.indexOf(index);
  }

  /// Devuelve el widget de pantalla correspondiente al PageIndex.
  Widget _getScreenForIndex(PageIndex index, AuthService authService) {
    if (index == PageIndex.inicio) {
      return MenuPrincipal(
        nombreUsuario: authService.userName ?? 'Usuario',
        alCerrarSesion: () async {
          await authService.logout();
        },
        onNavigate: (pageIndex) {
          if (pageIndex == PageIndex.settings) {
            Navigator.push(context,
                MaterialPageRoute(builder: (_) => SettingsPage(onLogout: authService.logout)));
          } else {
            context.read<BottomNavBarProvider>().currentIndex = pageIndex;
            _pageController.jumpToPage(_getPageIndexInView(pageIndex));
          }
        },
      );
    }
    return _screens[index] ?? const Center(child: Text("Página no encontrada"));
  }
}
