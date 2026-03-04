import 'dart:io';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import '../../components/my_app_bar.dart'; // Importar MyAppBar
import 'package:get_it/get_it.dart';
import '../../services/auth_service.dart';
import '../../di/dependencia_injection.dart';
import 'package:mediapp/ui/providers/cortes_form_provider.dart';
import 'package:mediapp/modelos/form_status.dart';
import '../../services/notificaciones_service.dart';
 
/// Wrapper para proveer el CortesFormProvider a la pantalla de CortesForm.
class CortesFormWrapper extends StatelessWidget {
  const CortesFormWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => CortesFormProvider(),
      child: const CortesForm(),
    );
  }
}

class CortesForm extends StatefulWidget {
  const CortesForm({super.key});

  @override
  CortesFormState createState() => CortesFormState();
}

class CortesFormState extends State<CortesForm>
    with SingleTickerProviderStateMixin {
  final TextEditingController _numeroCuentaController = TextEditingController();
  final TextEditingController _numeroMedidorController =
      TextEditingController();

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;

  final AuthService authService = getIt<AuthService>();
  final NotificacionesService notificacionesService =
      getIt<NotificacionesService>();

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

    // Mover el listener del provider aquí para que se configure una sola vez.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = Provider.of<CortesFormProvider>(context, listen: false);
      _setupProviderListener(provider);
    });
  }

  void _onAuthChanged() {
    if (mounted) {
      setState(() {
        // El estado del widget ahora depende del AuthService,
        // así que nos reconstruimos para reflejar los cambios.
      });
    }
  }

  void _setupProviderListener(CortesFormProvider provider) {
    provider.addListener(() {
      if (!mounted) return;

      if (provider.status == FormStatus.error) {
        _mostrarError(provider.errorMessage ?? 'Ocurrió un error desconocido.');
      } else if (provider.status == FormStatus.success) {
        final resultado = provider.successData;
        if (resultado != null) {
          if (resultado['local'] == true) {
            _mostrarExito('📱 Registro guardado localmente');
          } else {
            _mostrarExito('✅ Registro enviado al servidor');
          }

          _limpiarFormulario(provider);
        }
      }
    });
  }

  void _limpiarFormulario(CortesFormProvider provider) {
    _numeroCuentaController.clear();
    _numeroMedidorController.clear();
    provider.limpiarFormulario();
  }

  @override
  void dispose() {
    _animationController.dispose();
    _numeroCuentaController.dispose();
    _numeroMedidorController.dispose();
    authService.removeListener(_onAuthChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // El ChangeNotifierProvider debe estar por encima de esta página.
    // Asumimos que se provee en el árbol de widgets superior.
    return Scaffold(
      appBar: MyAppBar(
        title: "Cortes de Servicio",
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
                _buildSeccionIdentificacion(),
                const SizedBox(height: 24),
                _buildSeccionEvidenciaProcedimiento(),
                const SizedBox(height: 24),
                _buildSeccionEvidenciaCierre(),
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

  Widget _buildSeccionIdentificacion() {
    final provider = context.watch<CortesFormProvider>();
    return _buildSeccionContainer(
      titulo: '1) Identificación del servicio',
      icono: Icons.assignment_ind_outlined,
      contenido: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildTextField(
            controller: _numeroCuentaController,
            label: 'Número de cuenta',
            hint: 'Ej. 123456',
            icon: Icons.account_balance_wallet_outlined,
          ),
          const SizedBox(height: 20),
          _buildTextField(
            controller: _numeroMedidorController,
            label: 'Número de medidor',
            hint: 'Ej. 654321',
            keyboardType: TextInputType.text, // Permitir texto y números
            icon: Icons.speed_outlined,
          ),
          const SizedBox(height: 20),
          _buildTituloSeccion(
            'Tipo de intervención',
            'Puede seleccionar una o ambas según corresponda.',
          ),
          const SizedBox(height: 15),
          Column(
            children: [
              _buildCheckboxTile(
                'Suspensión de servicio de agua potable',
                provider.suspensionAgua,
                (value) => provider.setSuspensionAgua(value ?? false),
                Icons.water_drop_outlined,
              ),
              const SizedBox(height: 12),
              _buildCheckboxTile(
                'Suspensión de servicio de drenaje',
                provider.suspensionDrenaje,
                (value) => provider.setSuspensionDrenaje(value ?? false),
                Icons.plumbing_rounded,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSeccionEvidenciaProcedimiento() {
    // No es necesario, el Consumer se encarga.
    return _buildSeccionContainer(
      titulo: '2) Evidencia de procedimiento',
      icono: Icons.camera_alt_outlined,
      contenido: Consumer<CortesFormProvider>(
        builder: (context, provider, child) => _buildFotoButton(
          'Tomar foto del procedimiento',
          provider.fotoProcedimiento,
          () => provider.tomarFoto('procedimiento'),
          icon: Icons.construction_rounded,
        ),
      ),
    );
  }

  Widget _buildSeccionEvidenciaCierre() {
    final provider =
        context.watch<CortesFormProvider>(); // Necesario para el 'if'
    return _buildSeccionContainer(
      titulo: '3) Evidencia de cierre + GPS',
      icono: Icons.gps_fixed_rounded,
      contenido: Column(
        children: [
          Consumer<CortesFormProvider>(
            builder: (context, provider, child) => _buildFotoButton(
              'Tomar foto de cierre (con GPS)',
              provider.fotoCierre,
              () => provider.tomarFoto('cierre'),
              icon: Icons.camera_enhance_outlined,
              obteniendoUbicacion: provider.isLoadingLocation,
            ),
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
                      'Lat: ${provider.posicion!.latitude.toStringAsFixed(5)}, Lng: ${provider.posicion!.longitude.toStringAsFixed(5)}',
                      style: const TextStyle(
                        color: Color(0xFF2E7D32),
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
              borderSide: BorderSide(color: theme.dividerColor),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: theme.dividerColor),
            ),
            filled: true,
            fillColor: theme.colorScheme.surface,
            prefixIcon: Icon(icon, color: theme.colorScheme.primary),
          ),
          keyboardType: keyboardType,
        ),
      ],
    );
  }

  Widget _buildTituloSeccion(String titulo, String subtitulo) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          titulo,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          subtitulo,
          style: theme.textTheme.bodyMedium
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }

  Widget _buildCheckboxTile(
    String titulo,
    bool value,
    Function(bool?) onChanged,
    IconData icon,
  ) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: theme.dividerColor),
      ),
      child: InkWell(
        onTap: () => onChanged(!value),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color:
                      theme.colorScheme.primary.withAlpha((0.1 * 255).round()),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: theme.colorScheme.primary, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  titulo,
                  style: theme.textTheme.bodyLarge,
                ),
              ),
              Checkbox(
                value: value,
                onChanged: onChanged,
                activeColor: theme.colorScheme.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ],
          ),
        ),
      ),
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
              ? SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: fotoTomada
                        ? theme.colorScheme.onPrimary
                        : theme.colorScheme.onPrimary,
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
                  height: 180,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded,
                      color: Colors.white, size: 22),
                  onPressed: () {
                    // Corregido: Limpiar solo la foto específica en lugar de todo el formulario.
                    // El tipo de foto ('procedimiento' o 'cierre') se determina por el botón que se presiona.
                    // En este caso, es el botón de la foto de procedimiento.
                    context
                        .read<CortesFormProvider>()
                        .limpiarFoto('procedimiento');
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
    final provider = context.watch<CortesFormProvider>();
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        icon: provider.isSaving
            ? Container(
                width: 24,
                height: 24,
                padding: const EdgeInsets.all(2.0),
                child: const CircularProgressIndicator(
                    color: Colors.white, strokeWidth: 3),
              )
            : const Icon(Icons.save_alt_rounded),
        label: Text(provider.isSaving ? 'Guardando...' : 'Guardar registro'),
        onPressed: provider.isSaving
            ? null
            : () => provider.guardarRegistro(
                  numeroCuenta: _numeroCuentaController.text,
                  numeroMedidor: _numeroMedidorController.text,
                ),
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

  void _mostrarExito(String mensaje) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensaje),
        backgroundColor: Colors.green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  void _mostrarError(String mensaje) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensaje),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}
