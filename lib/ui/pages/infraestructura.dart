import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import '../../components/my_app_bar.dart';
import '../../di/dependencia_injection.dart';
import '../../services/auth_service.dart' as auth_service;
import '../../modelos/form_status.dart';
import '../providers/infraestructura_form_provider.dart';

/// Wrapper para proveer el InfraestructuraFormProvider a la pantalla.
class InfraestructuraFormWrapper extends StatelessWidget {
  const InfraestructuraFormWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => InfraestructuraFormProvider(),
      child: const InfraestructuraForm(),
    );
  }
}

/// La vista del formulario, ahora mucho más simple.
class InfraestructuraForm extends StatefulWidget {
  const InfraestructuraForm({super.key});

  @override
  InfraestructuraFormState createState() => InfraestructuraFormState();
}

class InfraestructuraFormState extends State<InfraestructuraForm>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  // Animaciones
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;

  final auth_service.AuthService authService =
      getIt<auth_service.AuthService>();

  @override
  void initState() {
    super.initState();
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
    authService.addListener(_onAuthChanged);

    // Listener para el provider
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<InfraestructuraFormProvider>();
      provider.addListener(() => _handleProviderState(provider));
    });
  }

  void _handleProviderState(InfraestructuraFormProvider provider) {
    if (!mounted) return;

    if (provider.status == FormStatus.error) {
      _mostrarError(provider.errorMessage ?? 'Ocurrió un error desconocido.');
    } else if (provider.status == FormStatus.success) {
      final resultado = provider.successData;
      if (resultado != null) {
        if (resultado['local'] == true) {
          _mostrarMensaje('📱 Registro guardado localmente');
        } else {
          _mostrarMensaje('✅ Registro enviado al servidor');
        }
        provider.limpiarFormulario();
      }
    }
  }

  void _onAuthChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    // ignore: unused_local_variable
    final provider = context.watch<InfraestructuraFormProvider>();

    return Scaffold(
      appBar: MyAppBar(
        title: "Infraestructura",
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
                _buildPaso1(provider),
                const SizedBox(height: 24),
                _buildPaso2(provider),
                const SizedBox(height: 24),
                _buildPaso3(provider),
                const SizedBox(height: 32),
                _buildEstadoBotones(provider),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPaso1(InfraestructuraFormProvider provider) {
    return _buildSeccionContainer(
      titulo: "Paso 1: Foto de factura / solicitud",
      icono: Icons.receipt_long_rounded,
      contenido: Column(
        children: [
          _buildBotonAccion(
            icono: Icons.camera_alt_outlined,
            texto: 'Usar cámara del teléfono',
            onTap: () => provider.seleccionarFoto(ImageSource.camera, 'factura'),
          ),
          const SizedBox(height: 12),
          _buildBotonAccion(
            icono: Icons.photo_library_outlined,
            texto: 'Elegir de la galería',
            onTap: () => provider.seleccionarFoto(ImageSource.gallery, 'factura'),
          ),
          if (provider.fotoFactura != null)
            _buildVistaPreviaFoto(provider.fotoFactura!, 'factura', provider),
        ],
      ),
    );
  }

  Widget _buildPaso2(InfraestructuraFormProvider provider) {
    return _buildSeccionContainer(
      titulo: "Paso 2: Fotos del trabajo realizado",
      icono: Icons.camera_outlined,
      contenido: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'La primera foto de este paso intentará guardar coordenadas (EXIF o GPS del equipo).',
            style: TextStyle(
              fontSize: 14,
              color: Theme.of(context)
                  .colorScheme
                  .onSurface
                  .withAlpha((0.7 * 255).round()),
              fontStyle: FontStyle.italic,
            ),
          ),
          const SizedBox(height: 16),
          _buildBotonAccion(
            icono: Icons.camera_alt_outlined,
            texto: 'Usar cámara del teléfono',
            onTap: () => provider.seleccionarFoto(ImageSource.camera, 'trabajo'),
          ),
          const SizedBox(height: 12),
          _buildBotonAccion(
            icono: Icons.photo_library_outlined,
            texto: 'Elegir de la galería',
            onTap: () => provider.seleccionarFoto(ImageSource.gallery, 'trabajo'),
          ),
          if (provider.fotosTrabajo.isNotEmpty)
            _buildGaleriaFotosTrabajo(provider),
        ],
      ),
    );
  }

  Widget _buildPaso3(InfraestructuraFormProvider provider) {
    final theme = Theme.of(context);
    return _buildSeccionContainer(
      titulo: "Paso 3: Descripción del trabajo",
      icono: Icons.description_outlined,
      contenido: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Descripción (texto opcional)',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: provider.descripcionController,
            maxLines: 4,
            decoration: InputDecoration(
              hintText: 'Escribe la descripción...',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: theme.dividerColor),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: theme.dividerColor),
              ),
              filled: true,
              fillColor: theme.colorScheme.surface,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Descripción en audio (opcional)',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 15),
          Row(
            children: [
              Expanded(
                child: _buildBotonAudio(
                  icono: provider.grabandoAudio ? Icons.stop_rounded : Icons.mic_none,
                  texto: provider.grabandoAudio ? 'Detener' : 'Grabar',
                  color: provider.grabandoAudio
                      ? Colors.red.shade700
                      : theme.colorScheme.secondary,
                  onTap: provider.grabandoAudio ? provider.detenerGrabacion : provider.iniciarGrabacion,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildBotonAudio(
                  icono: Icons.delete_outline_rounded,
                  texto: 'Borrar',
                  color: Colors.grey.shade600,
                  onTap: provider.audioGrabado ? provider.borrarAudio : null,
                ),
              ),
            ],
          ),
          if (provider.grabandoAudio)
            Padding(
              padding: const EdgeInsets.only(top: 15),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.withAlpha((0.1 * 255).round()),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: Colors.red.withAlpha((0.2 * 255).round())),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.mic, color: Colors.red, size: 20),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Grabando... ${_formatearDuracion(provider.duracionGrabacion)}',
                        style: const TextStyle(
                          color: Colors.red,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (provider.audioGrabado && !provider.grabandoAudio)
            Padding(
              padding: const EdgeInsets.only(top: 15),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.green.withAlpha((0.1 * 255).round()),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: Colors.green.withAlpha((0.2 * 255).round())),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.audiotrack_outlined,
                            color: Colors.green, size: 20),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Audio grabado (${_formatearDuracion(provider.duracionGrabacion)})',
                            style: TextStyle(
                              color: Colors.green.shade800,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          icon: Icon(
                              provider.reproduciendoAudio
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              size: 24),
                          onPressed: provider.reproducirAudio,
                          tooltip: 'Reproducir audio',
                          style: IconButton.styleFrom(
                            backgroundColor: theme.colorScheme.primary,
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ],
                    ),
                    if (provider.duracionGrabacion.inSeconds > 0)
                      Slider(
                        value: provider.posicionAudio.inSeconds.toDouble(),
                        max: provider.duracionGrabacion.inSeconds.toDouble(),
                        onChanged: (value) async {
                          // La lógica de seek estaría dentro del provider si se quisiera
                        },
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildEstadoBotones(InfraestructuraFormProvider provider) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        icon: provider.guardando
            ? Container(
                width: 24,
                height: 24,
                padding: const EdgeInsets.all(2.0),
                child: const CircularProgressIndicator(
                    color: Colors.white, strokeWidth: 3),
              )
            : const Icon(Icons.save_alt_rounded),
        label: Text(provider.guardando ? 'Guardando...' : 'Guardar registro'),
        onPressed: provider.guardando ? null : provider.guardarRegistro,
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

  Widget _buildBotonAccion({
    required IconData icono,
    required String texto,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: onTap,
        icon: Icon(icono),
        label: Text(texto),
        style: ElevatedButton.styleFrom(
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
    );
  }

  Widget _buildBotonAudio({
    required IconData icono,
    required String texto,
    required Color color,
    required VoidCallback? onTap,
  }) {
    return ElevatedButton.icon(
      onPressed: onTap,
      icon: Icon(icono, size: 20),
      label: Text(texto),
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        textStyle: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ).copyWith(
        elevation: WidgetStateProperty.all(onTap != null ? 2 : 0),
      ),
    );
  }

  void _mostrarDialogoUbicacion() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Ubicación Desactivada'),
        content:
            const Text('Active los servicios de ubicación para continuar.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              Geolocator.openLocationSettings();
            },
            child: const Text('Activar'),
          ),
        ],
      ),
    );
  }

  Widget _buildVistaPreviaFoto(File foto, String tipo, InfraestructuraFormProvider provider) {
    return Padding(
      padding: const EdgeInsets.only(top: 15.0),
      child: Card(
        clipBehavior: Clip.antiAlias,
        elevation: 2,
        shadowColor: Colors.black.withAlpha((0.2 * 255).round()),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        child: Stack(
          children: [
            Image.file(
              foto,
              height: 180,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                icon: const Icon(Icons.close_rounded,
                    color: Colors.white, size: 22),
                onPressed: () {
                  if (tipo == 'factura') provider.eliminarFotoFactura();
                },
                style: IconButton.styleFrom(
                  backgroundColor: Colors.black.withAlpha((0.5 * 255).round()),
                  shape: const CircleBorder(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGaleriaFotosTrabajo(InfraestructuraFormProvider provider) {
    return Padding(
      padding: const EdgeInsets.only(top: 15.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (provider.posicionTrabajo != null)
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 12),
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
                      'Lat: ${provider.posicionTrabajo!.latitude.toStringAsFixed(5)}, Lng: ${provider.posicionTrabajo!.longitude.toStringAsFixed(5)}',
                      style: TextStyle(
                        color: Colors.green.shade700,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          SizedBox(
            height: 120,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: provider.fotosTrabajo.length,
              itemBuilder: (context, index) {
                return Padding(
                  padding: const EdgeInsets.only(right: 12.0),
                  child: Card(
                    clipBehavior: Clip.antiAlias,
                    elevation: 2,
                    shadowColor: Colors.black.withAlpha((0.2 * 255).round()),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Stack(
                      children: [
                        Image.file(
                          provider.fotosTrabajo[index],
                          width: 120,
                          height: 120,
                          fit: BoxFit.cover,
                        ),
                        Positioned(
                          top: 4,
                          right: 4,
                          child: IconButton(
                            icon: const Icon(Icons.close_rounded, size: 16),
                            onPressed: () {
                              provider.eliminarFotoTrabajo(index);
                            },
                            style: IconButton.styleFrom(
                              backgroundColor:
                                  Colors.black.withAlpha((0.5 * 255).round()),
                              foregroundColor: Colors.white,
                              shape: const CircleBorder(),
                              padding: const EdgeInsets.all(4),
                            ),
                          ),
                        ),
                        Positioned(
                          bottom: 4,
                          left: 4,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  Colors.black.withAlpha((0.6 * 255).round()),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${index + 1}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  String _formatearDuracion(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, "0");
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return "$minutes:$seconds";
  }

  void _mostrarMensaje(String mensaje) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensaje),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  void _mostrarError(String mensaje) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensaje),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    authService.removeListener(_onAuthChanged);
    super.dispose();
  }
}
