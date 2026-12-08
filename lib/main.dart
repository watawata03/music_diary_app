import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

void main() {
  runApp(const MusicDiaryApp());
}

class MusicDiaryApp extends StatelessWidget {
  const MusicDiaryApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Music Diary',
      theme: ThemeData.dark().copyWith(
        primaryColor: Colors.green,
        colorScheme: const ColorScheme.dark(
          primary: Colors.green,
          secondary: Colors.greenAccent,
        ),
      ),
      home: const MainTabScreen(),
    );
  }
}

class MainTabScreen extends StatefulWidget {
  const MainTabScreen({super.key});

  @override
  State<MainTabScreen> createState() => _MainTabScreenState();
}

class _MainTabScreenState extends State<MainTabScreen> {
  int _currentIndex = 0;

  final List<Widget> _pages = const [
    MusicLogScreen(),
    StatsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _pages[_currentIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        selectedItemColor: Colors.greenAccent,
        onTap: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.library_music),
            label: 'ログ一覧',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.bar_chart),
            label: '統計・時間',
          ),
        ],
      ),
    );
  }
}

// ==========================================
// 1. ログ一覧画面
// ==========================================
class MusicLogScreen extends StatefulWidget {
  const MusicLogScreen({super.key});

  @override
  State<MusicLogScreen> createState() => _MusicLogScreenState();
}

class _MusicLogScreenState extends State<MusicLogScreen> {
  final String baseUrl = 'http://10.192.146.181:8000';

  List<dynamic> logs = [];
  bool isLoading = true;
  String errorMessage = '';
  bool showFavoritesOnly = false;

  @override
  void initState() {
    super.initState();
    fetchMusicLogs();
  }

  Future<void> fetchMusicLogs() async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/api/logs/'));
      if (response.statusCode == 200) {
        final data = json.decode(utf8.decode(response.bodyBytes));
        setState(() {
          logs = data['logs'];
          isLoading = false;
          errorMessage = '';
        });
      } else {
        setState(() {
          errorMessage = 'サーバーエラー: ${response.statusCode}';
          isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        errorMessage = '通信エラー: $e';
        isLoading = false;
      });
    }
  }

  Future<void> updateLog(int logId, {String? memo, bool? isFavorite}) async {
    final Map<String, dynamic> body = {};
    if (memo != null) body['memo'] = memo;
    if (isFavorite != null) body['is_favorite'] = isFavorite;

    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/logs/$logId/update/'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(body),
      );
      if (response.statusCode == 200) {
        setState(() {
          final index = logs.indexWhere((item) => item['id'] == logId);
          if (index != -1) {
            if (memo != null) logs[index]['memo'] = memo;
            if (isFavorite != null) logs[index]['is_favorite'] = isFavorite;
          }
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('更新に失敗しました: $e')),
      );
    }
  }

  void showMemoDialog(Map<String, dynamic> log) {
    final controller = TextEditingController(text: log['memo'] ?? '');
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(log['track_name'] ?? 'メモを編集'),
          content: TextField(
            controller: controller,
            maxLines: 4,
            decoration: const InputDecoration(
              hintText: 'この曲を聴いたときの気分や思い出を記録...',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('キャンセル'),
            ),
            ElevatedButton(
              onPressed: () {
                updateLog(log['id'], memo: controller.text);
                Navigator.pop(context);
              },
              child: const Text('保存'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final displayedLogs = showFavoritesOnly
        ? logs.where((log) => log['is_favorite'] == true).toList()
        : logs;

    return Scaffold(
      appBar: AppBar(
        title: Text(showFavoritesOnly ? 'お気に入り音楽ログ' : 'Spotify 音楽ライフログ'),
        actions: [
          IconButton(
            icon: Icon(
              showFavoritesOnly ? Icons.favorite : Icons.favorite_border,
              color: showFavoritesOnly ? Colors.red : null,
            ),
            onPressed: () {
              setState(() {
                showFavoritesOnly = !showFavoritesOnly;
              });
            },
            tooltip: 'お気に入りのみ表示',
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              setState(() {
                isLoading = true;
              });
              fetchMusicLogs();
            },
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : errorMessage.isNotEmpty
              ? Center(child: Text(errorMessage, style: const TextStyle(color: Colors.red)))
              : displayedLogs.isEmpty
                  ? Center(
                      child: Text(
                        showFavoritesOnly ? 'お気に入りの曲がまだありません' : '音楽ログがまだありません',
                      ),
                    )
                  : ListView.builder(
                      itemCount: displayedLogs.length,
                      itemBuilder: (context, index) {
                        final log = displayedLogs[index];
                        final bool isFav = log['is_favorite'] == true;
                        return Card(
                          margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          child: ListTile(
                            onTap: () => showMemoDialog(log),
                            leading: log['album_image_url'] != null
                                ? ClipRRect(
                                    borderRadius: BorderRadius.circular(6),
                                    child: Image.network(
                                      log['album_image_url'],
                                      width: 50,
                                      height: 50,
                                      fit: BoxFit.cover,
                                    ),
                                  )
                                : const Icon(Icons.music_note, size: 50),
                            title: Text(
                              log['track_name'] ?? '不明な曲',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(log['artist_name'] ?? '不明なアーティスト'),
                                Text(
                                  log['played_at'] ?? '',
                                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                                ),
                                if (log['memo'] != null && log['memo'].toString().isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(
                                      'メモ: ${log['memo']}',
                                      style: const TextStyle(color: Colors.amber),
                                    ),
                                  ),
                              ],
                            ),
                            trailing: IconButton(
                              icon: Icon(
                                isFav ? Icons.favorite : Icons.favorite_border,
                                color: isFav ? Colors.red : Colors.grey,
                              ),
                              onPressed: () {
                                updateLog(log['id'], isFavorite: !isFav);
                              },
                            ),
                          ),
                        );
                      },
                    ),
    );
  }
}

// ==========================================
// 2. 統計・時間帯グラフ画面
// ==========================================
class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  final String baseUrl = 'http://10.192.146.181:8000';
  Map<String, dynamic>? stats;
  bool isLoading = true;
  String errorMessage = '';

  @override
  void initState() {
    super.initState();
    fetchStats();
  }

  Future<void> fetchStats() async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/api/stats/'));
      if (response.statusCode == 200) {
        setState(() {
          stats = json.decode(utf8.decode(response.bodyBytes));
          isLoading = false;
          errorMessage = '';
        });
      } else {
        setState(() {
          errorMessage = 'サーバーエラー: ${response.statusCode}';
          isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        errorMessage = '通信エラー: $e';
        isLoading = false;
      });
    }
  }

  Widget _buildSummaryCard(String label, int count, IconData icon, Color color) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
          child: Column(
            children: [
              Icon(icon, color: color, size: 28),
              const SizedBox(height: 8),
              Text(
                '$count',
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('統計・リスニング分析'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              setState(() {
                isLoading = true;
              });
              fetchStats();
            },
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : errorMessage.isNotEmpty
              ? Center(child: Text(errorMessage, style: const TextStyle(color: Colors.red)))
              : RefreshIndicator(
                  onRefresh: fetchStats,
                  child: ListView(
                    padding: const EdgeInsets.all(12),
                    children: [
                      // 1. サマリーカード（総再生数・メモ数・お気に入り数）
                      Row(
                        children: [
                          _buildSummaryCard(
                            '総再生ログ',
                            stats?['total_count'] ?? 0,
                            Icons.headphones,
                            Colors.greenAccent,
                          ),
                          _buildSummaryCard(
                            'メモ数',
                            stats?['memo_count'] ?? 0,
                            Icons.edit_note,
                            Colors.amber,
                          ),
                          _buildSummaryCard(
                            'お気に入り',
                            stats?['favorite_count'] ?? 0,
                            Icons.favorite,
                            Colors.redAccent,
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // 2. トップアーティストランキング
                      const Text(
                        'よく聴くアーティスト TOP5',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            children: (stats?['top_artists'] as List<dynamic>? ?? []).map((artist) {
                              final double ratio = (artist['percent'] as num).toDouble();
                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 6),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            artist['artist_name'] ?? '',
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(fontWeight: FontWeight.w500),
                                          ),
                                        ),
                                        Text(
                                          '${artist['count']}回',
                                          style: const TextStyle(color: Colors.grey, fontSize: 12),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(4),
                                      child: LinearProgressIndicator(
                                        value: ratio,
                                        minHeight: 8,
                                        backgroundColor: Colors.grey[800],
                                        valueColor: const AlwaysStoppedAnimation<Color>(Colors.greenAccent),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),

                      // 3. 24時間再生グラフ
                      const Text(
                        '時間帯別リスニング傾向 (0時〜23時)',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 20, 12, 12),
                          child: SizedBox(
                            height: 160,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: (stats?['hourly_chart'] as List<dynamic>? ?? []).map((item) {
                                final double ratio = (item['ratio'] as num).toDouble();
                                final int hourInt = int.tryParse(item['hour'].toString()) ?? 0;
                                return Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 1.5),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        Expanded(
                                          child: Align(
                                            alignment: Alignment.bottomCenter,
                                            child: FractionallySizedBox(
                                              heightFactor: ratio.clamp(0.03, 1.0),
                                              child: Container(
                                                decoration: BoxDecoration(
                                                  color: (item['count'] as int) > 0
                                                      ? Colors.greenAccent
                                                      : Colors.grey[800],
                                                  borderRadius: const BorderRadius.vertical(
                                                    top: Radius.circular(3),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          hourInt % 3 == 0 ? '${item['hour']}' : '',
                                          style: const TextStyle(fontSize: 10, color: Colors.grey),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }
}