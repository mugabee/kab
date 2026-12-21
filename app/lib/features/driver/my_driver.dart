import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../profile/my_profile.dart';
import 'driver_repository.dart';
import 'fuel.dart';

/// The signed-in user's driver application (null if they never applied).
/// Reloads when the user signs in or out.
final myDriverProvider = AsyncNotifierProvider<MyDriver, DriverApplication?>(
  MyDriver.new,
);

class MyDriver extends AsyncNotifier<DriverApplication?> {
  DriverRepository get _repo => ref.read(driverRepositoryProvider);

  @override
  Future<DriverApplication?> build() async {
    if (!ref.watch(signedInProvider)) return null;
    return ref.watch(driverRepositoryProvider).loadMine();
  }

  /// Uploads any new photos, sends the application, then reloads it.
  /// [newPhotos] are photos picked in the form; other documents keep the
  /// photo already on the server.
  Future<void> submit({
    required String licenceNumber,
    required String plate,
    required String makeModel,
    required String colour,
    required int passengerSeats,
    FuelDetails fuel = const FuelDetails(),
    required Map<DriverDocument, Uint8List> newPhotos,
    String? contactPhone,
  }) async {
    final current = state.value;
    final paths = <DriverDocument, String>{};
    for (final doc in DriverDocument.values) {
      final bytes = newPhotos[doc];
      final path = bytes != null
          ? await _repo.uploadDocument(doc, bytes)
          : current?.pathOf(doc);
      if (path != null) paths[doc] = path;
      // Same file name as before, so forget the old link to show the new photo.
      if (bytes != null) ref.invalidate(documentUrlProvider(path!));
    }

    await _repo.submit(
      DriverApplicationForm(
        licenceNumber: licenceNumber,
        plate: plate,
        makeModel: makeModel,
        colour: colour,
        passengerSeats: passengerSeats,
        fuel: fuel,
        documentPaths: paths,
        contactPhone: contactPhone,
      ),
    );
    state = AsyncData(await _repo.loadMine());
  }
}

/// A temporary link to show the document photo stored at [path].
final documentUrlProvider = FutureProvider.family<String, String>(
  (ref, path) => ref.watch(driverRepositoryProvider).documentUrl(path),
);
