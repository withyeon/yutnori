import 'package:material_ui/material_ui.dart';
import 'package:yut_engine/yut_engine.dart';

import '../../online/backend.dart';
import '../../widgets/rule_options.dart';
import 'room_screen.dart';

/// 방 코드로 들어가거나 새 방을 만드는 화면.
class OnlineLobbyScreen extends StatefulWidget {
  const OnlineLobbyScreen({super.key, required this.backend});
  final GameBackend backend;

  @override
  State<OnlineLobbyScreen> createState() => _OnlineLobbyScreenState();
}

class _OnlineLobbyScreenState extends State<OnlineLobbyScreen> {
  final _name = TextEditingController(text: '손님');
  final _code = TextEditingController();
  int _maxPlayers = 2;
  bool _teamMode = false;
  RuleSet _rules = const RuleSet();
  bool _working = false;

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    super.dispose();
  }

  String get _playerName {
    final name = _name.text.trim();
    return name.isEmpty ? '손님' : name;
  }

  Future<void> _enter(Future<Room> Function() request) async {
    if (_working) return;
    setState(() => _working = true);
    try {
      final room = await request();
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => RoomScreen(backend: widget.backend, initial: room),
        ),
      );
    } on BackendException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  void _join() {
    final code = _code.text.trim().toUpperCase();
    if (code.isEmpty) return;
    _enter(() => widget.backend.joinRoom(code, _playerName));
  }

  void _create() {
    _enter(
      () => widget.backend.createRoom(
        name: _playerName,
        rules: _rules,
        maxPlayers: _maxPlayers,
        teamMode: _teamMode && _maxPlayers == 4,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('온라인 친구 방')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const SectionHeading('내 이름'),
                TextField(
                  controller: _name,
                  maxLength: 10,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    counterText: '',
                  ),
                ),
                const SectionHeading('코드로 들어가기'),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _code,
                        maxLength: 6,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          hintText: '방 코드 6자리',
                          counterText: '',
                        ),
                        onSubmitted: (_) => _join(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: _working ? null : _join,
                      child: const Text('들어가기'),
                    ),
                  ],
                ),
                const Divider(height: 40),
                const SectionHeading('새 방 만들기'),
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 2, label: Text('2명')),
                    ButtonSegment(value: 3, label: Text('3명')),
                    ButtonSegment(value: 4, label: Text('4명')),
                  ],
                  selected: {_maxPlayers},
                  onSelectionChanged: (v) =>
                      setState(() => _maxPlayers = v.first),
                ),
                if (_maxPlayers == 4)
                  SwitchListTile(
                    title: const Text('2대2 팀전'),
                    subtitle: const Text('들어온 순서대로 청·홍·청·홍 팀'),
                    value: _teamMode,
                    onChanged: (v) => setState(() => _teamMode = v),
                  ),
                const SectionHeading('한 차례 제한 시간'),
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 20, label: Text('20초')),
                    ButtonSegment(value: 30, label: Text('30초')),
                    ButtonSegment(value: 60, label: Text('60초')),
                  ],
                  selected: {_rules.turnSeconds},
                  onSelectionChanged: (v) => setState(
                    () => _rules = _rules.copyWith(turnSeconds: v.first),
                  ),
                ),
                RuleOptions(
                  rules: _rules,
                  onChanged: (r) => setState(() => _rules = r),
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: _working ? null : _create,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 6),
                    child: Text('방 만들기', style: TextStyle(fontSize: 18)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
