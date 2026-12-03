import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Shared, session-scoped profile state for the admin header and profile page.
class AdminProfileController extends ChangeNotifier {
  AdminProfileController(this._client);

  final SupabaseClient _client;
  Map<String, dynamic>? _profile;
  String? _photoUrl;
  bool _loading = true;

  Map<String, dynamic>? get profile => _profile;
  String? get photoUrl => _photoUrl;
  bool get isLoading => _loading;
  String get name {
    final value = _profile?['name']?.toString().trim() ?? '';
    return value.isEmpty ? 'CAVD Administrator' : value;
  }

  String get email =>
      _profile?['email']?.toString().trim() ??
      _client.auth.currentUser?.email ??
      '';

  String get role {
    final value = _profile?['role']?.toString().trim() ?? '';
    if (value.isEmpty || value.toLowerCase() == 'admin') {
      return 'CAVD Administrator';
    }
    return value;
  }

  Future<void> load() async {
    final user = _client.auth.currentUser;
    if (user == null) {
      _profile = null;
      _photoUrl = null;
      _loading = false;
      notifyListeners();
      return;
    }

    final requestedUserId = user.id;
    _loading = true;
    notifyListeners();
    try {
      final data = await _client
          .from('profiles')
          .select('name, email, photo_path, role')
          .eq('id', requestedUserId)
          .maybeSingle();

      String? url;
      final path = data?['photo_path']?.toString().trim() ?? '';
      if (path.isNotEmpty) {
        try {
          url = await _client.storage
              .from('avatars')
              .createSignedUrl(path, 3600);
        } catch (_) {
          // Keep the profile usable if a missing/invalid photo cannot be signed.
        }
      }

      // Avoid painting data from a prior session if auth changed during request.
      if (_client.auth.currentUser?.id != requestedUserId) return;
      _profile = data;
      _photoUrl = url;
    } catch (_) {
      if (_client.auth.currentUser?.id != requestedUserId) return;
      _profile = null;
      _photoUrl = null;
    } finally {
      if (_client.auth.currentUser?.id == requestedUserId) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> updateName(String value) async {
    final name = value.trim();
    final user = _client.auth.currentUser;
    if (user == null || name.isEmpty) {
      throw StateError('A signed-in administrator and full name are required.');
    }
    await _client.from('profiles').update({'name': name}).eq('id', user.id);
    await load();
  }

  Future<void> updatePhotoPath(String path) async {
    final user = _client.auth.currentUser;
    if (user == null || !path.startsWith('${user.id}/')) {
      throw StateError('The photo must belong to the signed-in administrator.');
    }
    await _client
        .from('profiles')
        .update({'photo_path': path})
        .eq('id', user.id);
    await load();
  }
}
