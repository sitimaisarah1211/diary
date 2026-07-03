import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'localization.dart';
import 'theme_notifier.dart';

class TrashPage extends StatefulWidget {
  final VoidCallback onToggleTheme;
  final VoidCallback onLanguageChange;

  const TrashPage({
    super.key,
    required this.onToggleTheme,
    required this.onLanguageChange,
  });

  @override
  State<TrashPage> createState() => _TrashPageState();
}

class _TrashPageState extends State<TrashPage> {
  String _formatDate(DateTime date) => DateFormat('dd MMM yyyy, HH:mm').format(date);

  Future<void> _restoreEntry(String id) async {
    final doc = await FirebaseFirestore.instance.collection('deleted_diaries').doc(id).get();
    if (!doc.exists) return;
    final data = doc.data()!;
    data.remove('deletedAt');
    await FirebaseFirestore.instance.collection('diaries').doc(id).set(data);
    await FirebaseFirestore.instance.collection('deleted_diaries').doc(id).delete();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.translate('entry_restored')),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  Future<void> _permanentlyDelete(String id) async {
    await FirebaseFirestore.instance.collection('deleted_diaries').doc(id).delete();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.translate('entry_deleted_perm')),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _confirmPermanentDelete(String id) {
    showDialog(
      context: context,
      builder: (ctx) => ValueListenableBuilder<bool>(
        valueListenable: darkModeNotifier,
        builder: (ctx, isDark, _) {
          return AlertDialog(
            backgroundColor: isDark ? Colors.grey[850] : Colors.white,
            title: Text(
              AppLocalizations.translate('delete_title'),
              style: TextStyle(color: isDark ? Colors.white : Colors.black),
            ),
            content: Text(
              AppLocalizations.translate('delete_confirm_perm'),
              style: TextStyle(color: isDark ? Colors.white70 : Colors.black87),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(
                  AppLocalizations.translate('cancel'),
                  style: TextStyle(color: isDark ? Colors.white : Colors.black),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                onPressed: () {
                  Navigator.pop(ctx);
                  _permanentlyDelete(id);
                },
                child: Text(
                  AppLocalizations.translate('delete_permanent'),
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: darkModeNotifier,
      builder: (context, isDark, _) {
        final user = FirebaseAuth.instance.currentUser;
        if (user == null) {
          return Scaffold(
            backgroundColor: isDark ? Colors.black : Colors.white,
            appBar: AppBar(
              title: Text(AppLocalizations.translate('trash')),
              backgroundColor: const Color(0xFF009688),
              foregroundColor: Colors.white,
            ),
            body: Center(
              child: Text(
                AppLocalizations.translate('login_again'),
                style: TextStyle(color: isDark ? Colors.white : Colors.black),
              ),
            ),
          );
        }

        return Scaffold(
          backgroundColor: isDark ? Colors.black : Colors.white,
          appBar: AppBar(
            title: Text(AppLocalizations.translate('trash')),
            backgroundColor: const Color(0xFF009688),
            foregroundColor: Colors.white,
            actions: [
              IconButton(
                icon: Icon(isDark ? Icons.light_mode : Icons.dark_mode),
                onPressed: widget.onToggleTheme,
                color: Colors.white,
              ),
            ],
          ),
          body: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('deleted_diaries')
                .where('userId', isEqualTo: user.uid)
                .orderBy('deletedAt', descending: true)
                .snapshots(),
            builder: (ctx, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.error_outline, size: 60, color: Colors.red.shade300),
                      const SizedBox(height: 16),
                      Text(
                        '${AppLocalizations.translate('error')}: ${snapshot.error}',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: isDark ? Colors.white70 : Colors.red),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: () => setState(() {}),
                        child: Text(AppLocalizations.translate('retry')),
                      ),
                    ],
                  ),
                );
              }
              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.delete_outline, size: 60, color: isDark ? Colors.grey.shade600 : Colors.grey),
                      const SizedBox(height: 16),
                      Text(
                        AppLocalizations.currentLanguage == 'ms' ? 'Tiada entri dalam tong sampah' : 'No entries in trash',
                        style: TextStyle(fontSize: 16, color: isDark ? Colors.grey.shade400 : Colors.grey),
                      ),
                    ],
                  ),
                );
              }

              final docs = snapshot.data!.docs;
              return ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: docs.length,
                itemBuilder: (ctx, i) {
                  final data = docs[i].data() as Map<String, dynamic>;
                  final id = docs[i].id;
                  final feeling = data['feeling']?.toString() ?? 'Unknown';
                  final description = data['description']?.toString() ?? '';
                  final deletedAt = data['deletedAt'] as Timestamp?;
                  final date = deletedAt != null ? deletedAt.toDate() : DateTime.now();

                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    color: isDark ? Colors.grey[850] : Colors.white,
                    child: ListTile(
                      leading: Text(
                        _getEmojiForFeeling(feeling),
                        style: const TextStyle(fontSize: 30),
                      ),
                      title: Text(
                        feeling,
                        style: TextStyle(color: isDark ? Colors.white : Colors.black),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: isDark ? Colors.white70 : Colors.black87),
                          ),
                          Text(
                            'Dipadam: ${_formatDate(date)}',
                            style: TextStyle(fontSize: 10, color: Colors.grey.shade500),
                          ),
                        ],
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: Icon(Icons.restore, color: Colors.green),
                            onPressed: () => _restoreEntry(id),
                            tooltip: 'Pulihkan',
                          ),
                          IconButton(
                            icon: Icon(Icons.delete_forever, color: Colors.red),
                            onPressed: () => _confirmPermanentDelete(id),
                            tooltip: 'Padam kekal',
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        );
      },
    );
  }

  String _getEmojiForFeeling(String feeling) {
    switch (feeling) {
      case 'Happy': return '😊';
      case 'Sad': return '😭';
      case 'Angry': return '🤬';
      case 'Excited': return '🤩';
      case 'Amazed': return '😲';
      default: return '😐';
    }
  }
}