package com.game;

import com.game.GameModels.*;

import java.security.SecureRandom;
import java.util.*;
import java.util.concurrent.ConcurrentHashMap;

/**
 * Thread-safe game room manager and authoritative rules engine.
 * Supports 2–4 players in either Five in a Row (Gomoku) or Tic-Tac-Toe mode.
 */
public final class GameService {
    private static final String CODE_CHARS = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
    private static final String[] SYMBOLS = {"X", "O", "▲", "■"};
    private static final String[] COLORS = {"#FF5D73", "#38BDF8", "#34D399", "#FBBF24"};

    private final SecureRandom random = new SecureRandom();
    private final Map<String, Room> rooms = new ConcurrentHashMap<>();

    public List<Map<String, Object>> listRooms() {
        List<Map<String, Object>> list = new ArrayList<>();
        for (Room r : rooms.values()) {
            synchronized (r) {
                if (r.players.isEmpty()) continue;
                list.add(r.toSummaryMap());
            }
        }
        list.sort((a, b) -> {
            String sa = (String) a.get("status");
            String sb = (String) b.get("status");
            if (!sa.equals(sb)) {
                if (sa.equals("WAITING")) return -1;
                if (sb.equals("WAITING")) return 1;
            }
            return String.valueOf(a.get("code")).compareTo(String.valueOf(b.get("code")));
        });
        return list;
    }

    public Map<String, Object> createRoom(String playerName, String mode, int boardSize, int maxPlayers) {
        String cleanName = sanitizeName(playerName);
        String cleanMode = "tictactoe".equalsIgnoreCase(mode) ? "tictactoe" : "gomoku";
        int size;
        int winLen;
        int maxP;

        if ("tictactoe".equals(cleanMode)) {
            size = 3;
            winLen = 3;
            maxP = 2;
        } else {
            size = Math.max(9, Math.min(19, boardSize > 0 ? boardSize : 15));
            winLen = 5;
            maxP = Math.max(2, Math.min(4, maxPlayers > 0 ? maxPlayers : 2));
        }

        String code = generateRoomCode();
        Room room = new Room(code, cleanMode, size, winLen, maxP);
        Player host = addPlayerLocked(room, cleanName, true);
        addSystemMessage(room, cleanName + " created the room.");
        rooms.put(code, room);

        Map<String, Object> resp = new LinkedHashMap<>();
        resp.put("playerId", host.id);
        resp.put("room", room.toFullMap());
        return resp;
    }

    public Map<String, Object> joinRoom(String code, String playerName) {
        Room room = getRoomOrThrow(code);
        String cleanName = sanitizeName(playerName);

        synchronized (room) {
            if (room.status != GameStatus.WAITING) {
                throw new IllegalStateException("This game has already started.");
            }
            if (room.players.size() >= room.maxPlayers) {
                throw new IllegalStateException("Room is full (" + room.maxPlayers + "/" + room.maxPlayers + ").");
            }
            Player player = addPlayerLocked(room, cleanName, false);
            addSystemMessage(room, cleanName + " joined as " + player.symbol + ".");
            if (room.players.size() == room.maxPlayers) {
                room.status = GameStatus.PLAYING;
                room.currentTurnIndex = room.starterOffset % room.players.size();
                addSystemMessage(room, "Room is full — match started! " + room.currentPlayer().name + " goes first.");
            }
            bump(room);

            Map<String, Object> resp = new LinkedHashMap<>();
            resp.put("playerId", player.id);
            resp.put("room", room.toFullMap());
            return resp;
        }
    }

    public Map<String, Object> startGame(String code, String playerId) {
        Room room = getRoomOrThrow(code);
        synchronized (room) {
            Player p = requirePlayer(room, playerId);
            if (!p.isHost) {
                throw new IllegalStateException("Only the host can start the game early.");
            }
            if (room.status != GameStatus.WAITING) {
                return room.toFullMap();
            }
            if (room.players.size() < 2) {
                throw new IllegalStateException("Need at least 2 players to start.");
            }
            room.status = GameStatus.PLAYING;
            room.currentTurnIndex = room.starterOffset % room.players.size();
            addSystemMessage(room, "Match started! " + room.currentPlayer().name + " goes first.");
            bump(room);
            return room.toFullMap();
        }
    }

    public Map<String, Object> getRoomState(String code) {
        Room room = getRoomOrThrow(code);
        synchronized (room) {
            return room.toFullMap();
        }
    }

    public Map<String, Object> waitForUpdate(String code, long sinceVersion, long timeoutMs) {
        Room room = getRoomOrThrow(code);
        long deadline = System.currentTimeMillis() + Math.max(1000, Math.min(20000, timeoutMs));
        synchronized (room) {
            while (room.version <= sinceVersion) {
                long remaining = deadline - System.currentTimeMillis();
                if (remaining <= 0) break;
                try {
                    room.wait(remaining);
                } catch (InterruptedException e) {
                    Thread.currentThread().interrupt();
                    break;
                }
            }
            return room.toFullMap();
        }
    }

    public Map<String, Object> makeMove(String code, String playerId, int row, int col) {
        Room room = getRoomOrThrow(code);
        synchronized (room) {
            if (room.status != GameStatus.PLAYING) {
                throw new IllegalStateException("The game is not currently active.");
            }
            Player player = requirePlayer(room, playerId);
            Player current = room.currentPlayer();
            if (current == null || !current.id.equals(player.id)) {
                throw new IllegalStateException("It's not your turn yet.");
            }
            if (row < 0 || row >= room.boardSize || col < 0 || col >= room.boardSize) {
                throw new IllegalArgumentException("Move is out of bounds.");
            }
            if (room.board[row][col] != 0) {
                throw new IllegalStateException("That cell is already occupied.");
            }

            room.board[row][col] = player.index;
            room.moveCount++;
            room.lastMove = new int[]{row, col};

            List<int[]> winLine = findWinningLine(room.board, room.boardSize, room.winLength, row, col, player.index);
            if (winLine != null) {
                room.status = GameStatus.FINISHED;
                room.winnerId = player.id;
                room.winnerName = player.name;
                room.winnerSymbol = player.symbol;
                room.winningCells = winLine;
                player.score++;
                addSystemMessage(room, player.name + " (" + player.symbol + ") wins Round " + room.roundNumber + "!");
            } else if (room.moveCount >= room.boardSize * room.boardSize) {
                room.status = GameStatus.FINISHED;
                room.isDraw = true;
                addSystemMessage(room, "Round " + room.roundNumber + " ended in a draw!");
            } else {
                room.currentTurnIndex = (room.currentTurnIndex + 1) % room.players.size();
            }

            bump(room);
            return room.toFullMap();
        }
    }

    public Map<String, Object> rematch(String code, String playerId) {
        Room room = getRoomOrThrow(code);
        synchronized (room) {
            Player player = requirePlayer(room, playerId);
            if (room.players.size() < 2) {
                throw new IllegalStateException("Need at least 2 players for a rematch.");
            }
            room.board = new int[room.boardSize][room.boardSize];
            room.moveCount = 0;
            room.lastMove = null;
            room.winnerId = null;
            room.winnerName = null;
            room.winnerSymbol = null;
            room.isDraw = false;
            room.winningCells = new ArrayList<>();
            room.roundNumber++;
            room.starterOffset = (room.starterOffset + 1) % room.players.size();
            room.currentTurnIndex = room.starterOffset;
            room.status = GameStatus.PLAYING;
            addSystemMessage(room, player.name + " started Round " + room.roundNumber + "! " + room.currentPlayer().name + " goes first.");
            bump(room);
            return room.toFullMap();
        }
    }

    public Map<String, Object> sendChat(String code, String playerId, String text) {
        Room room = getRoomOrThrow(code);
        synchronized (room) {
            Player player = requirePlayer(room, playerId);
            String clean = text == null ? "" : text.trim();
            if (clean.isEmpty()) throw new IllegalArgumentException("Message cannot be empty.");
            if (clean.length() > 140) clean = clean.substring(0, 140);
            room.messages.add(new ChatMessage(player.name, player.symbol, player.colorHex, clean));
            bump(room);
            return room.toFullMap();
        }
    }

    public Map<String, Object> leaveRoom(String code, String playerId) {
        Room room = rooms.get(normalizeCode(code));
        if (room == null) return Map.of("ok", true);
        synchronized (room) {
            Player removed = room.findPlayer(playerId);
            if (removed != null) {
                room.players.remove(removed);
                addSystemMessage(room, removed.name + " left the room.");
                if (room.players.isEmpty()) {
                    rooms.remove(room.code);
                    return Map.of("ok", true);
                }
                if (room.status == GameStatus.PLAYING && room.players.size() < 2) {
                    room.status = GameStatus.WAITING;
                    room.board = new int[room.boardSize][room.boardSize];
                    room.moveCount = 0;
                    room.lastMove = null;
                    addSystemMessage(room, "Waiting for more players to join...");
                } else if (room.currentTurnIndex >= room.players.size()) {
                    room.currentTurnIndex = 0;
                }
                bump(room);
            }
            return room.toFullMap();
        }
    }

    private Player addPlayerLocked(Room room, String name, boolean isHost) {
        int slot = nextAvailableSlot(room);
        String id = UUID.randomUUID().toString().replace("-", "").substring(0, 12);
        Player p = new Player(id, name, slot, SYMBOLS[slot - 1], COLORS[slot - 1], isHost);
        room.players.add(p);
        return p;
    }

    private int nextAvailableSlot(Room room) {
        Set<Integer> used = new HashSet<>();
        for (Player p : room.players) used.add(p.index);
        for (int i = 1; i <= 4; i++) {
            if (!used.contains(i)) return i;
        }
        throw new IllegalStateException("No player slots available.");
    }

    private static List<int[]> findWinningLine(int[][] board, int size, int winLen, int row, int col, int playerVal) {
        int[][] dirs = {{0, 1}, {1, 0}, {1, 1}, {1, -1}};
        for (int[] d : dirs) {
            List<int[]> line = new ArrayList<>();
            line.add(new int[]{row, col});

            // Forward
            for (int step = 1; step < winLen; step++) {
                int r = row + d[0] * step;
                int c = col + d[1] * step;
                if (r < 0 || r >= size || c < 0 || c >= size || board[r][c] != playerVal) break;
                line.add(new int[]{r, c});
            }
            // Backward
            for (int step = 1; step < winLen; step++) {
                int r = row - d[0] * step;
                int c = col - d[1] * step;
                if (r < 0 || r >= size || c < 0 || c >= size || board[r][c] != playerVal) break;
                line.add(new int[]{r, c});
            }
            if (line.size() >= winLen) {
                return line;
            }
        }
        return null;
    }

    private void addSystemMessage(Room room, String text) {
        room.messages.add(new ChatMessage("System", "★", "#A78BFA", text));
    }

    private void bump(Room room) {
        room.version++;
        room.notifyAll();
    }

    private Room getRoomOrThrow(String code) {
        Room r = rooms.get(normalizeCode(code));
        if (r == null) throw new NoSuchElementException("Room not found: " + normalizeCode(code));
        return r;
    }

    private Player requirePlayer(Room room, String playerId) {
        Player p = room.findPlayer(playerId);
        if (p == null) throw new SecurityException("Player is not in this room.");
        return p;
    }

    private String generateRoomCode() {
        for (int attempt = 0; attempt < 50; attempt++) {
            StringBuilder sb = new StringBuilder(5);
            for (int i = 0; i < 5; i++) {
                sb.append(CODE_CHARS.charAt(random.nextInt(CODE_CHARS.length())));
            }
            String code = sb.toString();
            if (!rooms.containsKey(code)) return code;
        }
        return Long.toString(System.currentTimeMillis(), 36).toUpperCase(Locale.ROOT).substring(0, 5);
    }

    private static String normalizeCode(String code) {
        return code == null ? "" : code.trim().toUpperCase(Locale.ROOT);
    }

    private static String sanitizeName(String name) {
        if (name == null || name.isBlank()) return "Player";
        String trimmed = name.trim();
        return trimmed.length() > 18 ? trimmed.substring(0, 18) : trimmed;
    }
}
