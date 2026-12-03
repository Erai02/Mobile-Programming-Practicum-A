import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;
  runApp(const MyApp());
}

class Post {
  const Post({
    required this.id,
    required this.userId,
    required this.title,
    required this.body,
    required this.createdAt,
  });
  final int id;
  final int userId;
  final String title;
  final String body;
  final DateTime createdAt;

  factory Post.fromJson(Map<String, dynamic> json, {DateTime? createdAt}) =>
      Post(
        id: (json['id'] as num?)?.toInt() ?? 0,
        userId: (json['userId'] as num?)?.toInt() ?? 1,
        title: json['title'] as String? ?? '',
        body: json['body'] as String? ?? '',
        createdAt: createdAt ?? DateTime.now(),
      );

  Post copyWith({int? id, int? userId, String? title, String? body}) => Post(
    id: id ?? this.id,
    userId: userId ?? this.userId,
    title: title ?? this.title,
    body: body ?? this.body,
    createdAt: createdAt,
  );
}

class PostApi {
  PostApi({http.Client? client}) : _client = client ?? http.Client();
  static final Uri _postsUri = Uri.parse(
    'https://jsonplaceholder.typicode.com/posts',
  );
  final http.Client _client;

  Future<Post> createPost(String title, String body) async {
    final response = await _client
        .post(
          _postsUri,
          headers: {'Content-Type': 'application/json; charset=UTF-8'},
          body: jsonEncode({'title': title, 'body': body, 'userId': 1}),
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 201) {
      throw HttpException(response.statusCode, 'membuat');
    }
    return Post.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
      createdAt: DateTime.now(),
    );
  }

  Future<Post> updatePost(
    int id,
    String title,
    String body, {
    DateTime? createdAt,
  }) async {
    final response = await _client
        .put(
          Uri.parse('${_postsUri.toString()}/1'),
          headers: {'Content-Type': 'application/json; charset=UTF-8'},
          body: jsonEncode({
            'id': 1,
            'title': title,
            'body': body,
            'userId': 1,
          }),
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) {
      throw HttpException(response.statusCode, 'memperbarui');
    }
    return Post.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
      createdAt: createdAt,
    );
  }

  Future<void> deletePost(int id) async {
    final response = await _client
        .delete(Uri.parse('${_postsUri.toString()}/$id'))
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) {
      throw HttpException(response.statusCode, 'menghapus');
    }
  }

  void dispose() => _client.close();
}

class HttpException implements Exception {
  const HttpException(this.statusCode, this.operation);
  final int statusCode;
  final String operation;
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, this.client});
  final http.Client? client;

  @override
  Widget build(BuildContext context) {
    GoogleFonts.config.allowRuntimeFetching = false;
    final openSans = GoogleFonts.openSans();
    return MaterialApp(
      title: 'Demo CRUD client-server',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo.shade900),
        scaffoldBackgroundColor: Colors.blueGrey.shade50,
        textTheme: ThemeData.light().textTheme.apply(
          fontFamily: 'Open Sans',
          fontFamilyFallback: openSans.fontFamilyFallback,
        ),
        useMaterial3: true,
      ),
      home: HomePage(client: client),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key, this.createdPost, this.client});
  final Post? createdPost;
  final http.Client? client;
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final PostApi _api;
  Post? createdPost;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _api = PostApi(client: widget.client);
    createdPost = widget.createdPost;
  }

  @override
  void dispose() {
    _api.dispose();
    super.dispose();
  }

  void _showMessage(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: error ? Colors.red.shade700 : Colors.green.shade700,
        ),
      );
  }

  Future<void> _openPostDialog({Post? post}) async {
    if (_busy) return;
    final titleController = TextEditingController(text: post?.title ?? '');
    final bodyController = TextEditingController(text: post?.body ?? '');
    final route = DialogRoute<_PostFormResult>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(post == null ? 'Tambah Post' : 'Update Post'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                key: const Key('titleField'),
                controller: titleController,
                decoration: const InputDecoration(labelText: 'Nama'),
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('bodyField'),
                controller: bodyController,
                decoration: const InputDecoration(labelText: 'Pekerjaan'),
                maxLines: 3,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              final form = _PostFormResult(
                titleController.text.trim(),
                bodyController.text.trim(),
              );
              if (form.title.isEmpty || form.body.isEmpty) {
                _showMessage('Nama dan pekerjaan wajib diisi', error: true);
                return;
              }
              Navigator.pop(dialogContext, form);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    final result = await Navigator.of(context).push(route);
    // A pop future resolves before the reverse transition; completed does not.
    await route.completed;
    titleController.dispose();
    bodyController.dispose();
    if (result == null || !mounted) return;
    if (result.title.isEmpty || result.body.isEmpty) {
      _showMessage('Nama dan pekerjaan wajib diisi', error: true);
      return;
    }
    await _savePost(result, existing: post);
  }

  Future<void> _savePost(_PostFormResult form, {Post? existing}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final saved = existing == null
          ? await _api.createPost(form.title, form.body)
          : await _api.updatePost(
              existing.id,
              form.title,
              form.body,
              createdAt: existing.createdAt,
            );
      if (!mounted) return;
      setState(() => createdPost = saved);
      _showMessage(
        existing == null ? 'Post berhasil dibuat' : 'Post berhasil diperbarui',
      );
    } on HttpException catch (error) {
      _showMessage(
        'Gagal ${error.operation} post (HTTP ${error.statusCode})',
        error: true,
      );
    } on TimeoutException {
      _showMessage('Koneksi timeout, silakan coba lagi', error: true);
    } catch (_) {
      _showMessage('Terjadi kesalahan jaringan', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmDelete() async {
    final post = createdPost;
    if (post == null || _busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Konfirmasi Hapus'),
        content: const Text('Apakah Anda yakin ingin menghapus post ini?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await _api.deletePost(post.id);
      if (!mounted) return;
      setState(() => createdPost = null);
      _showMessage('Post berhasil dihapus');
    } on HttpException catch (error) {
      _showMessage(
        'Gagal menghapus post (HTTP ${error.statusCode})',
        error: true,
      );
    } on TimeoutException {
      _showMessage('Koneksi timeout, silakan coba lagi', error: true);
    } catch (_) {
      _showMessage('Terjadi kesalahan jaringan', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _dateText(DateTime date) =>
      '${DateFormat('dd/MM/yyyy HH:mm').format(date.toUtc().add(const Duration(hours: 7)))} WIB';

  @override
  Widget build(BuildContext context) {
    final post = createdPost;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.indigo.shade900,
        foregroundColor: Colors.white,
        title: Text(
          'Demo CRUD client-server',
          style: GoogleFonts.montserrat(fontWeight: FontWeight.w700),
        ),
      ),
      body: Column(
        children: [
          if (_busy) const LinearProgressIndicator(),
          Expanded(
            child: post == null
                ? Center(
                    child: Text(
                      'Demo CRUD client-server di Flutter',
                      style: GoogleFonts.montserrat(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Card(
                        elevation: 2,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'ID: ${post.id}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text('User ID: ${post.userId}'),
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      post.title,
                                      style: GoogleFonts.montserrat(
                                        fontSize: 26,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  PopupMenuButton<String>(
                                    onSelected: (value) {
                                      if (value == 'update') {
                                        _openPostDialog(post: post);
                                      }
                                      if (value == 'delete') {
                                        _confirmDelete();
                                      }
                                    },
                                    itemBuilder: (context) => const [
                                      PopupMenuItem(
                                        value: 'update',
                                        child: Text('Update'),
                                      ),
                                      PopupMenuItem(
                                        value: 'delete',
                                        child: Text('Delete'),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                post.body,
                                style: GoogleFonts.openSans(fontSize: 18),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                _dateText(post.createdAt),
                                style: TextStyle(
                                  color: Colors.blueGrey.shade700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: Colors.indigo.shade900,
        foregroundColor: Colors.white,
        tooltip: 'Tambah Post',
        onPressed: _busy ? null : () => _openPostDialog(),
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _PostFormResult {
  const _PostFormResult(this.title, this.body);
  final String title;
  final String body;
}
