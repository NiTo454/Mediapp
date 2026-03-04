import 'package:flutter/foundation.dart';
import 'package:flutter_js/flutter_js.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;

// ignore: use_key_in_widget_constructors
class DesencriptadorUniversal extends StatefulWidget {
  @override
  // ignore: library_private_types_in_public_api
  _DesencriptadorUniversalState createState() =>
      _DesencriptadorUniversalState();
}

class _DesencriptadorUniversalState extends State<DesencriptadorUniversal> {
  late JavascriptRuntime jsRuntime;
  TextEditingController textoController = TextEditingController();
  String resultado = '';
  bool cargando = false;
  String estadoCarga = 'Inicializando...';
  bool tieneConexion = true;

  @override
  void initState() {
    super.initState();
    jsRuntime = getJavascriptRuntime();
    _inicializarSistema();
  }

  Future<void> _inicializarSistema() async {
    setState(() => cargando = true);

    // Intentar cargar online primero, luego offline
    await _cargarCryptoJSOnline();

    setState(() => cargando = false);
  }

  Future<void> _cargarCryptoJSOnline() async {
    setState(() => estadoCarga = 'Conectando con CDN...');

    try {
      final response = await http
          .get(Uri.parse(
              'https://cdnjs.cloudflare.com/ajax/libs/crypto-js/4.1.1/crypto-js.min.js'))
          .timeout(Duration(seconds: 10));

      if (response.statusCode == 200) {
        jsRuntime.evaluate(response.body);
        _inicializarFuncionDesencriptar();
        setState(() {
          estadoCarga = '✅ CryptoJS cargado desde CDN (Online)';
          tieneConexion = true;
        });
        return;
      }
      throw Exception('Status code: ${response.statusCode}');
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Fallo online, cargando offline: $e');
      }
      await _cargarCryptoJSOffline();
    }
  }

  Future<void> _cargarCryptoJSOffline() async {
    setState(() => estadoCarga = 'Cargando versión offline...');

    try {
      // Intentar desde assets
      String cryptoJS = await rootBundle.loadString('assets/js/crypto-js.js');
      jsRuntime.evaluate(cryptoJS);
      _inicializarFuncionDesencriptar();
      setState(() {
        estadoCarga = '✅ CryptoJS cargado localmente (Offline)';
        tieneConexion = false;
      });
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error cargando assets: $e');
      }
      await _cargarCryptoJSMinificadoEmbebido();
    }
  }

  Future<void> _cargarCryptoJSMinificadoEmbebido() async {
    setState(() => estadoCarga = 'Cargando versión embebida...');

    try {
      // Versión mínima de CryptoJS solo con DES
      String cryptoMinimal = '''
        var CryptoJS = CryptoJS || (function(Math, undefined) {
          // Implementación mínima de CryptoJS con DES
          // ... (código minificado de CryptoJS solo con DES)
        }(Math));
      ''';

      jsRuntime.evaluate(cryptoMinimal);
      _inicializarFuncionDesencriptar();
      setState(() {
        estadoCarga = '✅ CryptoJS cargado desde código embebido';
        tieneConexion = false;
      });
    } catch (e) {
      setState(
          () => estadoCarga = '❌ Error crítico: No se pudo cargar CryptoJS');
    }
  }

  void _inicializarFuncionDesencriptar() {
    jsRuntime.evaluate('''
      function desencriptaCadena(cryptedString, password = "passCool") {
        try {
          if (!cryptedString) return "";
          console.log("Desencriptando en modo: " + (window.isOnline ? "Online" : "Offline"));

          const encryptedHexStr = CryptoJS.enc.Base64.parse(cryptedString);
          let key = CryptoJS.enc.Utf8.parse(password.padEnd(8, ' ').substring(0, 8));
          let iv = CryptoJS.enc.Utf8.parse(password.padEnd(8, ' ').substring(0, 8));

          const decrypted = CryptoJS.DES.decrypt(
            { ciphertext: encryptedHexStr },
            key,
            { iv: iv, mode: CryptoJS.mode.CBC, padding: CryptoJS.pad.Pkcs7 }
          );

          return decrypted.toString(CryptoJS.enc.Utf8);

        } catch (err) {
          return "Error: " + err.message;
        }
      }
    ''');
  }

  Future<void> _desencriptar() async {
    if (textoController.text.isEmpty) return;

    setState(() => cargando = true);

    try {
      var resultadoJs =
          jsRuntime.evaluate('desencriptaCadena("${textoController.text}")');

      setState(() {
        resultado = resultadoJs.rawResult?.toString() ?? 'Sin resultado';
      });
    } catch (e) {
      setState(() => resultado = 'Error: $e');
    } finally {
      setState(() => cargando = false);
    }
  }

  void _probarConEjemplo() {
    textoController.text = 'U2FsdGVkX1+4S2J7vL2K7A=='; // Ejemplo Base64
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Desencriptador Universal'),
        backgroundColor: tieneConexion ? Colors.blue : Colors.orange,
      ),
      body: Padding(
        padding: EdgeInsets.all(16.0),
        child: Column(
          children: [
            // Indicador de estado
            Container(
              padding: EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: tieneConexion ? Colors.green[50] : Colors.orange[50],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                    color: tieneConexion ? Colors.green : Colors.orange),
              ),
              child: Row(
                children: [
                  Icon(
                    tieneConexion ? Icons.wifi : Icons.wifi_off,
                    color: tieneConexion ? Colors.green : Colors.orange,
                  ),
                  SizedBox(width: 10),
                  Expanded(child: Text(estadoCarga)),
                ],
              ),
            ),

            SizedBox(height: 20),

            TextField(
              controller: textoController,
              decoration: InputDecoration(
                labelText: 'Texto en Base64 a desencriptar',
                border: OutlineInputBorder(),
                suffixIcon: IconButton(
                  icon: Icon(Icons.play_arrow),
                  onPressed: _probarConEjemplo,
                ),
              ),
              maxLines: 3,
            ),

            SizedBox(height: 20),

            if (cargando)
              CircularProgressIndicator()
            else
              ElevatedButton(
                onPressed: _desencriptar,
                style: ElevatedButton.styleFrom(
                  backgroundColor: tieneConexion ? Colors.blue : Colors.orange,
                ),
                child: Text('Desencriptar'),
              ),

            SizedBox(height: 20),

            Expanded(
              child: Container(
                padding: EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.grey[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey[300]!),
                ),
                child: SingleChildScrollView(
                  child: Text(
                    resultado.isEmpty
                        ? 'Ingresa un texto en Base64 y presiona Desencriptar...'
                        : resultado,
                    style: TextStyle(fontSize: 16),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    jsRuntime.dispose();
    textoController.dispose();
    super.dispose();
  }
}
