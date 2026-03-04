import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mediapp/di/dependencia_injection.dart';
import 'package:mediapp/services/api_service.dart';
import 'package:mediapp/modelos/registro_enviado_modelo.dart';
import 'package:mediapp/services/sync_provider.dart';
import 'package:provider/provider.dart';
import 'string_extension.dart';

class EnviadosScreen extends StatefulWidget {
  const EnviadosScreen({super.key});

  @override
  State<EnviadosScreen> createState() => _EnviadosScreenState();
}

class _EnviadosScreenState extends State<EnviadosScreen> {
  final ServicioApi _apiService = getIt<ServicioApi>();
  final ValueNotifier<int> _reloadNotifier = ValueNotifier(0);
  late final SyncProvider _syncProvider; // Declaramos como late final

  @override
  void initState() {
    super.initState();
    // Registrar el listener una sola vez después del primer frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncProvider = Provider.of<SyncProvider>(context, listen: false); // Inicializamos aquí
      _syncProvider.syncCompletedNotifier.addListener(_recargarEnviados);
    });
  }

  @override
  void dispose() {
    // Quitar el listener al destruir
    // Ya no es necesario el try-catch, _syncProvider está garantizado de ser inicializado.
    _syncProvider.syncCompletedNotifier.removeListener(_recargarEnviados);
    _reloadNotifier.dispose();
    super.dispose();
  }

  void _recargarEnviados() {
    if (mounted) _reloadNotifier.value++;
  }

  Future<List<RegistroEnviado>> _fetchEnviados() async {
    final mapas = await _apiService.obtenerRegistrosEnviados();
    return mapas.map((map) => RegistroEnviado.fromMap(map)).toList();
  }

  IconData _getIconForType(String tipo) {
    switch (tipo.toLowerCase()) {
      case 'corte':
        return Icons.cut_outlined;
      case 'entrega_individual':
        return Icons.person_outline;
      case 'entrega_edificio':
        return Icons.apartment_outlined;
      case 'medidor':
        return Icons.speed_outlined;
      case 'infraestructura':
        return Icons.construction_outlined;
      case 'notificacion':
        return Icons.note_alt_outlined;
      default:
        return Icons.cloud_done_outlined;
    }
  }

  String _formatTipo(String tipo) {
    switch (tipo.toLowerCase()) {
      case 'corte':
        return 'Corte';
      case 'entrega_individual':
        return 'Entrega Individual';
      case 'entrega_edificio':
        return 'Entrega Edificio';
      case 'medidor':
        return 'Medidor';
      case 'infraestructura':
        return 'Infraestructura';
      case 'notificacion':
        return 'Notificación';
      default:
        return tipo.capitalize();
    }
  }

  void _mostrarDetalles(BuildContext context, RegistroEnviado item) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_formatTipo(item.tipo)),
        content: SingleChildScrollView(
          child: ListBody(
            children: item.entries.map((e) {
              if (e.key.contains('_path')) return const SizedBox.shrink();
              final value = e.value is List ? (e.value as List).join(', ') : e.value.toString();
              return _buildDetailRow(e.key, value);
            }).toList(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cerrar')),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String key, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: RichText(
        text: TextSpan(
          style: DefaultTextStyle.of(context).style,
          children: <TextSpan>[
            TextSpan(text: '${key.replaceAll('_', ' ').capitalize()}: ', style: const TextStyle(fontWeight: FontWeight.bold)),
            TextSpan(text: value),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Usamos ValueListenable para forzar recarga cuando SyncProvider notifique
    return ValueListenableBuilder<int>(
      valueListenable: _reloadNotifier,
      builder: (context, _, __) => FutureBuilder<List<RegistroEnviado>>(
        future: _fetchEnviados(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error al cargar enviados: ${snapshot.error}'));
          }

          final enviados = snapshot.data ?? [];
          if (enviados.isEmpty) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.cloud_done_outlined, size: 60, color: Colors.grey),
                  SizedBox(height: 16),
                  Text('¡Todo sincronizado!', style: TextStyle(fontSize: 18)),
                  Text('No hay registros enviados.', style: TextStyle(color: Colors.grey)),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () async {
              _reloadNotifier.value++;
            },
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: enviados.length,
              separatorBuilder: (_, __) => const SizedBox(height: 6),
              itemBuilder: (context, index) {
                final item = enviados[index];
                final fecha = item.fechaRegistro;
                return Card(
                  margin: const EdgeInsets.symmetric(horizontal: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 2,
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                    leading: CircleAvatar(
                      backgroundColor: Theme.of(context).colorScheme.primary.withOpacity(0.1),
                      child: Icon(_getIconForType(item.tipo), color: Theme.of(context).colorScheme.primary),
                    ),
                    title: Text(_formatTipo(item.tipo), style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(item.subtitulo, maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: Text(
                      fecha != null ? DateFormat('dd/MM/yy\nHH:mm').format(fecha) : '',
                      textAlign: TextAlign.right,
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    onTap: () => _mostrarDetalles(context, item),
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
