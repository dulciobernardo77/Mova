import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/offline/offline_providers.dart';
import '../../../core/session/session_controller.dart';
import '../../../design_system/mova_theme.dart';
import '../../../design_system/widgets.dart';
import '../data/profile_api.dart';

class ProfilePage extends ConsumerStatefulWidget {
  const ProfilePage({super.key});

  @override
  ConsumerState<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends ConsumerState<ProfilePage> {
  static const Map<String, Map<String, String>> _options =
      <String, Map<String, String>>{
    'primaryGoal': <String, String>{
      'FAT_LOSS': 'Perder gordura',
      'MUSCLE_GAIN': 'Ganhar massa muscular',
      'STRENGTH': 'Ganhar força',
      'ENDURANCE': 'Resistência',
      'GENERAL_FITNESS': 'Bem-estar geral',
    },
    'experienceLevel': <String, String>{
      'BEGINNER': 'Principiante',
      'INTERMEDIATE': 'Intermédio',
      'ADVANCED': 'Avançado',
    },
    'trainingLocation': <String, String>{
      'HOME': 'Em casa',
      'GYM': 'Ginásio',
      'OUTDOOR': 'Ao ar livre',
      'MIXED': 'Misto',
    },
    'visibility': <String, String>{
      'PRIVATE': 'Privado',
      'FOLLOWERS': 'Seguidores',
      'PUBLIC': 'Público',
    },
  };

  final _name = TextEditingController();
  final _height = TextEditingController();

  Me? _me;
  bool _loading = true;
  bool _saving = false;
  String? _error;
  String _goal = 'GENERAL_FITNESS';
  String _experience = 'BEGINNER';
  String _location = 'HOME';
  String _visibility = 'PRIVATE';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _height.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final me = await ref.read(profileApiProvider).me();
      if (!mounted) {
        return;
      }
      setState(() {
        _me = me;
        _name.text = me.profile.displayName ?? me.account.email.split('@').first;
        _height.text = me.profile.heightCm == null
            ? ''
            : me.profile.heightCm!.round().toString();
        _goal = me.profile.primaryGoal ?? 'GENERAL_FITNESS';
        _experience = me.profile.experienceLevel ?? 'BEGINNER';
        _location = me.profile.trainingLocation ?? 'HOME';
        _visibility = me.profile.visibility ?? 'PRIVATE';
      });
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _error = error.message);
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.length < 2) {
      setState(() => _error = 'O nome tem de ter pelo menos 2 caracteres.');
      return;
    }

    final heightText = _height.text.trim();
    double? height;
    if (heightText.isNotEmpty) {
      height = double.tryParse(heightText.replaceAll(',', '.'));
      if (height == null || height < 80 || height > 250) {
        setState(() => _error = 'A altura tem de estar entre 80 e 250 cm.');
        return;
      }
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final profile = await ref.read(profileApiProvider).update(
            displayName: name,
            heightCm: height,
            primaryGoal: _goal,
            experienceLevel: _experience,
            trainingLocation: _location,
            visibility: _visibility,
          );
      if (!mounted) {
        return;
      }
      setState(() {
        final me = _me;
        if (me != null) {
          _me = Me(account: me.account, profile: profile);
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Perfil actualizado')),
      );
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _error = error.message);
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _logout() async {
    // Send what is queued before leaving; anything still pending stays in this account's
    // outbox and is replayed the next time it signs in.
    await ref.read(syncProvider.notifier).flush();
    final userId = ref.read(sessionProvider)?.userId;
    await ref.read(sessionProvider.notifier).logout();
    // The phone may be shared: the cached diary must not outlive the session.
    await ref.read(jsonCacheProvider).clear(userId);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Perfil')),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: MovaColors.lime))
          : RefreshIndicator(
              color: MovaColors.lime,
              backgroundColor: MovaColors.surface,
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                children: <Widget>[
                  if (_error != null) ...<Widget>[
                    MovaErrorBanner(message: _error!),
                    const SizedBox(height: 16),
                  ],
                  _header(),
                  const SizedBox(height: 20),
                  if (_me != null) ...<Widget>[
                    _accountCard(_me!.account),
                    const SizedBox(height: 20),
                  ],
                  const MovaSectionHeader(title: 'Os teus dados'),
                  MovaCard(
                    child: Column(
                      children: <Widget>[
                        MovaField(
                          label: 'Nome',
                          controller: _name,
                          hint: 'Como queres ser tratado',
                        ),
                        const SizedBox(height: 18),
                        MovaField(
                          label: 'Altura (cm)',
                          controller: _height,
                          hint: 'Ex.: 172',
                          keyboardType: TextInputType.number,
                        ),
                        const SizedBox(height: 18),
                        _picker(
                          label: 'Objectivo',
                          value: _goal,
                          options: _options['primaryGoal']!,
                          onChanged: (value) => setState(() => _goal = value!),
                        ),
                        const SizedBox(height: 18),
                        _picker(
                          label: 'Experiência',
                          value: _experience,
                          options: _options['experienceLevel']!,
                          onChanged: (value) => setState(() => _experience = value!),
                        ),
                        const SizedBox(height: 18),
                        _picker(
                          label: 'Onde treinas',
                          value: _location,
                          options: _options['trainingLocation']!,
                          onChanged: (value) => setState(() => _location = value!),
                        ),
                        const SizedBox(height: 18),
                        _picker(
                          label: 'Privacidade',
                          value: _visibility,
                          options: _options['visibility']!,
                          onChanged: (value) => setState(() => _visibility = value!),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  MovaPrimaryButton(
                    label: 'Guardar alterações',
                    loading: _saving,
                    onPressed: _save,
                  ),
                  const SizedBox(height: 26),
                  TextButton(
                    onPressed: _logout,
                    style: TextButton.styleFrom(
                      foregroundColor: MovaColors.danger,
                    ),
                    child: const Text('Terminar sessão'),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Os teus dados de saúde são privados por defeito e tratados segundo a Lei 22/11 '
                    'de Protecção de Dados de Angola. Podes pedir a exportação ou eliminação a '
                    'qualquer momento.',
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.5,
                      color: MovaColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _header() {
    final name = _me?.profile.displayName ?? _name.text;
    final trimmed = name.trim();
    final initial = trimmed.isEmpty ? 'M' : trimmed.substring(0, 1).toUpperCase();

    return Row(
      children: <Widget>[
        Container(
          height: 58,
          width: 58,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: MovaColors.lime.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: MovaColors.lime.withValues(alpha: 0.4)),
          ),
          child: Text(
            initial,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w900,
              color: MovaColors.lime,
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                name.isEmpty ? 'Atleta MOVA' : name,
                style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 3),
              Text(
                _me?.account.email ?? '',
                style: const TextStyle(
                  fontSize: 13,
                  color: MovaColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _accountCard(Account account) {
    return MovaCard(
      child: Column(
        children: <Widget>[
          _accountRow('Telemóvel', account.phone ?? 'Não indicado'),
          _accountRow('Região', account.region),
          _accountRow('Idioma', account.locale),
          _accountRow('Membro desde', _formatDate(account.createdAt), last: true),
        ],
      ),
    );
  }

  Widget _accountRow(String label, String value, {bool last = false}) {
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text(
            label,
            style: const TextStyle(fontSize: 13, color: MovaColors.textSecondary),
          ),
          Text(
            value,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  /// Tappable field + bottom sheet: full control over the dark styling, and no dependency on
  /// the Material dropdown, whose `value` parameter is deprecated.
  Widget _picker({
    required String label,
    required String value,
    required Map<String, String> options,
    required ValueChanged<String?> onChanged,
  }) {
    final selectedKey = options.containsKey(value) ? value : options.keys.first;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.1,
            color: MovaColors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _choose(
            label: label,
            options: options,
            selected: selectedKey,
            onChanged: onChanged,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
            decoration: BoxDecoration(
              color: MovaColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: MovaColors.stroke, width: 1.2),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    options[selectedKey] ?? '',
                    style: const TextStyle(fontSize: 15),
                  ),
                ),
                const Icon(
                  Icons.expand_more,
                  size: 20,
                  color: MovaColors.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _choose({
    required String label,
    required Map<String, String> options,
    required String selected,
    required ValueChanged<String?> onChanged,
  }) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: MovaColors.surfaceHigh,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                label,
                style: Theme.of(sheetContext).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 8),
              for (final entry in options.entries)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    entry.value,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: entry.key == selected
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                  trailing: entry.key == selected
                      ? const Icon(Icons.check, color: MovaColors.lime, size: 20)
                      : null,
                  onTap: () => Navigator.of(sheetContext).pop(entry.key),
                ),
            ],
          ),
        ),
      ),
    );

    if (picked != null) {
      onChanged(picked);
    }
  }

  String _formatDate(DateTime date) {
    final local = date.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    return '$day/$month/${local.year}';
  }
}
