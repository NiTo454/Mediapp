import 'package:flutter/material.dart';
import 'package:mediapp/ui/theme/theme_provider.dart';
import 'package:provider/provider.dart';

class Ayudaconfiguracion extends StatefulWidget {
  const Ayudaconfiguracion({super.key});

  @override
  State<Ayudaconfiguracion> createState() => _AyudaconfiguracionState();
}

class _AyudaconfiguracionState extends State<Ayudaconfiguracion> {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: const Text('Ayuda y Soporte'),
        backgroundColor: theme.colorScheme.primary,
        foregroundColor: theme.colorScheme.onPrimary,
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text('Acerca de la App'),
              subtitle: const Text('Información de la versión y detalles'),
              onTap: () => _mostrarDialogoAcercaDe(context),
            ),
            ListTile(
              leading: const Icon(Icons.security),
              title: const Text('Política de Privacidad'),
              subtitle:
                  const Text('Términos, condiciones y protección de datos'),
              onTap: () => _mostrarDialogoPrivacidad(context),
            ),
            ListTile(
              leading: const Icon(Icons.help_outline),
              title: const Text('Centro de Ayuda'),
              subtitle: const Text('Preguntas frecuentes y soporte'),
              onTap: () => _mostrarDialogoAyuda(context),
            ),
            ListTile(
              leading: const Icon(Icons.contact_support),
              title: const Text('Contacto'),
              subtitle: const Text('Soporte técnico y asistencia'),
              onTap: () => _mostrarDialogoContacto(context),
            ),
            ListTile(
              leading: const Icon(Icons.update),
              title: const Text('Actualizaciones'),
              subtitle: const Text('Últimas novedades y mejoras'),
              onTap: () => _mostrarDialogoActualizaciones(context),
            ),
            const Divider(height: 32),
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Text(
                'Preguntas Frecuentes',
                style: theme.textTheme.titleLarge?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            _buildFAQItem(
              context,
              question: '¿Cómo escanear un recibo?',
              answer:
                  'Ve a "Escanear Recibo" y sigue las instrucciones en pantalla.',
            ),
            _buildFAQItem(
              context,
              question: '¿Se requiere conexión a internet?',
              answer:
                  'Solo para sincronizar datos. El escaneo funciona offline.',
            ),
            _buildFAQItem(
              context,
              question: '¿Cómo activar la biometría?',
              answer:
                  'En Configuración > Seguridad puedes activar el acceso con huella.',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFAQItem(BuildContext context,
      {required String question, required String answer}) {
    return ListTile(
      title:
          Text(question, style: const TextStyle(fontWeight: FontWeight.bold)),
      subtitle: Text(answer),
    );
  }

  void _mostrarDialogoAcercaDe(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Acerca de la App'),
        content: const SingleChildScrollView(child: _AcercaDeContent()),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  void _mostrarDialogoPrivacidad(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Política de Privacidad'),
        content: const SingleChildScrollView(
          child: Text(
            'En MediApp nos comprometemos a proteger tu privacidad y datos personales. '
            'Toda la información recopilada se utiliza únicamente para mejorar '
            'tu experiencia en la aplicación.\n\n'
            '• Tus datos de medidores se almacenan localmente\n'
            '• Los recibos escaneados se procesan de forma segura\n'
            '• No compartimos tu información con terceros\n'
            '• Cumplimos con las normativas de protección de datos',
          ),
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

  void _mostrarDialogoAyuda(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('¿Cómo podemos ayudarte?'),
        content: const Text(
          "Estamos aquí para resolver tus dudas y problemas técnicos. "
          "Si necesitas asistencia adicional, contacta a nuestro equipo de soporte.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('De acuerdo'),
          ),
        ],
      ),
    );
  }

  void _mostrarDialogoContacto(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Soporte Técnico'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildContactInfo(context, Icons.email, 'soporte@mediapp.com'),
              _buildContactInfo(context, Icons.phone, '+1 234 567 8900'),
              _buildContactInfo(
                context,
                Icons.access_time,
                'Lun-Vie: 9:00 - 18:00',
              ),
            ],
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

  Widget _buildContactInfo(BuildContext context, IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        children: [
          Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 16),
          Text(text),
        ],
      ),
    );
  }

  void _mostrarDialogoActualizaciones(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Últimas Actualizaciones'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildUpdateItem(
                  'v1.0.0', 'Versión inicial con funcionalidades básicas'),
              _buildUpdateItem('v1.1.0', 'Mejoras en el escáner de recibos'),
              _buildUpdateItem('v1.2.0', 'Sincronización en segundo plano'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Excelente'),
          ),
        ],
      ),
    );
  }

  Widget _buildUpdateItem(String version, String description) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(version, style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(description),
        ],
      ),
    );
  }
}

class _AcercaDeContent extends StatelessWidget {
  const _AcercaDeContent();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset("assets/images/CAAMTHDEVS-02.png", height: 80),
        const SizedBox(height: 24),
        Text(
          "MediApp",
          style: theme.textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Text(
          "Versión 1.0.0 (beta)",
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 16),
        Text(
          "© 2025 CAAMTH. Todos los derechos reservados.",
          style: theme.textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
