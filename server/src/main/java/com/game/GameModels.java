package com.game;

import java.util.*;

/**
 * Domain models for rooms, players, chat messages, and game state.
 */
public final class GameModels {
    private GameModels() {}

    public enum GameStatus {
        WAITING, PLAYING, FINISHED
    }

    public static final class Player {
        public final String id;
        public final String name;
        public final int index; // 1..4 (used as board cell value)
        public final String symbol;
        public final String colorHex;
        public final boolean isHost;
        public int score = 0;

        public Player(String id, String name, int index, String symbol, String colorHex, boolean isHost) {
            this.id = id;
            this.name = name;
            this.index = index;
            this.symbol = symbol;
            this.colorHex = colorHex;
            this.isHost = isHost;
        }

        public Map<String, Object> toMap() {
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("id", id);
            m.put("name", name);
            m.put("index", index);
            m.put("symbol", symbol);
            m.put("colorHex", colorHex);
            m.put("isHost", isHost);
            m.put("score", score);
            return m;
        }
    }

    public static final class ChatMessage {
        public final String sender;
        public final String symbol;
        public final String colorHex;
        public final String text;
        public final long timestamp;

        public ChatMessage(String sender, String symbol, String colorHex, String text) {
            this.sender = sender;
            this.symbol = symbol;
            this.colorHex = colorHex;
            this.text = text;
            this.timestamp = System.currentTimeMillis();
        }

        public Map<String, Object> toMap() {
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("sender", sender);
            m.put("symbol", symbol);
            m.put("colorHex", colorHex);
            m.put("text", text);
            m.put("timestamp", timestamp);
            return m;
        }
    }

    public static final class Room {
        public final String code;
        public final String mode; // "gomoku" or "tictactoe"
        public final int boardSize;
        public final int winLength;
        public final int maxPlayers;
        public final long createdAt;

        public final List<Player> players = new ArrayList<>();
        public final List<ChatMessage> messages = new ArrayList<>();
        public int[][] board;
        public GameStatus status = GameStatus.WAITING;
        public int currentTurnIndex = 0; // index into players list
        public int roundNumber = 1;
        public int starterOffset = 0;
        public int moveCount = 0;
        public int[] lastMove = null; // [row, col]
        public String winnerId = null;
        public String winnerName = null;
        public String winnerSymbol = null;
        public boolean isDraw = false;
        public List<int[]> winningCells = new ArrayList<>();
        public long version = 1;

        public Room(String code, String mode, int boardSize, int winLength, int maxPlayers) {
            this.code = code;
            this.mode = mode;
            this.boardSize = boardSize;
            this.winLength = winLength;
            this.maxPlayers = maxPlayers;
            this.createdAt = System.currentTimeMillis();
            this.board = new int[boardSize][boardSize];
        }

        public Player findPlayer(String playerId) {
            for (Player p : players) {
                if (p.id.equals(playerId)) return p;
            }
            return null;
        }

        public Player currentPlayer() {
            if (players.isEmpty() || status != GameStatus.PLAYING) return null;
            return players.get(currentTurnIndex % players.size());
        }

        public Map<String, Object> toSummaryMap() {
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("code", code);
            m.put("mode", mode);
            m.put("boardSize", boardSize);
            m.put("winLength", winLength);
            m.put("maxPlayers", maxPlayers);
            m.put("playerCount", players.size());
            m.put("status", status.name());
            m.put("hostName", players.isEmpty() ? "—" : players.get(0).name);
            m.put("roundNumber", roundNumber);
            return m;
        }

        public Map<String, Object> toFullMap() {
            Map<String, Object> m = toSummaryMap();
            m.put("version", version);
            m.put("board", board);
            m.put("moveCount", moveCount);
            m.put("lastMove", lastMove);
            m.put("isDraw", isDraw);
            m.put("winnerId", winnerId);
            m.put("winnerName", winnerName);
            m.put("winnerSymbol", winnerSymbol);
            m.put("winningCells", winningCells);

            Player cur = currentPlayer();
            m.put("currentPlayerId", cur == null ? null : cur.id);
            m.put("currentPlayerName", cur == null ? null : cur.name);
            m.put("currentPlayerSymbol", cur == null ? null : cur.symbol);

            List<Map<String, Object>> playerList = new ArrayList<>();
            for (Player p : players) playerList.add(p.toMap());
            m.put("players", playerList);

            List<Map<String, Object>> msgList = new ArrayList<>();
            int start = Math.max(0, messages.size() - 30);
            for (int i = start; i < messages.size(); i++) {
                msgList.add(messages.get(i).toMap());
            }
            m.put("messages", msgList);
            return m;
        }
    }
}
