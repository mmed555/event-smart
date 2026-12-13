import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../models/booking.dart';

/// Keeps the last successful copy of "my bookings" on the phone so QR passes
/// open at the gate without internet. Tickets hold a server-signed token, so
/// a cached pass is still verified by the server when it is scanned.
///
/// Stored in the same encrypted storage as the JWT (the tickets are bearer
/// passes, so they deserve the same protection).
class TicketCache {
  TicketCache([FlutterSecureStorage? storage])
      : _storage = storage ??
            const FlutterSecureStorage(aOptions: AndroidOptions(encryptedSharedPreferences: true));

  final FlutterSecureStorage _storage;
  static const _key = 'eviq_bookings_cache';
  static const _syncedKey = 'eviq_bookings_synced_at';

  Future<void> save(List<Booking> bookings) async {
    await _storage.write(key: _key, value: jsonEncode(bookings.map((b) => b.toJson()).toList()));
    await _storage.write(key: _syncedKey, value: DateTime.now().toIso8601String());
  }

  Future<({List<Booking> bookings, DateTime? syncedAt})> load() async {
    try {
      final raw = await _storage.read(key: _key);
      final synced = await _storage.read(key: _syncedKey);
      final list = raw == null
          ? <Booking>[]
          : (jsonDecode(raw) as List).map((e) => Booking.fromJson(Map<String, dynamic>.from(e as Map))).toList();
      return (bookings: list, syncedAt: synced == null ? null : DateTime.tryParse(synced));
    } catch (_) {
      return (bookings: <Booking>[], syncedAt: null);
    }
  }

  Future<void> clear() async {
    await _storage.delete(key: _key);
    await _storage.delete(key: _syncedKey);
  }
}
