import 'package:flutter/material.dart';

// Paleta de colores para el modo oscuro
const pantone532 = Color(0xFF1E1E33); // Fondo principal (Aclarado)
const pantone2747 = Color(0xFF2C2E74); // Azul (Primario)
const pantone192 = Color(0xFFE62645); // Rojo (Secundario/Error)
const pantone465 = Color(0xFFC09B56); // Dorado (Acento/Éxito)
const blanco = Color(0xFFFFFFFF); // Texto principal
const superficieOscura =
    Color(0xFF2A2A45); // Superficies de tarjetas (Aclarado)

ThemeData darkMode = ThemeData(
  brightness: Brightness.dark,
  colorScheme: ColorScheme.dark(
    surface: superficieOscura, // Color para tarjetas y superficies elevadas
    primary: pantone2747,
    secondary: pantone192,
    tertiary: pantone465,
    error: pantone192,
    onSurface: blanco.withAlpha(230),
    onPrimary: blanco,
    onSecondary: blanco,
    onError: blanco,
    outline: pantone2747.withAlpha(179),
    shadow: Colors.black.withAlpha(77),
    onSurfaceVariant: Colors.grey[300]!,
    surfaceContainerHighest: superficieOscura,
  ),
  scaffoldBackgroundColor: pantone532,
  appBarTheme: const AppBarTheme(
    backgroundColor: pantone2747,
    foregroundColor: blanco,
    elevation: 0,
    centerTitle: true,
  ),
  textTheme: const TextTheme(
    bodyLarge: TextStyle(color: Color(0xE6FFFFFF)), // 80% opacity
    bodyMedium: TextStyle(color: Color(0xB3FFFFFF)), // 70% opacity
    titleLarge: TextStyle(color: blanco, fontWeight: FontWeight.bold),
    titleMedium: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
    labelLarge: TextStyle(color: pantone2747, fontWeight: FontWeight.w600),
  ),
  iconTheme: const IconThemeData(color: Colors.white),
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: pantone532.withAlpha(128),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(16)),
      borderSide: BorderSide(color: pantone2747.withAlpha(128)),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(16)),
      borderSide: BorderSide(color: pantone2747.withAlpha(128)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(16)),
      borderSide: BorderSide(color: pantone2747, width: 2),
    ),
    hintStyle: TextStyle(color: blanco.withAlpha(128)),
    labelStyle: TextStyle(color: pantone2747),
    prefixIconColor: blanco,
  ),
  elevatedButtonTheme: ElevatedButtonThemeData(
    style: ElevatedButton.styleFrom(
      backgroundColor: pantone2747,
      foregroundColor: blanco,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      textStyle: const TextStyle(fontWeight: FontWeight.bold),
    ),
  ),
);
