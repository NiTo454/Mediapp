import 'dart:io';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import 'package:mediapp/components/my_app_bar.dart';
import 'package:mediapp/di/dependencia_injection.dart';
import 'package:mediapp/services/auth_service.dart';
import 'package:mediapp/modelos/form_status.dart';
import 'package:mediapp/ui/widgets/custom_scanner_overlay.dart';
import 'package:mediapp/ui/providers/entrega_individual_form_provider.dart';

/// Wrapper para proveer el EntregaIndividualFormProvider a la pantalla.
class QREntregaIndividualWrapper extends StatelessWidget {
  const QREntregaIndividualWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => EntregaIndividualFormProvider(),
      child: const QREntregaIndividual(),
    );
  }
}

/// La vista del formulario, ahora mucho más simple.
class QREntregaIndividual extends StatefulWidget {
  const QREntregaIndividual({super.key});

  @override
  State<QREntregaIndividual> createState() => _QREntregaIndividualState();
}

class _QREntregaIndividualState extends State<QREntregaIndividual>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;

  final AuthService authService = getIt<AuthService>();

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 300), // Más rápido
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
    );
    _scaleAnimation = Tween<double>(begin: 0.95, end: 1).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
    );

    // Iniciar animación inmediatamente
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _animationController.forward();
    });

    authService.addListener(_onAuthChanged);

    // Listener para el provider
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<EntregaIndividualFormProvider>();
      provider.addListener(() => _handleProviderState(provider));
    });
  }

  void _onAuthChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void _handleProviderState(EntregaIndividualFormProvider provider) {
    if (!mounted) return;

    if (provider.status == FormStatus.error) {
      _mostrarError(provider.errorMessage ?? 'Ocurrió un error desconocido.');
    } else if (provider.status == FormStatus.success) {
      final resultado = provider.successData;
      if (resultado != null) {
        if (resultado['local'] == true) {
          _mostrarExito("📱 Entrega guardada localmente");
        } else {
          _mostrarExito("✅ Entrega enviada al servidor");
        }
        _mostrarResumenEntrega(provider);
      }
    }
  }

  void _mostrarExito(String mensaje) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensaje),
        backgroundColor: Colors.green,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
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
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _finalizarEntrega(EntregaIndividualFormProvider provider) async {
    if (provider.cuenta.isEmpty || provider.foto == null) {
      _mostrarError("Debe escanear un QR y tomar la foto de evidencia.");
      return;
    }

    if (provider.posicion == null) {
      _mostrarError("No se ha podido obtener la ubicación GPS.");
      provider.obtenerCoordenadas(); // Reintentar
      return;
    }

    // Diálogo de confirmación
    if (!mounted) return;
    final confirmado = await showDialog<bool>(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text("¿Finalizar entrega?"),
            content: Text("Se registrará la entrega para: ${provider.cuenta}"),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text("Cancelar"),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text("Finalizar"),
              ),
            ],
          ),
        ) ??
        false;

    if (confirmado) {
      provider.procesarEnvio();
    }
  }

  void _mostrarResumenEntrega(EntregaIndividualFormProvider provider) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.check_circle, color: Colors.green),
            SizedBox(width: 8),
            Text("Entrega Completada"),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("Entrega registrada para:"),
            const SizedBox(height: 8),
            Text(provider.cuenta,
                style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: Colors.green)),
            if (provider.posicion != null) ...[
              const SizedBox(height: 12),
              Text(
                '📍 Ubicación: ${provider.posicion!.latitude.toStringAsFixed(4)}, ${provider.posicion!.longitude.toStringAsFixed(4)}',
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.of(context).pop();
              provider.resetScanner();
            },
            child: const Text("Escanear Siguiente"),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    // El provider se encarga de sus propios controllers
    authService.removeListener(_onAuthChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EntregaIndividualFormProvider>();
    return Scaffold(
      appBar: MyAppBar(
        title: "Entrega Individual",
        userName: authService.userName ?? 'Usuario',
        userStatus: authService.ConnectionStatus,
      ),
      body: Column(
        children: [
          const _Header(),
          Expanded(
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: ScaleTransition(
                scale: _scaleAnimation,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16), // Menos padding
                  child: Column(
                    children: [
                      _buildScannerSection(provider),
                      const SizedBox(height: 16), // Menos espacio
                      _buildResultPanel(provider),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScannerSection(EntregaIndividualFormProvider provider) {
    return SizedBox(
      height: 250, // Altura fija más pequeña
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12), // Bordes menos redondeados
        child: Stack(
          children: [
            MobileScanner(
              controller: provider.scannerController,
              onDetect: provider.onDetectQR,
            ),
            if (provider.procesandoQR)
              Container(
                color: Colors.black.withAlpha((0.5 * 255).round()),
                child: const Center(
                  child: CircularProgressIndicator(),
                ),
              ),
            CustomScannerOverlay(
              color: Theme.of(context).colorScheme.primary,
              isActive: provider.isScanning && !provider.procesandoQR,
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                icon: Icon(
                  provider.flashEncendido ? Icons.flash_on : Icons.flash_off,
                  color: Colors.white,
                ),
                onPressed: provider.toggleFlash,
                style: IconButton.styleFrom(
                  backgroundColor: Colors.black.withAlpha((0.4 * 255).round()),
                  padding: const EdgeInsets.all(8),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultPanel(EntregaIndividualFormProvider provider) {
    return Card(
      elevation: 2, // Menos elevación
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16), // Menos padding
        child: AnimatedSize(
          duration: const Duration(milliseconds: 200), // Más rápido
          child: provider.procesandoQR
              ? _buildLoadingState()
              : provider.cuenta.isNotEmpty
                  ? _buildSuccessState(provider)
                  : _buildInitialState(),
        ),
      ),
    );
  }

  Widget _buildLoadingState() {
    return const Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircularProgressIndicator(),
        SizedBox(height: 12),
        Text("Procesando QR...", style: TextStyle(fontSize: 14)),
      ],
    );
  }

  Widget _buildSuccessState(EntregaIndividualFormProvider provider) {
    final canFinalizar = provider.foto != null && !provider.enviando;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Información de cuenta
        Row(
          children: [
            Icon(Icons.qr_code, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                "Cuenta escaneada:",
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context)
                      .colorScheme
                      .onSurface
                      .withAlpha((0.7 * 255).round()),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Theme.of(context)
                .colorScheme
                .primary
                .withAlpha((0.1 * 255).round()),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            provider.cuenta,
            style: TextStyle(
              fontSize: 16.sp,
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Botón para tomar foto (si no se ha tomado)
        if (provider.foto == null)
          _buildFotoButton(
            '📸 Tomar Foto de Evidencia',
            provider.tomarFoto,
            loading: provider.obteniendoUbicacion,
          ),

        // Vista previa de foto
        if (provider.foto != null) ...[
          const SizedBox(height: 12),
          Text(
            "Foto de evidencia:",
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Theme.of(context)
                  .colorScheme
                  .onSurface
                  .withAlpha((0.7 * 255).round()),
            ),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.file(
              provider.foto!,
              height: 120,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: provider.tomarFoto,
            icon: const Icon(Icons.camera_alt),
            label: const Text("Tomar otra foto"),
          ),
        ],

        // Información de ubicación
        if (provider.posicion != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.green.withAlpha((0.1 * 255).round()),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(Icons.gps_fixed, color: Colors.green, size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Ubicación obtenida',
                    style: TextStyle(
                      color: Colors.green.shade700,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 16),

        // Botones de acción
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: provider.resetScanner,
                child: const Text("Escanear Otro"),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ElevatedButton(
                onPressed: canFinalizar ? () => _finalizarEntrega(provider) : null,
                child: provider.enviando
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text("Finalizar Entrega"),
              ),
            ),
          ],
        )
      ],
    );
  }

  Widget _buildInitialState() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.qr_code_scanner,
          size: 48,
          color: Theme.of(context)
              .colorScheme
              .onSurface
              .withAlpha((0.3 * 255).round()),
        ),
        SizedBox(height: 12.h),
        Text(
          "Escanee el código QR",
          style: TextStyle(
            fontSize: 16.sp,
            fontWeight: FontWeight.bold,
            color: Theme.of(context)
                .colorScheme
                .onSurface
                .withAlpha((0.7 * 255).round()),
          ),
        ),
      ],
    );
  }

  Widget _buildFotoButton(String texto, VoidCallback onPressed,
      {bool loading = false}) {
    return ElevatedButton.icon(
      onPressed: loading ? null : onPressed,
      icon: loading
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2))
          : const Icon(Icons.camera_alt),
      label: Text(loading ? 'Obteniendo ubicación...' : texto),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 24),
      decoration: BoxDecoration(
        color: Theme.of(context)
            .colorScheme
            .primary
            .withAlpha((0.05 * 255).round()),
      ),
      child: Column(
        children: [
          Icon(
            Icons.qr_code_scanner,
            color: Theme.of(context).colorScheme.primary,
            size: 36,
          ),
          const SizedBox(height: 12),
          Text(
            "Escaneo Rápido",
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            "Escanea QR → Toma foto → Finaliza",
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
        ],
      ),
    );
  }
}
