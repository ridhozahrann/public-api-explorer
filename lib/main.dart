import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Public API Explorer',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      home: const PublicApiExplorerPage(),
    );
  }
}

class PokemonItem {
  final int id;
  final String name;
  final String imageUrl;

  PokemonItem({required this.id, required this.name, required this.imageUrl});

  factory PokemonItem.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as int;
    final name = (json['name'] as String).toLowerCase();

    // sprites.other.official-artwork.front_default (biasanya paling cakep)
    final imageUrl =
        json['sprites']?['other']?['official-artwork']?['front_default'] ??
            json['sprites']?['front_default'] ??
            '';

    return PokemonItem(id: id, name: name, imageUrl: imageUrl);
  }
}

class PublicApiExplorerPage extends StatefulWidget {
  const PublicApiExplorerPage({super.key});

  @override
  State<PublicApiExplorerPage> createState() => _PublicApiExplorerPageState();
}

class _PublicApiExplorerPageState extends State<PublicApiExplorerPage> {
  // GET state
  bool _isLoading = false;
  String? _error;
  List<PokemonItem> _pokemons = [];

  // POST state (form)
  final _nameCtrl = TextEditingController();
  final _jobCtrl = TextEditingController();
  bool _isPosting = false;

  @override
  void initState() {
    super.initState();
    _fetchPokemons();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _jobCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetchPokemons() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      // Ambil 12 pokemon pertama (bisa kamu ubah)
      final ids = List.generate(12, (i) => i + 1);

      // Fetch detail per pokemon (paralel)
      final futures = ids.map((id) async {
        final url = Uri.parse('https://pokeapi.co/api/v2/pokemon/$id');
        final res = await http.get(url);
        if (res.statusCode != 200) {
          throw Exception('GET gagal untuk pokemon id=$id');
        }
        final jsonMap = jsonDecode(res.body) as Map<String, dynamic>;
        return PokemonItem.fromJson(jsonMap);
      }).toList();

      final items = await Future.wait(futures);

      setState(() {
        _pokemons = items..sort((a, b) => a.id.compareTo(b.id));
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
      });
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _postDummyUser() async {
    final name = _nameCtrl.text.trim();
    final job = _jobCtrl.text.trim();

    if (name.isEmpty || job.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nama & Job wajib diisi.')),
      );
      return;
    }

    setState(() => _isPosting = true);

    try {
      final url = Uri.parse('https://reqres.in/api/users');
      final res = await http.post(
        url,
        headers: {'Content-Type': 'application/json; charset=utf-8'},
        body: jsonEncode({'name': name, 'job': job}),
      );

      if (res.statusCode == 201 || res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        // contoh respon: {name, job, id, createdAt}
        final id = data['id']?.toString() ?? '-';

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Data Berhasil Dikirim! (id: $id)')),
        );

        _nameCtrl.clear();
        _jobCtrl.clear();
      } else {
        throw Exception('POST gagal (status ${res.statusCode})');
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal kirim data: $e')),
      );
    } finally {
      if (mounted) setState(() => _isPosting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Public API Explorer'),
        actions: [
          IconButton(
            tooltip: 'Refresh GET',
            onPressed: _isLoading ? null : _fetchPokemons,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _fetchPokemons,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cs.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'GET: PokeAPI (No Auth)',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  SizedBox(height: 6),
                  Text('Menampilkan: ID, Nama, dan Gambar Pokémon'),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // GET Section
            if (_isLoading) ...[
              const SizedBox(height: 32),
              const Center(child: CircularProgressIndicator()),
              const SizedBox(height: 12),
              const Center(child: Text('Mengambil data...')),
              const SizedBox(height: 32),
            ] else if (_error != null) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: cs.errorContainer,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Terjadi error saat GET',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Text(_error!),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _fetchPokemons,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Coba lagi'),
                    ),
                  ],
                ),
              ),
            ] else ...[
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _pokemons.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisExtent: 220,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                ),
                itemBuilder: (context, i) {
                  final p = _pokemons[i];
                  return Card(
                    elevation: 0,
                    color: cs.surfaceContainerHighest,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Center(
                              child: p.imageUrl.isEmpty
                                  ? const Icon(Icons.image_not_supported)
                                  : Image.network(
                                      p.imageUrl,
                                      fit: BoxFit.contain,
                                      errorBuilder: (_, _, _) =>
                                          const Icon(Icons.broken_image),
                                    ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '#${p.id}',
                            style: TextStyle(
                              color: cs.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            _capitalize(p.name),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Sumber: pokeapi.co',
                            style: TextStyle(
                              fontSize: 12,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],

            const SizedBox(height: 20),
            const Divider(),
            const SizedBox(height: 12),

            // POST Section Header
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cs.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'POST: ReqRes (Simulasi Kirim Data)',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  SizedBox(height: 6),
                  Text('Isi form singkat, lalu kirim dummy data ke server.'),
                ],
              ),
            ),

            const SizedBox(height: 12),

            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Nama',
                border: OutlineInputBorder(),
              ),
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _jobCtrl,
              decoration: const InputDecoration(
                labelText: 'Job',
                border: OutlineInputBorder(),
              ),
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _isPosting ? null : _postDummyUser(),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _isPosting ? null : _postDummyUser,
              icon: _isPosting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send),
              label: Text(_isPosting ? 'Mengirim...' : 'Kirim Data (POST)'),
            ),

            const SizedBox(height: 24),
            Text(
              'Checklist:',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: cs.onSurface,
              ),
            ),
            const SizedBox(height: 6),
            const Text('✅ GET data dari Public API (PokeAPI)'),
            const Text('✅ Tampil minimal 2 info + gambar'),
            const Text('✅ Loading Indicator saat GET'),
            const Text('✅ POST dummy data ke ReqRes + SnackBar sukses'),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  String _capitalize(String s) {
    if (s.isEmpty) return s;
    return s[0].toUpperCase() + s.substring(1);
  }
}