# GridClash — Multiplayer Five in a Row & Tic-Tac-Toe

A real-time multiplayer board game built with **Flutter** (client) and **Java** (zero-dependency HTTP server). Supports **2 to 4 players** on customizable boards, live room browser, instant turn synchronization via long-polling, win-line highlighting, persistent round scoreboard, rematch support, and in-game chat.

## Project Structure

```text
FiveInARowMultiplayer/
├── server/                       # Java 21+ backend (no external libraries needed)
│   ├── pom.xml                   # Optional Maven project file
│   └── src/main/java/com/game/
│       ├── Main.java             # HTTP server, routes, and CORS handling
│       ├── GameService.java      # Thread-safe room manager & win/draw logic
│       ├── GameModels.java       # Room, Player, ChatMessage models
│       └── JsonUtil.java         # Zero-dependency JSON parser/serializer
├── app/                          # Flutter multiplatform client (Web, Windows, Android)
│   └── lib/
│       ├── main.dart             # App entry point
│       ├── theme/app_theme.dart  # Dark modern theme
│       ├── models/game_models.dart
│       ├── services/game_api.dart
│       └── screens/
│           ├── home_screen.dart  # Create / join / browse rooms + server config
│           ├── lobby_screen.dart # Room code sharing & player slots
│           └── game_screen.dart  # Live board, scoreboard, win banner & chat
├── screenshots/                  # Captured PNG screenshots from the app
├── FiveInARow_Screenshots.pdf    # PDF deliverable with app screenshots
├── FiveInARow_SourceCode.zip     # Zip deliverable containing the source code
├── run_server.bat                # Double-click to compile & start the Java server
├── run_app_web.bat               # Double-click to run Flutter app in Chrome
└── run_app_windows.bat           # Double-click to run Flutter app on Windows
```

## How to Run (Easy 2-Step Guide)

### Step 1: Start the Java Backend Server
Double-click **`run_server.bat`** (or run manually in PowerShell/CMD):
```bat
cd server
mkdir bin
javac -d bin src\main\java\com\game\*.java
java -cp bin com.game.Main 8090
```
You should see:
`GridClash Java Server is running! Local URL: http://localhost:8090`

Keep that terminal window open while playing.

### Step 2: Start the Flutter Game App
Double-click **`run_app_web.bat`** to open in Chrome (or **`run_app_windows.bat`** for Windows desktop).

Or run manually:
```bat
cd app
flutter pub get
flutter run -d chrome
```

### How to Play Multiplayer (2–4 Players)
- **Same computer:** Open a second browser tab/window to the same app URL (or launch a second app window).
  1. Player 1 enters a nickname, picks **Five in a Row** (11×11 or 15×15, 2–4 players) or **Tic-Tac-Toe** (3×3, 2 players), and clicks **Create & Host Room**.
  2. Player 2 (and optionally 3 & 4) enters a nickname and either enters the 5-letter **Room Code** or clicks **Join** in the **Open Rooms** list.
  3. The match starts automatically when the room fills, or the host can click **Start Match** once at least 2 players have joined.
- **Different devices on the same Wi-Fi (LAN):**
  1. Find the host computer's local IP address using `ipconfig` (e.g., `192.168.1.25`).
  2. In the Flutter app, click the **Server Status pill** (top-right on the home screen).
  3. Set the Server URL to `http://192.168.1.25:8090` and click **Save & Connect**.
  4. Make sure Windows Firewall allows inbound connections on TCP port `8090`.

## Screenshots

### Home Screen & Waiting Lobby
| Home Screen (Create / Join / Browse Rooms) | Waiting Lobby (Shareable Room Code) |
|---|---|
| ![Home Screen](screenshots/01_home_screen.png) | ![Waiting Lobby](screenshots/02_waiting_lobby.png) |

### Five in a Row (Gomoku • 2–4 Players)
| 3-Player Match Start | Mid-Game & Live Chat | 5-in-a-Row Victory |
|---|---|---|
| ![3-Player Start](screenshots/03_3player_gomoku_start.png) | ![Gomoku Mid-Game](screenshots/04_gomoku_midgame.png) | ![Gomoku Victory](screenshots/05_gomoku_victory.png) |

### Tic-Tac-Toe (Classic 3×3 • 2 Players)
| Active Match | Diagonal Win & Rematch |
|---|---|
| ![Tic-Tac-Toe Mid-Game](screenshots/06_tictactoe_midgame.png) | ![Tic-Tac-Toe Victory](screenshots/07_tictactoe_victory.png) |

## Features
- **Two game modes:** Five in a Row (Gomoku, 11×11 or 15×15) and classic Tic-Tac-Toe (3×3)
- **2–4 player support** with distinct symbols & colors (`X`, `O`, `▲`, `■`)
- **Authoritative Java server** with turn validation, bounds checks, draw detection, and 4-direction winning line detection
- **Real-time updates** via HTTP long-polling (`GET /api/rooms/{code}/wait?since={version}`)
- **Room browser** & shareable 5-character room codes with one-click copy
- **Live scoreboard** & instant **Play Rematch** (rotates starting player)
- **In-game chat** with quick reaction chips (`GLHF!`, `Nice move!`, `GG!`, `Rematch?`)
- **Configurable server URL** for localhost or LAN Wi-Fi multiplayer

## REST API Endpoints
| Method | Path | Description |
|--------|------|-------------|
| `GET` | `/api/health` | Check server status |
| `GET` | `/api/rooms` | List all active rooms |
| `POST` | `/api/rooms` | Create a new room |
| `POST` | `/api/rooms/{code}/join` | Join a room by code |
| `POST` | `/api/rooms/{code}/start` | Host starts match early |
| `GET` | `/api/rooms/{code}` | Fetch current room state |
| `GET` | `/api/rooms/{code}/wait?since=N` | Long-poll for next state update |
| `POST` | `/api/rooms/{code}/move` | Place a mark at `(row, col)` |
| `POST` | `/api/rooms/{code}/rematch` | Start the next round |
| `POST` | `/api/rooms/{code}/chat` | Send a room chat message |
| `POST` | `/api/rooms/{code}/leave` | Leave the room |
