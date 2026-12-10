import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Ссылка, найденная в тексте объекта.
class LinkInfo {
  const LinkInfo({
    required this.url,
    required this.start,
    required this.end,
    this.driveId,
    this.driveKind = '',
  });

  /// Нормализованный URL (для www. добавляется https://).
  final String url;

  /// Границы ссылки в исходном тексте (для подсветки).
  final int start;
  final int end;

  /// Идентификатор файла/папки Google Диска, если ссылка ведёт туда.
  final String? driveId;

  /// file, folder, document, spreadsheet, presentation, form.
  final String driveKind;

  bool get isGoogleDrive => driveId != null && driveId!.isNotEmpty;

  /// Человеко-понятное название, пока настоящее имя файла не загружено.
  String get fallbackTitle {
    if (isGoogleDrive) {
      return switch (driveKind) {
        'folder' => 'Папка Google Диска',
        'document' => 'Документ Google',
        'spreadsheet' => 'Таблица Google',
        'presentation' => 'Презентация Google',
        'form' => 'Форма Google',
        _ => 'Файл Google Диска',
      };
    }
    final uri = Uri.tryParse(url);
    if (uri == null) return url;
    final parts = uri.pathSegments.where((part) => part.isNotEmpty).toList();
    if (parts.isNotEmpty) {
      final last = Uri.decodeComponent(parts.last);
      if (last.contains('.')) return last;
    }
    return uri.host.isNotEmpty ? uri.host : url;
  }
}

final RegExp _linkPattern = RegExp(
  r'(?:https?://|www\.)[^\s<>"“”«»]+',
  caseSensitive: false,
);

const String _trailingChars = '.,;:!?…)]}\"\'';
const Set<String> _googleHosts = <String>{
  'drive.google.com',
  'docs.google.com',
};

/// Находит все ссылки в тексте. Поддерживает http(s):// и www.
List<LinkInfo> findLinks(String text) {
  if (text.isEmpty) return const <LinkInfo>[];
  final result = <LinkInfo>[];
  for (final match in _linkPattern.allMatches(text)) {
    var raw = match.group(0)!;
    var end = match.end;
    while (raw.isNotEmpty && _trailingChars.contains(raw[raw.length - 1])) {
      raw = raw.substring(0, raw.length - 1);
      end--;
    }
    if (raw.isEmpty) continue;
    var url = raw;
    if (url.toLowerCase().startsWith('www.')) url = 'https://$url';
    final drive = _parseGoogleDrive(url);
    result.add(LinkInfo(
      url: url,
      start: match.start,
      end: end,
      driveId: drive?.id,
      driveKind: drive?.kind ?? '',
    ));
  }
  return result;
}

/// Первая ссылка в тексте или null.
LinkInfo? firstLink(String text) {
  final links = findLinks(text);
  return links.isEmpty ? null : links.first;
}

/// Строит TextSpan с визуально выделенными ссылками.
TextSpan buildLinkText(String text, TextStyle style) {
  final links = findLinks(text);
  if (links.isEmpty) return TextSpan(text: text, style: style);
  final children = <InlineSpan>[];
  var cursor = 0;
  for (final link in links) {
    if (link.start < cursor) continue;
    if (link.start > cursor) {
      children.add(TextSpan(text: text.substring(cursor, link.start)));
    }
    children.add(TextSpan(
      text: text.substring(link.start, link.end),
      style: style.copyWith(
        color: const Color(0xFF1A73E8),
        decoration: TextDecoration.underline,
        decorationColor: const Color(0xFF1A73E8),
      ),
    ));
    cursor = link.end;
  }
  if (cursor < text.length) {
    children.add(TextSpan(text: text.substring(cursor)));
  }
  return TextSpan(style: style, children: children);
}

/// Открывает ссылку во внешнем браузере/приложении.
Future<bool> openExternalLink(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null) return false;
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

/// Асинхронно достаёт название файла Google Диска со страницы ссылки.
/// Результат кешируется на время работы приложения.
class LinkNameResolver {
  static final Map<String, Future<String?>> _cache = <String, Future<String?>>{};

  static Future<String?> resolve(LinkInfo link) {
    if (!link.isGoogleDrive) {
      return Future<String?>.value(link.fallbackTitle);
    }
    final key = '${link.driveKind}:${link.driveId}';
    return _cache.putIfAbsent(key, () => _fetchGoogleDriveTitle(link.url));
  }

  static Future<String?> _fetchGoogleDriveTitle(String url) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 5)
      ..autoUncompress = true;
    try {
      final request = await client.getUrl(Uri.parse(url));
      request.headers.set(
        HttpHeaders.userAgentHeader,
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) '
        'AppleWebKit/537.36 (KHTML, like Gecko) Chrome/122.0 Safari/537.36',
      );
      request.headers.set(
        HttpHeaders.acceptHeader,
        'text/html,application/xhtml+xml',
      );
      final response =
          await request.close().timeout(const Duration(seconds: 8));
      if (response.statusCode < 200 || response.statusCode >= 400) return null;
      final html = await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 8));
      return _extractTitle(html);
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  static String? _extractTitle(String html) {
    String? raw;
    final patterns = <RegExp>[
      RegExp(
        r'''<meta[^>]+(?:property|name)=["'](?:og:title|title)["'][^>]*content=["']([^"']+)["']''',
        caseSensitive: false,
      ),
      RegExp(
        r'''<meta[^>]+content=["']([^"']+)["'][^>]*(?:property|name)=["'](?:og:title|title)["']''',
        caseSensitive: false,
      ),
    ];
    for (final pattern in patterns) {
      raw = pattern.firstMatch(html)?.group(1);
      if (raw != null && raw.trim().isNotEmpty) break;
    }
    raw ??= RegExp(
      r'<title[^>]*>(.*?)</title>',
      caseSensitive: false,
      dotAll: true,
    ).firstMatch(html)?.group(1);
    if (raw == null) return null;

    var title = _decodeHtml(raw).replaceAll(RegExp(r'\s+'), ' ').trim();
    title = title
        .replaceAll(
          RegExp(
            r'\s*[-–—|]\s*Google (Drive|Docs|Sheets|Slides|Forms)\s*$',
            caseSensitive: false,
          ),
          '',
        )
        .trim();
    final lower = title.toLowerCase();
    if (title.isEmpty ||
        lower == 'google drive' ||
        lower == 'google docs' ||
        lower.contains('sign in') ||
        lower.contains('войдите') ||
        lower.contains('accounts.google') ||
        lower.contains('before you continue')) {
      return null;
    }
    return title;
  }

  static String _decodeHtml(String value) {
    return value
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&apos;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&#x2F;', '/')
        .replaceAll('&#47;', '/')
        .replaceAll('&nbsp;', ' ');
  }
}

List<String> _withoutUserSegments(List<String> segments) {
  final result = <String>[];
  for (var i = 0; i < segments.length; i++) {
    if (segments[i] == 'u' &&
        i + 1 < segments.length &&
        int.tryParse(segments[i + 1]) != null) {
      i++;
      continue;
    }
    result.add(segments[i]);
  }
  return result;
}

({String id, String kind})? _parseGoogleDrive(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null) return null;
  final host = uri.host.toLowerCase();
  if (!_googleHosts.contains(host)) return null;
  // В ссылках Google может быть префикс аккаунта: /u/0/, /u/1/ и т.п.
  final segments = _withoutUserSegments(uri.pathSegments);
  String? id;
  var kind = 'file';

  if (host == 'drive.google.com') {
    final fileIndex = segments.indexOf('file');
    if (fileIndex >= 0 &&
        fileIndex + 2 < segments.length &&
        segments[fileIndex + 1] == 'd') {
      id = segments[fileIndex + 2];
      kind = 'file';
    } else {
      final folderIndex = segments.indexOf('folders');
      if (folderIndex >= 0 && folderIndex + 1 < segments.length) {
        id = segments[folderIndex + 1];
        kind = 'folder';
      } else {
        id = uri.queryParameters['id'];
        if (id != null) kind = 'file';
      }
    }
  } else if (host == 'docs.google.com') {
    final typeIndex = segments.indexOf('d');
    final type = segments.isEmpty ? '' : segments.first;
    kind = switch (type) {
      'document' => 'document',
      'spreadsheets' => 'spreadsheet',
      'presentation' => 'presentation',
      'forms' => 'form',
      _ => 'file',
    };
    if (typeIndex >= 0 && typeIndex + 1 < segments.length) {
      var idIndex = typeIndex + 1;
      // Публичные формы: /forms/d/e/<id>/viewform
      if (segments[idIndex] == 'e' && idIndex + 1 < segments.length) {
        idIndex++;
      }
      id = segments[idIndex];
    }
  }

  if (id == null || id.isEmpty) return null;
  return (id: id, kind: kind);
}
