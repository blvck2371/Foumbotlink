import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../controllers/home_controller.dart';
import '../../models/feed_item.dart';
import '../../routes/app_routes.dart';
import '../../services/auth_service.dart';
import '../../services/feed_service.dart';
import '../../services/moderation_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/theme_controller.dart';
import '../../widgets/foumbot_app_bar.dart';
import '../../widgets/foumbot_loader.dart';
import '../../widgets/post_actions_menu.dart';
import '../../widgets/post_body_text.dart';
import '../../widgets/post_media.dart';
import '../../widgets/post_poll_view.dart';
import '../../widgets/post_video.dart';
import '../../widgets/repost_banner.dart';
import '../../widgets/user_avatar.dart';
import '../../widgets/verified_badge.dart';
import '../../widgets/live_ring.dart';

class FeedPostScreen extends StatefulWidget {
  const FeedPostScreen({super.key});

  @override
  State<FeedPostScreen> createState() => _FeedPostScreenState();
}

class _FeedPostScreenState extends State<FeedPostScreen> {
  final _commentCtrl = TextEditingController();
  final _commentFocus = FocusNode();
  final _home = Get.find<HomeController>();
  final _feed = Get.find<FeedService>();
  final _auth = Get.find<AuthService>();
  final _moderation = Get.find<ModerationService>();
  Workers? _hiddenWorker;

  late String _postId;
  String? _replyToCommentId;
  String? _replyToAuthorName;

  /// Commentaire en cours de modification : le champ du bas sert alors à
  /// réécrire un texte existant plutôt qu'à en ajouter un nouveau.
  FeedComment? _editingComment;

  final Set<String> _expandedReplies = {};

  List<FeedComment> _comments = [];
  bool _loadingComments = true;
  FeedItem? _firestorePost;
  bool _loadingPost = true;

  StreamSubscription? _commentsSub;
  StreamSubscription? _postSub;

  @override
  void initState() {
    super.initState();
    _postId = Get.arguments as String;
    _loadPost();
    _watchPost();
    _watchComments();
    // Bloquer quelqu'un (ou être bloqué) retire ses commentaires sans
    // attendre le prochain chargement.
    _hiddenWorker = _moderation.watchHidden((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _commentsSub?.cancel();
    _hiddenWorker?.dispose();
    _postSub?.cancel();
    _commentCtrl.dispose();
    _commentFocus.dispose();
    super.dispose();
  }

  String? get _uid => _auth.isSignedIn ? _auth.uid : null;

  FeedItem? get _post {
    final index = _home.items.indexWhere((e) => e.id == _postId);
    if (index >= 0) return _home.items[index];
    return _firestorePost;
  }

  Future<void> _loadPost() async {
    final index = _home.items.indexWhere((e) => e.id == _postId);
    if (index >= 0) {
      if (mounted) setState(() => _loadingPost = false);
      return;
    }
    final post = await _feed.getById(
      _postId,
      likedByMe: _home.isLikedByMe(_postId),
    );
    if (mounted) setState(() { _firestorePost = post; _loadingPost = false; });
  }

  /// Suit le document du post. Il peut être modifié ou supprimé depuis le
  /// fil, un autre appareil, ou masqué par la modération pendant qu'on le
  /// lit : dans ce dernier cas on referme l'écran plutôt que d'afficher
  /// indéfiniment un contenu qui n'existe plus.
  void _watchPost() {
    _postSub = _feed.watchPost(
      _postId,
      isLikedByMe: _home.isLikedByMe,
      onData: (post) {
        if (!mounted) return;
        if (post == null) {
          if (Get.currentRoute == AppRoutes.feedPost) Get.back();
          return;
        }
        setState(() {
          _firestorePost = post;
          _loadingPost = false;
        });
      },
    );
  }

  void _startEditComment(FeedComment comment) {
    setState(() {
      _editingComment = comment;
      _replyToCommentId = null;
      _replyToAuthorName = null;
      _commentCtrl.text = comment.text;
      _commentCtrl.selection = TextSelection.collapsed(
        offset: comment.text.length,
      );
    });
    _commentFocus.requestFocus();
  }

  void _cancelEditComment() {
    setState(() {
      _editingComment = null;
      _commentCtrl.clear();
    });
  }

  /// Commentaires et réponses, sans ceux des comptes masqués par un
  /// blocage dans un sens ou dans l'autre.
  List<FeedComment> get _visibleComments => [
        for (final c in _comments)
          if (!_moderation.hides(c.authorUid))
            c..replies.removeWhere((r) => _moderation.hides(r.authorUid)),
      ];

  void _watchComments() {
    _commentsSub = _feed.watchComments(
      _postId,
      currentUid: _uid,
      onData: (comments) {
        if (mounted) setState(() { _comments = comments; _loadingComments = false; });
      },
    );
  }

  void _toggleReplies(String commentId) {
    setState(() {
      if (_expandedReplies.contains(commentId)) {
        _expandedReplies.remove(commentId);
      } else {
        _expandedReplies.add(commentId);
      }
    });
  }

  void _startReply(FeedComment comment) {
    setState(() {
      _editingComment = null;
      _commentCtrl.clear();
      _replyToCommentId = comment.id;
      _replyToAuthorName = comment.authorName;
      _expandedReplies.add(comment.id);
    });
    _commentFocus.requestFocus();
  }

  void _cancelReply() {
    setState(() {
      _replyToCommentId = null;
      _replyToAuthorName = null;
    });
  }

  Future<void> _submitComment() async {
    final text = _commentCtrl.text;
    if (text.trim().isEmpty) return;

    final editing = _editingComment;
    if (editing != null) {
      _cancelEditComment();
      FocusScope.of(context).unfocus();
      await _home.editComment(_postId, editing, text);
      return;
    }

    final parentId = _replyToCommentId;
    final replyName = _replyToAuthorName;
    _commentCtrl.clear();
    _cancelReply();
    FocusScope.of(context).unfocus();

    await _home.addComment(
      _postId,
      text,
      parentCommentId: parentId,
      replyToName: replyName,
    );
    if (parentId != null) _expandedReplies.add(parentId);
  }

  @override
  Widget build(BuildContext context) {
    final themeController = Get.find<ThemeController>();
    final textTheme = Theme.of(context).textTheme;

    return Obx(() {
      final isDark = themeController.isDarkMode;
      final post = _post;
      final ink = isDark ? AppColors.white : AppColors.black;
      final muted = isDark ? AppColors.whiteMuted : AppColors.gray;

      if (_loadingPost) {
        return Scaffold(
          backgroundColor: isDark ? AppColors.black : AppColors.white,
          appBar: FoumbotAppBar(isDark: isDark, title: 'Publication'),
          body: const Center(
            child: FoumbotLoader(),
          ),
        );
      }

      if (post == null) {
        return Scaffold(
          backgroundColor: isDark ? AppColors.black : AppColors.white,
          appBar: FoumbotAppBar(isDark: isDark, title: 'Publication'),
          body: Center(
            child: Text(
              'Publication introuvable',
              style: GoogleFonts.manrope(
                color: isDark ? AppColors.whiteMuted : AppColors.gray,
              ),
            ),
          ),
        );
      }

      final badgeColor = switch (post.type) {
        FeedType.annonce => AppColors.orange,
        FeedType.info => AppColors.blue,
        FeedType.post => AppColors.blue,
      };

      return Scaffold(
        backgroundColor: isDark ? AppColors.black : AppColors.white,
        appBar: FoumbotAppBar(
          isDark: isDark,
          title: post.typeLabel,
          actions: [
            IconButton(
              tooltip: 'Thème',
              onPressed: themeController.toggleTheme,
              icon: Icon(
                isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                color: AppColors.orange,
              ),
            ),
            PostActionsMenu(post: post, isDark: isDark, iconSize: 22),
          ],
        ),
        body: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: isDark
                  ? const [
                      AppColors.black,
                      AppColors.blackSoft,
                      AppColors.blackElevated,
                    ]
                  : const [
                      AppColors.white,
                      AppColors.whiteSoft,
                      AppColors.white,
                    ],
            ),
          ),
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  children: [
                    if (post.isRepost &&
                        post.repostOfAuthorName != null &&
                        post.repostOfAuthorName!.isNotEmpty)
                      RepostBanner(
                        originalAuthorName: post.repostOfAuthorName!,
                        originalAuthorUid: post.repostOfAuthorUid,
                        originalAuthorPhotoUrl: post.repostOfAuthorPhotoUrl,
                        isDark: isDark,
                      ),
                    Row(
                      children: [
                        GestureDetector(
                          onTap: post.authorUid.isEmpty
                              ? null
                              : () => Get.toNamed(
                                    AppRoutes.userProfile,
                                    arguments: post.authorUid,
                                    preventDuplicates: false,
                                  ),
                          behavior: HitTestBehavior.opaque,
                          child: LiveRing(
                            uid: post.authorUid,
                            radius: 20,
                            child: UserAvatar(
                              name: post.authorName,
                              photoUrl: post.authorPhotoUrl,
                              radius: 20,
                              backgroundColor:
                                  badgeColor.withValues(alpha: 0.15),
                              foregroundColor: badgeColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: GestureDetector(
                            onTap: post.authorUid.isEmpty
                                ? null
                                : () => Get.toNamed(
                                      AppRoutes.userProfile,
                                      arguments: post.authorUid,
                                      preventDuplicates: false,
                                    ),
                            behavior: HitTestBehavior.opaque,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        post.authorName,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.manrope(
                                          fontWeight: FontWeight.w800,
                                          color: ink,
                                        ),
                                      ),
                                    ),
                                    VerifiedMark(
                                      uid: post.authorUid,
                                      hint: post.authorVerified,
                                      size: 16,
                                      gap: 5,
                                    ),
                                  ],
                                ),
                                Text(
                                  '${post.authorSubtitle} · '
                                  '${_home.timeAgo(post.publishedAt)}'
                                  '${post.isEdited ? ' · modifié' : ''}',
                                  style: GoogleFonts.manrope(
                                    fontSize: 12,
                                    color: muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: badgeColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            post.typeLabel.toUpperCase(),
                            style: GoogleFonts.manrope(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: badgeColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    // Titre et message facultatifs — voir `FeedItem.hasTitle`.
                    if (post.hasTitle) ...[
                      Text(
                        post.title,
                        style: textTheme.headlineMedium?.copyWith(
                          color: ink,
                          height: 1.15,
                        ),
                      ),
                      if (post.hasBody) const SizedBox(height: 12),
                    ],
                    if (post.hasBody)
                      PostBodyText(
                        text: post.body,
                        mentions: post.mentions,
                        expandable: false,
                        linkColor: isDark
                            ? AppColors.orangeSoft
                            : AppColors.orangeReadable,
                        style: (textTheme.bodyLarge ?? const TextStyle())
                            .copyWith(color: muted, height: 1.5),
                      ),
                    if (post.hasPoll) ...[
                      const SizedBox(height: 14),
                      PostPollView(
                        key: ValueKey('poll_${post.id}'),
                        post: post,
                        isDark: isDark,
                      ),
                    ],
                    if (post.hasVideo) ...[
                      const SizedBox(height: 14),
                      PostVideos(
                        videos: post.videos,
                        isDark: isDark,
                        heroPrefix: 'post_video_${post.id}',
                        borderRadius: 16,
                      ),
                    ],
                    if (post.hasImages) ...[
                      const SizedBox(height: 14),
                      PostMedia(
                        imageUrls: post.imageUrls,
                        isDark: isDark,
                        // Préfixe distinct de celui du fil (`feed_…`) :
                        // deux écrans qui partagent un tag `Hero` se
                        // renvoient leurs photos à chaque navigation.
                        heroPrefix: 'post_${post.id}',
                        borderRadius: 16,
                        onLike: () => _home.toggleLike(post.id),
                        alreadyLiked: post.likedByMe,
                      ),
                    ],
                    const SizedBox(height: 18),
                    Text(
                      '${post.likesCount} J’aime · ${post.commentsCount} commentaires',
                      style: GoogleFonts.manrope(
                        fontSize: 13,
                        color: muted,
                      ),
                    ),
                    const Divider(height: 28),
                    Row(
                      children: [
                        Expanded(
                          child: _ActionButton(
                            icon: post.likedByMe
                                ? Icons.favorite
                                : Icons.favorite_border,
                            label: 'J’aime',
                            color: post.likedByMe
                                ? AppColors.orange
                                : (isDark
                                    ? AppColors.white
                                    : AppColors.black),
                            onTap: () => _home.toggleLike(post.id),
                          ),
                        ),
                        Expanded(
                          child: _ActionButton(
                            icon: post.commentsDisabled
                                ? Icons.speaker_notes_off_outlined
                                : Icons.chat_bubble_outline,
                            label: post.commentsDisabled
                                ? 'Commentaires fermés'
                                : 'Commenter',
                            color: post.commentsDisabled
                                ? muted
                                : (isDark ? AppColors.white : AppColors.black),
                            onTap: post.commentsDisabled
                                ? () {}
                                : () => _commentFocus.requestFocus(),
                          ),
                        ),
                        // Un sondage ne se republie pas : la copie
                        // n'emporterait que la question, sans les choix.
                        if (!post.hasPoll)
                        Expanded(
                          child: _ActionButton(
                            icon: Icons.repeat_rounded,
                            label: 'Republier',
                            color: isDark ? AppColors.white : AppColors.black,
                            onTap: () => _home.repostPost(post),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Commentaires',
                      style: textTheme.titleLarge?.copyWith(color: ink),
                    ),
                    const SizedBox(height: 12),
                    if (_loadingComments)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.all(20),
                          child: FoumbotLoader(),
                        ),
                      )
                    else if (_visibleComments.isEmpty)
                      Text(
                        'Soyez le premier à commenter.',
                        style: GoogleFonts.manrope(color: muted),
                      )
                    else
                      ..._visibleComments.map(
                        (c) => _CommentNode(
                          postId: _postId,
                          comment: c,
                          depth: 0,
                          isDark: isDark,
                          ink: ink,
                          muted: muted,
                          timeAgo: _home.timeAgo,
                          expandedIds: _expandedReplies,
                          onToggleReplies: _toggleReplies,
                          onLike: (commentId, currentlyLiked) =>
                              _home.toggleCommentLike(
                                  _postId, commentId, currentlyLiked),
                          onReply: _startReply,
                          onEdit: _startEditComment,
                          canReply: !post.commentsDisabled,
                        ),
                      ),
                  ],
                ),
              ),
              SafeArea(
                top: false,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.blackSoft : AppColors.white,
                    border: Border(
                      top: BorderSide(
                        color: ink.withValues(alpha: 0.08),
                      ),
                    ),
                  ),
                  // Commentaires fermés par l'auteur : on retire le champ
                  // plutôt que de le désactiver, et on dit pourquoi.
                  child: post.commentsDisabled
                      ? Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.speaker_notes_off_outlined,
                                size: 18,
                                color: muted,
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  'L’auteur a fermé les commentaires.',
                                  style: GoogleFonts.manrope(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: muted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_editingComment != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8, left: 4),
                          child: Row(
                            children: [
                              Icon(
                                Icons.edit_outlined,
                                size: 16,
                                color: AppColors.blue,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Modification du commentaire',
                                  style: GoogleFonts.manrope(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.blue,
                                  ),
                                ),
                              ),
                              InkWell(
                                onTap: _cancelEditComment,
                                borderRadius: BorderRadius.circular(12),
                                child: Padding(
                                  padding: const EdgeInsets.all(4),
                                  child: Icon(
                                    Icons.close,
                                    size: 18,
                                    color: muted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      else if (_replyToAuthorName != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8, left: 4),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Réponse à $_replyToAuthorName',
                                  style: GoogleFonts.manrope(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: muted,
                                  ),
                                ),
                              ),
                              InkWell(
                                onTap: _cancelReply,
                                borderRadius: BorderRadius.circular(12),
                                child: Padding(
                                  padding: const EdgeInsets.all(4),
                                  child: Icon(
                                    Icons.close,
                                    size: 18,
                                    color: muted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _commentCtrl,
                              focusNode: _commentFocus,
                              textInputAction: TextInputAction.send,
                              onSubmitted: (_) => _submitComment(),
                              decoration: InputDecoration(
                                hintText: _editingComment != null
                                    ? 'Modifier votre commentaire…'
                                    : _replyToAuthorName != null
                                        ? 'Répondre à $_replyToAuthorName…'
                                        : 'Écrire un commentaire…',
                                filled: true,
                                fillColor: isDark
                                    ? AppColors.blackElevated
                                    : AppColors.whiteSoft,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(24),
                                  borderSide: BorderSide.none,
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filled(
                            onPressed: _submitComment,
                            style: IconButton.styleFrom(
                              backgroundColor: AppColors.orange,
                              foregroundColor: AppColors.white,
                            ),
                            icon: Icon(
                              _editingComment != null
                                  ? Icons.check_rounded
                                  : Icons.send_rounded,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    });
  }
}

class _CommentNode extends StatelessWidget {
  const _CommentNode({
    required this.postId,
    required this.comment,
    required this.depth,
    required this.isDark,
    required this.ink,
    required this.muted,
    required this.timeAgo,
    required this.expandedIds,
    required this.onToggleReplies,
    required this.onLike,
    required this.onReply,
    required this.onEdit,
    required this.canReply,
  });

  final String postId;
  final FeedComment comment;
  final int depth;
  final bool isDark;
  final Color ink;
  final Color muted;
  final String Function(DateTime) timeAgo;
  final Set<String> expandedIds;
  final void Function(String commentId) onToggleReplies;
  final void Function(String commentId, bool currentlyLiked) onLike;
  final void Function(FeedComment comment) onReply;
  final void Function(FeedComment comment) onEdit;

  /// Faux quand l'auteur du post a fermé les commentaires : les échanges
  /// existants restent lisibles, mais on ne peut plus y répondre.
  final bool canReply;

  static const double _rootAvatar = 36;
  static const double _replyAvatar = 28;
  static const double _lineWidth = 2;
  static const int _maxIndentDepth = 4;

  double get _avatarSize => depth == 0 ? _rootAvatar : _replyAvatar;

  @override
  Widget build(BuildContext context) {
    final lineColor = ink.withValues(alpha: isDark ? 0.28 : 0.16);
    final replies = comment.replies;
    final replyCount = replies.length;
    final isExpanded = expandedIds.contains(comment.id);
    final avatarSize = _avatarSize;

    return Padding(
      padding: EdgeInsets.only(bottom: depth == 0 ? 16 : 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Un commentaire supprimé garde son icône barrée : il n'y a
              // plus d'auteur à montrer. Sinon, photo de profil quand elle
              // existe et initiales en secours (UserAvatar) — auparavant
              // `comment.authorPhotoUrl` était ignoré et seule la première
              // lettre du nom s'affichait.
              if (comment.deleted)
                CircleAvatar(
                  radius: avatarSize / 2,
                  backgroundColor: muted.withValues(alpha: 0.15),
                  child: Icon(
                    Icons.block,
                    size: depth == 0 ? 16 : 13,
                    color: muted,
                  ),
                )
              else
                UserAvatar(
                  name: comment.authorName,
                  photoUrl: comment.authorPhotoUrl,
                  radius: avatarSize / 2,
                  backgroundColor: AppColors.blue.withValues(alpha: 0.15),
                  foregroundColor: AppColors.blue,
                  fontSize: depth == 0 ? 13 : 11,
                ),
              const SizedBox(width: 10),
              Expanded(
                child: _CommentBody(
                  postId: postId,
                  comment: comment,
                  isDark: isDark,
                  ink: ink,
                  muted: muted,
                  timeAgo: timeAgo,
                  onLike: onLike,
                  onReply: onReply,
                  onEdit: onEdit,
                  canReply: canReply,
                ),
              ),
            ],
          ),
          if (replyCount > 0) ...[
            Padding(
              padding: EdgeInsets.only(left: avatarSize + 10, top: 4),
              child: InkWell(
                onTap: () => onToggleReplies(comment.id),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    isExpanded
                        ? 'Masquer les réponses'
                        : replyCount == 1
                            ? 'Voir 1 réponse'
                            : 'Voir $replyCount réponses',
                    style: GoogleFonts.manrope(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.blue,
                    ),
                  ),
                ),
              ),
            ),
            if (isExpanded)
              Padding(
                padding:
                    EdgeInsets.only(left: (avatarSize - _lineWidth) / 2),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border(
                      left: BorderSide(color: lineColor, width: _lineWidth),
                    ),
                  ),
                  child: Padding(
                    padding: EdgeInsets.only(
                      left: depth < _maxIndentDepth ? 18 : 10,
                      top: 10,
                    ),
                    child: Column(
                      children: [
                        for (final reply in replies)
                          _CommentNode(
                            postId: postId,
                            comment: reply,
                            depth: depth + 1,
                            isDark: isDark,
                            ink: ink,
                            muted: muted,
                            timeAgo: timeAgo,
                            expandedIds: expandedIds,
                            onToggleReplies: onToggleReplies,
                            onLike: onLike,
                            onReply: onReply,
                            onEdit: onEdit,
                            canReply: canReply,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _CommentBody extends StatelessWidget {
  const _CommentBody({
    required this.postId,
    required this.comment,
    required this.isDark,
    required this.ink,
    required this.muted,
    required this.timeAgo,
    required this.onLike,
    required this.onReply,
    required this.onEdit,
    required this.canReply,
  });

  final String postId;
  final FeedComment comment;
  final bool isDark;
  final Color ink;
  final Color muted;
  final String Function(DateTime) timeAgo;
  final void Function(String commentId, bool currentlyLiked) onLike;
  final void Function(FeedComment comment) onReply;
  final void Function(FeedComment comment) onEdit;
  final bool canReply;

  @override
  Widget build(BuildContext context) {
    // Commentaire vidé par son auteur : il ne subsiste que pour porter ses
    // réponses (voir FeedService.deleteComment). Ni likes, ni réponse, ni
    // menu — il n'y a plus de contenu sur quoi agir.
    if (comment.deleted) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isDark ? AppColors.blackElevated : AppColors.whiteSoft,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          'Commentaire supprimé',
          style: GoogleFonts.manrope(
            color: muted,
            fontSize: 13,
            fontStyle: FontStyle.italic,
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(12, 8, 4, 12),
          decoration: BoxDecoration(
            color: isDark ? AppColors.blackElevated : AppColors.whiteSoft,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: NameWithBadge(
                        name: comment.authorName,
                        uid: comment.authorUid,
                        badgeSize: 13,
                        style: GoogleFonts.manrope(
                          fontWeight: FontWeight.w800,
                          color: ink,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                  CommentActionsMenu(
                    postId: postId,
                    comment: comment,
                    isDark: isDark,
                    onEdit: () => onEdit(comment),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Text.rich(
                  TextSpan(
                    children: [
                      if (comment.replyToName != null)
                        TextSpan(
                          text: '@${comment.replyToName} ',
                          style: GoogleFonts.manrope(
                            color: AppColors.blue,
                            fontWeight: FontWeight.w700,
                            height: 1.35,
                          ),
                        ),
                      TextSpan(
                        text: comment.text,
                        style: GoogleFonts.manrope(
                          color: muted,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Row(
            children: [
              Text(
                '${timeAgo(comment.createdAt)}'
                '${comment.isEdited ? ' · modifié' : ''}',
                style: GoogleFonts.manrope(
                  fontSize: 11,
                  color: muted,
                ),
              ),
              const SizedBox(width: 14),
              InkWell(
                onTap: () => onLike(comment.id, comment.likedByMe),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 2,
                    vertical: 2,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        comment.likedByMe
                            ? Icons.favorite
                            : Icons.favorite_border,
                        size: 14,
                        color: comment.likedByMe ? AppColors.orange : muted,
                      ),
                      if (comment.likesCount > 0) ...[
                        const SizedBox(width: 4),
                        Text(
                          '${comment.likesCount}',
                          style: GoogleFonts.manrope(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: comment.likedByMe ? AppColors.orange : muted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (canReply) ...[
                const SizedBox(width: 14),
                InkWell(
                  onTap: () => onReply(comment),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 2,
                      vertical: 2,
                    ),
                    child: Text(
                      'Répondre',
                      style: GoogleFonts.manrope(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: muted,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 8),
            Text(
              label,
              style: GoogleFonts.manrope(
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
