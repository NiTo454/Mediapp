// widgets/dialogs/sync_error_dialog.dart
import 'package:flutter/material.dart';
import '../../modelos/sync_modelo.dart';

class SyncErrorDialog extends StatelessWidget {
  final SyncResult syncResult;

  const SyncErrorDialog({super.key, required this.syncResult});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.error, color: Colors.orange),
          const SizedBox(width: 8),
          Text('Resultado de Sincronización'),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Procesados: ${syncResult.total} registros'),
            Text('Exitosos: ${syncResult.successful}'),
            Text('Fallidos: ${syncResult.failed}'),

            if (syncResult.hasErrors) ...[
              const SizedBox(height: 16),
              Text('Errores:', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              SizedBox(
                height: 150,
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: syncResult.errors.length,
                  itemBuilder: (context, index) {
                    final error = syncResult.errors[index];
                    return ListTile(
                      dense: true,
                      leading: Icon(
                        Icons.warning,
                        size: 16,
                        color: Colors.orange,
                      ),
                      title: Text('ID ${error.recordId}'),
                      subtitle: Text(error.message),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Cerrar'),
        ),
      ],
    );
  }
}
