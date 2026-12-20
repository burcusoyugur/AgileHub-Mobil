import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/comment.dart';
import '../providers/auth_provider.dart';
import '../services/comment_service.dart';
import '../utils/formatters.dart';
import '../utils/validators.dart';
import 'state_views.dart';

/// Görev detayında yorumların listelendiği, yazıldığı ve silindiği bölüm.
///
/// Kendi kaydırması yoktur; detay ekranının kaydırılan listesine gömülür:
/// `CommentSection(taskId: task.id)`. Yorumları [CommentService]'ten alır,
/// giriş yapan kullanıcıyı [AuthProvider]'dan okur.
class CommentSection extends StatefulWidget {
  final int taskId;

  const CommentSection({super.key, required this.taskId});

  @override
  State<CommentSection> createState() => _CommentSectionState();
}

class _CommentSectionState extends State<CommentSection> {
  final _formKey = GlobalKey<FormState>();
  final _controller = TextEditingController();

  List<Comment>? _comments;
  Object? _loadError;
  bool _sending = false;

  /// Silinmekte olan yorumlar; aynı yoruma iki kez basılmasın diye.
  final Set<int> _deleting = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(CommentSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.taskId != widget.taskId) _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _comments = null;
      _loadError = null;
    });
    try {
      final comments = await context.read<CommentService>().getComments(
        widget.taskId,
      );
      if (!mounted) return;
      setState(() => _comments = comments);
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadError = e);
    }
  }

  Future<void> _send() async {
    if (_sending || !_formKey.currentState!.validate()) return;

    final messenger = ScaffoldMessenger.of(context);
    setState(() => _sending = true);
    try {
      final comment = await context.read<CommentService>().addComment(
        widget.taskId,
        _controller.text.trim(),
      );
      if (!mounted) return;
      setState(() => _comments = [...?_comments, comment]);
      _controller.clear();
    } catch (e) {
      showErrorSnackBarOn(messenger, e);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _delete(Comment comment) async {
    if (_deleting.contains(comment.id)) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Yorumu sil'),
        content: const Text('Bu yorum silinsin mi? Bu işlem geri alınamaz.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Vazgeç'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    setState(() => _deleting.add(comment.id));
    try {
      await context.read<CommentService>().deleteComment(comment.id);
      if (!mounted) return;
      setState(
        () => _comments = _comments?.where((c) => c.id != comment.id).toList(),
      );
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Yorum silindi')));
    } catch (e) {
      showErrorSnackBarOn(messenger, e);
    } finally {
      if (mounted) setState(() => _deleting.remove(comment.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final comments = _comments;
    final currentUserId = context.select<AuthProvider, String?>(
      (auth) => auth.currentUser?.id,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          comments == null ? 'Yorumlar' : 'Yorumlar (${comments.length})',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        if (_loadError != null)
          ErrorView.fromError(
            _loadError!,
            fallback: 'Yorumlar yüklenemedi',
            onRetry: _load,
          )
        else if (comments == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: LoadingView(),
          )
        else ...[
          if (comments.isEmpty)
            const EmptyView(
              icon: Icons.chat_bubble_outline,
              message: 'Henüz yorum yok. İlk yorumu sen yaz.',
            )
          else
            for (final comment in comments)
              _CommentTile(
                comment: comment,
                isOwn: comment.userId == currentUserId,
                deleting: _deleting.contains(comment.id),
                onDelete: () => _delete(comment),
              ),
          const SizedBox(height: 8),
          _buildInput(context),
        ],
      ],
    );
  }

  Widget _buildInput(BuildContext context) {
    return Form(
      key: _formKey,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: TextFormField(
              controller: _controller,
              enabled: !_sending,
              minLines: 1,
              maxLines: 5,
              keyboardType: TextInputType.multiline,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(hintText: 'Yorum yaz...'),
              validator: Validators.comment,
            ),
          ),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: IconButton.filled(
              tooltip: 'Gönder',
              onPressed: _sending ? null : _send,
              icon: _sending
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send),
            ),
          ),
        ],
      ),
    );
  }
}

class _CommentTile extends StatelessWidget {
  final Comment comment;
  final bool isOwn;
  final bool deleting;
  final VoidCallback onDelete;

  const _CommentTile({
    required this.comment,
    required this.isOwn,
    required this.deleting,
    required this.onDelete,
  });

  String get _initial {
    final name = comment.userName.trim();
    return name.isEmpty ? '?' : name.characters.first.toUpperCase();
  }

  /// Yazı ölçeği bunun üstündeyse tarih adın altına iner (görev detayındaki
  /// bilgi satırlarıyla aynı eşik).
  static const _stackAbove = 1.2;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    // Büyük yazıda ad, tarih ve "Sil" tek satıra sığmayıp taşıyordu.
    final stacked =
        MediaQuery.textScalerOf(context).scale(14) / 14 > _stackAbove;
    final date = Text(
      formatDate(comment.createdAt),
      style: theme.textTheme.bodySmall?.copyWith(
        color: colors.onSurfaceVariant,
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: colors.primaryContainer,
            foregroundColor: colors.onPrimaryContainer,
            child: Text(_initial),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      // Tarih alttayken ad, "Sil"e kadar bütün yeri alır.
                      fit: stacked ? FlexFit.tight : FlexFit.loose,
                      child: Text(
                        comment.userName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (!stacked) ...[const SizedBox(width: 8), date],
                    if (isOwn) ...[
                      if (!stacked) const Spacer(),
                      TextButton(
                        onPressed: deleting ? null : onDelete,
                        // Görünen düğme küçük kalır; dokunma alanı (padded)
                        // Android'in önerdiği 48 dp olur. compact yoğunluk
                        // bu alanı 40 dp'ye düşürüyordu.
                        style: TextButton.styleFrom(
                          foregroundColor: colors.error,
                          minimumSize: const Size(48, 32),
                        ),
                        child: const Text('Sil'),
                      ),
                    ],
                  ],
                ),
                if (stacked) date,
                const SizedBox(height: 2),
                // Text satır sonlarını olduğu gibi gösterir.
                Text(comment.content, style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
