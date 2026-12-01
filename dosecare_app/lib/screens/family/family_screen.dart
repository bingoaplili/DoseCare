import 'package:flutter/material.dart';
import '../../models/family_models.dart';
import '../../services/api_service.dart';
import '../../services/family_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import 'shared_view_screen.dart';

/// Owner: invite people and choose what they may see. Family member: accept invitations and
/// open what has been shared with you. Sharing is opt-in, view-only, and can be revoked at any time.
class FamilyScreen extends StatefulWidget {
  const FamilyScreen({super.key});

  @override
  State<FamilyScreen> createState() => _FamilyScreenState();
}

class _FamilyScreenState extends State<FamilyScreen> {
  final _service = FamilyService();
  final _email = TextEditingController();
  final Set<String> _chosen = {'medicines', 'prescribed', 'schedule'};
  List<FamilyShare> _sent = [], _received = [], _mine = [];
  bool _loading = true, _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([_service.sent(), _service.received(), _service.sharedWithMe()]);
      if (!mounted) return;
      setState(() {
        _sent = results[0];
        _received = results[1];
        _mine = results[2];
        _loading = false;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  Future<void> _run(Future<void> Function() action, {String? done}) async {
    setState(() => _busy = true);
    try {
      await action();
      if (done != null && mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(done)));
      await _load();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message), backgroundColor: AppColors.error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _invite() async {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter the family member\'s e-mail address.')));
      return;
    }
    await _run(() async {
      await _service.invite(email, _chosen.toList());
      _email.clear();
    }, done: 'Invitation sent. They must accept it before they can see anything.');
  }

  Future<void> _editPermissions(FamilyShare share) async {
    final picked = Set<String>.from(share.permissions);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('What can they see?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final entry in familyPermissionLabels.entries)
                CheckboxListTile(
                  dense: true,
                  value: picked.contains(entry.key),
                  title: Text(entry.value),
                  onChanged: entry.key == 'medicines'
                      ? null // always included
                      : (v) => setLocal(() => v == true ? picked.add(entry.key) : picked.remove(entry.key)),
                ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
          ],
        ),
      ),
    );
    if (ok == true) await _run(() => _service.setPermissions(share.id, picked.toList()), done: 'Sharing updated.');
  }

  Future<void> _confirmRevoke(FamilyShare share) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Stop sharing?'),
        content: const Text('They will lose access immediately.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep sharing')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Stop sharing')),
        ],
      ),
    );
    if (ok == true) await _run(() => _service.endShare(share.id), done: 'Access removed.');
  }

  String _summary(List<String> permissions) => permissions.map((p) => familyPermissionLabels[p] ?? p).join(' • ');

  Widget _heading(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 22, 4, 8),
        child: Text(text, style: AppTextStyles.jakarta(size: 16, color: AppColors.plum)),
      );

  Widget _card(Widget child) => Card(margin: const EdgeInsets.only(bottom: 10), child: Padding(padding: const EdgeInsets.all(14), child: child));

  @override
  Widget build(BuildContext context) {
    final activeSent = _sent.where((s) => s.isActive).toList();
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Family sharing')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Share your medicine information with someone you trust. They can only look, never change anything, '
                'and you can stop sharing at any time.', style: AppTextStyles.interText(size: 13.5)),
            if (_error != null) _card(Text(_error!, style: AppTextStyles.interText(color: AppColors.error))),
            _heading('Invite a family member'),
            _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Their e-mail address'),
              ),
              const SizedBox(height: 8),
              Text('They can see:', style: AppTextStyles.interText(size: 13)),
              for (final entry in familyPermissionLabels.entries)
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: _chosen.contains(entry.key),
                  title: Text(entry.value),
                  onChanged: entry.key == 'medicines'
                      ? null
                      : (v) => setState(() => v == true ? _chosen.add(entry.key) : _chosen.remove(entry.key)),
                ),
              const SizedBox(height: 6),
              SizedBox(width: double.infinity, child: ElevatedButton(onPressed: _busy ? null : _invite, child: const Text('Send invitation'))),
            ])),
            if (_received.isNotEmpty) _heading('Invitations for you'),
            for (final s in _received)
              _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${s.ownerName ?? 'Someone'} wants to share with you', style: AppTextStyles.jakarta(size: 15, color: AppColors.plum)),
                const SizedBox(height: 4),
                Text('You would see: ${_summary(s.permissions)}', style: AppTextStyles.interText(size: 12.5)),
                Row(children: [
                  TextButton(onPressed: _busy ? null : () => _run(() => _service.accept(s.id), done: 'Accepted.'), child: const Text('Accept')),
                  TextButton(onPressed: _busy ? null : () => _run(() => _service.reject(s.id)), child: const Text('Decline')),
                ]),
              ])),
            if (_mine.isNotEmpty) _heading('Shared with you'),
            for (final s in _mine)
              _card(ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(s.ownerName ?? 'Family member', style: AppTextStyles.jakarta(size: 15, color: AppColors.plum)),
                subtitle: Text('View only • ${_summary(s.permissions)}', style: AppTextStyles.interText(size: 12.5)),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SharedViewScreen(share: s))),
              )),
            if (_mine.isNotEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: Text('To stop seeing someone\'s information, open them and choose "Leave".', style: AppTextStyles.interText(size: 12)),
              ),
            _heading('People you share with'),
            if (_loading) const Center(child: CircularProgressIndicator()),
            if (!_loading && activeSent.isEmpty) Text('You are not sharing with anyone.', style: AppTextStyles.interText(size: 13.5)),
            for (final s in activeSent)
              _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.viewerName ?? s.inviteeEmail ?? '', style: AppTextStyles.jakarta(size: 15, color: AppColors.plum)),
                Text(s.isPending ? 'Waiting for them to accept' : 'Sharing', style: AppTextStyles.interText(size: 12.5, color: s.isPending ? AppColors.warning : AppColors.success)),
                const SizedBox(height: 4),
                Text(_summary(s.permissions), style: AppTextStyles.interText(size: 12.5)),
                Row(children: [
                  TextButton(onPressed: _busy ? null : () => _editPermissions(s), child: const Text('Change what they see')),
                  TextButton(
                    onPressed: _busy ? null : () => s.isPending ? _run(() => _service.cancel(s.id), done: 'Invitation cancelled.') : _confirmRevoke(s),
                    child: Text(s.isPending ? 'Cancel invitation' : 'Stop sharing', style: const TextStyle(color: AppColors.error)),
                  ),
                ]),
              ])),
          ],
        ),
      ),
    );
  }
}
