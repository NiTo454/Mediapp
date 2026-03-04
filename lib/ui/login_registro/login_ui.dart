import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:local_auth/local_auth.dart';
import '../../services/api_service.dart';
import 'package:get_it/get_it.dart';
import '../../services/auth_service.dart';
import '../../services/background_service.dart'; // <-- 1. Importar el servicio
import '../../di/dependencia_injection.dart';

class PantallaLogin extends StatefulWidget {
  final void Function()? onRegisterTap;
  final void Function(String usuario)? onLoginSuccess;

  const PantallaLogin({super.key, this.onRegisterTap, this.onLoginSuccess});

  @override
  State<PantallaLogin> createState() => _PantallaLoginState();
}

class _PantallaLoginState extends State<PantallaLogin> {
  final nombreController = TextEditingController();
  final codigoController = TextEditingController();
  final numeroController = TextEditingController();
  final passwordController = TextEditingController();

  final LocalAuthentication _auth = LocalAuthentication();

  bool _obscurePassword = true;
  bool _loading = false;
  bool _rememberMe = false;
  bool _biometricPromptShown = false;
  bool _userHasInteracted = false; // Flag to track user interaction
  bool _biometricsAvailable = false;

  @override
  void initState() {
    super.initState();
    _cargarCredencialesGuardadas();
    _checkBiometrics();
  }

  // Verificar si la biometría está disponible
  Future<void> _checkBiometrics() async {
    try {
      final bool canCheckBiometrics = await _auth.canCheckBiometrics;
      final bool isDeviceSupported = await _auth.isDeviceSupported();
      final List<BiometricType> availableBiometrics = await _auth.getAvailableBiometrics();

      if (mounted) {
        setState(() {
          _biometricsAvailable =
              canCheckBiometrics && isDeviceSupported && availableBiometrics.isNotEmpty;
        });
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error checking biometrics: $e');
      }
      if (mounted) {
        setState(() {
          _biometricsAvailable = false;
        });
      }
    }
  }

  Future<void> _cargarCredencialesGuardadas() async {
    final prefs = await SharedPreferences.getInstance();
    final savedUser = prefs.getString('usuario_guardado');
    final savedRemember = prefs.getBool('recordarme') ?? false;

    if (savedRemember && savedUser != null) {
      if (mounted) {
        setState(() {
          _rememberMe = true;
          final partes = savedUser.split('-');
          if (partes.length == 3) {
            nombreController.text = partes[0];
            codigoController.text = partes[1];
            numeroController.text = partes[2];
          }
        });
      }

      // Esperar a que el widget esté completamente construido
      if (mounted && !_biometricPromptShown && _biometricsAvailable) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          Future.delayed(const Duration(milliseconds: 500), () {
            // Only show dialog if user has not interacted with the screen
            if (mounted && !_userHasInteracted) {
              _biometricPromptShown = true;
              _mostrarDialogoBiometrico();
            }
          });
        });
      }
    }
  }

  // Mostrar diálogo antes de solicitar huella
  void _mostrarDialogoBiometrico() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.fingerprint),
            SizedBox(width: 8),
            Text('Autenticación Biométrica'),
          ],
        ),
        content: Text('¿Deseas iniciar sesión con tu huella digital?',
            style: TextStyle(fontSize: 14.sp)),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _biometricPromptShown = false;
            },
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              loginWithBiometrics();
            },
            child: const Text('Continuar'),
          ),
        ],
      ),
    );
  }

  /// Lógica para login con huella CORREGIDA
  Future<void> loginWithBiometrics() async {
    if (_loading) return;

    if (mounted) setState(() => _loading = true);

    try {
      final bool canCheckBiometrics = await _auth.canCheckBiometrics;
      final bool isDeviceSupported = await _auth.isDeviceSupported();

      if (!canCheckBiometrics || !isDeviceSupported) {
        _mostrarError(
          'La autenticación biométrica no está disponible en este dispositivo.',
        );
        return;
      }

      final prefs = await SharedPreferences.getInstance();
      final savedPassword = prefs.getString('password_guardada');
      final savedUser = prefs.getString('usuario_guardado');

      if (savedPassword == null || savedUser == null) {
        if (!mounted) return;
        _mostrarError(
          'No hay credenciales guardadas para autenticación biométrica.',
        );
        return;
      }

      final bool didAuthenticate = await _auth.authenticate(
        localizedReason: 'Autentícate con tu huella para iniciar sesión',
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
          useErrorDialogs: true,
        ),
      );

      if (didAuthenticate) {
        final partes = savedUser.split('-');
        if (partes.length == 3) {
          nombreController.text = partes[0];
          codigoController.text = partes[1];
          numeroController.text = partes[2];
        }
        passwordController.text = savedPassword;

        await login();
      } else {
        if (!mounted) return;
        _mostrarError('Autenticación biométrica fallida o cancelada.');
      }
    } catch (e) {
      debugPrint('Error en autenticación biométrica: $e');
      if (!mounted) return;
      _mostrarError('Error en la autenticación biométrica: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _guardarCredenciales() async {
    final prefs = await SharedPreferences.getInstance();
    if (_rememberMe) {
      final usuario = '${nombreController.text}-${codigoController.text}-${numeroController.text}';
      await prefs.setString('usuario_guardado', usuario);
      await prefs.setBool('recordarme', true);
      await prefs.setString('password_guardada', passwordController.text);
    } else {
      await prefs.remove('usuario_guardado');
      await prefs.setBool('recordarme', false);
      await prefs.remove('password_guardada');
    }
  }

  /// Lógica para iniciar sesión (MEJORADA)
  Future<void> login() async {
    if (nombreController.text.isEmpty ||
        codigoController.text.isEmpty ||
        numeroController.text.isEmpty ||
        passwordController.text.isEmpty) {
      _mostrarError('Por favor, completa todos los campos');
      return;
    }

    if (mounted) setState(() => _loading = true);

    try {
      final usuario = '${nombreController.text}-${codigoController.text}-${numeroController.text}';
      final apiService = getIt<ServicioApi>(); // Obtener la instancia
      final response = await apiService.loginUsuario(
        // Usar la instancia
        usuario,
        passwordController.text,
      );

      if (response != null && response['user'] != null) {
        // --- MEJORA: Iniciar el servicio en segundo plano ---
        await initializeBackgroundService(); // <-- 2. Iniciar servicio

        // +++ FIX: Guardar credenciales en AuthService para renovación de token (Refresh Token)
        final authService = getIt<AuthService>();
        await authService.login(
          response,
          username: usuario,
          password: passwordController.text,
        );

        await _guardarCredenciales();

        final prefs = await SharedPreferences.getInstance();
        if (response['user']['id'] != null) {
          await prefs.setInt('id', response['user']['id']);
        }
        await prefs.setString('token', response['token']);
        if (response['user']['nombre'] != null) {
          await prefs.setString('nombre_usuario', response['user']['nombre']);
        }

        if (widget.onLoginSuccess != null) {
          widget.onLoginSuccess!(usuario);
        }
      } else {
        // Este caso es por si la API devuelve una respuesta inesperada sin ser un error
        _mostrarError('Respuesta inválida del servidor');
      }
    } catch (e) {
      // Captura la excepción y muestra el mensaje específico
      _mostrarError(e.toString().replaceFirst("Exception: ", ""));
    } finally {
      if (mounted) setState(() => _loading = false);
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

  void _mostrarDialogoOlvidePassword() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Olvidaste tu contraseña?'),
        content: const Text(
          'Por favor contacta al administrador del sistema para recuperar tu contraseña.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      body: GestureDetector(
        onTap: () {
          _userHasInteracted = true;
          FocusScope.of(context).unfocus();
        },
        child: Container(
          decoration: const BoxDecoration(
            image: DecorationImage(
              image: AssetImage('assets/icons/fondoazul.jpg'),
              fit: BoxFit.cover,
            ),
          ),
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: 24.w),
              child: Container(
                constraints: BoxConstraints(maxWidth: 480.w),
                padding: EdgeInsets.all(40.w),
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
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildHeader(theme),
                    SizedBox(height: 40.h),
                    _buildUsuarioFields(colorScheme),
                    SizedBox(height: 24.h),
                    _buildPasswordField(colorScheme),
                    SizedBox(height: 20.h),
                    _buildOptionsRow(),
                    SizedBox(height: 28.h),
                    _buildLoginButton(colorScheme),
                    if (_rememberMe && _biometricsAvailable)
                      Padding(
                        padding: EdgeInsets.only(top: 16.h),
                        child: SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            icon: Icon(Icons.fingerprint, size: 20.w, color: colorScheme.primary),
                            label: Text(
                              'Acceder con huella digital',
                              style: TextStyle(
                                fontSize: 14.sp,
                                fontWeight: FontWeight.w500,
                                color: colorScheme.primary,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              padding: EdgeInsets.symmetric(vertical: 14.h),
                              side: BorderSide(
                                color: colorScheme.primary.withOpacity(0.3),
                                width: 1,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              backgroundColor: colorScheme.primary.withOpacity(0.05),
                            ),
                            onPressed: _loading ? null : loginWithBiometrics,
                          ),
                        ),
                      ),
                    SizedBox(height: 32.h),
                    _buildRegisterLink(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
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
          ),
        ),
        SizedBox(height: 10.h),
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

  Widget _buildUsuarioFields(ColorScheme colorScheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Credenciales de Usuario",
          style: TextStyle(
            fontSize: 14.sp,
            fontWeight: FontWeight.w600,
            color: const Color.fromARGB(255, 18, 9, 95),
            letterSpacing: 0.9,
          ),
        ),
        SizedBox(height: 12.h),
        Container(
          padding: EdgeInsets.symmetric(horizontal: 5.w),
          child: Row(
            children: [
              Expanded(
                flex: 5, // tamaño del contenedor
                child: TextField(
                  controller: nombreController,
                  textAlign: TextAlign.center,
                  maxLength: 30, // Permitir nombres más largos
                  style: TextStyle(
                    fontSize: 18.sp, // Aumentar tamaño de fuente
                    fontWeight: FontWeight.w400,
                  ),
                  decoration: InputDecoration(
                    hintText: "Nombre(s)",
                    hintStyle: TextStyle(
                      color: Colors.grey.shade500,
                      fontSize: 14.sp,
                    ),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(vertical: 1.h),
                    counterText: "", // Ocultar contador de caracteres
                  ),
                ),
              ),
              Container(
                width: 12.w,
                alignment: Alignment.center,
                child: Text(
                  "-",
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w500,
                    color: Colors.grey.shade500,
                  ),
                ),
              ),
              Expanded(
                flex: 5,
                child: TextField(
                  controller: codigoController,
                  textAlign: TextAlign.center,
                  maxLength: 30,
                  style: TextStyle(
                    fontSize: 18.sp, // Reducir tamaño de fuente
                    fontWeight: FontWeight.w400,
                  ),
                  decoration: InputDecoration(
                    hintText: "Cod",
                    hintStyle: TextStyle(
                      color: Colors.grey.shade500,
                      fontSize: 14.sp,
                    ),
                    border: InputBorder.none,
                    counterText: "",
                    contentPadding: EdgeInsets.symmetric(vertical: 1.h),
                  ),
                ),
              ),
              Container(
                width: 12.w,
                alignment: Alignment.center,
                child: Text(
                  "-",
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w500,
                    color: Colors.grey.shade500,
                  ),
                ),
              ),
              Expanded(
                flex: 5,
                child: TextField(
                  controller: numeroController,
                  textAlign: TextAlign.center,
                  maxLength: 30,
                  style: TextStyle(
                    fontSize: 18.sp, // Reducir tamaño de fuente
                    fontWeight: FontWeight.w400,
                  ),
                  decoration: InputDecoration(
                    hintText: "Número",
                    hintStyle: TextStyle(
                      color: Colors.grey.shade500,
                      fontSize: 14.sp,
                    ),
                    border: InputBorder.none,
                    counterText: "",
                    contentPadding: EdgeInsets.symmetric(vertical: 9.h),
                    isDense: true,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPasswordField(ColorScheme colorScheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Contraseña",
          style: TextStyle(
            fontSize: 14.sp,
            fontWeight: FontWeight.w600,
            color: const Color.fromARGB(255, 18, 9, 95),
            letterSpacing: 0.5,
          ),
        ),
        SizedBox(height: 12.h),
        Container(
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(12),
          ),
          child: TextField(
            controller: passwordController,
            obscureText: _obscurePassword,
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
                vertical: 16.h,
              ),
              suffixIcon: Padding(
                padding: EdgeInsets.only(right: 8.w),
                child: IconButton(
                  icon: Icon(
                    _obscurePassword ? Icons.visibility_off : Icons.visibility,
                    color: Colors.grey.shade500,
                    size: 20.w,
                  ),
                  onPressed: () {
                    if (mounted) {
                      setState(() => _obscurePassword = !_obscurePassword);
                    }
                  },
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

  Widget _buildOptionsRow() {
    return Column(
      children: [
        Row(
          children: [
            Container(
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Checkbox(
                    value: _rememberMe,
                    onChanged: (value) {
                      if (mounted) setState(() => _rememberMe = value ?? false);
                    },
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  GestureDetector(
                    onTap: () {
                      if (mounted) setState(() => _rememberMe = !_rememberMe);
                    },
                    child: Text(
                      "Recordar credenciales",
                      style: TextStyle(
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w500,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: 8.h),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(
              onPressed: _mostrarDialogoOlvidePassword,
              style: TextButton.styleFrom(
                padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                "¿Contraseña olvidada?",
                style: TextStyle(
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w500,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildLoginButton(ColorScheme colorScheme) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: _loading ? null : login,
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
                    "Iniciar Sesión",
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

  Widget _buildRegisterLink() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          "¿Nuevo en el sistema? ",
          style: TextStyle(
            fontSize: 12.sp,
            color: Colors.grey.shade900,
            fontWeight: FontWeight.w400,
          ),
        ),
        GestureDetector(
          onTap: widget.onRegisterTap,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
            child: Text(
              "Solicitar acceso",
              style: TextStyle(
                fontSize: 12.sp,
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    nombreController.dispose();
    codigoController.dispose();
    numeroController.dispose();
    passwordController.dispose();
    super.dispose();
  }
}
