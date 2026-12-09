-- 윷놀이 온라인 친구 방.
--
-- 테이블은 API에 노출되지 않는 yutnori 스키마에 두고, 앱은 public의 yut_* 함수로만
-- 읽고 쓴다. 로그인은 쓰지 않는다. 기기가 만든 비밀 값(p_secret)의 해시가 사용자
-- ID이고, 함수가 그 값으로 차례와 방장을 확인한다. 윷 결과는 서버가 정한다.

create schema if not exists yutnori;

create table yutnori.rooms (
  code text primary key,
  host_uid text not null,
  rules jsonb not null,
  max_players int not null check (max_players between 2 and 4),
  team_mode boolean not null default false,
  players jsonb not null default '[]'::jsonb,
  started boolean not null default false,
  created_at timestamptz not null default now()
);

create table yutnori.games (
  code text primary key references yutnori.rooms (code) on delete cascade,
  version int not null default 0,
  state jsonb not null,
  last_action jsonb,
  deadline timestamptz,
  updated_at timestamptz not null default now()
);

-- 정책을 하나도 두지 않아 API 역할은 테이블을 직접 읽거나 쓸 수 없다.
alter table yutnori.rooms enable row level security;
alter table yutnori.games enable row level security;

-- ---------------------------------------------------------------------------
-- 내부 함수
-- ---------------------------------------------------------------------------

create function yutnori.uid_of(p_secret text) returns text
language plpgsql immutable set search_path = '' as $$
begin
  if p_secret is null or length(p_secret) < 32 then
    raise exception '잘못된 요청입니다';
  end if;
  return left(encode(sha256(convert_to(p_secret, 'UTF8')), 'hex'), 32);
end $$;

create function yutnori.room_json(r yutnori.rooms) returns jsonb
language sql stable set search_path = '' as $$
  select jsonb_build_object(
    'code', r.code,
    'hostUid', r.host_uid,
    'rules', r.rules,
    'maxPlayers', r.max_players,
    'teamMode', r.team_mode,
    'players', r.players,
    'started', r.started
  )
$$;

create function yutnori.game_json(g yutnori.games) returns jsonb
language sql stable set search_path = '' as $$
  select jsonb_build_object(
    'version', g.version,
    'state', g.state,
    'lastAction', g.last_action,
    'deadline', to_char(g.deadline at time zone 'utc', 'YYYY-MM-DD"T"HH24:MI:SS.MS"Z"')
  )
$$;

-- 방 채널에 "바뀌었다"는 신호만 보낸다. 내용은 기기가 yut_snapshot으로 다시 읽는다.
create function yutnori.notify(p_code text) returns void
language plpgsql set search_path = '' as $$
begin
  perform realtime.send(jsonb_build_object('code', p_code), 'changed', 'yut:' || p_code, false);
exception when others then
  -- 신호를 못 보내도 기기가 주기적으로 다시 읽으므로 요청은 실패시키지 않는다.
  null;
end $$;

create function yutnori.deadline_for(p_state jsonb) returns timestamptz
language sql stable set search_path = '' as $$
  select case
    when (p_state -> 'rules' ->> 'turnSeconds')::int > 0 and p_state ->> 'phase' <> 'finished'
      then now() + make_interval(secs => (p_state -> 'rules' ->> 'turnSeconds')::int)
  end
$$;

create function yutnori.seat_of(p_players jsonb, p_uid text) returns int
language sql immutable set search_path = '' as $$
  select (ord - 1)::int
  from jsonb_array_elements(p_players) with ordinality as t (p, ord)
  where p ->> 'uid' = p_uid
  limit 1
$$;

-- 윷을 던져 상태에 반영한다. 엔진(packages/yut_engine)의 던지기 처리와 같아야 한다.
create function yutnori.apply_throw(p_state jsonb, out new_state jsonb, out action jsonb)
language plpgsql volatile set search_path = '' as $$
declare
  rules jsonb := p_state -> 'rules';
  -- 윷가락 하나가 배를 보일 확률 60%. 첫 번째가 빽도 표시가 있는 윷가락이다.
  flats boolean[] := array[random() < 0.6, random() < 0.6, random() < 0.6, random() < 0.6];
  flat_count int;
  result text;
  throws_left int := (p_state ->> 'throwsLeft')::int - 1;
  pending jsonb := p_state -> 'pending';
  seat int := (p_state ->> 'seat')::int;
  seats int := jsonb_array_length(p_state -> 'seatTeams');
  team jsonb;
  movable boolean;
begin
  select count(*) into flat_count from unnest(flats) as f where f;

  if (rules ->> 'nak')::boolean and random() < (rules ->> 'nakChance')::float8 then
    result := null;
  else
    result := case flat_count
      when 0 then 'mo'
      when 1 then case when (rules ->> 'backDo')::boolean and flats[1] then 'backDo' else 'do_' end
      when 2 then 'gae'
      when 3 then 'geol'
      else 'yut'
    end;
  end if;

  if result is not null then
    pending := pending || to_jsonb(result);
    if result in ('yut', 'mo') then
      throws_left := throws_left + 1;
    end if;
  end if;
  action := jsonb_build_object('type', 'throw', 'result', result, 'flats', to_jsonb(flats));

  if throws_left > 0 then
    new_state := p_state || jsonb_build_object(
      'throwsLeft', throws_left, 'pending', pending, 'phase', 'throwing');
    return;
  end if;

  if jsonb_array_length(pending) > 0 then
    team := p_state -> 'teams' -> ((p_state -> 'seatTeams' ->> seat)::int);
    -- 앞으로 가는 결과는 늘 쓸 수 있다. 빽도만 남았으면 판에 말이 있어야 한다.
    movable := exists (select 1 from jsonb_array_elements_text(pending) as e where e <> 'backDo')
      or jsonb_array_length(team -> 'stacks') > 0
      or ((team ->> 'home')::int > 0 and rules ->> 'backDoWithoutPiece' = 'asDo');
    if movable then
      new_state := p_state || jsonb_build_object(
        'throwsLeft', 0, 'pending', pending, 'phase', 'moving');
      return;
    end if;
  end if;

  new_state := p_state || jsonb_build_object(
    'seat', (seat + 1) % seats, 'phase', 'throwing', 'throwsLeft', 1, 'pending', '[]'::jsonb);
end $$;

-- 기기가 계산해 보낸 이동 결과가 말이 되는지 본다. 규칙 전체를 다시 계산하지는
-- 않고, 조작으로 만들 수 없는 상태(말 개수, 차례, 승리 조건)만 걸러 낸다.
create function yutnori.check_move(p_old jsonb, p_new jsonb) returns void
language plpgsql immutable set search_path = '' as $$
declare
  pieces int := (p_old -> 'rules' ->> 'pieceCount')::int;
  seats int := jsonb_array_length(p_old -> 'seatTeams');
  team_count int := jsonb_array_length(p_old -> 'teams');
  old_seat int := (p_old ->> 'seat')::int;
  new_seat int;
  mover int := (p_old -> 'seatTeams' ->> old_seat)::int;
  old_pending int := jsonb_array_length(p_old -> 'pending');
  new_pending int;
  phase text := p_new ->> 'phase';
  t jsonb;
  old_t jsonb;
  on_board int;
begin
  if p_new is null
    or p_new -> 'rules' is distinct from p_old -> 'rules'
    or p_new -> 'seatTeams' is distinct from p_old -> 'seatTeams'
    or jsonb_typeof(p_new -> 'teams') <> 'array'
    or jsonb_array_length(p_new -> 'teams') <> team_count
    or jsonb_typeof(p_new -> 'pending') <> 'array'
    or phase is null or phase not in ('throwing', 'moving', 'finished') then
    raise exception '둘 수 없는 수입니다';
  end if;

  new_seat := (p_new ->> 'seat')::int;
  new_pending := jsonb_array_length(p_new -> 'pending');
  if new_seat < 0 or new_seat >= seats
    or (p_new ->> 'throwsLeft')::int < 0
    or (p_new ->> 'throwsLeft')::int > (p_old ->> 'throwsLeft')::int + 1 then
    raise exception '둘 수 없는 수입니다';
  end if;

  for i in 0 .. team_count - 1 loop
    t := p_new -> 'teams' -> i;
    old_t := p_old -> 'teams' -> i;
    select coalesce(sum((s ->> 'count')::int), 0) into on_board
      from jsonb_array_elements(t -> 'stacks') as s;
    if (t ->> 'home')::int < 0 or (t ->> 'finished')::int < 0
      or (t ->> 'home')::int + (t ->> 'finished')::int + on_board <> pieces then
      raise exception '둘 수 없는 수입니다';
    end if;
    if i <> mover and (
      (t ->> 'finished')::int <> (old_t ->> 'finished')::int
      or (t ->> 'home')::int < (old_t ->> 'home')::int) then
      raise exception '둘 수 없는 수입니다';
    end if;
  end loop;

  if phase = 'finished' then
    if (p_new ->> 'winner')::int is distinct from mover
      or (p_new -> 'teams' -> mover ->> 'finished')::int <> pieces then
      raise exception '둘 수 없는 수입니다';
    end if;
  else
    if p_new ->> 'winner' is not null then
      raise exception '둘 수 없는 수입니다';
    end if;
    if new_seat = old_seat then
      -- 같은 차례가 이어지면 결과 하나를 쓴 것이다.
      if new_pending <> old_pending - 1 then
        raise exception '둘 수 없는 수입니다';
      end if;
    elsif new_seat <> (old_seat + 1) % seats or new_pending <> 0 or phase <> 'throwing' then
      raise exception '둘 수 없는 수입니다';
    end if;
  end if;
end $$;

create function yutnori.save_game(p_code text, p_version int, p_state jsonb, p_action jsonb)
returns void
language plpgsql set search_path = '' as $$
begin
  update yutnori.games
    set version = p_version,
        state = p_state,
        last_action = p_action,
        deadline = yutnori.deadline_for(p_state),
        updated_at = now()
    where code = p_code;
  perform yutnori.notify(p_code);
end $$;

-- ---------------------------------------------------------------------------
-- 앱이 부르는 함수
-- ---------------------------------------------------------------------------

-- 방 코드를 아는 사람은 방과 판을 읽을 수 있다.
create function public.yut_snapshot(p_code text) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'room', (select yutnori.room_json(r) from yutnori.rooms r where r.code = upper(p_code)),
    'game', (select yutnori.game_json(g) from yutnori.games g where g.code = upper(p_code)),
    'now', to_char(now() at time zone 'utc', 'YYYY-MM-DD"T"HH24:MI:SS.MS"Z"')
  )
$$;

create function public.yut_create_room(
  p_secret text, p_name text, p_rules jsonb, p_max_players int, p_team_mode boolean
) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  v_uid text := yutnori.uid_of(p_secret);
  v_name text := left(btrim(coalesce(p_name, '')), 10);
  v_rules jsonb;
  v_code text;
  v_room yutnori.rooms;
  chars constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
begin
  if p_max_players is null or p_max_players < 2 or p_max_players > 4 then
    raise exception '정원은 2~4명입니다';
  end if;
  if coalesce(p_team_mode, false) and p_max_players <> 4 then
    raise exception '팀전은 4명이어야 합니다';
  end if;
  if v_name = '' then
    v_name := '손님';
  end if;

  -- 받은 값을 그대로 믿지 않고 형과 범위를 맞춰 다시 만든다.
  v_rules := jsonb_build_object(
    'pieceCount', least(4, greatest(1, (p_rules ->> 'pieceCount')::int)),
    'backDo', (p_rules ->> 'backDo')::boolean,
    'backDoWithoutPiece',
      case when p_rules ->> 'backDoWithoutPiece' = 'asDo' then 'asDo' else 'discard' end,
    'nak', (p_rules ->> 'nak')::boolean,
    'nakChance', least(0.5, greatest(0, (p_rules ->> 'nakChance')::float8)),
    'stackCaptureBonus', (p_rules ->> 'stackCaptureBonus')::boolean,
    'turnSeconds', least(300, greatest(10, (p_rules ->> 'turnSeconds')::int))
  );
  if v_rules::text like '%null%' then
    raise exception '규칙 값이 잘못됐습니다';
  end if;

  -- 하루 넘은 방은 지운다.
  delete from yutnori.rooms where created_at < now() - interval '1 day';

  loop
    select string_agg(substr(chars, 1 + floor(random() * length(chars))::int, 1), '')
      into v_code from generate_series(1, 6);
    exit when not exists (select 1 from yutnori.rooms where code = v_code);
  end loop;

  insert into yutnori.rooms (code, host_uid, rules, max_players, team_mode, players)
    values (v_code, v_uid, v_rules, p_max_players, coalesce(p_team_mode, false),
      jsonb_build_array(jsonb_build_object('uid', v_uid, 'name', v_name)))
    returning * into v_room;
  return yutnori.room_json(v_room);
end $$;

create function public.yut_join_room(p_secret text, p_code text, p_name text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  v_uid text := yutnori.uid_of(p_secret);
  v_name text := left(btrim(coalesce(p_name, '')), 10);
  v_room yutnori.rooms;
begin
  select * into v_room from yutnori.rooms where code = upper(p_code) for update;
  if not found then
    raise exception '방을 찾을 수 없습니다';
  end if;
  -- 이미 들어와 있으면 그대로 돌려준다(다시 접속).
  if yutnori.seat_of(v_room.players, v_uid) is not null then
    return yutnori.room_json(v_room);
  end if;
  if v_room.started then
    raise exception '이미 시작한 방입니다';
  end if;
  if jsonb_array_length(v_room.players) >= v_room.max_players then
    raise exception '방이 가득 찼습니다';
  end if;
  if v_name = '' then
    v_name := '손님';
  end if;
  update yutnori.rooms
    set players = players || jsonb_build_array(jsonb_build_object('uid', v_uid, 'name', v_name))
    where code = v_room.code
    returning * into v_room;
  perform yutnori.notify(v_room.code);
  return yutnori.room_json(v_room);
end $$;

create function public.yut_leave_room(p_secret text, p_code text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_uid text := yutnori.uid_of(p_secret);
  v_room yutnori.rooms;
  v_rest jsonb;
begin
  select * into v_room from yutnori.rooms where code = upper(p_code) for update;
  if not found or v_room.started or yutnori.seat_of(v_room.players, v_uid) is null then
    return;
  end if;
  select coalesce(jsonb_agg(p order by ord), '[]'::jsonb) into v_rest
    from jsonb_array_elements(v_room.players) with ordinality as t (p, ord)
    where p ->> 'uid' <> v_uid;
  if jsonb_array_length(v_rest) = 0 then
    delete from yutnori.rooms where code = v_room.code;
  else
    update yutnori.rooms
      set players = v_rest,
          host_uid = case when host_uid = v_uid then v_rest -> 0 ->> 'uid' else host_uid end
      where code = v_room.code;
  end if;
  perform yutnori.notify(v_room.code);
end $$;

create function public.yut_start_game(p_secret text, p_code text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_uid text := yutnori.uid_of(p_secret);
  v_room yutnori.rooms;
  v_count int;
  v_seat_teams jsonb;
  v_teams jsonb;
  v_state jsonb;
begin
  select * into v_room from yutnori.rooms where code = upper(p_code) for update;
  if not found then
    raise exception '방을 찾을 수 없습니다';
  end if;
  if v_room.host_uid <> v_uid then
    raise exception '방장만 시작할 수 있습니다';
  end if;
  if v_room.started then
    return;
  end if;
  v_count := jsonb_array_length(v_room.players);
  if v_room.team_mode and v_count <> 4 then
    raise exception '팀전은 4명이 모여야 시작합니다';
  end if;
  if v_count < 2 then
    raise exception '2명 이상이어야 시작합니다';
  end if;

  select jsonb_agg(case when v_room.team_mode then i % 2 else i end order by i)
    into v_seat_teams from generate_series(0, v_count - 1) as i;
  select jsonb_agg(jsonb_build_object(
      'home', (v_room.rules ->> 'pieceCount')::int, 'finished', 0, 'stacks', '[]'::jsonb))
    into v_teams
    from generate_series(1, case when v_room.team_mode then 2 else v_count end);
  v_state := jsonb_build_object(
    'rules', v_room.rules,
    'seatTeams', v_seat_teams,
    'teams', v_teams,
    'seat', 0,
    'phase', 'throwing',
    'throwsLeft', 1,
    'pending', '[]'::jsonb,
    'winner', null
  );

  insert into yutnori.games (code, version, state, deadline)
    values (v_room.code, 0, v_state, yutnori.deadline_for(v_state));
  update yutnori.rooms set started = true where code = v_room.code;
  perform yutnori.notify(v_room.code);
end $$;

-- 요청한 사람이 지금 차례인 판을 잠가서 돌려준다. 아니면 거절한다.
create function yutnori.lock_turn(p_uid text, p_code text, p_version int, p_any_member boolean)
returns yutnori.games
language plpgsql set search_path = '' as $$
declare
  v_room yutnori.rooms;
  v_game yutnori.games;
  v_seat int;
begin
  select * into v_room from yutnori.rooms where code = upper(p_code);
  if not found then
    raise exception '방을 찾을 수 없습니다';
  end if;
  v_seat := yutnori.seat_of(v_room.players, p_uid);
  if v_seat is null then
    raise exception '이 방의 참가자가 아닙니다';
  end if;
  select * into v_game from yutnori.games where code = v_room.code for update;
  if not found then
    raise exception '아직 시작하지 않은 방입니다';
  end if;
  if p_any_member then
    return v_game;
  end if;
  if v_game.version <> p_version then
    raise exception '이미 진행된 차례입니다';
  end if;
  if v_seat <> (v_game.state ->> 'seat')::int then
    raise exception '내 차례가 아닙니다';
  end if;
  return v_game;
end $$;

create function public.yut_throw(p_secret text, p_code text, p_version int) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_game yutnori.games := yutnori.lock_turn(yutnori.uid_of(p_secret), p_code, p_version, false);
  v_next jsonb;
  v_action jsonb;
begin
  if v_game.state ->> 'phase' <> 'throwing' then
    raise exception '지금은 윷을 던질 차례가 아닙니다';
  end if;
  select new_state, action into v_next, v_action from yutnori.apply_throw(v_game.state);
  perform yutnori.save_game(v_game.code, v_game.version + 1, v_next, v_action);
end $$;

create function public.yut_move(
  p_secret text, p_code text, p_version int, p_action jsonb, p_state jsonb
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_game yutnori.games := yutnori.lock_turn(yutnori.uid_of(p_secret), p_code, p_version, false);
begin
  if v_game.state ->> 'phase' <> 'moving' or p_action ->> 'type' is distinct from 'move' then
    raise exception '지금은 말을 움직일 차례가 아닙니다';
  end if;
  perform yutnori.check_move(v_game.state, p_state);
  perform yutnori.save_game(v_game.code, v_game.version + 1, p_state, p_action);
end $$;

-- 제한 시간이 지난 차례를 방 안 누구나 대신 진행시킨다. 던질 차례면 서버가 던지고,
-- 움직일 차례면 요청한 기기가 고른 수를 받는다. 시간이 안 지났으면 아무 일도 없다.
create function public.yut_claim_timeout(
  p_secret text, p_code text, p_version int, p_action jsonb default null, p_state jsonb default null
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_game yutnori.games := yutnori.lock_turn(yutnori.uid_of(p_secret), p_code, p_version, true);
  v_next jsonb;
  v_action jsonb;
begin
  if v_game.version <> p_version
    or v_game.state ->> 'phase' = 'finished'
    or v_game.deadline is null
    or now() < v_game.deadline then
    return;
  end if;
  if v_game.state ->> 'phase' = 'throwing' then
    select new_state, action into v_next, v_action from yutnori.apply_throw(v_game.state);
    perform yutnori.save_game(v_game.code, v_game.version + 1, v_next, v_action);
  else
    if p_action ->> 'type' is distinct from 'move' then
      raise exception '대신 둘 수가 필요합니다';
    end if;
    perform yutnori.check_move(v_game.state, p_state);
    perform yutnori.save_game(v_game.code, v_game.version + 1, p_state, p_action);
  end if;
end $$;

-- ---------------------------------------------------------------------------
-- 권한: 앱(anon)은 yut_* 함수만 부를 수 있다.
-- ---------------------------------------------------------------------------

revoke all on schema yutnori from public, anon, authenticated;
revoke all on all tables in schema yutnori from public, anon, authenticated;
revoke all on all functions in schema yutnori from public, anon, authenticated;

revoke all on function
  public.yut_snapshot(text),
  public.yut_create_room(text, text, jsonb, int, boolean),
  public.yut_join_room(text, text, text),
  public.yut_leave_room(text, text),
  public.yut_start_game(text, text),
  public.yut_throw(text, text, int),
  public.yut_move(text, text, int, jsonb, jsonb),
  public.yut_claim_timeout(text, text, int, jsonb, jsonb)
from public;

grant execute on function
  public.yut_snapshot(text),
  public.yut_create_room(text, text, jsonb, int, boolean),
  public.yut_join_room(text, text, text),
  public.yut_leave_room(text, text),
  public.yut_start_game(text, text),
  public.yut_throw(text, text, int),
  public.yut_move(text, text, int, jsonb, jsonb),
  public.yut_claim_timeout(text, text, int, jsonb, jsonb)
to anon, authenticated;
