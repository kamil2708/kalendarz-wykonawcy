import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

class ActionService {
  ActionService._();

  static Future<void> makePhoneCall(
    BuildContext context,
    String phoneNumber,
  ) async {
    final cleanPhone = phoneNumber.replaceAll(RegExp(r'\s+'), '');
    if (cleanPhone.isEmpty) {
      _showSnackbar(context, 'Brak numeru telefonu do wykonania połączenia.');
      return;
    }

    final Uri phoneUri = Uri(scheme: 'tel', path: cleanPhone);
    try {
      final launched = await launchUrl(phoneUri);
      if (!launched && context.mounted) {
        _showSnackbar(context, 'Nie można uruchomić aplikacji telefonu.');
      }
    } catch (e) {
      if (context.mounted) {
        _showSnackbar(context, 'Błąd podczas próby połączenia: $e');
      }
    }
  }

  static Future<void> sendSms(
    BuildContext context,
    String phoneNumber, {
    String? body,
  }) async {
    final cleanPhone = phoneNumber.replaceAll(RegExp(r'\s+'), '');
    if (cleanPhone.isEmpty) {
      _showSnackbar(context, 'Brak numeru telefonu do wysłania SMS.');
      return;
    }

    final String? encodedBody =
        (body != null && body.trim().isNotEmpty)
            ? 'body=${Uri.encodeComponent(body.trim())}'
            : null;
    final Uri smsUri = Uri(
      scheme: 'sms',
      path: cleanPhone,
      query: encodedBody,
    );

    try {
      final launched = await launchUrl(smsUri);
      if (!launched && context.mounted) {
        _showSnackbar(context, 'Nie można uruchomić aplikacji SMS.');
      }
    } catch (e) {
      if (context.mounted) {
        _showSnackbar(context, 'Błąd podczas wysyłania SMS: $e');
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

    // Używamy query + Uri.encodeComponent, aby spacje były kodowane jako %20 zamiast '+'
    final Uri emailUri = Uri(
      scheme: 'mailto',
      path: cleanEmail,
      query: 'subject=${Uri.encodeComponent(subject)}',
    );

    try {
      final launched = await launchUrl(emailUri);
      if (!launched && context.mounted) {
        _showSnackbar(context, 'Nie można uruchomić klienta poczty e-mail.');
      }
    } catch (e) {
      if (context.mounted) {
        _showSnackbar(context, 'Błąd podczas otwierania poczty: $e');
      }
    }
  }

  static Future<void> openMaps(
    BuildContext context,
    String locationQuery,
  ) async {
    final query = locationQuery.trim();
    if (query.isEmpty) {
      _showSnackbar(context, 'Lokalizacja nie została podana.');
      return;
    }

    final encodedQuery = Uri.encodeComponent(query);

    final Uri nativeMapUri = Platform.isIOS
        ? Uri.parse('maps:?q=$encodedQuery')
        : Uri.parse('geo:0,0?q=$encodedQuery');

    final Uri webMapUri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=$encodedQuery',
    );

    try {
      if (await canLaunchUrl(nativeMapUri)) {
        await launchUrl(nativeMapUri, mode: LaunchMode.externalApplication);
      } else if (await canLaunchUrl(webMapUri)) {
        await launchUrl(webMapUri, mode: LaunchMode.externalApplication);
      } else if (context.mounted) {
        _showSnackbar(context, 'Nie znaleziono aplikacji do obsługi map.');
      }
    } catch (_) {
      try {
        await launchUrl(webMapUri, mode: LaunchMode.externalApplication);
      } catch (innerError) {
        if (context.mounted) {
          _showSnackbar(context, 'Nie udało się otworzyć mapy: $innerError');
        }
      }
    }
  }

  static Future<void> openExternalUrl(BuildContext context, String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
      _showSnackbar(context, 'Nieprawidłowy adres linku.');
      return;
    }
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && context.mounted) {
        _showSnackbar(context, 'Nie udało się otworzyć linku.');
      }
    } catch (e) {
      if (context.mounted) {
        _showSnackbar(context, 'Błąd otwierania linku: $e');
      }
    }
  }

  static Future<void> copyToClipboard(
    BuildContext context,
    String text,
    String label,
  ) async {
    if (text.trim().isEmpty) {
      _showSnackbar(context, 'Brak danych do skopiowania.');
      return;
    }
    await Clipboard.setData(ClipboardData(text: text.trim()));
    if (context.mounted) {
      _showSnackbar(context, 'Skopiowano: $label');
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
