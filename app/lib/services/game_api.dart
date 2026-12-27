import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/game_models.dart';

class GameApiException implements Exception {
  final String message;
  const GameApiException(this.message);

  @override
  String toString() => message;
}

class GameApi {
  String baseUrl;

  GameApi({this.baseUrl = 'http://localhost:8090'});

  Uri _uri(String path, [Map<String, String>? query]) {
    final cleaned = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    return Uri.parse('$cleaned$path').replace(queryParameters: query);
  }

  Map<String, dynamic> _decodeResponse(http.Response res) {
    final text = utf8.decode(res.bodyBytes);
    final data = text.isEmpty
        ? <String, dynamic>{}
        : Map<String, dynamic>.from(jsonDecode(text) as Map);
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return data;
    }
    throw GameApiException(data['error'] as String? ?? 'Server error (${res.statusCode})');
  }

  Future<bool> checkHealth() async {
    try {
      final res = await http
          .get(_uri('/api/health'))
          .timeout(const Duration(seconds: 3));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<List<RoomSummary>> listRooms() async {
    final res = await http
        .get(_uri('/api/rooms'))
        .timeout(const Duration(seconds: 5));
    final data = _decodeResponse(res);
    final raw = (data['rooms'] as List?) ?? const [];
    return raw
        .map((e) => RoomSummary.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<JoinSessionResult> createRoom({
    required String playerName,
    required String mode,
    required int boardSize,
    required int maxPlayers,
  }) async {
    final res = await http
        .post(
          _uri('/api/rooms'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'playerName': playerName,
            'mode': mode,
            'boardSize': boardSize,
            'maxPlayers': maxPlayers,
          }),
        )
        .timeout(const Duration(seconds: 6));
    final data = _decodeResponse(res);
    return JoinSessionResult(
      playerId: data['playerId'] as String,
      room: RoomState.fromJson(Map<String, dynamic>.from(data['room'] as Map)),
    );
  }

  Future<JoinSessionResult> joinRoom({
    required String code,
    required String playerName,
  }) async {
    final res = await http
        .post(
          _uri('/api/rooms/${code.trim().toUpperCase()}/join'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'playerName': playerName}),
        )
        .timeout(const Duration(seconds: 6));
    final data = _decodeResponse(res);
    return JoinSessionResult(
      playerId: data['playerId'] as String,
      room: RoomState.fromJson(Map<String, dynamic>.from(data['room'] as Map)),
    );
  }

  Future<RoomState> startGame(String code, String playerId) async {
    final res = await http
        .post(
          _uri('/api/rooms/$code/start'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'playerId': playerId}),
        )
        .timeout(const Duration(seconds: 6));
    return RoomState.fromJson(_decodeResponse(res));
  }

  Future<RoomState> waitForUpdate(String code, int sinceVersion) async {
    final res = await http
        .get(_uri('/api/rooms/$code/wait', {'since': '$sinceVersion'}))
        .timeout(const Duration(seconds: 20));
    return RoomState.fromJson(_decodeResponse(res));
  }

  Future<RoomState> makeMove(String code, String playerId, int row, int col) async {
    final res = await http
        .post(
          _uri('/api/rooms/$code/move'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'playerId': playerId, 'row': row, 'col': col}),
        )
        .timeout(const Duration(seconds: 6));
    return RoomState.fromJson(_decodeResponse(res));
  }

  Future<RoomState> rematch(String code, String playerId) async {
    final res = await http
        .post(
          _uri('/api/rooms/$code/rematch'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'playerId': playerId}),
        )
        .timeout(const Duration(seconds: 6));
    return RoomState.fromJson(_decodeResponse(res));
  }

  Future<RoomState> sendChat(String code, String playerId, String text) async {
    final res = await http
        .post(
          _uri('/api/rooms/$code/chat'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'playerId': playerId, 'text': text}),
        )
        .timeout(const Duration(seconds: 6));
    return RoomState.fromJson(_decodeResponse(res));
  }

  Future<void> leaveRoom(String code, String playerId) async {
    try {
      await http
          .post(
            _uri('/api/rooms/$code/leave'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'playerId': playerId}),
          )
          .timeout(const Duration(seconds: 4));
    } catch (_) {}
  }
}
