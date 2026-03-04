import 'package:flutter/foundation.dart';
import 'package:mediapp/modelos/sync_modelo.dart';
import 'package:mediapp/services/sync_servicio.dart'; // Asegúrate que la ruta sea correcta. Puede ser 'services/sync_service.dart'

class SyncProvider with ChangeNotifier {
  bool _isSyncing = false;
  bool get isSyncing => _isSyncing;

  // Nuevo: Notificador para cuando la sincronización se completa.
  final ValueNotifier<int> _syncCompletedNotifier = ValueNotifier(0);
  ValueNotifier<int> get syncCompletedNotifier => _syncCompletedNotifier;

  Future<SyncResult> sync() async {
    if (_isSyncing) return SyncResult.empty(); // Already syncing

    _isSyncing = true;
    notifyListeners();

    SyncResult result;
    try {
      result = await SyncServicio.syncPendingRecords();
      // Notificar que la sincronización ha terminado.
      // Incrementamos el valor para asegurar que los listeners reaccionen.
      _syncCompletedNotifier.value++;
      return result; // Devolver el resultado
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }
}
