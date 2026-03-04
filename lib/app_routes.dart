import 'package:flutter/material.dart';
import 'package:mediapp/ui/login_registro/login_ui.dart';
import 'package:mediapp/ui/login_registro/registro_ui.dart';
import 'package:mediapp/ui/configuracion/opciones/espaciolibre.dart';
import 'package:mediapp/ui/navigation/auth_gate.dart';
import 'package:mediapp/ui/pages/entrega_individual.dart';
import 'package:mediapp/ui/pages/entrega_edificio.dart';

class AppRoutes {
  static const splash = '/';
  static const login = '/login';
  static const registro = '/registro';
  static const storageInfo = '/storage-info';
  static const entregaIndividual = '/entrega-individual';
  static const notificaciones = '/adeudos';
  static const entregaEdificio = '/entrega-edificio';

  static Map<String, WidgetBuilder> get routes {
    return {
      // La ruta inicial ahora será AuthGate que decide si mostrar login o la app
      splash: (context) => const AuthGate(),
      login: (context) => const PantallaLogin(),
      registro: (context) => const PantallaRegistro(),
      // Las rutas de settings y ayuda se manejan en MainNavigator
      storageInfo: (context) => const StorageInfoScreen(),
      entregaIndividual: (context) => const QREntregaIndividualWrapper(),
      entregaEdificio: (context) => const QREntregaEdificio(),
    };
  }
}
