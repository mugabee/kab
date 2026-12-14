import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'fuel.dart';

enum DriverStatus { pending, approved, rejected }

/// The three document photos, and their file names in the user's own folder
/// of the private 'driver-documents' bucket.
enum DriverDocument {
  nationalId('national_id.jpg'),
  licence('licence.jpg'),
  registration('registration.jpg');

  const DriverDocument(this.fileName);
  final String fileName;
}

class Vehicle {
  const Vehicle({
    required this.plate,
    required this.makeModel,
    required this.colour,
    required this.passengerSeats,
    this.fuel = const FuelDetails(),
    this.registrationDocPath,
  });

  final String plate; // "RAB123C"
  final String makeModel;
  final String colour;
  final int passengerSeats;
  final FuelDetails fuel;
  final String? registrationDocPath;
}

/// The signed-in user's driver application and their car.
class DriverApplication {
  const DriverApplication({
    required this.status,
    required this.licenceNumber,
    this.rejectionReason,
    this.idDocumentPath,
    this.licenceDocPath,
    this.vehicle,
  });

  final DriverStatus status;
  final String licenceNumber;
  final String? rejectionReason;
  final String? idDocumentPath;
  final String? licenceDocPath;
  final Vehicle? vehicle;

  String? pathOf(DriverDocument doc) => switch (doc) {
    DriverDocument.nationalId => idDocumentPath,
    DriverDocument.licence => licenceDocPath,
    DriverDocument.registration => vehicle?.registrationDocPath,
  };
}

/// What the user typed in the "Become a driver" form.
class DriverApplicationForm {
  const DriverApplicationForm({
    required this.licenceNumber,
    required this.plate,
    required this.makeModel,
    required this.colour,
    required this.passengerSeats,
    this.fuel = const FuelDetails(),
    required this.documentPaths,
  });

  final String licenceNumber;
  final String plate;
  final String makeModel;
  final String colour;
  final int passengerSeats;
  final FuelDetails fuel;
  final Map<DriverDocument, String> documentPaths;
}

/// Loads and sends driver applications. Screens use this instead of calling
/// Supabase directly, so tests can replace it with a fake.
class DriverRepository {
  DriverRepository(this._client);

  final SupabaseClient _client;

  static const _bucket = 'driver-documents';

  String get _userId => _client.auth.currentUser!.id;

  /// The user's application, or null if they never applied.
  Future<DriverApplication?> loadMine() async {
    final driver = await _client
        .from('drivers')
        .select(
          'licence_number, id_document_path, licence_doc_path, status, rejection_reason',
        )
        .eq('user_id', _userId)
        .maybeSingle();
    if (driver == null) return null;

    final car = await _client
        .from('vehicles')
        .select(
          'plate, make_model, colour, passenger_seats, registration_doc_path, fuel_type, litres_per_100km',
        )
        .eq('driver_id', _userId)
        .eq('is_active', true)
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();

    return DriverApplication(
      status: DriverStatus.values.byName(driver['status'] as String),
      licenceNumber: driver['licence_number'] as String,
      rejectionReason: driver['rejection_reason'] as String?,
      idDocumentPath: driver['id_document_path'] as String?,
      licenceDocPath: driver['licence_doc_path'] as String?,
      vehicle: car == null
          ? null
          : Vehicle(
              plate: car['plate'] as String,
              makeModel: car['make_model'] as String,
              colour: car['colour'] as String,
              passengerSeats: car['passenger_seats'] as int,
              fuel: FuelDetails.fromRow(car),
              registrationDocPath: car['registration_doc_path'] as String?,
            ),
    );
  }

  /// Uploads a document photo (replacing any old one) and returns its path.
  Future<String> uploadDocument(DriverDocument doc, Uint8List jpegBytes) async {
    // The security rules only allow uploads into a folder named after your own user id.
    final path = '$_userId/${doc.fileName}';
    await _client.storage
        .from(_bucket)
        .uploadBinary(
          path,
          jpegBytes,
          fileOptions: const FileOptions(
            upsert: true,
            contentType: 'image/jpeg',
          ),
        );
    return path;
  }

  /// Sends the application and the car together. The database checks
  /// everything again and puts the application in review.
  Future<void> submit(DriverApplicationForm form) => _client.rpc(
    'submit_driver_application',
    params: {
      'licence_number': form.licenceNumber.trim(),
      'id_document_path': form.documentPaths[DriverDocument.nationalId],
      'licence_doc_path': form.documentPaths[DriverDocument.licence],
      'plate': form.plate,
      'make_model': form.makeModel.trim(),
      'colour': form.colour.trim(),
      'passenger_seats': form.passengerSeats,
      'registration_doc_path': form.documentPaths[DriverDocument.registration],
      ...form.fuel.toRow(),
    },
  );

  /// A temporary link (valid 1 hour) to show one of your document photos.
  Future<String> documentUrl(String path) =>
      _client.storage.from(_bucket).createSignedUrl(path, 3600);
}

final driverRepositoryProvider = Provider<DriverRepository>(
  (ref) => DriverRepository(Supabase.instance.client),
);

/// True if [error] means "this plate is already registered".
bool isPlateTakenError(Object error) =>
    error is PostgrestException && error.code == '23505';
