import 'dart:io';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';

import '../../components/my_app_bar.dart';
import '../../di/dependencia_injection.dart';
import '../../services/auth_service.dart' as auth_service;
import '../../services/notificaciones_service.dart'; // Importar el servicio
import 'package:mediapp/modelos/form_status.dart';
import 'package:mediapp/ui/providers/adeudos_form_provider.dart';

class Adeudos extends StatelessWidget {
  final Map<String, dynamic> datosQR;
  const Adeudos({super.key, required this.datosQR});

  @override
  Widget build(BuildContext context) {
    return _AdeudosPage(datosQR: datosQR);
  }
}

class _AdeudosPage extends StatelessWidget {
  final Map<String, dynamic> datosQR;
  const _AdeudosPage({required this.datosQR});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AdeudosFormProvider(datosQR),
      child: const _AdeudosView(),
    );
  }
}

class _AdeudosView extends StatefulWidget {
  const _AdeudosView();

  @override
  State<_AdeudosView> createState() => _AdeudosViewState();
}

class _AdeudosViewState extends State<_AdeudosView>
    with TickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;

  late auth_service.AuthService authService;

  @override
  void initState() {
    super.initState();

    // Animaciones
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeIn),
    );
    _scaleAnimation = Tween<double>(begin: 0.9, end: 1).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
    );
    _animationController.forward();

    // Obtener instancia de AuthService
    authService = getIt<auth_service.AuthService>();
    authService.addListener(_onAuthChanged);

    // Inicializar notificaciones
    NotificacionesService().init();
    NotificacionesService().solicitarPermisoNotificaciones();

    // Listener para el provider
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<AdeudosFormProvider>();
      provider.addListener(() => _handleProviderState(provider));
    });
  }

  void _onAuthChanged() {
    if (mounted) setState(() {});
  }

  void _handleProviderState(AdeudosFormProvider provider) {
    if (!mounted) return;

    if (provider.status == FormStatus.error) {
      _mostrarError(provider.errorMessage ?? 'Ocurrió un error');
    } else if (provider.status == FormStatus.success) {
      final resultado = provider.successData;
      if (resultado != null) {
        if (resultado['local'] == true) {
          _mostrarExito('Guardado localmente (sin conexión)');
        } else {
          _mostrarExito('Registro guardado exitosamente 🎉');
        }
        provider.limpiarFormulario();
      }
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    authService.removeListener(_onAuthChanged);
    super.dispose();
  }

  void _mostrarError(String mensaje) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensaje),
        backgroundColor: Theme.of(context).colorScheme.error,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  void _mostrarExito(String mensaje) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensaje),
        backgroundColor: Colors.green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: MyAppBar(
        title: "Notificaciones de Adeudo",
        userName: authService.userName ?? 'Usuario',
        userStatus: authService.ConnectionStatus,
      ),
      body: FadeTransition(
        opacity: _fadeAnimation,
        child: ScaleTransition(
          scale: _scaleAnimation,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 16),
                _buildSeccionEvidencia(),
                const SizedBox(height: 24),
                _buildSeccionObservaciones(),
                const SizedBox(height: 32),
                _buildBotonGuardar(),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ===================== SECCIONES UI =====================

  Widget _buildSeccionObservaciones() {
    final provider = context.watch<AdeudosFormProvider>();
    return _buildSeccionContainer(
      titulo: '2. Observaciones',
      icono: Icons.description_outlined,
      contenido: Column(
        children: [
          _buildDropdownField(
            label: 'Tipo de Notificación',
            hint: 'Selecciona la opción',
            icon: Icons.edit_note_rounded,
            provider: provider,
          ),
        ],
      ),
    );
  }

  Widget _buildSeccionEvidencia() {
    final provider = context.watch<AdeudosFormProvider>();
    return _buildSeccionContainer(
      titulo: '1. Evidencia Fotográfica (Obligatorio)',
      icono: Icons.camera_alt_outlined,
      contenido: Column(
        children: [
          _buildFotoButton(
            'Tomar foto de fachada (con GPS)',
            provider.fotoFachada,
            () => provider.tomarFotoFachada(),
            icon: Icons.camera_enhance_outlined,
            obteniendoUbicacion: provider.isLoadingLocation,
          ),
          if (provider.posicion != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.green.withAlpha((0.1 * 255).round()),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: Colors.green.withAlpha((0.2 * 255).round())),
              ),
              child: Row(
                children: [
                  Icon(Icons.gps_fixed, color: Colors.green.shade600, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Lat: ${provider.posicion!.latitude.toStringAsFixed(5)}, '
                      'Lng: ${provider.posicion!.longitude.toStringAsFixed(5)}',
                      style: TextStyle(
                        color: Colors.green.shade700,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSeccionContainer({
    required String titulo,
    required IconData icono,
    required Widget contenido,
  }) {
    final theme = Theme.of(context);
    return Card(
      elevation: 2,
      shadowColor: theme.colorScheme.shadow.withAlpha((0.1 * 255).round()),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
            color: theme.dividerColor.withAlpha((0.5 * 255).round())),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary
                        .withAlpha((0.1 * 255).round()),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child:
                      Icon(icono, color: theme.colorScheme.primary, size: 24),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    titulo,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            contenido,
          ],
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType keyboardType = TextInputType.number,
    int maxLines = 1,
  }) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          decoration: InputDecoration(
            hintText: hint,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            filled: true,
            fillColor: theme.colorScheme.surface,
            prefixIcon: Icon(icon, color: theme.colorScheme.primary),
          ),
          keyboardType: keyboardType,
          maxLines: maxLines,
        ),
      ],
    );
  }

  Widget _buildDropdownField({
    required String label,
    required String hint,
    required IconData icon,
    required AdeudosFormProvider provider,
  }) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: provider.observacionSeleccionada,
          decoration: InputDecoration(
            hintText: hint,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            filled: true,
            fillColor: theme.colorScheme.surface,
            prefixIcon: Icon(icon, color: theme.colorScheme.primary),
          ),
          items: provider.opcionesObservacion
              .map((String value) => DropdownMenuItem<String>(
                    value: value,
                    child: Text(value),
                  ))
              .toList(),
          onChanged: (String? newValue) {
            provider.setObservacion(newValue);
          },
          validator: null, // Se quita el validador para hacerlo opcional
          isExpanded: true,
        ),
      ],
    );
  }

  Widget _buildFotoButton(
    String texto,
    File? foto,
    VoidCallback onPressed, {
    bool obteniendoUbicacion = false,
    required IconData icon,
  }) {
    final theme = Theme.of(context);
    final bool fotoTomada = foto != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ElevatedButton.icon(
          onPressed: obteniendoUbicacion ? null : onPressed,
          icon: obteniendoUbicacion
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Icon(fotoTomada ? Icons.check_circle_outline_rounded : icon),
          label: Text(obteniendoUbicacion ? 'Obteniendo GPS...' : texto),
          style: ElevatedButton.styleFrom(
            backgroundColor:
                fotoTomada ? Colors.green.shade600 : theme.colorScheme.primary,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        if (foto != null) ...[
          const SizedBox(height: 15),
          Card(
            clipBehavior: Clip.antiAlias,
            elevation: 2,
            shadowColor: Colors.black.withAlpha((0.2 * 255).round()),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Stack(
              alignment: Alignment.topRight,
              children: [
                Image.file(
                  foto,
                  height: 200,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded,
                      color: Colors.white, size: 22),
                  onPressed: () {
                    context.read<AdeudosFormProvider>().limpiarFoto();
                  },
                  style: IconButton.styleFrom(
                    backgroundColor:
                        Colors.black.withAlpha((0.5 * 255).round()),
                    shape: const CircleBorder(),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildBotonGuardar() {
    final provider = context.watch<AdeudosFormProvider>();
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        icon: provider.isSaving ? Container(width: 24, height: 24, padding: const EdgeInsets.all(2.0), child: const CircularProgressIndicator(color: Colors.white, strokeWidth: 3)) : const Icon(Icons.save_alt_rounded),
        label: Text(provider.isSaving ? 'Guardando...' : 'Guardar Registro'),
        onPressed: provider.isSaving
            ? null
            : () => provider.guardarRegistro(),
        style: ElevatedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}
