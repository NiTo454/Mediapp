import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../services/api_service.dart';
import '../../di/dependencia_injection.dart';

class PantallaRegistro extends StatefulWidget {
  final void Function()? onLoginTap;
  const PantallaRegistro({super.key, this.onLoginTap});

  @override
  State<PantallaRegistro> createState() => _PantallaRegistroState();
}

class _PantallaRegistroState extends State<PantallaRegistro> {
  final _formKey = GlobalKey<FormState>();
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _loading = false;
  bool _userHasInteracted = false;
  bool _termsAccepted = false;

  final nombreController = TextEditingController();
  final apellidoPaternoController = TextEditingController();
  final apellidoMaternoController = TextEditingController();
  final numeroEmpleadoController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmController = TextEditingController();

  @override
  void dispose() {
    nombreController.dispose();
    apellidoPaternoController.dispose();
    apellidoMaternoController.dispose();
    numeroEmpleadoController.dispose();
    passwordController.dispose();
    confirmController.dispose();
    super.dispose();
  }

  Future<void> registrar() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_termsAccepted) {
      _mostrarError('Debes aceptar los términos y condiciones');
      return;
    }

    setState(() => _loading = true);

    try {
      // Construcción del nombre de usuario
      final nombre = nombreController.text.trim();
      final apPaterno = apellidoPaternoController.text.trim();
      final apMaterno = apellidoMaternoController.text.trim();
      final numEmpleado = numeroEmpleadoController.text.trim();

      if (apPaterno.isEmpty || apMaterno.isEmpty) {
        _mostrarError("Los apellidos no pueden estar vacíos");
        setState(() => _loading = false);
        return;
      }

      final usuario =
          '$nombre-${apPaterno[0].toUpperCase()}${apMaterno[0].toUpperCase()}-$numEmpleado';

      // Llamada corregida a la API
      final apiService = getIt<ServicioApi>(); // Obtener la instancia
      final exito = await apiService.registrarUsuario(
          // Usar la instancia
          nombre: nombre,
          apellidoPaterno: apPaterno,
          apellidoMaterno: apMaterno,
          numeroEmpleado: int.parse(numEmpleado),
          usuario: usuario,
          password: passwordController.text);

      if (!mounted) return;
      if (exito) {
        _mostrarExito('¡Registro exitoso!\nTu usuario es: $usuario');
      } else {
        _mostrarError(
          'Error al registrar. El número de empleado o usuario puede estar ya en uso.',
        );
      }
    } catch (e) {
      _mostrarError('Error: ${e.toString().replaceFirst("Exception: ", "")}');
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  void _mostrarError(String mensaje) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensaje),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  void _mostrarExito(String mensaje) {
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.check_circle, color: Colors.green),
            SizedBox(width: 8),
            Text('Registro Exitoso'),
          ],
        ),
        content: Text(mensaje),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              if (widget.onLoginTap != null) {
                widget.onLoginTap!();
              }
            },
            child: const Text('Ir a Login'),
          ),
        ],
      ),
    );
  }

  void _mostrarTerminos() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Términos y Condiciones'),
        content: SingleChildScrollView(
          child: Text(
            'Al registrarte en MediApp, aceptas:\n\n'
            '• Proporcionar información verídica y actualizada\n'
            '• Mantener la confidencialidad de tu cuenta\n'
            '• Utilizar la aplicación conforme a las políticas de la empresa\n'
            '• Reportar cualquier uso no autorizado de tu cuenta\n\n'
            'El administrador se reserva el derecho de suspender cuentas que violen estos términos.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  String? _validarNombre(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Por favor ingresa tu nombre';
    }
    if (value.trim().length < 2) {
      return 'El nombre debe tener al menos 2 caracteres';
    }
    return null;
  }

  String? _validarApellido(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Por favor ingresa tu apellido';
    }
    if (value.trim().length < 2) {
      return 'El apellido debe tener al menos 2 caracteres';
    }
    return null;
  }

  String? _validarNumeroEmpleado(String? value) {
    if (value == null || value.isEmpty) {
      return 'Por favor ingresa tu número de empleado';
    }
    if (int.tryParse(value) == null) {
      return 'Debe ser un número válido';
    }
    return null;
  }

  String? _validarPassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Por favor ingresa una contraseña';
    }
    if (value.length < 6) {
      return 'La contraseña debe tener al menos 6 caracteres';
    }
    return null;
  }

  String? _validarConfirmacion(String? value) {
    if (value == null || value.isEmpty) {
      return 'Por favor confirma tu contraseña';
    }
    if (value != passwordController.text) {
      return 'Las contraseñas no coinciden';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      body: GestureDetector(
        onTap:(){
          _userHasInteracted = true;
          FocusScope.of(context).unfocus();
        },
        child:Container(
        decoration: const BoxDecoration(
          image: DecorationImage(
              image: AssetImage('assets/icons/fondoazul.jpg'),
              fit: BoxFit.cover,
            ),
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(vertical: 24.w),
            child: Container(
              constraints: BoxConstraints(maxWidth: 300.w), // Reducimos el ancho máximo
              padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 24.w), // Ajustamos el padding
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.08),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
                border: Border.all(
                  color: Colors.grey.shade200,
                  width: 1,
                ),
              ),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildHeader(theme),
                    SizedBox(height: 24.h),
                    _buildNombreField(colorScheme),
                    SizedBox(height: 16.h),
                    _buildApellidosFields(colorScheme),
                    SizedBox(height: 16.h),
                    _buildNumeroEmpleadoField(colorScheme),
                    SizedBox(height: 16.h),
                    _buildPasswordField(
                      colorScheme,
                      'Contraseña',
                      passwordController,
                      _obscurePassword,
                      () =>
                          setState(() => _obscurePassword = !_obscurePassword),
                    ),
                    SizedBox(height: 16.h),
                    _buildPasswordField(
                      colorScheme,
                      'Confirmar Contraseña',
                      confirmController,
                      _obscureConfirm,
                      () => setState(() => _obscureConfirm = !_obscureConfirm),
                    ),
                    SizedBox(height: 16.h),
                    _buildTermsCheckbox(),
                    SizedBox(height: 24.h),
                    _buildRegisterButton(colorScheme),
                    SizedBox(height: 24.h),
                    _buildLoginLink(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    )
    );
  }

  Widget _buildHeader(ThemeData theme) {
    return Column(
      children: [
        Container(
          width: 80.w,
          height: 80.w,
          child: Image.asset(
            'assets/icons/CAAMTH.png',
            width: 40.w,
          )
        ),
        SizedBox(height: 24.h),
        Text(
          "MediApp",
          style: TextStyle(
            fontSize: 25.sp,
            fontWeight: FontWeight.w700,
            color: theme.colorScheme.primary,
            letterSpacing: -0.5,
          ),
        ),
        SizedBox(height: 1.h),
      ],
    );
  }

  Widget _buildNombreField(ColorScheme colorScheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Nombre",
          style: TextStyle(
            fontSize: 14.sp,
            fontWeight: FontWeight.w600,
            color: const Color.fromARGB(255, 18, 9, 95),
            letterSpacing: 0.5,
          ),
        ),
        SizedBox(height: 8.h),
        Container(
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(12),
          ),
          child: TextFormField(
            controller: nombreController,
            validator: _validarNombre,
            style: TextStyle(
              fontSize: 14.sp,
              fontWeight: FontWeight.w500,
            ),
            decoration: InputDecoration(
              hintText: "Ingresa tu nombre",
              hintStyle: TextStyle(
                color: Colors.grey.shade500,
                fontSize: 14.sp,
              ),
              border: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(
                horizontal: 16.w,
                vertical: 14.h,
              ),
              prefixIcon: Icon(
                Icons.person_outline,
                color: Colors.grey.shade500,
                size: 20.w,
              ),
            ),
            textCapitalization: TextCapitalization.words,
          ),
        ),
      ],
    );
  }

  Widget _buildApellidosFields(ColorScheme colorScheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Apellidos",
          style: TextStyle(
            fontSize: 14.sp,
            fontWeight: FontWeight.w600,
          color: const Color.fromARGB(255, 18, 9, 95),
            letterSpacing: 0.5,
          ),
        ),
        SizedBox(height: 8.h),
        Row(
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: TextFormField(
                  controller: apellidoPaternoController,
                  validator: _validarApellido,
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w500,
                  ),
                  decoration: InputDecoration(
                    hintText: "Paterno",
                    hintStyle: TextStyle(
                      color: Colors.grey.shade500,
                      fontSize: 14.sp,
                    ),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 16.w,
                      vertical: 14.h,
                    ),
                    prefixIcon: Icon(
                      Icons.person_outline,
                      color: Colors.grey.shade500,
                      size: 20.w,
                    ),
                  ),
                  textCapitalization: TextCapitalization.words,
                ),
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: TextFormField(
                  controller: apellidoMaternoController,
                  validator: _validarApellido,
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w500,
                  ),
                  decoration: InputDecoration(
                    hintText: "Materno",
                    hintStyle: TextStyle(
                      color: Colors.grey.shade500,
                      fontSize: 14.sp,
                    ),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 16.w,
                      vertical: 14.h,
                    ),
                    prefixIcon: Icon(
                      Icons.person_outline,
                      color: Colors.grey.shade500,
                      size: 20.w,
                    ),
                  ),
                  textCapitalization: TextCapitalization.words,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildNumeroEmpleadoField(ColorScheme colorScheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Número de Empleado",
          style: TextStyle(
            fontSize: 14.sp,
            fontWeight: FontWeight.w600,
            color: const Color.fromARGB(255, 18, 9, 95),
            letterSpacing: 0.5,
          ),
        ),
        SizedBox(height: 8.h),
        Container(
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(12),
          ),
          child: TextFormField(
            controller: numeroEmpleadoController,
            validator: _validarNumeroEmpleado,
            keyboardType: TextInputType.number,
            style: TextStyle(
              fontSize: 14.sp,
              fontWeight: FontWeight.w500,
            ),
            decoration: InputDecoration(
              hintText: "Ingresa tu número de empleado",
              hintStyle: TextStyle(
                color: Colors.grey.shade500,
                fontSize: 14.sp,
              ),
              border: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(
                horizontal: 16.w,
                vertical: 14.h,
              ),
              prefixIcon: Icon(
                Icons.badge_outlined,
                color: Colors.grey.shade500,
                size: 20.w,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPasswordField(
    ColorScheme colorScheme,
    String label,
    TextEditingController controller,
    bool obscureText,
    VoidCallback onToggleVisibility,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 14.sp,
            fontWeight: FontWeight.w600,
            color: const Color.fromARGB(255, 18, 9, 95),
            letterSpacing: 0.5,
          ),
        ),
        SizedBox(height: 8.h),
        Container(
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(12),
          ),
          child: TextFormField(
            controller: controller,
            obscureText: obscureText,
            validator:
                label.contains('Confirmar') ? _validarConfirmacion : _validarPassword,
            style: TextStyle(
              fontSize: 14.sp,
              fontWeight: FontWeight.w500,
            ),
            decoration: InputDecoration(
              hintText: "Ingresa tu contraseña",
              hintStyle: TextStyle(
                color: Colors.grey.shade500,
                fontSize: 14.sp,
              ),
              border: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(
                horizontal: 16.w,
                vertical: 14.h,
              ),
              prefixIcon: Icon(
                Icons.lock_outline,
                color: Colors.grey.shade500,
                size: 20.w,
              ),
              suffixIcon: Padding(
                padding: EdgeInsets.only(right: 8.w),
                child: IconButton(
                  icon: Icon(
                    obscureText ? Icons.visibility_off : Icons.visibility,
                    color: Colors.grey.shade500,
                    size: 20.w,
                  ),
                  onPressed: onToggleVisibility,
                ),
              ),
              suffixIconConstraints: BoxConstraints(
                maxWidth: 40.w,
                maxHeight: 40.w,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTermsCheckbox() {
    return Container(
      padding: EdgeInsets.all(12.w),
      child: Row(
        children: [
          Checkbox(
            value: _termsAccepted,
            onChanged: (value) => setState(() => _termsAccepted = value ?? false),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          Expanded(
            child: Wrap(
              children: [
                Text(
                  'Acepto los ',
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: Colors.grey.shade700,
                  ),
                ),
                GestureDetector(
                  onTap: _mostrarTerminos,
                  child: Text(
                    'términos y condiciones',
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRegisterButton(ColorScheme colorScheme) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: _loading ? null : registrar,
        style: ElevatedButton.styleFrom(
          backgroundColor: colorScheme.primary,
          foregroundColor: Colors.white,
          padding: EdgeInsets.symmetric(vertical: 16.h),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          elevation: 0,
          shadowColor: Colors.transparent,
        ),
        child: _loading
            ? SizedBox(
                width: 20.w,
                height: 20.w,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    "Crear Cuenta",
                    style: TextStyle(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildLoginLink() {
    return Container(
      padding: EdgeInsets.all(16.w),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            "¿Ya tienes una cuenta? ",
            style: TextStyle(
              fontSize: 12.sp,
              color: Colors.grey.shade600,
              fontWeight: FontWeight.w400,
            ),
          ),
          GestureDetector(
            onTap: widget.onLoginTap,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                "Iniciar sesión",
                style: TextStyle(
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}