import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'package:mediapp/app_routes.dart';
import 'package:mediapp/di/dependencia_injection.dart';
import 'package:mediapp/services/auth_service.dart';
import 'package:mediapp/services/notificaciones_service.dart';
import 'package:mediapp/services/qr_service.dart';
import 'package:mediapp/services/sync_provider.dart';
import 'package:mediapp/ui/navigation/auth_gate.dart';
import 'package:mediapp/ui/providers/bottom_nav_provider.dart';
import 'package:mediapp/ui/theme/theme_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: ".env");
  // Inicializa y solicita permisos de una vez.
  final notificacionesService = NotificacionesService();
  await notificacionesService.init();
  await notificacionesService.solicitarPermisoNotificaciones();
  await DependencyInjection.setup(); // Configura GetIt
  await QRServicio.inicializar(); // Asegurar que el servicio de QR esté listo

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => SyncProvider()),
        ChangeNotifierProvider(create: (_) => BottomNavBarProvider()),
        ChangeNotifierProvider(create: (_) => getIt<AuthService>()),
        Provider<NotificacionesService>(
            create: (_) => getIt<NotificacionesService>()),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Envuelve MaterialApp con ScreenUtilInit para configurar la responsividad.
    return ScreenUtilInit(
      designSize: const Size(375, 812), // Tamaño de diseño base (ej. iPhone X)
      minTextAdapt: true, // Permite que el texto se adapte
      splitScreenMode: true, // Soporte para pantalla dividida
      builder: (context, child) {
        return Consumer<ThemeProvider>(
          builder: (context, themeProvider, child) {
            return MaterialApp(
              title: 'MediApp',
              debugShowCheckedModeBanner: false,
              theme: themeProvider.theme.copyWith(),
              routes: AppRoutes.routes,
            );
          },
        );
      },
    );
  }
}
