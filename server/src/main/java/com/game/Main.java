package com.game;

import com.sun.net.httpserver.HttpExchange;
import com.sun.net.httpserver.HttpServer;

import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.InetSocketAddress;
import java.net.URI;
import java.nio.charset.StandardCharsets;
import java.util.*;
import java.util.concurrent.Executors;

/**
 * Zero-dependency Java HTTP game server for Five in a Row (Gomoku) & Tic-Tac-Toe.
 * Run with: java -cp bin com.game.Main [port]
 */
public final class Main {
    private static final GameService GAME = new GameService();

    public static void main(String[] args) throws IOException {
        int port = 8090;
        if (args.length > 0) {
            try { port = Integer.parseInt(args[0]); } catch (NumberFormatException ignored) {}
        }

        HttpServer server = HttpServer.create(new InetSocketAddress("0.0.0.0", port), 0);
        server.setExecutor(Executors.newVirtualThreadPerTaskExecutor());
        server.createContext("/api/", Main::handleApi);
        server.createContext("/", exchange -> {
            addCors(exchange);
            if ("OPTIONS".equalsIgnoreCase(exchange.getRequestMethod())) {
                exchange.sendResponseHeaders(204, -1);
                return;
            }
            sendJson(exchange, 200, Map.of(
                    "service", "GridClash Multiplayer Server",
                    "status", "running",
                    "modes", List.of("gomoku", "tictactoe"),
                    "maxPlayers", 4
            ));
        });

        server.start();
        System.out.println("========================================");
        System.out.println("  GridClash Java Server is running!");
        System.out.println("  Local URL:  http://localhost:" + port);
        System.out.println("  Health:     http://localhost:" + port + "/api/health");
        System.out.println("  Press Ctrl+C to stop.");
        System.out.println("========================================");
    }

    private static void handleApi(HttpExchange exchange) throws IOException {
        addCors(exchange);
        String method = exchange.getRequestMethod().toUpperCase(Locale.ROOT);
        if ("OPTIONS".equals(method)) {
            exchange.sendResponseHeaders(204, -1);
            return;
        }

        URI uri = exchange.getRequestURI();
        String path = uri.getPath();
        Map<String, String> query = parseQuery(uri.getRawQuery());

        try {
            if (path.equals("/api/health") && method.equals("GET")) {
                sendJson(exchange, 200, Map.of("status", "ok", "timestamp", System.currentTimeMillis()));
                return;
            }

            if (path.equals("/api/rooms") && method.equals("GET")) {
                sendJson(exchange, 200, Map.of("rooms", GAME.listRooms()));
                return;
            }

            if (path.equals("/api/rooms") && method.equals("POST")) {
                Map<String, Object> body = readJsonBody(exchange);
                String playerName = JsonUtil.getString(body, "playerName", "Player 1");
                String mode = JsonUtil.getString(body, "mode", "gomoku");
                int boardSize = JsonUtil.getInt(body, "boardSize", 15);
                int maxPlayers = JsonUtil.getInt(body, "maxPlayers", 2);
                sendJson(exchange, 201, GAME.createRoom(playerName, mode, boardSize, maxPlayers));
                return;
            }

            // Routes under /api/rooms/{code}...
            if (path.startsWith("/api/rooms/")) {
                String rest = path.substring("/api/rooms/".length());
                String[] parts = rest.split("/");
                String code = parts[0];

                if (parts.length == 1 && method.equals("GET")) {
                    sendJson(exchange, 200, GAME.getRoomState(code));
                    return;
                }

                if (parts.length == 2) {
                    String action = parts[1];
                    switch (action) {
                        case "join" -> {
                            if (!method.equals("POST")) break;
                            Map<String, Object> body = readJsonBody(exchange);
                            String name = JsonUtil.getString(body, "playerName", "Player");
                            sendJson(exchange, 200, GAME.joinRoom(code, name));
                            return;
                        }
                        case "start" -> {
                            if (!method.equals("POST")) break;
                            Map<String, Object> body = readJsonBody(exchange);
                            String playerId = JsonUtil.getString(body, "playerId", "");
                            sendJson(exchange, 200, GAME.startGame(code, playerId));
                            return;
                        }
                        case "wait" -> {
                            if (!method.equals("GET")) break;
                            long since = parseLong(query.get("since"), 0L);
                            sendJson(exchange, 200, GAME.waitForUpdate(code, since, 15000));
                            return;
                        }
                        case "move" -> {
                            if (!method.equals("POST")) break;
                            Map<String, Object> body = readJsonBody(exchange);
                            String playerId = JsonUtil.getString(body, "playerId", "");
                            int row = JsonUtil.getInt(body, "row", -1);
                            int col = JsonUtil.getInt(body, "col", -1);
                            sendJson(exchange, 200, GAME.makeMove(code, playerId, row, col));
                            return;
                        }
                        case "rematch" -> {
                            if (!method.equals("POST")) break;
                            Map<String, Object> body = readJsonBody(exchange);
                            String playerId = JsonUtil.getString(body, "playerId", "");
                            sendJson(exchange, 200, GAME.rematch(code, playerId));
                            return;
                        }
                        case "chat" -> {
                            if (!method.equals("POST")) break;
                            Map<String, Object> body = readJsonBody(exchange);
                            String playerId = JsonUtil.getString(body, "playerId", "");
                            String text = JsonUtil.getString(body, "text", "");
                            sendJson(exchange, 200, GAME.sendChat(code, playerId, text));
                            return;
                        }
                        case "leave" -> {
                            if (!method.equals("POST")) break;
                            Map<String, Object> body = readJsonBody(exchange);
                            String playerId = JsonUtil.getString(body, "playerId", "");
                            sendJson(exchange, 200, GAME.leaveRoom(code, playerId));
                            return;
                        }
                        default -> {}
                    }
                }
            }

            sendJson(exchange, 404, Map.of("error", "Endpoint not found: " + method + " " + path));
        } catch (NoSuchElementException e) {
            sendJson(exchange, 404, Map.of("error", e.getMessage()));
        } catch (SecurityException e) {
            sendJson(exchange, 403, Map.of("error", e.getMessage()));
        } catch (IllegalArgumentException e) {
            sendJson(exchange, 400, Map.of("error", e.getMessage()));
        } catch (IllegalStateException e) {
            sendJson(exchange, 409, Map.of("error", e.getMessage()));
        } catch (Exception e) {
            e.printStackTrace();
            sendJson(exchange, 500, Map.of("error", "Internal server error: " + e.getMessage()));
        }
    }

    private static void addCors(HttpExchange exchange) {
        var headers = exchange.getResponseHeaders();
        headers.set("Access-Control-Allow-Origin", "*");
        headers.set("Access-Control-Allow-Methods", "GET, POST, OPTIONS");
        headers.set("Access-Control-Allow-Headers", "Content-Type");
    }

    private static Map<String, Object> readJsonBody(HttpExchange exchange) throws IOException {
        try (InputStream is = exchange.getRequestBody()) {
            String raw = new String(is.readAllBytes(), StandardCharsets.UTF_8);
            return JsonUtil.parseObject(raw);
        }
    }

    private static void sendJson(HttpExchange exchange, int status, Object payload) throws IOException {
        byte[] bytes = JsonUtil.toJson(payload).getBytes(StandardCharsets.UTF_8);
        exchange.getResponseHeaders().set("Content-Type", "application/json; charset=utf-8");
        exchange.sendResponseHeaders(status, bytes.length);
        try (OutputStream os = exchange.getResponseBody()) {
            os.write(bytes);
        }
    }

    private static Map<String, String> parseQuery(String raw) {
        Map<String, String> map = new HashMap<>();
        if (raw == null || raw.isBlank()) return map;
        for (String pair : raw.split("&")) {
            int eq = pair.indexOf('=');
            if (eq > 0) {
                map.put(pair.substring(0, eq), pair.substring(eq + 1));
            }
        }
        return map;
    }

    private static long parseLong(String s, long def) {
        if (s == null) return def;
        try { return Long.parseLong(s.trim()); } catch (NumberFormatException e) { return def; }
    }
}
