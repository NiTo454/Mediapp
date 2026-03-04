import 'package:flutter/material.dart';
import 'package:mediapp/services/registro_local_service.dart';
import 'package:mediapp/services/sync_provider.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'string_extension.dart';

class PendientesScreen extends StatefulWidget {
  const PendientesScreen({super.key});

  @override
  State<PendientesScreen> createState() => _PendientesScreenState();
}

class _PendientesScreenState extends State<PendientesScreen> {
  // Usamos un ValueNotifier para controlar la recarga.
  final ValueNotifier<int> _reloadNotifier = ValueNotifier(0);
  // Guardamos la instancia del provider para usarla de forma segura en dispose() y otros métodos.
  late final SyncProvider _syncProvider; // Declaramos como late final

  @override
  void initState() {
    super.initState();
    // Registrar el listener una sola vez después del primer frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Usamos `listen: false` porque estamos en initState.
      _syncProvider = Provider.of<SyncProvider>(context, listen: false);
      _syncProvider.syncCompletedNotifier.addListener(_recargarPendientes);
    });
  }

  @override
  void dispose() {
    // Solo removemos el listener si el provider fue inicializado.
    _syncProvider?.syncCompletedNotifier.removeListener(_recargarPendientes);
    _reloadNotifier.dispose();
    super.dispose();
  }

  void _recargarPendientes() {
    // Dispara una recarga incrementando el notificador.
    if (mounted) _reloadNotifier.value++;
  }

  Future<List<Map<String, dynamic>>> _cargarPendientes() async {
    final List<Map<String, dynamic>> todosLosPendientes = [];

    // Cargar cada tipo de registro y añadirlo a la lista general
    final cortes = await RegistroLocalService.obtenerCortes();
    todosLosPendientes.addAll(cortes.map((c) => {...c, 'tipo': 'Corte'}));

    final entregasInd =
        await RegistroLocalService.obtenerEntregasIndividuales();
    todosLosPendientes
        .addAll(entregasInd.map((e) => {...e, 'tipo': 'Entrega Individual'}));

    final entregasEdi = await RegistroLocalService.obtenerEntregasEdificio();
    todosLosPendientes
        .addAll(entregasEdi.map((e) => {...e, 'tipo': 'Entrega Edificio'}));

    final medidores = await RegistroLocalService.obtenerMedidores();
    todosLosPendientes.addAll(medidores.map((m) => {...m, 'tipo': 'Medidor'}));

    final infra = await RegistroLocalService.obtenerInfraestructuras();
    todosLosPendientes
        .addAll(infra.map((i) => {...i, 'tipo': 'Infraestructura'}));

    final notificaciones = await RegistroLocalService.obtenerNotificaciones();
    todosLosPendientes
        .addAll(notificaciones.map((n) => {...n, 'tipo': 'Notificación'}));

    // Ordenar por fecha de registro (más reciente primero)
    todosLosPendientes.sort((a, b) {
      final dateA = DateTime.tryParse(a['datos']['fecha_registro'] ?? '');
      final dateB = DateTime.tryParse(b['datos']['fecha_registro'] ?? '');
      if (dateA == null || dateB == null) return 0;
      return dateB.compareTo(dateA);
    });

    return todosLosPendientes;
  }

  // Función para obtener un ícono representativo según el tipo
  IconData _getIconForType(String tipo) {
    switch (tipo) {
      case 'Corte':
        return Icons.cut_outlined;
      case 'Entrega Individual':
        return Icons.person_outline;
      case 'Entrega Edificio':
        return Icons.apartment_outlined;
      case 'Medidor':
        return Icons.speed_outlined;
      case 'Infraestructura':
        return Icons.construction_outlined;
      case 'Notificación':
        return Icons.note_alt_outlined;
      default:
        return Icons.pending_actions;
    }
  }

  // Función para obtener un subtítulo descriptivo
  String _getSubtitle(Map<String, dynamic> item) {
    final datos = item['datos'] as Map<String, dynamic>;
    switch (item['tipo']) {
      case 'Corte':
        return 'Cuenta: ${datos['numero_cuenta'] ?? 'N/A'}';
      case 'Entrega Individual':
        return 'Cuenta: ${datos['cuenta'] ?? 'N/A'}';
      case 'Entrega Edificio':
        return 'Múltiples cuentas';
      case 'Medidor':
        return 'Cuenta: ${datos['cuenta'] ?? 'N/A'} - Medidor: ${datos['medidor'] ?? 'N/A'}';
      case 'Infraestructura':
        return datos['descripcion']?.substring(
                0, (datos['descripcion'] as String).length > 40 ? 40 : null) ??
            'Sin descripción';
      case 'Notificación':
        return 'Observación: ${datos['observaciones'] ?? 'N/A'}';
      default:
        return 'ID: ${item['id']}';
    }
  }

  void _mostrarDetalles(BuildContext context, Map<String, dynamic> item) {
    final datos = item['datos'] as Map<String, dynamic>;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Detalles de "${item['tipo']}"'),
        content: SingleChildScrollView(
          child: ListBody(
            children: datos.entries.map((entry) {
              // Omitir la ruta de la foto para no mostrarla como texto largo
              if (entry.key.toString().contains('_path')) {
                return const SizedBox.shrink();
              }
              // Formatear listas para que sean legibles
              if (entry.value is List) {
                final listString = (entry.value as List).join(', ');
                return _buildDetailRow(entry.key, listString);
              }
              return _buildDetailRow(entry.key, entry.value.toString());
            }).toList(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  Future<bool> _confirmarEliminacion(BuildContext context) async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Confirmar Eliminación'),
            content: const Text(
                '¿Estás seguro de que quieres eliminar este registro pendiente?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Cancelar'),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                style: TextButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error),
                child: const Text('Eliminar'),
              ),
            ],
          ),
        ) ??
        false;
  }

  void _mostrarSnackBarEliminado(BuildContext context, String mensaje) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensaje),
        backgroundColor: Colors.green,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _eliminarPendiente(int id, String tipo) async {
    // Esta función ahora solo se encarga de la lógica de borrado.
    // La confirmación se hace en `confirmDismiss`.
    try {
      switch (tipo) {
        case 'Corte':
          await RegistroLocalService.eliminarCorte(id);
          break;
        case 'Entrega Individual':
          await RegistroLocalService.eliminarEntregaIndividual(id);
          break;
        case 'Entrega Edificio':
          await RegistroLocalService.eliminarEntregaEdificio(id);
          break;
        case 'Medidor':
          await RegistroLocalService.eliminarMedidor(id);
          break;
        case 'Infraestructura':
          await RegistroLocalService.eliminarInfraestructura(id);
          break;
        case 'Notificación':
          await RegistroLocalService.eliminarNotificacion(id);
          break;
      }

      if (!mounted) return;
      _mostrarSnackBarEliminado(context, 'Registro eliminado');

      // No es necesario recargar toda la lista, el Dismissible ya quita el elemento visualmente.
      // Si quieres asegurarte de que el estado esté 100% sincronizado, puedes dejar _recargarPendientes().
      // Pero para una mejor experiencia de usuario, es mejor no recargar.
      // _recargarPendientes();
    } catch (e) {
      if (!mounted) return;
      _mostrarSnackBarEliminado(context, 'Error al eliminar: $e');
    }
  }

  Widget _buildDetailRow(String key, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: RichText(
        text: TextSpan(
          style: DefaultTextStyle.of(context).style,
          children: <TextSpan>[
            TextSpan(
                text: '${key.replaceAll('_', ' ').capitalize()}: ',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            TextSpan(text: value),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: _reloadNotifier,
      builder: (context, _, __) => FutureBuilder<List<Map<String, dynamic>>>(
        future: _cargarPendientes(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Text('Error al cargar pendientes: ${snapshot.error}'),
            );
          }

          // Usar la variable de estado para poder modificarla
          final pendientes = snapshot.data ?? [];

          if (pendientes.isEmpty) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.cloud_done_outlined, size: 60, color: Colors.grey),
                  SizedBox(height: 16),
                  Text('¡Todo sincronizado!', style: TextStyle(fontSize: 18)),
                  Text('No hay registros pendientes.',
                      style: TextStyle(color: Colors.grey)),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () async {
              _reloadNotifier.value++;
            },
            child: ListView.builder(
              itemCount: pendientes.length,
              itemBuilder: (context, index) {
                final item = pendientes[index];
                final datos = item['datos'] as Map<String, dynamic>;
                final fechaRegistro =
                    DateTime.tryParse(datos['fecha_registro'] ?? '');

                return Dismissible(
                  key: Key(item['id'].toString()),
                  confirmDismiss: (direction) => _confirmarEliminacion(context),
                  direction: DismissDirection.endToStart,
                  onDismissed: (direction) {
                    _eliminarPendiente(
                        item['id'] as int, item['tipo'] as String);
                    // Remove the item from the list to avoid errors
                    setState(() {
                      pendientes.removeAt(index);
                    });
                  },
                  background: Container(
                    color: Colors.red,
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: const Icon(Icons.delete, color: Colors.white),
                  ),
                  child: Card(
                    elevation: 2,
                    margin:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                          vertical: 8, horizontal: 16),
                      leading: CircleAvatar(
                        backgroundColor: Theme.of(context)
                            .colorScheme
                            .primary
                            .withOpacity(0.1),
                        child: Icon(_getIconForType(item['tipo'] as String),
                            color: Theme.of(context).colorScheme.primary),
                      ),
                      title: Text(item['tipo'] as String,
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(_getSubtitle(item),
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      trailing: Text(
                        fechaRegistro != null
                            ? DateFormat('dd/MM/yy\nHH:mm')
                                .format(fechaRegistro)
                            : '',
                        textAlign: TextAlign.right,
                        style:
                            const TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                      onTap: () => _mostrarDetalles(context, item),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
