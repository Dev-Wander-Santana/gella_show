import 'package:flutter/material.dart';

/// Vermelho da logo Gella Show.
const corMarca = Color(0xFFC83E38);
const corFundo = Color(0xFFFBF7F5);

/// Quantidade a partir da qual o estoque é considerado baixo.
const limiteEstoqueBaixo = 10;

ThemeData temaGella() {
  final esquema = ColorScheme.fromSeed(seedColor: corMarca).copyWith(
    primary: corMarca,
    onPrimary: Colors.white,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: esquema,
    scaffoldBackgroundColor: corFundo,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: corMarca,
      elevation: 0,
      scrolledUnderElevation: 1,
      surfaceTintColor: Colors.transparent,
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
      filled: true,
      fillColor: Colors.white,
    ),
  );
}
