# 윷놀이 프로젝트 코드 설명 (한글)

각 모듈이 어떤 역할을 하는지 이해하기 쉽게 정리했습니다.

---

## 1. 앱 진입 및 Firebase

### `lib/main.dart`
- **역할**: 앱이 실행될 때 가장 먼저 실행되는 진입점.
- **동작**: `Firebase.initializeApp()`으로 Firebase를 켠 뒤, `MultiProvider`로 전역 상태(Auth, Lobby, Room, Game)를 등록하고, `AuthProvider`의 `ensureLogin()`을 호출해 익명 로그인을 시도합니다.
- **주의**: `lib/firebase_options.dart`는 `dart run flutterfire_cli:flutterfire configure`로 생성해야 합니다. 그 전에는 실행 시 에러가 납니다.

### `lib/app.dart`
- **역할**: MaterialApp과 테마, 라우트 설정.
- **라우트**: `/` → Auth, `/lobby` → 로비, `/room` → 대기방(roomId 필요), `/game` → 게임(roomId 필요).

---

## 2. 공통 설정 (core)

### `lib/core/constants.dart`
- 턴 제한 시간(15초), 윷판 노드 수(29), 말 개수(4), 방 인원(2~4), 윷가락 확률(배 60% / 등 40%), 빽도 윷가락 인덱스 등 **게임 규칙 관련 숫자**를 한 곳에 모아 둔 파일입니다.

### `lib/core/theme.dart`
- **한국 전통 느낌**을 위한 색상 정의. 나무/대지 계열(woodDark, woodLight 등), 강조색(진한 갈색·남색), 말 색(차분한 파랑·초록·금·갈색). **쨍한 빨간색은 사용하지 않습니다.**

### `lib/core/routes.dart`
- 화면 경로 이름 문자열(`/auth`, `/lobby`, `/room`, `/game`)을 상수로 정의해 오타를 줄이고 수정을 쉽게 합니다.

---

## 3. 데이터·모델 (data)

### `lib/data/models/room.dart`
- **RoomModel**: 방 하나의 정보. id, 제목, 최대/현재 인원, 게임 모드(개인/팀), 방장 uid, 참가자 uid 목록, 캐릭터 선택 맵, 게임 시작 여부. Firestore 문서와 맞춰 사용합니다.

### `lib/data/models/yut_result.dart`
- **YutResultType**: 도(1), 개(2), 걸(3), 윷(4), 모(5), 빽도(-1) enum.
- **YutResult**: 어떤 타입이 나왔는지, 4개 윷가락 각각 평평/둥근 결과(sticks)를 담습니다. 화면 표시·저장용.

### `lib/data/models/game_state.dart`
- **PiecePosition**: 말 한 개의 위치(노드 인덱스, 골인 여부).
- **TeamPieces**: 한 팀(또는 한 사람)의 말 4개 위치.
- **TurnInfo**: 현재 턴 인덱스, 던지는 유저 uid, 추가 기회 여부, 턴 시작 시각(타이머용).
- **GameState**: 방 id, 게임 모드, 턴 순서(turnOrder), 전체 말 위치(allPieces), 현재 턴, 마지막 윷 결과, 승자 uid.

### `lib/data/services/firebase_service.dart`
- **역할**: Firebase Auth·Firestore를 직접 호출하는 계층.
- **익명 로그인**: `signInAnonymously()`, 이미 로그인돼 있으면 그대로 반환.
- **방**: `createRoom`(방 생성), `joinRoom`/`leaveRoom`, `watchRooms`(로비 목록 스트림), `watchRoom`(한 방 스트림), `updateCharacterSelection`, `startGame`(gameStarted=true + games 컬렉션에 게임 문서 생성).
- **게임**: `watchGame`(게임 상태 스트림), `updateGameState`(말 위치·턴·윷 결과·승자 갱신).
- **팀전**: `startGame`에서 4인 팀일 때 턴 순서를 A→B→A→B로 넣습니다(0,2번 = A팀, 1,3번 = B팀).

### `lib/data/repositories/*.dart`
- **AuthRepository**: 익명 로그인만 담당.
- **RoomRepository**: 방 만들기/입장/퇴장/목록/캐릭터 선택/게임 시작을 FirebaseService에 맡깁니다.
- **GameRepository**: 게임 상태 읽기·쓰기를 FirebaseService에 맡깁니다.

---

## 4. 게임 규칙·로직 (features/game/logic)

### `lib/features/game/logic/board_graph.dart`
- **역할**: 정석 윷판의 **29개 노드와 이동 경로** 정의.
- **nextNodes**: 각 노드에서 “한 칸 앞”으로 갈 수 있는 노드(들). 5·10·19번은 분기(모서리). 직진 시에는 리스트의 첫 번째 노드를 사용.
- **prevNode**: 한 칸 뒤로 갈 때 쓰는 노드(빽도 등).
- **backDoStartToNode**: 시작점(0)에서 빽도가 나왔을 때 이동하는 노드(27 = 출구 직전).

### `lib/features/game/logic/yut_engine.dart`
- **역할**: 윷 던지기 확률과 말 이동·업기·잡기 계산.
- **throwYut()**: 4개 윷가락을 각각 60%(배)/40%(등)로 던져, 평평한 개수로 도/개/걸/윷/모, 1개일 때 특수 윷가락이면 빽도.
- **movePiece(from, step)**: from 노드에서 step만큼 전진한 노드 반환. step이 음수(빽도)면 시작점일 때 27로, 아니면 한 칸 뒤로.
- **getStackedPieceIndices**: 같은 팀 말이 같은 칸에 있으면 업기(같이 이동)할 말 인덱스.
- **getCapturedPieces**: 도착 칸에 상대 말이 있으면 잡기(상대 말을 0으로 보냄).

### `lib/features/game/logic/turn_timer.dart`
- **역할**: 턴당 15초 타이머. 1초마다 `onTick(남은 초)` 호출, 0이 되면 `onTimeout()` 호출 후 정지. 시간 초과 시 GameProvider에서 AI가 윷 던지고 말을 랜덤으로 움직이게 합니다.

---

## 5. 상태 관리 (providers)

### `lib/providers/auth_provider.dart`
- 익명 로그인 시도, 성공 시 uid 보유, 실패 시 에러 메시지. 로비 진입 전에 `ensureLogin()` 한 번 호출.

### `lib/providers/lobby_provider.dart`
- `subscribeRooms()`: 방 목록 실시간 구독.
- `createRoom()`: 최대 인원·게임 모드 설정 후 방 생성.
- `joinRoom()`: 기존 방 입장.

### `lib/providers/room_provider.dart`
- `subscribeRoom(roomId)`: 해당 방 실시간 구독.
- `selectCharacter()`: 캐릭터 선택(중복은 Firestore/UI에서 비활성화).
- `startGame()`: 방장만 호출 가능, 최소 인원 체크 후 게임 시작.
- `leaveRoom()`: 방 나가기.

### `lib/providers/game_provider.dart`
- **역할**: 게임 진행·턴·윷 던지기·말 이동·타이머·자동 플레이.
- `subscribeGame(roomId)`: 게임 상태 스트림 구독, 내 턴이면 15초 타이머 시작.
- **팀전**: `_teamIndexFromTurnIndex()`로 turnIndex → teamIndex 매핑(4인 팀일 때 turnIndex % 2).
- `throwYut()`: 윷 던지기 후, 이동 가능한 말이 없으면 턴만 넘기고, 하나면 자동 이동, 여러 개면 lastYutResult만 저장해 두고 UI에서 말 선택 대기.
- `movePiece()`: 사용자가 고른 말을 지정한 노드로 이동, 업기·잡기 반영, 윷/모/잡기 시 추가 기회, 4개 골인 시 승자 기록.
- `_onTurnTimeout()`: 15초 초과 시 AI가 윷 던지고 이동 가능한 말 중 하나를 랜덤으로 이동(탈주 대비).

---

## 6. 화면 (features)

### `lib/features/auth/auth_screen.dart`
- 로딩 중이면 “로그인 중...”, 에러면 “다시 시도” 버튼, 로그인 성공 시 로비로 `pushReplacementNamed(AppRoutes.lobby)`.

### `lib/features/lobby/lobby_screen.dart`
- 방 목록 표시, “방 만들기” 버튼 → 다이얼로그에서 제목·최대 인원·게임 모드 선택 후 방 생성하고 해당 방 대기방으로 이동.
- 방 항목 탭 시 `joinRoom()` 후 대기방으로 이동.

### `lib/features/room/room_waiting_screen.dart`
- 방 제목·인원·모드 표시, 캐릭터 4개 중 선택(이미 선택된 것은 Lock 표시). 방장만 “게임 시작” 버튼 표시, 시작 시 게임 화면으로 전환.

### `lib/features/game/game_screen.dart`
- 윷판(YutBoard), 턴·승패 문구, 마지막 윷 결과(도/개/걸/윷/모/빽도 + 윷가락 4개 표시).
- 내 턴이고 아직 윷을 안 던졌으면 “윷 던지기” 버튼.
- 던진 뒤 이동 가능한 말이 있으면 “말 1 → N번” 같은 칩으로 선택, 선택 시 `game.movePiece(roomId, turnIndex, pieceIndex, toNode)` 호출.
- 15초 타이머는 AppBar에 표시.

---

## 7. 윷판·위젯

### `lib/features/game/board/board_path.dart`
- 화면 크기에 맞춰 29개 노드의 **화면 좌표(Offset)** 를 계산. 원/사각형 형태로 배치.

### `lib/features/game/board/yut_board.dart`
- CustomPaint로 노드 원 그리기 + 각 팀 말을 색별로 원으로 표시. 선택된 말은 테두리 강조.

### `lib/widgets/wood_card.dart`
- 나무 느낌의 카드(배경색·테두리·InkWell). 로비·대기방 카드에 사용.

### `lib/widgets/yut_stick_widget.dart`
- 윷가락 한 개 표시(평평/둥근, 빽도 마크).

---

## 8. 실행 방법

1. Flutter 설치 후 프로젝트 폴더에서:
   - `flutter pub get`
   - `dart run flutterfire_cli:flutterfire configure` (Firebase 프로젝트 연결 후 `lib/firebase_options.dart` 생성)
2. Firebase 콘솔에서 Anonymous Auth, Firestore 사용 설정.
3. `flutter run -d chrome` (웹) 또는 `flutter run` (기본 디바이스).

이 구조와 파일들이 **익명 로그인 → 로비 → 방 만들기/입장 → 대기방(캐릭터 선택) → 게임(윷판·15초 턴·정석 규칙)** 까지 이어지도록 되어 있습니다.
