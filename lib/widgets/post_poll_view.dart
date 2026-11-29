import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/feed_item.dart';
import '../models/post_poll.dart';
import '../services/auth_service.dart';
import '../services/feed_service.dart';
import '../services/profile_gate.dart';
import '../theme/app_colors.dart';

/// Le sondage d'une publication, dans le fil comme sur l'écran de détail.
///
/// Tant qu'on n'a pas voté et que le sondage est ouvert : un bouton par
/// choix. Ensuite — ou pour l'auteur, ou une fois clos — les résultats en
/// barres. Le décompte suit le document en direct pendant que la carte
/// est à l'écran.
class PostPollView extends StatefulWidget {
  const PostPollView({super.key, required this.post, required this.isDark});

  final FeedItem post;
  final bool isDark;

  @override
  State<PostPollView> createState() => _PostPollViewState();
}

class _PostPollViewState extends State<PostPollView> {
  late PostPoll _poll = widget.post.poll!;
  String? _myVote;
  bool _voteLoaded = false;
  bool _sending = false;
  StreamSubscription<PostPoll?>? _sub;

  FeedService get _feed => Get.find<FeedService>();
  AuthService get _auth => Get.find<AuthService>();

  @override
  void initState() {
    super.initState();
    _loadMyVote();
    _sub = _feed.watchPoll(widget.post.id).listen((p) {
      if (p != null && mounted) setState(() => _poll = p);
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _loadMyVote() async {
    if (!_auth.isSignedIn) {
      setState(() => _voteLoaded = true);
      return;
    }
    try {
      final vote = await _feed.myPollVote(widget.post.id, _auth.uid);
      if (mounted) setState(() => _myVote = vote);
    } catch (_) {
      // Lecture impossible (hors ligne…) : on propose de voter ; un
      // second vote serait de toute façon refusé par les règles.
    }
    if (mounted) setState(() => _voteLoaded = true);
  }

  bool get _isAuthor =>
      _auth.isSignedIn && _auth.uid == widget.post.authorUid;

  bool get _showResults =>
      _myVote != null || _poll.isClosed || _isAuthor;

  Future<void> _vote(PollOption option) async {
    if (_sending) return;
    if (!await ProfileGate.ensure(reason: 'Pour voter')) return;
    if (!mounted) return;
    // Connecté à l'instant : il a peut-être déjà voté depuis un autre
    // appareil.
    final existing = await _feed
        .myPollVote(widget.post.id, _auth.uid)
        .catchError((_) => null);
    if (existing != null) {
      if (mounted) setState(() => _myVote = existing);
      return;
    }
    setState(() {
      _sending = true;
      // Affichage immédiat ; le serveur confirme le décompte juste après.
      _myVote = option.id;
      _poll = _poll.copyWith(
        counts: {..._poll.counts, option.id: _poll.countOf(option.id) + 1},
        totalVotes: _poll.totalVotes + 1,
      );
    });
    try {
      await _feed.votePoll(widget.post.id, _auth.uid, option.id);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _myVote = null;
        _poll = _poll.copyWith(
          counts: {
            ..._poll.counts,
            option.id: (_poll.countOf(option.id) - 1).clamp(0, 1 << 30),
          },
          totalVotes: (_poll.totalVotes - 1).clamp(0, 1 << 30),
        );
      });
      Get.snackbar(
        'Vote impossible',
        _poll.isClosed
            ? 'Ce sondage est terminé.'
            : 'Vérifiez votre connexion et réessayez.',
        duration: const Duration(seconds: 3),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final ink = isDark ? AppColors.white : AppColors.black;
    final muted = isDark ? AppColors.whiteMuted : AppColors.gray;
    final border = isDark ? AppColors.blackElevated : const Color(0xFFE4E4E4);
    final accent = isDark ? AppColors.orangeSoft : AppColors.orangeReadable;
    final showResults = _showResults;
    final leaders = _poll.leaders;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final option in _poll.options) ...[
            if (showResults)
              _ResultBar(
                text: option.text,
                share: _poll.shareOf(option.id),
                count: _poll.countOf(option.id),
                mine: option.id == _myVote,
                leading: _poll.isClosed && leaders.contains(option.id),
                ink: ink,
                accent: accent,
                track: isDark ? AppColors.blackElevated : AppColors.whiteSoft,
              )
            else
              _VoteButton(
                text: option.text,
                enabled: _voteLoaded && !_sending,
                color: accent,
                onTap: () => _vote(option),
              ),
            const SizedBox(height: 8),
          ],
          Text(
            [
              _poll.votesLabel,
              _poll.remainingLabel,
              if (_myVote != null) 'Vous avez voté',
            ].join(' · '),
            style: GoogleFonts.manrope(fontSize: 12, color: muted),
          ),
        ],
      ),
    );
  }
}

class _VoteButton extends StatelessWidget {
  const _VoteButton({
    required this.text,
    required this.enabled,
    required this.color,
    required this.onTap,
  });

  final String text;
  final bool enabled;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: enabled ? onTap : null,
      style: OutlinedButton.styleFrom(
        foregroundColor: color,
        side: BorderSide(color: color.withValues(alpha: 0.6)),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: GoogleFonts.manrope(fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _ResultBar extends StatelessWidget {
  const _ResultBar({
    required this.text,
    required this.share,
    required this.count,
    required this.mine,
    required this.leading,
    required this.ink,
    required this.accent,
    required this.track,
  });

  final String text;
  final double share;
  final int count;
  final bool mine;
  final bool leading;
  final Color ink;
  final Color accent;
  final Color track;

  @override
  Widget build(BuildContext context) {
    final pct = (share * 100).round();
    final strong = mine || leading;
    return Semantics(
      label: '$text : $pct pour cent, $count vote${count > 1 ? 's' : ''}'
          '${mine ? ', votre choix' : ''}',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Stack(
          children: [
            Positioned.fill(child: ColoredBox(color: track)),
            Positioned.fill(
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: share.clamp(0.0, 1.0),
                child: ColoredBox(
                  color: accent.withValues(alpha: strong ? 0.28 : 0.14),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      text,
                      style: GoogleFonts.manrope(
                        color: ink,
                        fontWeight: strong ? FontWeight.w800 : FontWeight.w600,
                      ),
                    ),
                  ),
                  if (mine) ...[
                    Icon(Icons.check_circle, size: 16, color: accent),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    '$pct %',
                    style: GoogleFonts.manrope(
                      color: ink,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
