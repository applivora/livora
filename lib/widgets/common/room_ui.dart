import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:buddy/services/verification_service.dart';

/// Colours and small building blocks for the Rooms list and room details
/// screens (iOS-style dark design).
class RoomUi {
  RoomUi._();

  static const Color bg = Colors.black;
  static const Color card = Color(0xFF1C1C1E);
  static const Color card2 = Color(0xFF2C2C2E);
  static const Color label2 = Color(0xA3EBEBF5);
  static const Color separator = Color(0x99545458);
  static const Color fill = Color(0x3D767680);
  static const Color tint = Color(0xFF5B9BFF);
  static const Color button = Color(0xFF2A6FE6);
  static const Color destructive = Color(0xFFFF6961);
  static const Color glass = Color(0x9E28282B);

  static const List<String> _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  /// Parses a Timestamp, DateTime, ISO string or dd-MM-yyyy string.
  static DateTime? parseDate(dynamic v) {
    if (v == null) return null;
    if (v is DateTime) return v;
    if (v is Timestamp) return v.toDate();
    final s = v.toString().trim();
    if (s.isEmpty) return null;
    final iso = DateTime.tryParse(s);
    if (iso != null) return iso;
    final m = RegExp(r'^(\d{1,2})[-/.](\d{1,2})[-/.](\d{4})').firstMatch(s);
    if (m != null) {
      return DateTime(
        int.parse(m.group(3)!),
        int.parse(m.group(2)!),
        int.parse(m.group(1)!),
      );
    }
    return null;
  }

  /// "31 Dec", or "Now" when the date has passed.
  static String shortDate(dynamic v) {
    final d = parseDate(v);
    if (d == null) return '—';
    final today = DateTime.now();
    if (!d.isAfter(DateTime(today.year, today.month, today.day))) return 'Now';
    return '${d.day} ${_months[d.month - 1]}';
  }

  /// "Shared Room" -> "Shared"
  static String roomType(String? v) {
    final s = (v ?? '').trim();
    if (s.isEmpty) return '—';
    return s.replaceAll(RegExp(r'\s*room$', caseSensitive: false), '');
  }

  /// Gender composition -> who the room is open to.
  static String openTo(String? v) {
    final s = (v ?? '').toLowerCase();
    if (s.isEmpty) return 'Anyone';
    if (s.contains('female') || s.contains('women') || s.contains('girl')) {
      return 'Women';
    }
    if (s.contains('male') || s.contains('men') || s.contains('boy')) {
      return 'Men';
    }
    if (s.contains('mix') || s.contains('both') || s.contains('co-ed')) {
      return 'Mixed';
    }
    if (s.contains('any') || s.contains('all')) return 'Anyone';
    return v!;
  }

  /// "Not Allowed" -> "Not allowed"
  static String sentence(String v) => v.replaceAllMapped(
    RegExp(r' ([A-Z])(?=[a-z])'),
    (m) => ' ${m.group(1)!.toLowerCase()}',
  );

  static String rupees(num v) {
    final n = v.round().toString();
    if (n.length <= 3) return '₹$n';
    final last3 = n.substring(n.length - 3);
    var rest = n.substring(0, n.length - 3);
    final parts = <String>[];
    while (rest.length > 2) {
      parts.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) parts.insert(0, rest);
    return '₹${parts.join(',')},$last3';
  }

  static IconData amenityIcon(String name) {
    final n = name.toLowerCase();
    if (n.contains('balcon')) return Icons.balcony_outlined;
    if (n.contains('geyser') || n.contains('hot water')) {
      return Icons.water_drop_outlined;
    }
    if (n.contains('fridge') || n.contains('refrigerator')) {
      return Icons.kitchen_outlined;
    }
    if (n.contains('parking')) return Icons.local_parking_outlined;
    if (n.contains('gym')) return Icons.fitness_center_outlined;
    if (n.contains('wifi') || n.contains('wi-fi') || n.contains('internet')) {
      return Icons.wifi;
    }
    if (n.contains('wash')) return Icons.local_laundry_service_outlined;
    if (n.contains('lift') || n.contains('elevator')) {
      return Icons.elevator_outlined;
    }
    if (n.contains('ac') || n.contains('air')) return Icons.ac_unit_outlined;
    if (n.contains('tv') || n.contains('television')) return Icons.tv_outlined;
    if (n.contains('power') || n.contains('backup')) {
      return Icons.bolt_outlined;
    }
    if (n.contains('security') || n.contains('cctv')) {
      return Icons.shield_outlined;
    }
    if (n.contains('kitchen') || n.contains('cook')) {
      return Icons.soup_kitchen_outlined;
    }
    return Icons.check;
  }

  static const TextStyle body = TextStyle(
    color: Colors.white,
    fontSize: 17,
    height: 22 / 17,
    letterSpacing: -0.2,
  );
  static const TextStyle secondary = TextStyle(
    color: label2,
    fontSize: 15,
    height: 20 / 15,
  );
  static const TextStyle sectionTitle = TextStyle(
    color: Colors.white,
    fontSize: 20,
    height: 25 / 20,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.3,
  );
}

/// Every photo URL of a listing document, in order: firstPhoto, then
/// uploadedPhotos (a map of strings or lists, or a plain list), then imageUrl.
List<String> roomPhotos(Map<String, dynamic> r) {
  final out = <String>[];
  void add(dynamic v) {
    if (v is! String) return;
    final url = v.trim();
    if (url.startsWith('http') && !out.contains(url)) out.add(url);
  }

  add(r['firstPhoto']);
  final photos = r['uploadedPhotos'];
  if (photos is Map) {
    for (final v in photos.values) {
      if (v is List) {
        v.forEach(add);
      } else {
        add(v);
      }
    }
  } else if (photos is List) {
    photos.forEach(add);
  }
  add(r['imageUrl']);
  return out;
}

/// Four-column strip: Room / Flat / Open to / Available from.
class RoomFactsStrip extends StatelessWidget {
  final Map<String, dynamic> room;
  const RoomFactsStrip({super.key, required this.room});

  @override
  Widget build(BuildContext context) {
    Widget cell(String label, String value) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: RoomUi.label2,
            fontSize: 12,
            height: 16 / 12,
          ),
        ),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 15,
            height: 20 / 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
    return Row(
      children: [
        Expanded(child: cell('Room', RoomUi.roomType(room['roomType']))),
        Expanded(
          child: cell(
            'Flat',
            (room['flatSize'] ?? '').toString().isEmpty
                ? '—'
                : room['flatSize'].toString(),
          ),
        ),
        Expanded(
          child: cell(
            'Open to',
            RoomUi.openTo(
              (room['genderComposition'] ?? room['gender'])?.toString(),
            ),
          ),
        ),
        SizedBox(
          width: 92,
          child: cell(
            'Available from',
            RoomUi.shortDate(
              room['availableFromDate'] ?? room['availableFrom'],
            ),
          ),
        ),
      ],
    );
  }
}

/// Builds [builder] with whether [userId] is a verified owner.
class OwnerVerified extends StatelessWidget {
  final String? userId;
  final Widget Function(BuildContext context, bool verified) builder;
  const OwnerVerified({super.key, required this.userId, required this.builder});

  @override
  Widget build(BuildContext context) {
    if (userId == null || userId!.isEmpty) return builder(context, false);
    return StreamBuilder<VerificationStatus>(
      stream: VerificationService().getVerificationStatusStream(userId),
      builder: (c, s) => builder(c, s.data?.isVerified ?? false),
    );
  }
}

/// Blue verified seal shown after a title.
class VerifiedSeal extends StatelessWidget {
  final double size;
  const VerifiedSeal({super.key, this.size = 17});

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Verified owner',
    child: Icon(Icons.verified, size: size, color: RoomUi.tint),
  );
}

/// Frosted, pill-shaped group of 44pt icon buttons.
class GlassButtonGroup extends StatelessWidget {
  final List<Widget> children;
  const GlassButtonGroup({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          height: 44,
          decoration: BoxDecoration(
            color: RoomUi.glass,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.14),
              width: 0.5,
            ),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: children),
        ),
      ),
    );
  }
}

class GlassIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final Color color;
  const GlassIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.color = Colors.white,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 44,
    height: 44,
    child: IconButton(
      padding: EdgeInsets.zero,
      tooltip: tooltip,
      icon: Icon(icon, size: 21, color: color),
      onPressed: onPressed,
    ),
  );
}

/// Photo carousel with a pill of page dots.
class RoomPhotoPager extends StatefulWidget {
  final List<String> images;
  final double height;
  final double dotsBottom;
  final BorderRadius borderRadius;
  final ValueChanged<int>? onTap;
  final ValueChanged<int>? onPageChanged;
  const RoomPhotoPager({
    super.key,
    required this.images,
    required this.height,
    this.dotsBottom = 10,
    this.borderRadius = BorderRadius.zero,
    this.onTap,
    this.onPageChanged,
  });

  @override
  State<RoomPhotoPager> createState() => _RoomPhotoPagerState();
}

class _RoomPhotoPagerState extends State<RoomPhotoPager> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final images = widget.images;
    return SizedBox(
      height: widget.height,
      child: ClipRRect(
        borderRadius: widget.borderRadius,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Container(color: RoomUi.card),
            if (images.isEmpty)
              const Center(
                child: Icon(
                  Icons.photo_outlined,
                  color: RoomUi.label2,
                  size: 40,
                ),
              )
            else
              PageView.builder(
                itemCount: images.length,
                onPageChanged: (i) {
                  setState(() => _index = i);
                  widget.onPageChanged?.call(i);
                },
                itemBuilder:
                    (context, i) => GestureDetector(
                      onTap:
                          widget.onTap == null ? null : () => widget.onTap!(i),
                      child: Semantics(
                        image: true,
                        label: 'Photo ${i + 1} of ${images.length}',
                        child: CachedNetworkImage(
                          imageUrl: images[i],
                          fit: BoxFit.cover,
                          // Decode at screen size to keep memory low.
                          memCacheWidth:
                              (MediaQuery.sizeOf(context).width *
                                      MediaQuery.devicePixelRatioOf(context))
                                  .round(),
                          fadeInDuration: const Duration(milliseconds: 150),
                          placeholder: (c, u) => Container(color: RoomUi.card),
                          errorWidget:
                              (c, u, e) => const Center(
                                child: Icon(
                                  Icons.broken_image_outlined,
                                  color: RoomUi.label2,
                                ),
                              ),
                        ),
                      ),
                    ),
              ),
            if (images.length > 1)
              Positioned(
                left: 0,
                right: 0,
                bottom: widget.dotsBottom,
                child: IgnorePointer(
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.34),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (int i = 0; i < math.min(images.length, 8); i++)
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              width: 6,
                              height: 6,
                              margin: EdgeInsets.only(left: i == 0 ? 0 : 6),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color:
                                    i == math.min(_index, 7)
                                        ? Colors.white
                                        : Colors.white.withValues(alpha: 0.45),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Dashed circle outline used for open flatmate spots.
class DashedCirclePainter extends CustomPainter {
  final Color color;
  const DashedCirclePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint =
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5;
    final r = size.width / 2 - 0.75;
    const dashes = 14;
    const sweep = 2 * math.pi / dashes;
    for (int i = 0; i < dashes; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: size.center(Offset.zero), radius: r),
        i * sweep,
        sweep * 0.6,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(DashedCirclePainter old) => old.color != color;
}
