import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/game_models.dart';
import '../services/game_api.dart';
import '../theme/app_theme.dart';
import 'game_screen.dart';

class LobbyScreen extends StatefulWidget {
  final GameApi api;
  final String playerId;
  final RoomState initialRoom;

  const LobbyScreen({
    super.key,
    required this.api,
    required this.playerId,
    required this.initialRoom,
  });

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen> {
  late RoomState _room;
  bool _active = true;
  bool _starting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _room = widget.initialRoom;
    _pollLoop();
  }

  @override
  void dispose() {
    _active = false;
    super.dispose();
  }

  Future<void> _pollLoop() async {
    while (_active && mounted) {
      try {
        final next = await widget.api.waitForUpdate(_room.code, _room.version);
        if (!_active || !mounted) return;
        setState(() => _room = next);
        if (next.status == 'PLAYING') {
          _active = false;
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => GameScreen(
                api: widget.api,
                playerId: widget.playerId,
                initialRoom: next,
              ),
            ),
          );
          return;
        }
      } catch (_) {
        await Future<void>.delayed(const Duration(seconds: 2));
      }
    }
  }

  Future<void> _startGame() async {
    setState(() {
      _starting = true;
      _error = null;
    });
    try {
      final next = await widget.api.startGame(_room.code, widget.playerId);
      if (!mounted) return;
      setState(() => _room = next);
      if (next.status == 'PLAYING') {
        _active = false;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => GameScreen(
              api: widget.api,
              playerId: widget.playerId,
              initialRoom: next,
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  Future<void> _leave() async {
    _active = false;
    await widget.api.leaveRoom(_room.code, widget.playerId);
    if (mounted) Navigator.of(context).pop();
  }

  void _copyCode() {
    Clipboard.setData(ClipboardData(text: _room.code));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Room code ${_room.code} copied to clipboard!'),
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppTheme.surfaceAlt,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final me = _room.playerById(widget.playerId);
    final isHost = me?.isHost ?? false;
    final canStart = isHost && _room.players.length >= 2;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0.5, -0.8),
              radius: 1.4,
              colors: [Color(0xFF1A2547), AppTheme.bg],
            ),
          ),
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          IconButton(
                            onPressed: _leave,
                            icon: const Icon(Icons.arrow_back_rounded),
                            tooltip: 'Leave room',
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Waiting Lobby • ${_room.modeLabel}',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(28),
                          child: Column(
                            children: [
                              const Text(
                                'SHARE THIS ROOM CODE',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.4,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 10),
                              InkWell(
                                onTap: _copyCode,
                                borderRadius: BorderRadius.circular(16),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 28,
                                    vertical: 14,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.accent.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: AppTheme.accentSoft.withValues(alpha: 0.55),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        _room.code,
                                        style: const TextStyle(
                                          fontSize: 36,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 6,
                                          color: Colors.white,
                                        ),
                                      ),
                                      const SizedBox(width: 14),
                                      const Icon(
                                        Icons.copy_rounded,
                                        color: AppTheme.accentSoft,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 26),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  'Players (${_room.players.length}/${_room.maxPlayers})',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              ...List.generate(_room.maxPlayers, (slot) {
                                if (slot < _room.players.length) {
                                  final p = _room.players[slot];
                                  final color = AppTheme.parseHex(p.colorHex);
                                  return Container(
                                    margin: const EdgeInsets.only(bottom: 10),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 13,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppTheme.surfaceAlt,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: color.withValues(alpha: 0.45),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 36,
                                          height: 36,
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            color: color.withValues(alpha: 0.2),
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                          child: Text(
                                            p.symbol,
                                            style: TextStyle(
                                              color: color,
                                              fontWeight: FontWeight.w900,
                                              fontSize: 18,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Text(
                                            p.id == widget.playerId
                                                ? '${p.name} (You)'
                                                : p.name,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 15,
                                            ),
                                          ),
                                        ),
                                        if (p.isHost)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 9,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppTheme.warning.withValues(alpha: 0.18),
                                              borderRadius: BorderRadius.circular(999),
                                            ),
                                            child: const Text(
                                              'HOST',
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w800,
                                                color: AppTheme.warning,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  );
                                }
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 14,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.surfaceAlt.withValues(alpha: 0.4),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: AppTheme.border.withValues(alpha: 0.6),
                                    ),
                                  ),
                                  child: const Row(
                                    children: [
                                      SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: AppTheme.textSecondary,
                                        ),
                                      ),
                                      SizedBox(width: 14),
                                      Text(
                                        'Waiting for player to join...',
                                        style: TextStyle(color: AppTheme.textSecondary),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                              if (_error != null) ...[
                                const SizedBox(height: 8),
                                Text(
                                  _error!,
                                  style: const TextStyle(color: AppTheme.danger),
                                ),
                              ],
                              const SizedBox(height: 14),
                              if (isHost)
                                SizedBox(
                                  width: double.infinity,
                                  child: ElevatedButton.icon(
                                    onPressed: canStart && !_starting ? _startGame : null,
                                    icon: const Icon(Icons.play_arrow_rounded),
                                    label: Text(
                                      canStart
                                          ? 'Start Match (${_room.players.length} Players)'
                                          : 'Waiting for at least 2 players...',
                                    ),
                                  ),
                                )
                              else
                                const Text(
                                  'The match starts automatically when the room fills or when the host clicks Start.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: AppTheme.textSecondary,
                                    fontSize: 13,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
