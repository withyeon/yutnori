# 윷놀이(Yutnori) 프로젝트 폴더 구조 설명

## 전체 구조

```
yutnori/
├── lib/
│   ├── main.dart                 # 앱 진입점, Firebase 초기화
│   ├── app.dart                  # MaterialApp, 테마, 라우팅
│   │
│   ├── core/                     # 공통 설정·상수
│   │   ├── constants.dart        # 게임 상수(노드 수, 턴 제한 시간 등)
│   │   ├── theme.dart            # 한국 전통 테마(나무 질감, 차분한 색)
│   │   └── routes.dart           # 화면 경로 이름
│   │
│   ├── data/                     # 데이터·모델·Firebase 연동
│   │   ├── models/               # 도메인 모델
│   │   │   ├── room.dart         # 방 정보
│   │   │   ├── game_state.dart   # 게임 상태(말 위치, 턴 등)
│   │   │   └── yut_result.dart   # 윷 결과(도/개/걸/윷/모/빽도)
│   │   ├── repositories/         # 방/게임 CRUD
│   │   │   ├── auth_repository.dart
│   │   │   ├── room_repository.dart
│   │   │   └── game_repository.dart
│   │   └── services/             # Firebase 직접 호출
│   │       └── firebase_service.dart
│   │
│   ├── features/                 # 기능별 화면·로직
│   │   ├── auth/                 # 로그인(익명)
│   │   │   └── auth_screen.dart
│   │   ├── lobby/                # 로비(방 목록, 방 만들기)
│   │   │   └── lobby_screen.dart
│   │   ├── room/                 # 대기방(캐릭터 선택, 시작)
│   │   │   └── room_waiting_screen.dart
│   │   └── game/                 # 윷판 게임
│   │       ├── game_screen.dart
│   │       ├── board/            # 윷판 UI
│   │       │   ├── yut_board.dart
│   │       │   └── board_path.dart
│   │       └── logic/            # 정석 규칙 로직
│   │           ├── yut_engine.dart
│   │           ├── board_graph.dart
│   │           └── turn_timer.dart
│   │
│   ├── providers/                # Provider 상태
│   │   ├── auth_provider.dart
│   │   ├── lobby_provider.dart
│   │   ├── room_provider.dart
│   │   └── game_provider.dart
│   │
│   └── widgets/                  # 공통 위젯
│       ├── wood_card.dart        # 나무 질감 카드
│       └── yut_stick_widget.dart # 윷가락 표시
│
├── web/                          # 웹 빌드 설정
│   ├── index.html
│   └── manifest.json
├── pubspec.yaml
└── PROJECT_STRUCTURE.md          # 이 파일
```

## 각 폴더 역할 (한글 요약)

| 폴더/파일 | 역할 |
|-----------|------|
| **core** | 앱 전역에서 쓰는 상수, 테마(색·나무 느낌), 라우트 이름 |
| **data/models** | 방, 게임 상태, 윷 결과 등 데이터 형태 정의 |
| **data/repositories** | 로그인, 방 만들기/입장/목록, 게임 상태 저장·불러오기 |
| **data/services** | Firebase Auth, Firestore 호출 래퍼 |
| **features/auth** | 익명 로그인 후 로비로 진입 |
| **features/lobby** | 방 목록 표시, 방 만들기(인원·개인/팀전), 방 입장 |
| **features/room** | 대기방, 캐릭터 선택(중복 불가), 방장의 게임 시작 |
| **features/game** | 윷판 화면, 29노드 이동, 턴 타이머, 정석 규칙(윷/모/빽도/업기 등) |
| **providers** | 로그인 여부, 로비/방/게임 상태를 화면과 연동 |
| **widgets** | 나무 카드, 윷가락 등 공통 UI |

이 구조대로 코드를 채우면, Firebase 익명 로그인 → 로비 → 방 입장 → 대기방(캐릭터 선택) → 게임(윷판) 흐름이 한 번에 연결됩니다.
