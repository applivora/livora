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

const _people = [
  [Color(0xFF5E5CE6), Color(0xFF3634A3)],
  [Color(0xFF1F8FC4), Color(0xFF0B567D)],
  [Color(0xFFC2577A), Color(0xFF843049)],
  [Color(0xFF2E9A69), Color(0xFF17603F)],
  [Color(0xFFB8703A), Color(0xFF713F1B)],
];

/// The same two colours for a name every time.
List<Color> personColors(String name) =>
    _people[name.trim().codeUnits.fold(0, (a, b) => (a * 31 + b) % 9973) %
        _people.length];

/// Round photo, or the first letter of the name.
class PersonAvatar extends StatelessWidget {
  final String? url;
  final String name;
  final double size;

  const PersonAvatar({
    super.key,
    required this.url,
    required this.name,
    this.size = 56,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final initial = Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: personColors(name),
        ),
      ),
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

/// Square mark of a business, like a logo: the icon of the service, or the
/// initials of a PG.
class BusinessMark extends StatelessWidget {
  final String category;
  final String name;
  final String type;
  final double size;

  const BusinessMark({
    super.key,
    required this.category,
    required this.name,
    required this.type,
    this.size = 44,
  });

  @override
  Widget build(BuildContext context) {
    final style = CategoryStyle.of(category);
    final color = context.tokens.onPrimary;
    final initials =
        name
            .split(RegExp(r'\s+'))
            .where((w) => w.isNotEmpty)
            .take(2)
            .map((w) => w.characters.first.toUpperCase())
            .join();
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: style.fill,
          borderRadius: BorderRadius.circular(size * 0.27),
        ),
        child:
            category == 'service' || initials.isEmpty
                ? Icon(
                  category == 'service' ? serviceIcon(type) : style.icon,
                  size: size * 0.52,
                  color: color,
                )
                : Text(
                  initials,
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    color: color,
                    fontSize: size * 0.36,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.3,
                  ),
                ),
      ),
    );
  }
}

/// Photos to swipe through, with dots.
class PhotoSwiper extends StatefulWidget {
  final List<String> photos;
  final String category;
  final ValueChanged<int>? onTap;
  final int cacheWidth;
  final double dotsBottom;

  const PhotoSwiper({
    super.key,
    required this.photos,
    required this.category,
    this.onTap,
    this.cacheWidth = 800,
    this.dotsBottom = 10,
  });

  @override
  State<PhotoSwiper> createState() => _PhotoSwiperState();
}

class _PhotoSwiperState extends State<PhotoSwiper> {
  int _at = 0;

  @override
  Widget build(BuildContext context) {
    final photos = widget.photos;
    if (photos.isEmpty) {
      return ListingPhoto(url: null, category: widget.category);
    }
    const over = LivoraTokens.dark; // On a photo in both themes
    return Stack(
      fit: StackFit.expand,
      children: [
        PageView.builder(
          itemCount: photos.length,
          onPageChanged: (i) => setState(() => _at = i),
          itemBuilder: (context, i) {
            final photo = Semantics(
              image: true,
              label: 'Photo ${i + 1} of ${photos.length}',
              child: ListingPhoto(
                url: photos[i],
                category: widget.category,
                cacheWidth: widget.cacheWidth,
              ),
            );
            return widget.onTap == null
                ? photo
                : GestureDetector(onTap: () => widget.onTap!(i), child: photo);
          },
        ),
        if (photos.length > 1)
          Positioned(
            left: 0,
            right: 0,
            bottom: widget.dotsBottom,
            child: IgnorePointer(
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: LivoraTokens.space8,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: over.bg.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(
                      LivoraTokens.radiusPill,
                    ),
                  ),
                  // Many photos would not fit as dots
                  child:
                      photos.length > 8
                          ? Text(
                            '${_at + 1} / ${photos.length}',
                            style: over.caption.copyWith(
                              color: over.textPrimary,
                            ),
                          )
                          : Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (var i = 0; i < photos.length; i++)
                                Container(
                                  width: 6,
                                  height: 6,
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: over.textPrimary.withValues(
                                      alpha: i == _at ? 1 : 0.45,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
