import 'package:flutter/material.dart';
import '../models/game_models.dart';
import '../services/game_api.dart';
import '../theme/app_theme.dart';

class GameScreen extends StatefulWidget {
  final GameApi api;
  final String playerId;
  final RoomState initialRoom;

  const GameScreen({
    super.key,
    required this.api,
    required this.playerId,
    required this.initialRoom,
  });

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  final _chatCtrl = TextEditingController();
  final _chatScroll = ScrollController();

  late RoomState _room;
  bool _active = true;
  bool _busyMove = false;
  String? _toastError;

  @override
  void initState() {
    super.initState();
    _room = widget.initialRoom;
    _pollLoop();
  }

  @override
  void dispose() {
    _active = false;
    _chatCtrl.dispose();
    _chatScroll.dispose();
    super.dispose();
  }

  Future<void> _pollLoop() async {
    while (_active && mounted) {
      try {
        final next = await widget.api.waitForUpdate(_room.code, _room.version);
        if (!_active || !mounted) return;
        final prevLen = _room.messages.length;
        setState(() => _room = next);
        if (next.messages.length != prevLen) {
          WidgetsBinding.instance.addPostFrameCallback((_) => _scrollChat());
        }
      } catch (_) {
        await Future<void>.delayed(const Duration(seconds: 2));
      }
    }
  }

  void _scrollChat() {
    if (_chatScroll.hasClients) {
      _chatScroll.animateTo(
        _chatScroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    }
  }

  bool get _isMyTurn =>
      _room.status == 'PLAYING' && _room.currentPlayerId == widget.playerId;

  Future<void> _tapCell(int r, int c) async {
    if (_busyMove || !_isMyTurn || _room.board[r][c] != 0) return;
    setState(() {
      _busyMove = true;
      _toastError = null;
    });
    try {
      final next = await widget.api.makeMove(_room.code, widget.playerId, r, c);
      if (mounted) setState(() => _room = next);
    } catch (e) {
      if (mounted) setState(() => _toastError = e.toString());
    } finally {
      if (mounted) setState(() => _busyMove = false);
    }
  }

  Future<void> _rematch() async {
    try {
      final next = await widget.api.rematch(_room.code, widget.playerId);
      if (mounted) setState(() => _room = next);
    } catch (e) {
      if (mounted) setState(() => _toastError = e.toString());
    }
  }

  Future<void> _sendChat(String text) async {
    final clean = text.trim();
    if (clean.isEmpty) return;
    _chatCtrl.clear();
    try {
      final next = await widget.api.sendChat(_room.code, widget.playerId, clean);
      if (mounted) {
        setState(() => _room = next);
        WidgetsBinding.instance.addPostFrameCallback((_) => _scrollChat());
      }
    } catch (_) {}
  }

  Future<void> _leave() async {
    _active = false;
    await widget.api.leaveRoom(_room.code, widget.playerId);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 900;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        backgroundColor: AppTheme.bg,
        body: SafeArea(
          child: Column(
            children: [
              _buildTopBar(),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: isWide
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              flex: 6,
                              child: Center(child: _buildBoardCard()),
                            ),
                            const SizedBox(width: 16),
                            SizedBox(
                              width: 340,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _buildStatusBanner(),
                                  const SizedBox(height: 12),
                                  _buildPlayersCard(),
                                  const SizedBox(height: 12),
                                  Expanded(child: _buildChatCard()),
                                ],
                              ),
                            ),
                          ],
                        )
                      : SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildStatusBanner(),
                              const SizedBox(height: 12),
                              _buildBoardCard(),
                              const SizedBox(height: 12),
                              _buildPlayersCard(),
                              const SizedBox(height: 12),
                              SizedBox(height: 240, child: _buildChatCard()),
                            ],
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        border: Border(bottom: BorderSide(color: AppTheme.border)),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: _leave,
            icon: const Icon(Icons.logout_rounded, size: 20),
            tooltip: 'Leave room',
          ),
          const SizedBox(width: 6),
          const Icon(Icons.grid_4x4_rounded, color: AppTheme.accentSoft, size: 22),
          const SizedBox(width: 8),
          Text(
            _room.modeLabel,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppTheme.accent.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppTheme.accentSoft.withValues(alpha: 0.4)),
            ),
            child: Text(
              'ROOM ${_room.code}',
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.1,
                color: AppTheme.accentSoft,
              ),
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
            decoration: BoxDecoration(
              color: AppTheme.surfaceAlt,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: AppTheme.border),
            ),
            child: Text(
              'Round ${_room.roundNumber}  •  Move ${_room.moveCount}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppTheme.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBanner() {
    Color color = AppTheme.accentSoft;
    IconData icon = Icons.hourglass_bottom_rounded;
    String title = 'Waiting for players...';
    String subtitle = 'Need at least 2 players to play.';

    if (_room.status == 'PLAYING') {
      final cur = _room.playerById(_room.currentPlayerId);
      color = cur != null ? AppTheme.parseHex(cur.colorHex) : AppTheme.accentSoft;
      icon = _isMyTurn ? Icons.touch_app_rounded : Icons.schedule_rounded;
      title = _isMyTurn
          ? 'Your Turn (${cur?.symbol ?? ''})'
          : "${_room.currentPlayerName ?? 'Opponent'}'s Turn (${cur?.symbol ?? ''})";
      subtitle = 'Get ${_room.winLength} in a row to win!';
    } else if (_room.status == 'FINISHED') {
      if (_room.isDraw) {
        color = AppTheme.warning;
        icon = Icons.handshake_rounded;
        title = "It's a Draw!";
        subtitle = 'The board is completely full.';
      } else {
        final wonByMe = _room.winnerId == widget.playerId;
        final winner = _room.playerById(_room.winnerId);
        color = winner != null ? AppTheme.parseHex(winner.colorHex) : AppTheme.success;
        icon = Icons.emoji_events_rounded;
        title = wonByMe
            ? 'Victory! You Won!'
            : '${_room.winnerName ?? 'Player'} Wins!';
        subtitle = 'Winning symbol: ${_room.winnerSymbol ?? ''}';
      }
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.55), width: 1.4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 26),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: color,
                      ),
                    ),
                    Text(
                      _toastError ?? subtitle,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (_room.status == 'FINISHED') ...[
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _rematch,
              style: ElevatedButton.styleFrom(
                backgroundColor: color,
                foregroundColor: Colors.black,
              ),
              icon: const Icon(Icons.replay_rounded, size: 18),
              label: const Text('Play Rematch'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBoardCard() {
    final size = _room.boardSize;
    final isTTT = _room.mode == 'tictactoe';

    return AspectRatio(
      aspectRatio: 1,
      child: Container(
        padding: EdgeInsets.all(isTTT ? 16 : 10),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppTheme.border, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.35),
              blurRadius: 28,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final gap = isTTT ? 10.0 : (size <= 11 ? 3.0 : 2.0);
            final cellSize = (constraints.maxWidth - gap * (size - 1)) / size;
            final fontSize = isTTT
                ? cellSize * 0.56
                : (cellSize * 0.62).clamp(11.0, 28.0);

            return Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List.generate(size, (r) {
                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List.generate(size, (c) {
                    final val = _room.board[r][c];
                    final owner = val == 0 ? null : _room.playerByIndex(val);
                    final isWin = _room.isWinningCell(r, c);
                    final isLast = _room.isLastMoveCell(r, c);
                    final pieceColor = owner != null
                        ? AppTheme.parseHex(owner.colorHex)
                        : Colors.transparent;

                    return GestureDetector(
                      onTap: () => _tapCell(r, c),
                      child: MouseRegion(
                        cursor: _isMyTurn && val == 0
                            ? SystemMouseCursors.click
                            : SystemMouseCursors.basic,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          width: cellSize,
                          height: cellSize,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: isWin
                                ? pieceColor.withValues(alpha: 0.32)
                                : val != 0
                                    ? AppTheme.surfaceAlt
                                    : const Color(0xFF141F38),
                            borderRadius: BorderRadius.circular(isTTT ? 16 : 5),
                            border: Border.all(
                              color: isWin
                                  ? pieceColor
                                  : isLast
                                      ? pieceColor.withValues(alpha: 0.85)
                                      : AppTheme.border.withValues(alpha: 0.85),
                              width: isWin ? 2.4 : (isLast ? 1.8 : 0.8),
                            ),
                            boxShadow: isWin
                                ? [
                                    BoxShadow(
                                      color: pieceColor.withValues(alpha: 0.45),
                                      blurRadius: 12,
                                    ),
                                  ]
                                : null,
                          ),
                          child: owner == null
                              ? null
                              : TweenAnimationBuilder<double>(
                                  key: ValueKey('cell_${r}_${c}_$val'),
                                  tween: Tween(begin: 0.25, end: 1.0),
                                  duration: const Duration(milliseconds: 180),
                                  curve: Curves.easeOutBack,
                                  builder: (_, scale, child) =>
                                      Transform.scale(scale: scale, child: child),
                                  child: Text(
                                    owner.symbol,
                                    style: TextStyle(
                                      color: pieceColor,
                                      fontSize: fontSize,
                                      fontWeight: FontWeight.w900,
                                      height: 1,
                                    ),
                                  ),
                                ),
                        ),
                      ),
                    );
                  }),
                );
              }),
            );
          },
        ),
      ),
    );
  }

  Widget _buildPlayersCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.leaderboard_rounded, size: 18, color: AppTheme.accentSoft),
                SizedBox(width: 7),
                Text(
                  'Scoreboard',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ..._room.players.map((p) {
              final color = AppTheme.parseHex(p.colorHex);
              final isTurn = _room.status == 'PLAYING' && _room.currentPlayerId == p.id;
              return Container(
                margin: const EdgeInsets.only(bottom: 7),
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                decoration: BoxDecoration(
                  color: isTurn ? color.withValues(alpha: 0.14) : AppTheme.surfaceAlt,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: isTurn ? color.withValues(alpha: 0.75) : AppTheme.border,
                  ),
                ),
                child: Row(
                  children: [
                    Text(
                      p.symbol,
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        p.id == widget.playerId ? '${p.name} (You)' : p.name,
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (isTurn)
                      Container(
                        margin: const EdgeInsets.only(right: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'TURN',
                          style: TextStyle(
                            color: color,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    Text(
                      '${p.score} W',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildChatCard() {
    const quickReplies = ['GLHF!', 'Nice move!', 'GG!', 'Rematch?'];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                Icon(Icons.chat_bubble_outline_rounded, size: 17, color: Color(0xFF38BDF8)),
                SizedBox(width: 7),
                Text(
                  'Room Chat',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.builder(
                controller: _chatScroll,
                itemCount: _room.messages.length,
                itemBuilder: (_, i) {
                  final m = _room.messages[i];
                  final color = AppTheme.parseHex(m.colorHex);
                  if (m.isSystem) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Text(
                        '• ${m.text}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontStyle: FontStyle.italic,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    );
                  }
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: RichText(
                      text: TextSpan(
                        style: const TextStyle(fontSize: 12.5, color: AppTheme.textPrimary),
                        children: [
                          TextSpan(
                            text: '${m.symbol} ${m.sender}: ',
                            style: TextStyle(fontWeight: FontWeight.w700, color: color),
                          ),
                          TextSpan(text: m.text),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: quickReplies.map((q) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ActionChip(
                      label: Text(q, style: const TextStyle(fontSize: 11.5)),
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _sendChat(q),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _chatCtrl,
                    decoration: const InputDecoration(
                      hintText: 'Say something...',
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                    onSubmitted: _sendChat,
                  ),
                ),
                const SizedBox(width: 6),
                IconButton.filled(
                  onPressed: () => _sendChat(_chatCtrl.text),
                  icon: const Icon(Icons.send_rounded, size: 18),
                  style: IconButton.styleFrom(backgroundColor: AppTheme.accent),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
