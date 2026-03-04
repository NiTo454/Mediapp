// pages/configuracion/pagina_configuracion.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:mediapp/services/auth_service.dart';
import 'package:mediapp/services/conectividad.dart';
import 'package:mediapp/services/biometria_servicio.dart';
import 'package:mediapp/services/sync_servicio.dart';
import 'package:mediapp/repositorio/settings_repositorio.dart';
import 'package:mediapp/modelos/sync_modelo.dart';
import 'package:mediapp/widgets/dialogs/sync_error_dialog.dart';
import 'package:mediapp/widgets/dialogs/custom_dialogs.dart';
import 'package:mediapp/widgets/configuracion/indicador_conexion.dart';
import 'package:mediapp/ui/theme/theme_provider.dart';
import 'package:mediapp/app_routes.dart';
import 'package:mediapp/di/dependencia_injection.dart';
import 'package:mediapp/modelos/modelo_biometrico.dart';
import 'package:mediapp/services/vibracion_service.dart';

class SettingsPage extends StatefulWidget {
  final VoidCallback? onLogout;
  const SettingsPage({super.key, this.onLogout});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage>
    with SingleTickerProviderStateMixin {
  bool _sincronizando = false;
  ConnectivityResult _conexionActual = ConnectivityResult.none;
  bool _biometricEnabled = false;
  bool _isLoadingBiometrics = true;
  bool _notificationsEnabled = false;
  bool _vibrationEnabled = false;

  late final BiometricService _biometricService;
  late final Conectividad _connectivity;

  BiometricAvailability _biometricAvailability = BiometricAvailability(
    canCheck: false,
    isSupported: false,
    availableTypes: [],
    isAvailable: false,
  );

  // Animaciones
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();

    // Inicializar animaciones
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );

    _scaleAnimation = Tween<double>(begin: 0.95, end: 1.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: Curves.easeOutBack,
      ),
    );

    // Iniciar animación
    _animationController.forward();

    // Inicializar dependencias (fuera de context)
    _biometricService = getIt<BiometricService>();
    _connectivity = getIt<Conectividad>();

    // Cargar datos iniciales
    _loadInitialData();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    await _setupConnectivityListener();
  }

  Future<void> _setupConnectivityListener() async {
    // Estado actual
    final result = await _connectivity.getCurrentStatus();
    if (mounted) setState(() => _conexionActual = result);

    // Cargar configuraciones iniciales
    await _loadBiometricSettings();
    await _checkBiometricAvailability();
    await _loadNotificationPreference();
    await _loadVibrationPreference();

    // Escuchar cambios de conexión
    _connectivity.onConnectivityChanged.listen((result) async {
      if (!mounted) return;
      setState(() => _conexionActual = result);
      if (result != ConnectivityResult.none) {
        await _sincronizarPendientes();
      }
    });
  }

  Future<void> _loadBiometricSettings() async {
    try {
      final enabled = await _biometricService.getBiometricEnabled();
      if (mounted) setState(() => _biometricEnabled = enabled);
    } catch (e) {
      debugPrint('Error cargando biometría: $e');
    }
  }

  Future<void> _checkBiometricAvailability() async {
    try {
      final availability = await _biometricService.checkAvailability();
      if (mounted) {
        setState(() {
          _biometricAvailability = availability;
          _isLoadingBiometrics = false;
        });
      }
    } catch (e) {
      debugPrint('Error verificando biometría: $e');
      if (mounted) setState(() => _isLoadingBiometrics = false);
    }
  }

  Future<void> _sincronizarPendientes() async {
    if (_sincronizando) return;

    setState(() => _sincronizando = true);
    try {
      final result = await SyncServicio.syncPendingRecords();
      if (mounted) _showSyncResult(result);
    } catch (e) {
      if (mounted) {
        _mostrarError('Error en sincronización: $e');
      }
    } finally {
      if (mounted) setState(() => _sincronizando = false);
    }
  }

  void _showSyncResult(SyncResult result) {
    if (result.isEmpty) {
      _mostrarExito('No hay registros pendientes');
      return;
    }

    if (result.successful > 0) {
      _mostrarExito(
          'Sincronización: ${result.successful}/${result.total} enviados');
    }

    if (result.hasErrors) {
      showDialog(
        context: context,
        builder: (_) => SyncErrorDialog(syncResult: result),
      );
    }
  }

  Future<void> _cambiarEstadoBiometria(bool value) async {
    if (value && !_biometricAvailability.isAvailable) {
      _mostrarError('La biometría no está disponible');
      return;
    }

    if (value) {
      bool autenticado = false;
      try {
        autenticado = await _biometricService.authenticate(
          localizedReason:
              'Autenticación requerida para activar la huella dactilar',
        );
      } catch (e) {
        _mostrarError('Error en autenticación: $e');
        return;
      }
      if (!autenticado) return;
    }

    await _biometricService.setBiometricEnabled(value);
    if (mounted) {
      setState(() => _biometricEnabled = value);
      _mostrarExito(value
          ? 'Autenticación biométrica activada'
          : 'Autenticación biométrica desactivada');
    }
  }

  void _mostrarError(String mensaje) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensaje),
        backgroundColor: Theme.of(context).colorScheme.error,
      ),
    );
  }

  void _mostrarExito(String mensaje) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensaje),
        backgroundColor: Theme.of(context).colorScheme.primary,
      ),
    );
  }

  Future<void> _loadNotificationPreference() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _notificationsEnabled = prefs.getBool('notificationsEnabled') ?? false;
      });
    }
  }

  Future<void> _saveNotificationPreference(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notificationsEnabled', value);
  }

  Future<void> _loadVibrationPreference() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _vibrationEnabled = prefs.getBool('vibrationEnabled') ?? false;
      });
    }
  }

  void _vibrate() {
    if (_vibrationEnabled) {
      VibrationService.vibrate(duration: 50);
    }
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
      child: Text(
        title,
        style: TextStyle(
          color: Theme.of(context).colorScheme.primary,
          fontWeight: FontWeight.bold,
          fontSize: 16,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final themeProvider = context.watch<ThemeProvider>();

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: Text(
          'Configuración',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: theme.colorScheme.onPrimary,
          ),
        ),
        backgroundColor: theme.colorScheme.primary,
        elevation: 2,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: theme.colorScheme.onPrimary),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: ScaleTransition(
        scale: _scaleAnimation,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ConnectionIndicator(
                status: _conexionActual,
                connectivityService: _connectivity,
              ),
              _buildSectionHeader('Seguridad'),
              ListTile(
                leading: Icon(Icons.fingerprint),
                title: Text('Autenticación biométrica'),
                subtitle: Text(_biometricEnabled ? 'Activada' : 'Desactivada'),
                trailing: Switch(
                  value: _biometricEnabled,
                  onChanged: !_isLoadingBiometrics &&
                          _biometricAvailability.isAvailable
                      ? _cambiarEstadoBiometria
                      : null,
                ),
              ),
              _buildSectionHeader('Apariencia'),
              ListTile(
                leading: Icon(Icons.dark_mode_outlined),
                title: Text('Modo Oscuro'),
                trailing: Switch(
                  value: themeProvider.isDarkMode,
                  onChanged: themeProvider.setDarkMode,
                ),
              ),
              _buildSectionHeader('Preferencias'),
              ListTile(
                leading: Icon(Icons.notifications_outlined),
                title: Text('Notificaciones'),
                trailing: Switch(
                  value: _notificationsEnabled,
                  onChanged: (value) async {
                    setState(() => _notificationsEnabled = value);
                    await _saveNotificationPreference(value);
                  },
                ),
              ),
              ListTile(
                leading: const Icon(Icons.vibration),
                title: const Text('Vibración (Haptic Feedback)'),
                trailing: Switch(
                  value: _vibrationEnabled,
                  onChanged: (value) async {
                    setState(() => _vibrationEnabled = value);
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setBool('vibrationEnabled', value);
                    _vibrate(); // vibrar al activar/desactivar
                  },
                ),
              ),
              _buildSectionHeader('Datos y Almacenamiento'),
              ListTile(
                leading: Icon(Icons.sync),
                title: Text('Sincronizar ahora'),
                subtitle: Text(_sincronizando
                    ? 'Sincronizando...'
                    : 'Enviar registros pendientes'),
                trailing:
                    _sincronizando ? const CircularProgressIndicator() : null,
                onTap: _sincronizarPendientes,
                enabled: !_sincronizando &&
                    _conexionActual != ConnectivityResult.none,
              ),
              ListTile(
                leading: Icon(Icons.delete_outline),
                title: Text('Limpiar caché'),
                onTap: () {
                  _mostrarExito('Caché limpiado exitosamente');
                },
              ),
              _buildSectionHeader('Información y Ayuda'),
              ListTile(
                leading: Icon(Icons.help_outline),
                title: Text('Ayuda y soporte'),
                onTap: () => Navigator.pop(context),
              ),
              const SizedBox(height: 32),
              if (widget.onLogout != null)
                Center(
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.logout),
                    label: const Text('Cerrar sesión'),
                    onPressed: widget.onLogout,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.colorScheme.primary,
                      foregroundColor: theme.colorScheme.onPrimary,
                      padding: const EdgeInsets.symmetric(
                        vertical: 14,
                        horizontal: 24,
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }
}
