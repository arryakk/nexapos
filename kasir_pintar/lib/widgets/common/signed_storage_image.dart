import 'package:flutter/material.dart';

import '../../services/storage_service.dart';

class SignedStorageImage extends StatefulWidget {
  final String bucket;
  final String pathOrUrl;
  final double? width;
  final double? height;
  final BoxFit fit;

  const SignedStorageImage({
    super.key,
    required this.bucket,
    required this.pathOrUrl,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
  });

  @override
  State<SignedStorageImage> createState() => _SignedStorageImageState();
}

class _SignedStorageImageState extends State<SignedStorageImage> {
  final StorageService _storage = StorageService();
  late Future<String> _urlFuture;

  @override
  void initState() {
    super.initState();
    _urlFuture = _storage.createSignedUrl(
      bucket: widget.bucket,
      pathOrUrl: widget.pathOrUrl,
    );
  }

  @override
  void didUpdateWidget(covariant SignedStorageImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pathOrUrl != widget.pathOrUrl ||
        oldWidget.bucket != widget.bucket) {
      _urlFuture = _storage.createSignedUrl(
        bucket: widget.bucket,
        pathOrUrl: widget.pathOrUrl,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: _urlFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return SizedBox(
            width: widget.width ?? 120,
            height: widget.height ?? 120,
            child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
          );
        }
        if (snapshot.hasError || !snapshot.hasData) {
          return SizedBox(
            width: widget.width ?? 120,
            height: widget.height ?? 120,
            child: const Center(child: Icon(Icons.broken_image_outlined)),
          );
        }
        return Image.network(
          snapshot.data!,
          width: widget.width,
          height: widget.height,
          fit: widget.fit,
          errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined),
        );
      },
    );
  }
}
