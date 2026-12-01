import '../models/family_models.dart';
import '../utils/date_labels.dart';
import 'api_service.dart';

/// Talks to the /family endpoints. Every permission is enforced by the backend;
/// this class (and the screens) can only ask.
class FamilyService {
  final ApiService _api;
  FamilyService({ApiService? api}) : _api = api ?? ApiService();

  List<FamilyShare> _shares(Object? data) =>
      ((data as List?) ?? const []).map((e) => FamilyShare.fromJson(e as Map<String, dynamic>)).toList();

  Future<List<FamilyShare>> sent() async => _shares((await _api.send('GET', '/family/invitations/sent')).data);
  Future<List<FamilyShare>> received() async => _shares((await _api.send('GET', '/family/invitations/received')).data);
  Future<List<FamilyShare>> sharedWithMe() async => _shares((await _api.send('GET', '/family/shared-with-me')).data);

  Future<void> invite(String email, List<String> permissions) async {
    await _api.send('POST', '/family/invitations', body: {'email': email, 'permissions': permissions});
  }

  Future<void> accept(int id) async => _api.send('POST', '/family/invitations/$id/accept');
  Future<void> reject(int id) async => _api.send('POST', '/family/invitations/$id/reject');
  Future<void> cancel(int id) async => _api.send('POST', '/family/invitations/$id/cancel');
  Future<void> endShare(int id) async => _api.send('DELETE', '/family/shares/$id');
  Future<void> setPermissions(int id, List<String> permissions) async =>
      _api.send('PUT', '/family/shares/$id/permissions', body: {'permissions': permissions});

  Future<List<SharedMedicine>> medicines(int shareId) async {
    final res = await _api.send('GET', '/family/shared/$shareId/medicines');
    return ((res.body['medicines'] as List?) ?? const [])
        .map((e) => SharedMedicine.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<SharedDose>> adherence(int shareId, {int days = 14}) async {
    final res = await _api.send('GET', '/family/shared/$shareId/adherence',
        query: {'days': '$days', 'today': DateLabels.apiDate(DateTime.now())});
    return ((res.body['doses'] as List?) ?? const [])
        .map((e) => SharedDose.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}
