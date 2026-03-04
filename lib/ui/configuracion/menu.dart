import 'package:flutter/material.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart'
    show
        AnimationLimiter,
        AnimationConfiguration,
        SlideAnimation,
        FadeInAnimation;
import 'package:provider/provider.dart';
import 'package:mediapp/services/sync_provider.dart';
import 'package:mediapp/ui/navigation/page_index.dart';
import 'package:mediapp/app_routes.dart';

// --- Constantes del Menú ---

class ConstantesMenu {
  static const double tamanoIcono = 20.0;
  static const double tamanoContenedorIcono = 40.0;
  static const double radioBordeTarjeta = 12.0;
  static const Duration duracionAnimacion = Duration(milliseconds: 475);
  static const EdgeInsets rellenoItemMenu = EdgeInsets.all(12);
  static const EdgeInsets rellenoTituloSeccion =
      EdgeInsets.symmetric(vertical: 12, horizontal: 16);
  static const EdgeInsets margenItemMenu =
      EdgeInsets.symmetric(vertical: 4, horizontal: 12);
}

// --- Modelos de Datos para el Menú ---

/// Define la acción a realizar cuando se toca un ítem del menú.
typedef AccionMenu = void Function(BuildContext context);

/// Representa un solo ítem en el menú.
class _ItemMenu {
  final IconData icono;
  final String titulo;
  final String subtitulo;
  final AccionMenu alTocar;

  const _ItemMenu({
    required this.icono,
    required this.titulo,
    required this.subtitulo,
    required this.alTocar,
  });
}

/// Representa una sección en el menú, que contiene un título y una lista de ítems.
class _SeccionMenu {
  final String titulo;
  final List<_ItemMenu> items;

  const _SeccionMenu({
    required this.titulo,
    required this.items,
  });
}

// --- Widget del Menú ---

/// Menú principal de la aplicación con accesos rápidos y navegación completa.
class MenuPrincipal extends StatelessWidget {
  final VoidCallback? alCerrarSesion;
  final String nombreUsuario;
  final void Function(PageIndex) onNavigate;
  final int registrosGuardados;
  final bool cargando;

  const MenuPrincipal({
    super.key,
    this.alCerrarSesion,
    this.nombreUsuario = 'Usuario',
    required this.onNavigate,
    this.registrosGuardados = 0,
    this.cargando = false,
  });

  // --- Métodos Auxiliares ---

  void _mostrarDialogoProximamente(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Theme.of(context).dialogTheme.backgroundColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.update,
              color: Theme.of(context).colorScheme.primary,
              size: 48,
            ),
            const SizedBox(height: 16),
            Text(
              'Próximamente',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Esta funcionalidad estará disponible en la próxima actualización.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 14,
                  color: Theme.of(context)
                      .colorScheme
                      .onSurface
                      .withAlpha((0.7 * 255).round())),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }

  void _manejarNavegacion(BuildContext context, AccionMenu accion) {
    if (cargando) return;

    try {
      accion(context);
    } catch (e) {
      debugPrint('Error de navegación: $e');
      _mostrarErrorGeneral(context);
    }
  }

  Future<void> _ejecutarSincronizacion(BuildContext context) async {
    final syncProvider = Provider.of<SyncProvider>(context, listen: false);
    if (syncProvider.isSyncing) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Row(
          children: [
            CircularProgressIndicator(strokeWidth: 2),
            SizedBox(width: 16),
            Text('Sincronizando registros...'),
          ],
        ),
        duration: Duration(days: 1), // Se oculta manualmente
      ),
    );

    try {
      final resultado = await syncProvider.sync();
      if (!context.mounted) return; // Check right after the await
      ScaffoldMessenger.of(context).hideCurrentSnackBar();

      if (resultado.successful > 0) {
        // This check is now redundant because of the one above, but it's harmless.
        _mostrarExito(context,
            'Sincronización completada. ${resultado.successful} registros enviados.');
      } else if (resultado.failed > 0) {
        // This check is now redundant.
        _mostrarErrorGeneral(
            context, 'Error al sincronizar algunos registros.');
      } else {
        // This check is now redundant.
        _mostrarExito(context, 'No hay registros pendientes por sincronizar.');
      }
    } catch (e) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      if (!context.mounted) return;
      _mostrarErrorGeneral(context, 'Error al sincronizar registros.');
    }
  }

  // --- Método de Construcción ---

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquemaColor = tema.colorScheme;

    // --- Definición de Datos del Menú ---
    final List<_SeccionMenu> seccionesMenu = [
      _SeccionMenu(
        titulo: 'Escaneo y Registro',
        items: [
          _ItemMenu(
            icono: Icons.document_scanner,
            titulo: 'Escanear Recibo',
            subtitulo: 'QR de recibos de agua',
            alTocar: (ctx) => ctx.pushNamed(AppRoutes.entregaIndividual),
          ),
          _ItemMenu(
            icono: Icons.construction_outlined,
            titulo: 'Infraestructura',
            subtitulo: 'Evicencia de trabajo realizado',
            alTocar: (ctx) => onNavigate(PageIndex.infraestructura),
          ),
        ],
      ),
      _SeccionMenu(
        titulo: 'Reportes y Gestión',
        items: [
          _ItemMenu(
            icono: Icons.assignment_turned_in,
            titulo: 'Reportes Enviados',
            subtitulo: 'Historial de reportes',
            alTocar: (ctx) => onNavigate(PageIndex.enviados),
          ),
          _ItemMenu(
            icono: Icons.pending_actions,
            titulo: 'Reportes Pendientes',
            subtitulo: 'Por enviar al servidor',
            alTocar: (ctx) => onNavigate(PageIndex.pendientes),
          ),
          _ItemMenu(
            icono: Icons.map_outlined,
            titulo: 'Seguimiento en Tiempo Real',
            subtitulo: 'Ver mapa con registros y usuarios',
            alTocar: (ctx) => onNavigate(PageIndex.seguimiento), // Esto activará la solicitud de contraseña en MainNavigator
          ),
          _ItemMenu(
            icono: Icons.sync,
            titulo: 'Sincronizar ahora',
            subtitulo: 'Enviar datos guardados al servidor',
            alTocar: _ejecutarSincronizacion,
          ),
        ],
      ),
      _SeccionMenu(
        titulo: 'Configuración',
        items: [
          _ItemMenu(
            icono: Icons.settings,
            titulo: 'Configuración',
            subtitulo: 'Ajustes de la aplicación',
            alTocar: (ctx) => onNavigate(PageIndex.settings),
          ),
          _ItemMenu(
            icono: Icons.help_center,
            titulo: 'Ayuda',
            subtitulo: 'Centro de ayuda, política de privacidad',
            alTocar: (ctx) => onNavigate(PageIndex.ayuda),
          ),
        ],
      ),
    ];

    return Scaffold(
      backgroundColor: esquemaColor.surface,
      body: Column(
        children: [
          // Encabezado
          _construirEncabezadoCompacto(context, tema),

          // Indicador de Carga
          if (cargando) _construirIndicadorCarga(),

          // Lista del Menú
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(0),
              itemCount: seccionesMenu.length,
              itemBuilder: (context, index) {
                final seccion = seccionesMenu[index];

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Título de Sección
                    _construirTituloSeccion(seccion.titulo, context),
                    // Ítems del Menú
                    ...seccion.items.map((item) {
                      return _buildMenuItem(
                        context: context,
                        icon: item.icono,
                        title: item.titulo,
                        subtitle: item.subtitulo,
                        onTap: () => _manejarNavegacion(context, item.alTocar),
                        loading: cargando,
                      );
                    }),
                  ],
                );
              },
            ),
          ),

          // Botón de Cerrar Sesión
          _construirBotonCerrarSesionCompacto(context),
        ],
      ),
    );
  }

  void _mostrarExito(BuildContext context, String mensaje) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensaje),
        backgroundColor: Colors.green,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _mostrarErrorGeneral(BuildContext context, [String? mensaje]) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensaje ?? 'Error al navegar. Intente nuevamente.'),
        backgroundColor: Theme.of(context).colorScheme.error,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
    );
  }

  // --- Widgets de Construcción de UI ---

  Widget _construirEncabezadoCompacto(BuildContext context, ThemeData tema) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
      decoration: BoxDecoration(
        color: tema.colorScheme.primary,
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(20),
          bottomRight: Radius.circular(20),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha((0.2 * 255).round()),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.water_drop,
                    size: 24,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 12),
                const Text(
                  'MediApp',
                  style: TextStyle(
                    fontSize: 24,
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              'Hola, $nombreUsuario',
              style: TextStyle(
                fontSize: 16,
                color: Colors.white.withAlpha((0.95 * 255).round()),
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(
                  Icons.save,
                  size: 14,
                  color: Colors.white.withAlpha((0.9 * 255).round()),
                ),
                const SizedBox(width: 6),
                Text(
                  '$registrosGuardados registros guardados',
                  style: TextStyle(
                      fontSize: 13,
                      color: Colors.white.withAlpha((0.9 * 255).round())),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _construirIndicadorCarga() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 8),
      child: Column(
        children: [
          SizedBox(height: 8),
          LinearProgressIndicator(),
          SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _construirTituloSeccion(String titulo, BuildContext context) {
    return Padding(
      padding: ConstantesMenu.rellenoTituloSeccion,
      child: Text(
        titulo,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }

  Widget _buildMenuItem({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    required bool loading,
  }) {
    return ListTile(
      leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.arrow_forward_ios, size: 16),
      onTap: loading ? null : onTap,
      enabled: !loading,
    );
  }

  Widget _construirBotonCerrarSesionCompacto(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          icon: const Icon(Icons.logout),
          label: const Text('Cerrar Sesión'),
          onPressed: cargando ? null : alCerrarSesion,
          style: ElevatedButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.primary,
            foregroundColor: Theme.of(context).colorScheme.onPrimary,
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ),
    );
  }
}

// --- Extensión para Navegación más Limpia ---

extension ContextoNavegacion on BuildContext {
  void pushNamed(String ruta) {
    Navigator.of(this).pushNamed(ruta);
  }
}
