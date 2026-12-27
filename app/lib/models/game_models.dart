class PlayerInfo {
  final String id;
  final String name;
  final int index;
  final String symbol;
  final String colorHex;
  final bool isHost;
  final int score;

  const PlayerInfo({
    required this.id,
    required this.name,
    required this.index,
    required this.symbol,
    required this.colorHex,
    required this.isHost,
    required this.score,
  });

  factory PlayerInfo.fromJson(Map<String, dynamic> j) => PlayerInfo(
        id: j['id'] as String? ?? '',
        name: j['name'] as String? ?? 'Player',
        index: (j['index'] as num?)?.toInt() ?? 1,
        symbol: j['symbol'] as String? ?? '?',
        colorHex: j['colorHex'] as String? ?? '#818CF8',
        isHost: j['isHost'] as bool? ?? false,
        score: (j['score'] as num?)?.toInt() ?? 0,
      );
}

class ChatMessage {
  final String sender;
  final String symbol;
  final String colorHex;
  final String text;
  final int timestamp;

  const ChatMessage({
    required this.sender,
    required this.symbol,
    required this.colorHex,
    required this.text,
    required this.timestamp,
  });

  bool get isSystem => sender == 'System';

  factory ChatMessage.fromJson(Map<String, dynamic> j) => ChatMessage(
        sender: j['sender'] as String? ?? 'System',
        symbol: j['symbol'] as String? ?? '★',
        colorHex: j['colorHex'] as String? ?? '#A78BFA',
        text: j['text'] as String? ?? '',
        timestamp: (j['timestamp'] as num?)?.toInt() ?? 0,
      );
}

class RoomSummary {
  final String code;
  final String mode;
  final int boardSize;
  final int winLength;
  final int maxPlayers;
  final int playerCount;
  final String status;
  final String hostName;
  final int roundNumber;

  const RoomSummary({
    required this.code,
    required this.mode,
    required this.boardSize,
    required this.winLength,
    required this.maxPlayers,
    required this.playerCount,
    required this.status,
    required this.hostName,
    required this.roundNumber,
  });

  bool get isJoinable => status == 'WAITING' && playerCount < maxPlayers;

  String get modeLabel =>
      mode == 'tictactoe' ? 'Tic-Tac-Toe (3×3)' : 'Five in a Row ($boardSize×$boardSize)';

  factory RoomSummary.fromJson(Map<String, dynamic> j) => RoomSummary(
        code: j['code'] as String? ?? '',
        mode: j['mode'] as String? ?? 'gomoku',
        boardSize: (j['boardSize'] as num?)?.toInt() ?? 15,
        winLength: (j['winLength'] as num?)?.toInt() ?? 5,
        maxPlayers: (j['maxPlayers'] as num?)?.toInt() ?? 2,
        playerCount: (j['playerCount'] as num?)?.toInt() ?? 0,
        status: j['status'] as String? ?? 'WAITING',
        hostName: j['hostName'] as String? ?? '—',
        roundNumber: (j['roundNumber'] as num?)?.toInt() ?? 1,
      );
}

class RoomState {
  final String code;
  final String mode;
  final int boardSize;
  final int winLength;
  final int maxPlayers;
  final int playerCount;
  final String status; // WAITING, PLAYING, FINISHED
  final int roundNumber;
  final int version;
  final int moveCount;
  final List<List<int>> board;
  final List<int>? lastMove;
  final bool isDraw;
  final String? winnerId;
  final String? winnerName;
  final String? winnerSymbol;
  final List<List<int>> winningCells;
  final String? currentPlayerId;
  final String? currentPlayerName;
  final String? currentPlayerSymbol;
  final List<PlayerInfo> players;
  final List<ChatMessage> messages;

  const RoomState({
    required this.code,
    required this.mode,
    required this.boardSize,
    required this.winLength,
    required this.maxPlayers,
    required this.playerCount,
    required this.status,
    required this.roundNumber,
    required this.version,
    required this.moveCount,
    required this.board,
    required this.lastMove,
    required this.isDraw,
    required this.winnerId,
    required this.winnerName,
    required this.winnerSymbol,
    required this.winningCells,
    required this.currentPlayerId,
    required this.currentPlayerName,
    required this.currentPlayerSymbol,
    required this.players,
    required this.messages,
  });

  String get modeLabel =>
      mode == 'tictactoe' ? 'Tic-Tac-Toe 3×3' : 'Five in a Row $boardSize×$boardSize';

  PlayerInfo? playerByIndex(int index) {
    for (final p in players) {
      if (p.index == index) return p;
    }
    return null;
  }

  PlayerInfo? playerById(String? id) {
    if (id == null) return null;
    for (final p in players) {
      if (p.id == id) return p;
    }
    return null;
  }

  bool isWinningCell(int r, int c) {
    for (final cell in winningCells) {
      if (cell.length >= 2 && cell[0] == r && cell[1] == c) return true;
    }
    return false;
  }

  bool isLastMoveCell(int r, int c) {
    return lastMove != null &&
        lastMove!.length >= 2 &&
        lastMove![0] == r &&
        lastMove![1] == c;
  }

  factory RoomState.fromJson(Map<String, dynamic> j) {
    final rawBoard = (j['board'] as List?) ?? const [];
    final board = rawBoard
        .map((row) => (row as List).map((v) => (v as num).toInt()).toList())
        .toList();

    final rawLast = j['lastMove'] as List?;
    final lastMove = rawLast?.map((v) => (v as num).toInt()).toList();

    final rawWin = (j['winningCells'] as List?) ?? const [];
    final winCells = rawWin
        .map((pair) => (pair as List).map((v) => (v as num).toInt()).toList())
        .toList();

    final rawPlayers = (j['players'] as List?) ?? const [];
    final players = rawPlayers
        .map((p) => PlayerInfo.fromJson(Map<String, dynamic>.from(p as Map)))
        .toList();

    final rawMsgs = (j['messages'] as List?) ?? const [];
    final msgs = rawMsgs
        .map((m) => ChatMessage.fromJson(Map<String, dynamic>.from(m as Map)))
        .toList();

    return RoomState(
      code: j['code'] as String? ?? '',
      mode: j['mode'] as String? ?? 'gomoku',
      boardSize: (j['boardSize'] as num?)?.toInt() ?? 15,
      winLength: (j['winLength'] as num?)?.toInt() ?? 5,
      maxPlayers: (j['maxPlayers'] as num?)?.toInt() ?? 2,
      playerCount: (j['playerCount'] as num?)?.toInt() ?? players.length,
      status: j['status'] as String? ?? 'WAITING',
      roundNumber: (j['roundNumber'] as num?)?.toInt() ?? 1,
      version: (j['version'] as num?)?.toInt() ?? 1,
      moveCount: (j['moveCount'] as num?)?.toInt() ?? 0,
      board: board,
      lastMove: lastMove,
      isDraw: j['isDraw'] as bool? ?? false,
      winnerId: j['winnerId'] as String?,
      winnerName: j['winnerName'] as String?,
      winnerSymbol: j['winnerSymbol'] as String?,
      winningCells: winCells,
      currentPlayerId: j['currentPlayerId'] as String?,
      currentPlayerName: j['currentPlayerName'] as String?,
      currentPlayerSymbol: j['currentPlayerSymbol'] as String?,
      players: players,
      messages: msgs,
    );
  }
}

class JoinSessionResult {
  final String playerId;
  final RoomState room;

  const JoinSessionResult({required this.playerId, required this.room});
}
