import 'dart:io' if (dart.library.html) '../storage/local_image_storage_stub.dart' as io;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import '../utils/image_utils.dart';
import '../utils/responsive_utils.dart';
import '../services/image_service.dart';

/// A responsive image widget that handles local image sources:
/// - Base64 string (memory)
/// - Local file path (file)
/// 
/// Automatically sizes images based on screen size
class ResponsiveImage extends StatelessWidget {
  final String? base64; // Base64 encoded image
  final String? localPath; // Local file path (or Firebase Storage URL on web)
  final String? imageUrl; // Firebase Storage download URL (preferred on web)
  final double? width;
  final double? height;
  final BoxFit fit;
  final Widget? placeholder;
  final Widget? errorWidget;

  const ResponsiveImage({
    super.key,
    this.base64,
    this.localPath,
    this.imageUrl,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.placeholder,
    this.errorWidget,
  });

  @override
  Widget build(BuildContext context) {
    // Determine image size based on screen width if not specified
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = ResponsiveUtils.isMobile(context);
    
    final imageWidth = width ?? (isMobile ? screenWidth * 0.9 : 200.0);
    final imageHeight = height ?? imageWidth;

    // Priority: base64 > imageUrl (web/Firebase Storage) > localPath (mobile)
    if (base64 != null && base64!.isNotEmpty) {
      return _buildBase64Image(base64!, imageWidth, imageHeight);
    } else if (imageUrl != null && imageUrl!.isNotEmpty) {
      // imageUrl is for Firebase Storage (web) or can be used on mobile too
      return _buildLocalImage(imageUrl!, imageWidth, imageHeight);
    } else if (localPath != null && localPath!.isNotEmpty) {
      // localPath is for local file storage (mobile)
      return _buildLocalImage(localPath!, imageWidth, imageHeight);
    } else {
      return _buildErrorWidget(imageWidth, imageHeight);
    }
  }

  Widget _buildBase64Image(String base64String, double width, double height) {
    return FutureBuilder<Uint8List?>(
      future: ImageUtils.getImageBytes(base64: base64String),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildPlaceholder(width, height);
        }
        if (snapshot.hasData && snapshot.data != null) {
          return SizedBox(
            width: width,
            height: height,
            child: Image.memory(
              snapshot.data!,
              width: width,
              height: height,
              fit: fit,
              errorBuilder: (context, error, stackTrace) {
                return _buildErrorWidget(width, height);
              },
            ),
          );
        }
        return _buildErrorWidget(width, height);
      },
    );
  }

  Widget _buildLocalImage(String path, double width, double height) {
    // Use bytes for both web and mobile to avoid File type issues
    // This works consistently across all platforms
    // On web, path might be a Firebase Storage URL
    return FutureBuilder<Uint8List?>(
      future: ImageService.getImageBytesByPath(path),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildPlaceholder(width, height);
        }
        if (snapshot.hasData && snapshot.data != null) {
          return SizedBox(
            width: width,
            height: height,
            child: Image.memory(
              snapshot.data!,
              width: width,
              height: height,
              fit: fit,
              errorBuilder: (context, error, stackTrace) {
                return _buildErrorWidget(width, height);
              },
            ),
          );
        }
        // Fallback: try to load as File on non-web platforms only
        if (!kIsWeb) {
          try {
            final file = io.File(path);
            if (file.existsSync()) {
              return SizedBox(
                width: width,
                height: height,
                child: Image.file(
                  // On non-web, io.File is dart:io.File, safe to cast
                  file as dynamic,
                  width: width,
                  height: height,
                  fit: fit,
                  errorBuilder: (context, error, stackTrace) {
                    return _buildErrorWidget(width, height);
                  },
                ),
              );
            }
          } catch (e) {
            // If file access fails, show error widget
          }
        }
        return _buildErrorWidget(width, height);
      },
    );
  }

  Widget _buildPlaceholder(double width, double height) {
    if (placeholder != null) return placeholder!;
    return SizedBox(
      width: width,
      height: height,
      child: const Center(
        child: CircularProgressIndicator(),
      ),
    );
  }

  Widget _buildErrorWidget(double width, double height) {
    if (errorWidget != null) return errorWidget!;
    return SizedBox(
      width: width,
      height: height,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.grey[200],
          border: Border.all(color: Colors.grey[400]!),
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Icon(
          Icons.broken_image,
          size: 48,
          color: Colors.grey,
        ),
      ),
    );
  }
}
