import 'package:flutter/material.dart';

/// Cores de arte provisórias. Servem para a prévia do editor até o desenho
/// final da pasta base existir. Não são a paleta de interface.
class AvatarPalette {
  const AvatarPalette._();

  static const skin = <String, Color>{
    'pele-clara-neutra': Color(0xFFF6D7C3),
    'pele-clara-rosada': Color(0xFFF3C1B0),
    'pele-media-dourada': Color(0xFFE0A878),
    'pele-media': Color(0xFFC68642),
    'pele-escura': Color(0xFF8D5524),
    'pele-escura-profunda': Color(0xFF4B2E1F),
  };

  static const hair = <String, Color>{
    'cabelo-preto': Color(0xFF1C1C1C),
    'cabelo-castanho-escuro': Color(0xFF3B2416),
    'cabelo-castanho': Color(0xFF6B3E26),
    'cabelo-ruivo': Color(0xFFB5522A),
    'cabelo-loiro': Color(0xFFE6C27A),
    'cabelo-grisalho': Color(0xFFB7B1A8),
    'cabelo-branco': Color(0xFFF4F1EA),
    'cabelo-coral': Color(0xFFE07A5F),
    'cabelo-rosa': Color(0xFFE7A0C4),
  };

  static const iris = <String, Color>{
    'iris-castanha': Color(0xFF6B3E26),
    'iris-verde': Color(0xFF3E7A4C),
    'iris-azul': Color(0xFF3A6EA5),
    'iris-mel': Color(0xFFC68642),
  };

  static const clothes = <String, Color>{
    'roupa-turquesa': Color(0xFF00BFA6),
    'roupa-verde': Color(0xFF00796B),
    'roupa-petroleo': Color(0xFF263D42),
    'roupa-ambar': Color(0xFFFFB86B),
    'roupa-lavanda': Color(0xFFB9A5E8),
    'roupa-coral': Color(0xFFE07A5F),
    'roupa-creme': Color(0xFFF7F5EF),
    'roupa-azul': Color(0xFF253C8B),
  };

  static const coat = <String, Color>{
    'pelagem-branco': Color(0xFFF7F5EF),
    'pelagem-cinzento': Color(0xFF9AA7A6),
    'pelagem-preto': Color(0xFF1C2426),
    'pelagem-amarelo': Color(0xFFE6C27A),
    'pelagem-laranja': Color(0xFFE08A3C),
    'pelagem-castanho': Color(0xFF8D5524),
    'pelagem-castanho-claro': Color(0xFFC4A574),
    'pelagem-castanho-escuro': Color(0xFF4B2E1F),
    'pelagem-bege': Color(0xFFE4D2B0),
  };

  static Color skinOf(String? id) => skin[id] ?? skin['pele-media']!;

  static Color hairOf(String? id) => hair[id] ?? hair['cabelo-castanho']!;

  static Color irisOf(String? id) => iris[id] ?? iris['iris-castanha']!;

  static Color clothesOf(String? id) =>
      clothes[id] ?? clothes['roupa-turquesa']!;

  static Color coatOf(String? id) => coat[id] ?? coat['pelagem-castanho']!;
}
