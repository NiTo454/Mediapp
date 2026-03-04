// widgets/configuracion/biometric_setting.dart
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import '../../services/biometria_servicio.dart';
import '../../modelos/modelo_biometrico.dart';

/// Un widget que muestra el estado de la configuración biométrica y permite al usuario cambiarla.
///
/// Este es un widget sin estado que depende de que se le proporcionen los datos
/// y los callbacks necesarios desde un widget padre con estado (como `SettingsPage`).
class BiometricSetting extends StatelessWidget {
  final BiometricService biometricService;
  final BiometricAvailability availability;
  final bool isEnabled;
  final bool isLoading;
  final ValueChanged<bool> onChanged;

  const BiometricSetting({
    super.key,
    required this.biometricService,
    required this.availability,
    required this.isEnabled,
    required this.isLoading,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return _buildLoadingSetting();
    }

    if (!availability.isAvailable) {
      return _buildUnavailableSetting();
    }

    return _buildBiometricSwitch();
  }

  Widget _buildLoadingSetting() {
    return const ListTile(
      leading: Icon(Icons.fingerprint),
      title: Text('Autenticación con Huella'),
      subtitle: Text('Verificando disponibilidad...'),
      trailing: Padding(
        padding: EdgeInsets.only(right: 12.0),
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
    );
  }

  Widget _buildUnavailableSetting() {
    return const ListTile(
      leading: Icon(Icons.fingerprint, color: Colors.grey),
      title: Text('Autenticación con Huella'),
      subtitle: Text('No disponible en este dispositivo'),
      trailing: Icon(Icons.error_outline, color: Colors.grey, size: 20),
    );
  }

  Widget _buildBiometricSwitch() {
    return Builder(
      builder: (context) {
        final colorScheme = Theme.of(context).colorScheme;
        return ListTile(
          leading: Icon(Icons.fingerprint, color: colorScheme.primary),
          title: const Text('Autenticación con Huella'),
          subtitle: Text(
            isEnabled
                ? 'Activada - Requerir huella al reanudar'
                : 'Desactivada',
          ),
          trailing: CupertinoSwitch(
            value: isEnabled,
            onChanged: onChanged,
            activeTrackColor: colorScheme.primary,
          ),
        );
      },
    );
  }
}
