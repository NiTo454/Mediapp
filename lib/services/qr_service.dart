import 'package:flutter_js/flutter_js.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

class QRServicio {
  static late JavascriptRuntime _jsRuntime;
  static bool _inicializado = false;
  // Corregido: El método debe ser público para ser llamado desde main.dart
  static Future<void> inicializar() async {
    if (_inicializado) return;

    _jsRuntime = getJavascriptRuntime();

    try {
      // Cargar CryptoJS desde assets
      String cryptoJS = await rootBundle.loadString('assets/Js/crypto-js.js');
      _jsRuntime.evaluate(cryptoJS);

      // Inicializar función de desencriptación
      _jsRuntime.evaluate('''
        function desencriptaCadena(cryptedString, password = "passCool") {
          try {
            if (!cryptedString) return "";

            // Decodificar URL encoding primero
            try {
              cryptedString = decodeURIComponent(cryptedString);
            } catch (e) {
              console.log("No se pudo decodificar URL: " + e);
            }

            // Convertimos el string base64 a bytes
            const encryptedHexStr = CryptoJS.enc.Base64.parse(cryptedString);

            // Convertimos password a WordArray de 8 bytes (DES requiere 64 bits)
            let key = CryptoJS.enc.Utf8.parse(password.padEnd(8, ' ').substring(0, 8));
            let iv = CryptoJS.enc.Utf8.parse(password.padEnd(8, ' ').substring(0, 8));

            // Desciframos usando DES CBC con PKCS7
            const decrypted = CryptoJS.DES.decrypt(
              { ciphertext: encryptedHexStr },
              key,
              { iv: iv, mode: CryptoJS.mode.CBC, padding: CryptoJS.pad.Pkcs7 }
            );

            return decrypted.toString(CryptoJS.enc.Utf8);

          } catch (err) {
            console.error("Error desencriptando: " + err.message);
            return "";
          }
        }
      ''');

      _inicializado = true;
      debugPrint('✅ QRServicio inicializado correctamente');
    } catch (e) {
      debugPrint('❌ Error inicializando QRServicio: $e');
      throw Exception('No se pudo inicializar el servicio de desencriptación');
    }
  }

  // Método para extraer parámetros de URL en Dart
  static String _extraerParametroURL(String url, String parametro) {
    try {
      final uri = Uri.parse(url);
      final valor = uri.queryParameters[parametro];
      return valor ?? '';
    } catch (e) {
      debugPrint('❌ Error extrayendo parámetro $parametro: $e');
      return '';
    }
  }

  // Método principal para procesar QR
  static Future<String> procesarQR(String codigoQR,
      {String password = "passCool"}) async {
    try {
      await inicializar(); // Corregido: Llamar al método público

      String textoParaDesencriptar = '';

      // Verificar si es una URL con parámetros
      if (codigoQR.contains('http') && codigoQR.contains('cod=')) {
        String codParam = _extraerParametroURL(codigoQR, 'cod');
        String validoParam = _extraerParametroURL(codigoQR, 'valido');

        debugPrint('🔗 URL detectada - cod: $codParam, valido: $validoParam');

        if (codParam.isEmpty) {
          return "ERROR: No se encontró parámetro 'cod' en la URL";
        }

        textoParaDesencriptar = codParam;

        // Si hay parámetro valido, también desencriptarlo
        if (validoParam.isNotEmpty) {
          String validoDesencriptado =
              await _desencriptarConJS(validoParam, password);
          if (validoDesencriptado.isNotEmpty) {
            debugPrint('🔐 Valido desencriptado: $validoDesencriptado');
          }
        }
      } else {
        // Es texto directo
        textoParaDesencriptar = codigoQR;
        debugPrint('📝 Texto directo detectado: $textoParaDesencriptar');
      }

      // Desencriptar el texto principal
      String resultado =
          await _desencriptarConJS(textoParaDesencriptar, password);

      if (resultado.isEmpty) {
        return "ERROR: No se pudo desencriptar el código";
      }

      debugPrint('✅ Resultado desencriptado: $resultado');
      return resultado;
    } catch (e) {
      debugPrint('❌ Error procesando QR: $e');
      return "Error: $e";
    }
  }

  // Método auxiliar para desencriptar con JavaScript
  static Future<String> _desencriptarConJS(
      String texto, String password) async {
    try {
      String textoEscapado = texto.replaceAll('"', '\\"');

      var resultado = _jsRuntime
          .evaluate('desencriptaCadena("$textoEscapado", "$password")');

      return resultado.rawResult?.toString() ?? '';
    } catch (e) {
      debugPrint('❌ Error en desencriptación JS: $e');
      return '';
    }
  }

  static void dispose() {
    if (_inicializado) {
      _jsRuntime.dispose();
      _inicializado = false;
    }
  }
}
