import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

import '../models/lamp_state.dart';

/// Lapisan tipis antara UI dan backend Firebase yang sudah siap.
/// Jika struktur data berubah, cukup ubah file ini.
class LampService {
  LampService._();
  static final LampService instance = LampService._();

  // Jika database bukan di region default, ganti dengan:
  // FirebaseDatabase.instanceFor(app: Firebase.app(), databaseURL: 'https://...')
  final DatabaseReference _lamp = FirebaseDatabase.instance.ref('lamp');

  /// Login anonim (Rules database mensyaratkan auth != null).
  Future<void> signIn() async {
    if (FirebaseAuth.instance.currentUser == null) {
      await FirebaseAuth.instance.signInAnonymously();
    }
  }

  /// Stream kondisi lampu. Bernilai null jika /lamp/state belum ada.
  Stream<LampState?> get stateStream =>
      _lamp.child('state').onValue.map((e) {
        final v = e.snapshot.value;
        return v is Map ? LampState.fromMap(v) : null;
      });

  /// Selisih jam HP terhadap jam server Firebase (ms).
  Stream<int> get serverOffset => FirebaseDatabase.instance
      .ref('.info/serverTimeOffset')
      .onValue
      .map((e) => e.snapshot.value is num ? (e.snapshot.value as num).toInt() : 0);

  /// Mengirim perintah ke /lamp/cmd. Field ts membuat setiap perintah unik.
  Future<void> send(Map<String, Object?> data) =>
      _lamp.child('cmd').update({...data, 'ts': ServerValue.timestamp});
}
