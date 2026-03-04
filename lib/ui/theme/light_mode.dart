import 'package:flutter/material.dart';

// Paleta de colores para el modo claro
const lPrimary = Color(0xFF2C2E74); // Azul profesional
const lSecondary = Color(0xFFE62645); // Rojo para acentos
const lTertiary = Color(0xFFC09B56); // Dorado elegante
const lBackground = Color(0xFFF8F9FA); // Fondo gris muy claro
const lSurface = Color(0xFFFFFFFF); // Superficies blancas
const lOnBackground = Color(0xFF1A1A1A); // Texto principal
const lOutline = Color(0xFFE0E0E0); // Bordes sutiles

ThemeData lightMode = ThemeData(
  brightness: Brightness.light,
  colorScheme: const ColorScheme.light(
    primary: Color.fromRGBO(44, 46, 116, 1),
    secondary: lSecondary,
    tertiary: lTertiary,
    surface: lSurface,
    onSurface: lOnBackground,
    outline: lOutline,
    onSurfaceVariant: Color(0xFF666666), // Texto secundario
    error: lSecondary,
    onPrimary: Colors.white,
    onSecondary: Colors.white,
    onError: Colors.white,
  ),
  scaffoldBackgroundColor: lBackground,
  appBarTheme: const AppBarTheme(
    backgroundColor: lPrimary,
    foregroundColor: Colors.white,
    elevation: 1,
    centerTitle: true,
  ),
  cardTheme: const CardThemeData(
    elevation: 1,
    color: lSurface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(12)),
      side: BorderSide(color: lOutline),
    ),
  ),
  textTheme: TextTheme(
    bodyLarge: TextStyle(color: lOnBackground),
    bodyMedium: TextStyle(color: lOnBackground.withAlpha(204)),
    titleLarge: TextStyle(color: lPrimary, fontWeight: FontWeight.bold),
    titleMedium: TextStyle(color: lPrimary, fontWeight: FontWeight.w600),
    labelLarge: TextStyle(color: lPrimary, fontWeight: FontWeight.w600),
  ),
  iconTheme: const IconThemeData(color: lPrimary),
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: lSurface,
    border: const OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(16)),
      borderSide: BorderSide.none,
    ),
    enabledBorder: const OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(16)),
      borderSide: BorderSide.none,
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: const BorderRadius.all(Radius.circular(16)),
      borderSide: BorderSide(color: lPrimary, width: 2),
    ),
    hintStyle: TextStyle(color: lOnBackground.withAlpha(128)),
    labelStyle: const TextStyle(color: lPrimary),
    prefixIconColor: lPrimary,
  ),
  elevatedButtonTheme: ElevatedButtonThemeData(
    style: ElevatedButton.styleFrom(
      backgroundColor: lPrimary,
      foregroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      textStyle: const TextStyle(fontWeight: FontWeight.bold),
    ),
  ),
);
