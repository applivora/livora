import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:buddy/config/category_style.dart';
import 'package:buddy/config/livora_tokens.dart';

/// A listing photo that fills its box, with a quiet placeholder.
class ListingPhoto extends StatelessWidget {
  final String? url;
  final String category;
  final int cacheWidth;

  const ListingPhoto({
    super.key,
    required this.url,
    this.category = 'room',
    this.cacheWidth = 800,
  });

  @override
  Widget build(BuildContext context) {
    final style = CategoryStyle.of(category);
    final placeholder = ColoredBox(
      color: style.tint(context),
      child: Center(
        child: Icon(
          style.icon,
          size: 40,
          color: style.accent(context).withValues(alpha: 0.7),
        ),
      ),
    );
    if (url == null || url!.isEmpty) return placeholder;
    return CachedNetworkImage(
      imageUrl: url!,
      fit: BoxFit.cover,
      memCacheWidth: cacheWidth,
      placeholder: (_, __) => ColoredBox(color: context.tokens.border),
      errorWidget: (_, __, ___) => placeholder,
    );
  }
}

/// Round photo, or the first letter of the name.
class PersonAvatar extends StatelessWidget {
  final String? url;
  final String name;
  final double size;

  /// Behind the initial when there is no photo.
  final Color? color;

  const PersonAvatar({
    super.key,
    required this.url,
    required this.name,
    this.size = 56,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final initial = Container(
      color: color ?? t.primaryFill,
      alignment: Alignment.center,
      child: Text(
        name.trim().isEmpty ? '?' : name.trim().characters.first.toUpperCase(),
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          color: t.onPrimary,
          fontSize: size * 0.4,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: ClipOval(
          child:
              url == null || url!.isEmpty
                  ? initial
                  : CachedNetworkImage(
                    imageUrl: url!,
                    fit: BoxFit.cover,
                    memCacheWidth: (size * 3).round(),
                    placeholder: (_, __) => ColoredBox(color: t.border),
                    errorWidget: (_, __, ___) => initial,
                  ),
        ),
      ),
    );
  }
}
