import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

typedef SafeImageLoader = Future<Uint8List?> Function(Uri uri);

/// Load bytes directly, rejecting redirects before a second request is made.
Future<Uint8List?> loadSafePosterBytes(Uri uri, {http.Client? client}) async {
  if (!SafeAnimeImage.isAllowedUrl(uri.toString())) return null;
  final owned = client == null;
  final active = client ?? http.Client();
  try {
    final request = http.Request('GET', uri)..followRedirects = false;
    final response = await active
        .send(request)
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200 ||
        !(response.headers['content-type']?.toLowerCase().startsWith(
              'image/',
            ) ??
            false) ||
        (response.contentLength ?? 0) > 8 * 1024 * 1024) {
      return null;
    }
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response.stream.timeout(
      const Duration(seconds: 15),
    )) {
      if (bytes.length + chunk.length > 8 * 1024 * 1024) return null;
      bytes.add(chunk);
    }
    return bytes.takeBytes();
  } catch (_) {
    return null;
  } finally {
    if (owned) active.close();
  }
}

/// Renders posters only from the image origin used by the anime provider.
class SafeAnimeImage extends StatefulWidget {
  const SafeAnimeImage({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.loader,
  });

  final String url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final SafeImageLoader? loader;

  static bool isAllowedUrl(String value) {
    final uri = Uri.tryParse(value);
    return uri != null &&
        uri.scheme == 'https' &&
        uri.host == 'cdn.myanimelist.net' &&
        uri.userInfo.isEmpty &&
        uri.port == 443;
  }

  @override
  State<SafeAnimeImage> createState() => _SafeAnimeImageState();
}

class _SafeAnimeImageState extends State<SafeAnimeImage> {
  late Future<Uint8List?> _bytes;

  @override
  void initState() {
    super.initState();
    _bytes = _load();
  }

  @override
  void didUpdateWidget(covariant SafeAnimeImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url || oldWidget.loader != widget.loader) {
      _bytes = _load();
    }
  }

  Future<Uint8List?> _load() async {
    if (!SafeAnimeImage.isAllowedUrl(widget.url)) return null;
    return (widget.loader ?? loadSafePosterBytes)(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List?>(
    future: _bytes,
    builder: (context, snapshot) {
      final bytes = snapshot.data;
      if (snapshot.connectionState != ConnectionState.done || bytes == null) {
        return _fallback();
      }
      return Image.memory(
        bytes,
        width: widget.width,
        height: widget.height,
        fit: widget.fit,
        errorBuilder: (_, _, _) => _fallback(),
      );
    },
  );

  Widget _fallback() => ColoredBox(
    color: const Color(0xFF27253A),
    child: SizedBox(
      width: widget.width,
      height: widget.height,
      child: const Center(
        child: Icon(Icons.broken_image_outlined, color: Color(0xFFA9A5BC)),
      ),
    ),
  );
}
