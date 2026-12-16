import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'my_profile.dart';

/// A round profile photo. Shows, in order of preference:
/// a just-picked photo ([bytes]), the saved photo ([photoPath]),
/// or the first letter of [name].
class Avatar extends ConsumerWidget {
  const Avatar({super.key, this.photoPath, this.bytes, this.name, this.radius = 24});

  final String? photoPath;
  final Uint8List? bytes;
  final String? name;
  final double radius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ImageProvider? image;
    if (bytes != null) {
      image = MemoryImage(bytes!);
    } else if (photoPath != null) {
      final url = ref.watch(photoUrlProvider(photoPath!)).value;
      if (url != null) image = NetworkImage(url);
    }

    final initial = (name ?? '').trim().isEmpty ? null : name!.trim()[0].toUpperCase();
    final colors = Theme.of(context).colorScheme;
    return CircleAvatar(
      radius: radius,
      backgroundColor: colors.primaryContainer,
      foregroundImage: image,
      child: initial != null
          ? Text(initial, style: TextStyle(fontSize: radius * 0.8))
          : Icon(Icons.person_outline, size: radius),
    );
  }
}
