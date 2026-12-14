import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../design_system/mova_theme.dart';
import '../../../design_system/widgets.dart';
import '../data/social_api.dart';
import '../data/social_models.dart';

/// Community feed: the workouts of the athletes the user follows, with kudos.
///
/// The list is derived on the server from the follow graph, so there is nothing to post here: the
/// act of logging a workout already feeds it. Reads fall back to the cached first page; kudos and
/// follows are online actions and say so when the network is gone.
class SocialPage extends ConsumerStatefulWidget {
  const SocialPage({super.key});

  @override
  ConsumerState<SocialPage> createState() => _SocialPageState();
}

class _SocialPageState extends ConsumerState<SocialPage> {
  List<FeedItem>? _items;
  String? _error;
  bool _loading = false;
  bool _loadingMore = false;
  DateTime? _nextBefore;

  /// Session ids with a kudos request in flight, so a double tap is one call.
  final Set<String> _busy = <String>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool more = false}) async {
    if (_loading || _loadingMore) {
      return;
    }
    setState(() {
      if (more) {
        _loadingMore = true;
      } else {
        _loading = true;
        _error = null;
      }
    });

    try {
      final page = await ref.read(socialApiProvider).feed(before: more ? _nextBefore : null);
      if (!mounted) {
        return;
      }
      setState(() {
        _items = more ? <FeedItem>[...?_items, ...page.items] : page.items;
        _nextBefore = page.nextBefore;
        _error = null;
      });
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      if (more) {
        // The page on screen stays; only the "load more" tap failed.
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
      } else {
        setState(() => _error = error.message);
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  Future<void> _toggleKudos(FeedItem item) async {
    if (_busy.contains(item.id)) {
      return;
    }
    setState(() => _busy.add(item.id));

    try {
      final result =
          await ref.read(socialApiProvider).toggleKudos(item.id, on: !item.kudosByMe);
      if (!mounted) {
        return;
      }
      setState(() {
        _items = _items
            ?.map((each) => each.id == item.id
                ? each.copyWith(kudos: result.kudos, kudosByMe: result.kudosByMe)
                : each)
            .toList(growable: false);
      });
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) {
        setState(() => _busy.remove(item.id));
      }
    }
  }

  Future<void> _openDiscover() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: MovaColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => const _DiscoverSheet(),
    );
    // Following someone changes the feed; a fresh page is cheaper than tracking the diff.
    if (mounted) {
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Comunidade'),
        actions: <Widget>[
          IconButton(
            onPressed: _openDiscover,
            icon: const Icon(Icons.person_add_alt_1_outlined, size: 20),
            tooltip: 'Seguir atletas',
          ),
          IconButton(
            onPressed: _loading ? null : () => _load(),
            icon: const Icon(Icons.refresh, size: 20),
            tooltip: 'Actualizar',
          ),
        ],
      ),
      body: items == null ? _placeholder() : _feed(items),
    );
  }

  Widget _placeholder() {
    if (_error == null) {
      return const Center(child: CircularProgressIndicator(color: MovaColors.lime));
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: <Widget>[
        MovaErrorBanner(message: _error!),
        const SizedBox(height: 16),
        MovaPrimaryButton(label: 'Tentar de novo', onPressed: () => _load()),
      ],
    );
  }

  Widget _feed(List<FeedItem> items) {
    if (items.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => _load(),
        color: MovaColors.lime,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 40, 20, 32),
          children: <Widget>[
            const MovaEmptyState(
              icon: Icons.people_outline,
              title: 'O teu feed está vazio',
              message: 'Segue atletas para veres aqui os treinos deles. Seguir é silencioso: '
                  'ninguém recebe aviso.',
            ),
            const SizedBox(height: 4),
            MovaPrimaryButton(label: 'Descobrir atletas', onPressed: _openDiscover),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => _load(),
      color: MovaColors.lime,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        itemCount: items.length + (_nextBefore == null ? 0 : 1),
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          if (index >= items.length) {
            return Padding(
              padding: const EdgeInsets.only(top: 4),
              child: MovaPrimaryButton(
                label: 'Carregar mais',
                loading: _loadingMore,
                onPressed: () => _load(more: true),
              ),
            );
          }
          final item = items[index];
          return _FeedCard(
            item: item,
            busy: _busy.contains(item.id),
            onKudos: () => _toggleKudos(item),
          );
        },
      ),
    );
  }
}

class _FeedCard extends StatelessWidget {
  const _FeedCard({required this.item, required this.busy, required this.onKudos});

  final FeedItem item;
  final bool busy;
  final VoidCallback onKudos;

  @override
  Widget build(BuildContext context) {
    final trimmedNotes = item.notes?.trim() ?? '';

    return MovaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              _Avatar(name: item.authorName),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      item.authorName,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _relativeTime(item.startedAt),
                      style: const TextStyle(fontSize: 12, color: MovaColors.textSecondary),
                    ),
                  ],
                ),
              ),
              if (item.perceivedEffort != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: MovaColors.lime.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(100),
                  ),
                  child: Text(
                    'RPE ${item.perceivedEffort}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.4,
                      color: MovaColors.lime,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              _Metric(value: '${item.setCount}', label: 'séries'),
              const SizedBox(width: 18),
              _Metric(value: '${item.totalReps}', label: 'reps'),
              if (item.volumeKg > 0) ...<Widget>[
                const SizedBox(width: 18),
                _Metric(value: _weight(item.volumeKg), label: 'kg'),
              ],
            ],
          ),
          if (item.exercises.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            Text(
              item.exercises.join(' · '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.4,
                color: MovaColors.textSecondary,
              ),
            ),
          ],
          if (trimmedNotes.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              '“$trimmedNotes”',
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                height: 1.45,
                fontStyle: FontStyle.italic,
                color: MovaColors.textPrimary,
              ),
            ),
          ],
          const SizedBox(height: 6),
          TextButton.icon(
            onPressed: busy ? null : onKudos,
            icon: busy
                ? const SizedBox(
                    height: 16,
                    width: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: MovaColors.lime,
                    ),
                  )
                : Icon(
                    item.kudosByMe ? Icons.favorite : Icons.favorite_border,
                    size: 18,
                  ),
            label: Text(item.kudos == 0 ? 'Kudos' : '${item.kudos} kudos'),
            style: TextButton.styleFrom(
              foregroundColor: item.kudosByMe ? MovaColors.lime : MovaColors.textSecondary,
              padding: EdgeInsets.zero,
              minimumSize: const Size(0, 36),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.name, this.radius = 18});

  final String name;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: radius,
      backgroundColor: MovaColors.lime.withValues(alpha: 0.12),
      child: Text(
        _initials(name),
        style: TextStyle(
          fontSize: radius * 0.78,
          fontWeight: FontWeight.w800,
          color: MovaColors.lime,
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: <Widget>[
        Text(
          value,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(fontSize: 11.5, color: MovaColors.textSecondary),
        ),
      ],
    );
  }
}

/// Follow picker. The server sends only non-private profiles, so an empty list means "nothing
/// public matches", never "everyone is hidden from you".
class _DiscoverSheet extends ConsumerStatefulWidget {
  const _DiscoverSheet();

  @override
  ConsumerState<_DiscoverSheet> createState() => _DiscoverSheetState();
}

class _DiscoverSheetState extends ConsumerState<_DiscoverSheet> {
  final _search = TextEditingController();
  List<Athlete>? _athletes;
  String? _error;
  String? _busy;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// Keeps the current list on screen while the new query runs; the spinner only owns the
  /// first open, when there is nothing to keep.
  Future<void> _load() async {
    try {
      final athletes = await ref.read(socialApiProvider).athletes(query: _search.text);
      if (!mounted) {
        return;
      }
      setState(() {
        _athletes = athletes;
        _error = null;
      });
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _error = error.message);
    }
  }

  Future<void> _toggle(Athlete athlete) async {
    if (_busy != null) {
      return;
    }
    setState(() => _busy = athlete.id);

    final api = ref.read(socialApiProvider);
    try {
      if (athlete.following) {
        await api.unfollow(athlete.id);
      } else {
        await api.follow(athlete.id);
      }
      if (!mounted) {
        return;
      }
      setState(() {
        _athletes = _athletes
            ?.map((each) => each.id == athlete.id
                ? each.copyWith(following: !athlete.following)
                : each)
            .toList(growable: false);
      });
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) {
        setState(() => _busy = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Center(
            child: Container(
              height: 4,
              width: 42,
              decoration: BoxDecoration(
                color: MovaColors.stroke,
                borderRadius: BorderRadius.circular(100),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              const Expanded(
                child: Text(
                  'Descobrir atletas',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                style: TextButton.styleFrom(foregroundColor: MovaColors.textSecondary),
                child: const Text('Fechar'),
              ),
            ],
          ),
          TextField(
            controller: _search,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _load(),
            decoration: const InputDecoration(
              hintText: 'Procurar atleta',
              prefixIcon: Icon(Icons.search, size: 20),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(height: 340, child: _list()),
        ],
      ),
    );
  }

  Widget _list() {
    final athletes = _athletes;

    if (athletes == null) {
      if (_error != null) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            MovaErrorBanner(message: _error!),
            const SizedBox(height: 12),
            MovaPrimaryButton(label: 'Tentar de novo', onPressed: _load),
          ],
        );
      }
      return const Center(child: CircularProgressIndicator(color: MovaColors.lime));
    }

    if (athletes.isEmpty) {
      return const MovaEmptyState(
        icon: Icons.search_off,
        title: 'Ninguém encontrado',
        message: 'Só aparecem atletas com perfil público. Quem mantém o perfil privado não '
            'aparece na descoberta.',
      );
    }

    return ListView.separated(
      itemCount: athletes.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final athlete = athletes[index];
        final busy = _busy == athlete.id;
        return Row(
          children: <Widget>[
            _Avatar(name: athlete.displayName, radius: 17),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    athlete.displayName,
                    style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    athlete.isPublic ? 'Perfil público' : 'Visível para seguidores',
                    style: const TextStyle(fontSize: 11.5, color: MovaColors.textSecondary),
                  ),
                ],
              ),
            ),
            if (busy)
              const SizedBox(
                height: 18,
                width: 18,
                child: CircularProgressIndicator(strokeWidth: 2, color: MovaColors.lime),
              )
            else
              MovaPill(
                label: athlete.following ? 'A seguir' : 'Seguir',
                selected: athlete.following,
                onTap: () => _toggle(athlete),
              ),
          ],
        );
      },
    );
  }
}

String _initials(String name) {
  final words = name.trim().split(RegExp(r'\s+')).where((word) => word.isNotEmpty).toList();
  if (words.isEmpty) {
    return 'M';
  }
  if (words.length == 1) {
    return words.first.substring(0, 1).toUpperCase();
  }
  return '${words.first.substring(0, 1)}${words[1].substring(0, 1)}'.toUpperCase();
}

/// Volume is read in kg; keep one decimal only when the value is not round.
String _weight(double volumeKg) {
  if (volumeKg >= 1000) {
    final tonnes = volumeKg / 1000;
    return tonnes % 1 == 0 ? tonnes.toStringAsFixed(0) : tonnes.toStringAsFixed(1);
  }
  return volumeKg % 1 == 0 ? volumeKg.toStringAsFixed(0) : volumeKg.toStringAsFixed(1);
}

String _relativeTime(DateTime time) {
  final diff = DateTime.now().difference(time);
  if (diff.inMinutes < 1) {
    return 'agora';
  }
  if (diff.inMinutes < 60) {
    return 'há ${diff.inMinutes} min';
  }
  if (diff.inHours < 24) {
    return 'há ${diff.inHours} h';
  }
  if (diff.inDays == 1) {
    return 'ontem';
  }
  if (diff.inDays < 7) {
    return 'há ${diff.inDays} dias';
  }
  final day = time.day.toString().padLeft(2, '0');
  final month = time.month.toString().padLeft(2, '0');
  return '$day/$month/${time.year}';
}
