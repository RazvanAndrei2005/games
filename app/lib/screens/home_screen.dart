import 'dart:async';
import 'package:flutter/material.dart';
import '../models/game_models.dart';
import '../services/game_api.dart';
import '../theme/app_theme.dart';
import 'game_screen.dart';
import 'lobby_screen.dart';

class HomeScreen extends StatefulWidget {
  final GameApi api;
  const HomeScreen({super.key, required this.api});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _nameCtrl = TextEditingController(text: 'Player');
  final _codeCtrl = TextEditingController();

  String _mode = 'gomoku';
  int _boardSize = 15;
  int _maxPlayers = 2;

  bool _serverOnline = false;
  bool _loadingRooms = false;
  bool _submitting = false;
  String? _error;
  List<RoomSummary> _rooms = [];
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _checkAndRefresh();
    _refreshTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (mounted) _checkAndRefresh(silent: true);
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _checkAndRefresh({bool silent = false}) async {
    if (!silent && mounted) setState(() => _loadingRooms = true);
    final ok = await widget.api.checkHealth();
    List<RoomSummary> rooms = [];
    if (ok) {
      try {
        rooms = await widget.api.listRooms();
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _serverOnline = ok;
      _rooms = rooms;
      _loadingRooms = false;
    });
  }

  String _playerName() {
    final n = _nameCtrl.text.trim();
    return n.isEmpty ? 'Player' : n;
  }

  Future<void> _createRoom() async {
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final result = await widget.api.createRoom(
        playerName: _playerName(),
        mode: _mode,
        boardSize: _boardSize,
        maxPlayers: _mode == 'tictactoe' ? 2 : _maxPlayers,
      );
      if (!mounted) return;
      await _openSession(result);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _joinRoom(String code) async {
    final clean = code.trim().toUpperCase();
    if (clean.isEmpty) {
      setState(() => _error = 'Please enter a room code.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final result = await widget.api.joinRoom(
        code: clean,
        playerName: _playerName(),
      );
      if (!mounted) return;
      await _openSession(result);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _openSession(JoinSessionResult session) async {
    final Widget destination = session.room.status == 'PLAYING'
        ? GameScreen(
            api: widget.api,
            playerId: session.playerId,
            initialRoom: session.room,
          )
        : LobbyScreen(
            api: widget.api,
            playerId: session.playerId,
            initialRoom: session.room,
          );
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => destination),
    );
    if (mounted) _checkAndRefresh();
  }

  void _showServerDialog() {
    final ctrl = TextEditingController(text: widget.api.baseUrl);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppTheme.border),
        ),
        title: const Text('Server Address'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Connect to your local Java server or a LAN Wi-Fi host (e.g. http://192.168.1.10:8090).',
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: ctrl,
              decoration: const InputDecoration(
                labelText: 'Server URL',
                hintText: 'http://localhost:8090',
                prefixIcon: Icon(Icons.dns_rounded),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final url = ctrl.text.trim();
              if (url.isNotEmpty) {
                widget.api.baseUrl = url;
              }
              Navigator.pop(ctx);
              _checkAndRefresh();
            },
            child: const Text('Save & Connect'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 820;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(-0.7, -0.8),
            radius: 1.4,
            colors: [
              Color(0xFF1A2547),
              AppTheme.bg,
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1080),
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHeader(),
                    const SizedBox(height: 22),
                    _buildNameBar(),
                    if (_error != null) ...[
                      const SizedBox(height: 14),
                      _buildErrorBanner(_error!),
                    ],
                    const SizedBox(height: 22),
                    if (isWide)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: _buildCreateCard()),
                          const SizedBox(width: 20),
                          Expanded(child: _buildJoinCard()),
                        ],
                      )
                    else ...[
                      _buildCreateCard(),
                      const SizedBox(height: 18),
                      _buildJoinCard(),
                    ],
                    const SizedBox(height: 20),
                    _buildFooterLegend(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: const LinearGradient(
              colors: [Color(0xFF6366F1), Color(0xFF38BDF8)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF6366F1).withValues(alpha: 0.35),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: const Icon(Icons.grid_4x4_rounded, color: Colors.white, size: 28),
        ),
        const SizedBox(width: 14),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'GridClash',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                  color: AppTheme.textPrimary,
                ),
              ),
              Text(
                'Multiplayer Five in a Row & Tic-Tac-Toe  •  2–4 Players',
                style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
              ),
            ],
          ),
        ),
        InkWell(
          onTap: _showServerDialog,
          borderRadius: BorderRadius.circular(999),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: _serverOnline
                    ? AppTheme.success.withValues(alpha: 0.45)
                    : AppTheme.danger.withValues(alpha: 0.45),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _serverOnline ? AppTheme.success : AppTheme.danger,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _serverOnline ? 'Java Server Online' : 'Server Offline',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(Icons.settings_rounded, size: 15, color: AppTheme.textSecondary),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildNameBar() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.border),
      ),
      child: Row(
        children: [
          const Icon(Icons.person_rounded, color: AppTheme.accentSoft, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: _nameCtrl,
              maxLength: 18,
              decoration: const InputDecoration(
                labelText: 'Your Nickname',
                counterText: '',
                isDense: true,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                contentPadding: EdgeInsets.symmetric(vertical: 4),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorBanner(String message) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: AppTheme.danger.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.danger.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, color: AppTheme.danger, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: Color(0xFFFFB4BE), fontSize: 13.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCreateCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                Icon(Icons.add_circle_outline_rounded, color: AppTheme.accentSoft),
                SizedBox(width: 8),
                Text(
                  'Create a Room',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Text(
              'Game Mode',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _selectTile(
                    selected: _mode == 'gomoku',
                    title: 'Five in a Row',
                    subtitle: 'Gomoku • 2–4 players',
                    icon: Icons.grid_on_rounded,
                    onTap: () => setState(() => _mode = 'gomoku'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _selectTile(
                    selected: _mode == 'tictactoe',
                    title: 'Tic-Tac-Toe',
                    subtitle: 'Classic 3×3 • 2 players',
                    icon: Icons.close_rounded,
                    onTap: () => setState(() => _mode = 'tictactoe'),
                  ),
                ),
              ],
            ),
            if (_mode == 'gomoku') ...[
              const SizedBox(height: 16),
              const Text(
                'Board Size',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [11, 15].map((size) {
                  final sel = _boardSize == size;
                  return ChoiceChip(
                    label: Text('$size × $size'),
                    selected: sel,
                    selectedColor: AppTheme.accent,
                    checkmarkColor: Colors.white,
                    labelStyle: TextStyle(
                      color: sel ? Colors.white : AppTheme.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                    side: BorderSide(color: sel ? AppTheme.accentSoft : AppTheme.border),
                    onSelected: (_) => setState(() => _boardSize = size),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              const Text(
                'Max Players',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [2, 3, 4].map((p) {
                  final sel = _maxPlayers == p;
                  return ChoiceChip(
                    label: Text('$p Players'),
                    selected: sel,
                    selectedColor: AppTheme.accent,
                    checkmarkColor: Colors.white,
                    labelStyle: TextStyle(
                      color: sel ? Colors.white : AppTheme.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                    side: BorderSide(color: sel ? AppTheme.accentSoft : AppTheme.border),
                    onSelected: (_) => setState(() => _maxPlayers = p),
                  );
                }).toList(),
              ),
            ],
            const SizedBox(height: 22),
            ElevatedButton.icon(
              onPressed: _submitting || !_serverOnline ? null : _createRoom,
              icon: _submitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.rocket_launch_rounded, size: 19),
              label: Text(_serverOnline ? 'Create & Host Room' : 'Start Java Server First'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _selectTile({
    required bool selected,
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: selected
              ? AppTheme.accent.withValues(alpha: 0.18)
              : AppTheme.surfaceAlt,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppTheme.accentSoft : AppTheme.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: selected ? AppTheme.accentSoft : AppTheme.textSecondary, size: 22),
            const SizedBox(height: 8),
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: const TextStyle(color: AppTheme.textSecondary, fontSize: 11.5),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildJoinCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.login_rounded, color: Color(0xFF38BDF8)),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Join a Room',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh rooms',
                  onPressed: _loadingRooms ? null : () => _checkAndRefresh(),
                  icon: const Icon(Icons.refresh_rounded, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _codeCtrl,
                    textCapitalization: TextCapitalization.characters,
                    maxLength: 5,
                    decoration: const InputDecoration(
                      hintText: 'Room Code (e.g. A7K2P)',
                      counterText: '',
                      prefixIcon: Icon(Icons.tag_rounded),
                    ),
                    onSubmitted: _joinRoom,
                  ),
                ),
                const SizedBox(width: 10),
                ElevatedButton(
                  onPressed: _submitting || !_serverOnline
                      ? null
                      : () => _joinRoom(_codeCtrl.text),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0EA5E9),
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
                  ),
                  child: const Text('Join'),
                ),
              ],
            ),
            const SizedBox(height: 18),
            const Text(
              'Open Rooms',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 8),
            if (!_serverOnline)
              _emptyRoomsState(
                Icons.cloud_off_rounded,
                'Cannot reach the server at ${widget.api.baseUrl}. Run run_server.bat first.',
              )
            else if (_rooms.isEmpty)
              _emptyRoomsState(
                Icons.meeting_room_outlined,
                'No active rooms yet. Create one on the left to start playing!',
              )
            else
              Column(
                children: _rooms.take(5).map((r) {
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceAlt,
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(color: AppTheme.border),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                          decoration: BoxDecoration(
                            color: AppTheme.accent.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            r.code,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.2,
                              fontSize: 13,
                              color: AppTheme.accentSoft,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${r.hostName} • ${r.modeLabel}',
                                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                '${r.playerCount}/${r.maxPlayers} players • ${r.status}',
                                style: const TextStyle(fontSize: 11.5, color: AppTheme.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (r.isJoinable)
                          OutlinedButton(
                            onPressed: _submitting ? null : () => _joinRoom(r.code),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            ),
                            child: const Text('Join'),
                          )
                        else
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: AppTheme.border.withValues(alpha: 0.5),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'In Game',
                              style: TextStyle(fontSize: 11.5, color: AppTheme.textSecondary),
                            ),
                          ),
                      ],
                    ),
                  );
                }).toList(),
              ),
          ],
        ),
      ),
    );
  }

  Widget _emptyRoomsState(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 14),
      decoration: BoxDecoration(
        color: AppTheme.surfaceAlt.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.border.withValues(alpha: 0.6)),
      ),
      child: Column(
        children: [
          Icon(icon, color: AppTheme.textSecondary, size: 28),
          const SizedBox(height: 8),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12.5),
          ),
        ],
      ),
    );
  }

  Widget _buildFooterLegend() {
    final badges = const [
      ('X', Color(0xFFFF5D73), 'Player 1'),
      ('O', Color(0xFF38BDF8), 'Player 2'),
      ('▲', Color(0xFF34D399), 'Player 3'),
      ('■', Color(0xFFFBBF24), 'Player 4'),
    ];
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 12,
      runSpacing: 8,
      children: badges.map((b) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: AppTheme.surface.withValues(alpha: 0.8),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: AppTheme.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                b.$1,
                style: TextStyle(color: b.$2, fontWeight: FontWeight.w900, fontSize: 14),
              ),
              const SizedBox(width: 6),
              Text(
                b.$3,
                style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}
