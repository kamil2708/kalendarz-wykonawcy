import 'dart:io';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class ActionService {
  ActionService._();

  static Future<void> makePhoneCall(BuildContext context, String phoneNumber) async {
    final cleanPhone = phoneNumber.replaceAll(RegExp(r'\s+'), '');
    if (cleanPhone.isEmpty) {
      _showSnackbar(context, 'Brak numeru telefonu do wykonania połączenia.');
      return;
    }

    final Uri phoneUri = Uri(scheme: 'tel', path: cleanPhone);
    try {
      if (await canLaunchUrl(phoneUri)) {
        await launchUrl(phoneUri);
      } else {
        if (context.mounted) {
          _showSnackbar(context, 'Nie można uruchomić aplikacji telefonu.');
        }
      }
    } catch (e) {
      if (context.mounted) {
        _showSnackbar(context, 'Błąd podczas próby połączenia: $e');
      }
    }
  }

  static Future<void> sendEmail(
    BuildContext context,
    String email, {
    String subject = 'W sprawie zlecenia',
  }) async {
    final cleanEmail = email.trim();
    if (cleanEmail.isEmpty) {
      _showSnackbar(context, 'Brak adresu e-mail.');
      return;
    }

    final Uri emailUri = Uri(
      scheme: 'mailto',
      path: cleanEmail,
      queryParameters: {'subject': subject},
    );

    try {
      if (await canLaunchUrl(emailUri)) {
        await launchUrl(emailUri);
      } else {
        if (context.mounted) {
          _showSnackbar(context, 'Nie można uruchomić klienta poczty e-mail.');
        }
      }
    } catch (e) {
      if (context.mounted) {
        _showSnackbar(context, 'Błąd podczas wysyłania e-maila: $e');
      }
    }
  }

  static Future<void> openMaps(BuildContext context, String locationQuery) async {
    final query = locationQuery.trim();
    if (query.isEmpty) {
      _showSnackbar(context, 'Lokalizacja nie została podana.');
      return;
    }

    final encodedQuery = Uri.encodeComponent(query);

    // Próba natywna (Android: geo:0,0?q=..., iOS: maps:?q=...)
    Uri nativeMapUri;
    if (Platform.isIOS) {
      nativeMapUri = Uri.parse('maps:?q=$encodedQuery');
    } else {
      nativeMapUri = Uri.parse('geo:0,0?q=$encodedQuery');
    }

    // Zapasowy uniwersalny link Google Maps
    final Uri webMapUri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=$encodedQuery',
    );

    try {
      if (await canLaunchUrl(nativeMapUri)) {
        await launchUrl(nativeMapUri, mode: LaunchMode.externalApplication);
      } else if (await canLaunchUrl(webMapUri)) {
        await launchUrl(webMapUri, mode: LaunchMode.externalApplication);
      } else {
        if (context.mounted) {
          _showSnackbar(context, 'Nie znaleziono aplikacji do obsługi map.');
        }
      }
    } catch (e) {
      // Fallback w razie błędu protokołu geo
      try {
        await launchUrl(webMapUri, mode: LaunchMode.externalApplication);
      } catch (innerError) {
        if (context.mounted) {
          _showSnackbar(context, 'Nie udało się otworzyć mapy: $innerError');
        }
      }
    }
  }

  static void _showSnackbar(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 3),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
