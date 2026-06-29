import 'package:flutter/material.dart';

/// A lightweight class to replace [FontAwesomeIcons] for common social icons.
/// This helps reduce bundle size by removing the font_awesome_flutter dependency.
class AppIcons {
  /// Google icon using a custom painter or SVG path could be used, 
  /// but for now we'll use a standard Material icon or a simple placeholder 
  /// to ensure functionality while planning the next step.
  static const IconData google = Icons.g_mobiledata;

  /// Custom icon data for Instagram
  static const IconData instagram = Icons.camera_alt_outlined;

  /// Custom icon data for WhatsApp
  static const IconData whatsapp = Icons.chat_bubble_outline_rounded;

  /// Custom icon data for X (Twitter)
  static const IconData xTwitter = Icons.close_rounded;
}
