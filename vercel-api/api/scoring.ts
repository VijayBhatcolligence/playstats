import type { VercelRequest, VercelResponse } from "@vercel/node";
import { verifyJWT } from "../lib/auth";
import { hasuraAdmin } from "../lib/hasura";

// ═══════════════════════════════════════════════════════════════════════════
// Unified Scoring API — handles multiple actions via `action` field
// Actions: config, players, ball, undo-ball, innings, point, undo-point, delete-match, delete-tournament, quick-match
// ═══════════════════════════════════════════════════════════════════════════

// ── Shared Queries ───────────────────────────────────────────────────────

const GET_MATCH_TOURNAMENT = `
  query GetMatchTournament($matchId: uuid!) {
    matches_by_pk(id: $matchId) {
      id status tournament_id
      tournament { id created_by }
    }
  }
`;

const CHECK_TOURNAMENT_ADMIN = `
  query CheckTournamentAdmin($tournamentId: uuid!, $userId: uuid!) {
    tournament_admins(
      where: { tournament_id: { _eq: $tournamentId }, user_id: { _eq: $userId } }
      limit: 1
    ) { id }
  }
`;

const UPDATE_MATCH_STATUS = `
  mutation UpdateMatchStatus($matchId: uuid!, $status: String!) {
    update_matches_by_pk(pk_columns: { id: $matchId }, _set: { status: $status }) { id }
  }
`;

// ── Config Mutations ─────────────────────────────────────────────────────

const UPSERT_MATCH_CONFIG = `
  mutation UpsertMatchConfig(
    $matchId: uuid!, $sportType: String!,
    $oversPerInnings: smallint, $ballsPerOver: smallint,
    $ballType: String, $pitchType: String,
    $tossWinnerTeamId: uuid, $tossDecision: String,
    $setsToWin: smallint, $pointsPerSet: smallint, $finalSetPoints: smallint,
    $gamesToWin: smallint, $pointsPerGame: smallint,
    $matchType: String, $shuttlecockType: String, $courtType: String,
    $umpire1Name: String, $umpire1Phone: String,
    $umpire2Name: String, $umpire2Phone: String
  ) {
    insert_match_config_one(
      object: {
        match_id: $matchId, sport_type: $sportType,
        overs_per_innings: $oversPerInnings, balls_per_over: $ballsPerOver,
        ball_type: $ballType, pitch_type: $pitchType,
        toss_winner_team_id: $tossWinnerTeamId, toss_decision: $tossDecision,
        sets_to_win: $setsToWin, points_per_set: $pointsPerSet, final_set_points: $finalSetPoints,
        games_to_win: $gamesToWin, points_per_game: $pointsPerGame,
        match_type: $matchType, shuttlecock_type: $shuttlecockType, court_type: $courtType,
        umpire_1_name: $umpire1Name, umpire_1_phone: $umpire1Phone,
        umpire_2_name: $umpire2Name, umpire_2_phone: $umpire2Phone
      },
      on_conflict: {
        constraint: match_config_match_id_key,
        update_columns: [
          sport_type, overs_per_innings, balls_per_over, ball_type, pitch_type,
          toss_winner_team_id, toss_decision,
          sets_to_win, points_per_set, final_set_points,
          games_to_win, points_per_game, match_type, shuttlecock_type, court_type,
          umpire_1_name, umpire_1_phone, umpire_2_name, umpire_2_phone, updated_at
        ]
      }
    ) { id }
  }
`;

// ── Players Mutations ────────────────────────────────────────────────────

const DELETE_MATCH_PLAYERS = `
  mutation DeleteMatchPlayers($matchId: uuid!) {
    delete_match_players(where: { match_id: { _eq: $matchId } }) { affected_rows }
  }
`;

const INSERT_MATCH_PLAYERS = `
  mutation InsertMatchPlayers($objects: [match_players_insert_input!]!) {
    insert_match_players(objects: $objects) { affected_rows }
  }
`;

// ── Ball Event Queries ──────────────────────────────────────────────────

const GET_MATCH_CONFIG = `
  query GetMatchConfig($matchId: uuid!) {
    match_config(where: { match_id: { _eq: $matchId } }, limit: 1) {
      overs_per_innings
      balls_per_over
    }
  }
`;

const GET_LAST_BALL = `
  query GetLastBall($inningsId: uuid!) {
    ball_events(
      where: { innings_id: { _eq: $inningsId } }
      order_by: { sequence_number: desc }
      limit: 1
    ) {
      id sequence_number over_number ball_number
      total_score total_wickets total_overs_display
      is_legal_ball
    }
  }
`;

const COUNT_LEGAL_BALLS = `
  query CountLegalBalls($inningsId: uuid!) {
    ball_events_aggregate(
      where: { innings_id: { _eq: $inningsId }, is_legal_ball: { _eq: true } }
    ) {
      aggregate { count }
    }
  }
`;

const INSERT_BALL_EVENT = `
  mutation InsertBallEvent($object: ball_events_insert_input!) {
    insert_ball_events_one(object: $object) { id }
  }
`;

const UPDATE_INNINGS_TOTALS = `
  mutation UpdateInningsTotals(
    $inningsId: uuid!,
    $totalRuns: Int!, $totalWickets: Int!, $totalOvers: numeric!,
    $totalExtras: Int!, $extrasWides: Int!, $extrasNoBalls: Int!,
    $extrasByes: Int!, $extrasLegByes: Int!
  ) {
    update_innings_by_pk(
      pk_columns: { id: $inningsId },
      _set: {
        total_runs: $totalRuns, total_wickets: $totalWickets, total_overs: $totalOvers,
        total_extras: $totalExtras, extras_wides: $extrasWides, extras_no_balls: $extrasNoBalls,
        extras_byes: $extrasByes, extras_leg_byes: $extrasLegByes
      }
    ) { id }
  }
`;

const COMPLETE_INNINGS = `
  mutation CompleteInnings($inningsId: uuid!, $reason: String!) {
    update_innings_by_pk(
      pk_columns: { id: $inningsId },
      _set: { is_completed: true, completed_reason: $reason }
    ) { id }
  }
`;

const REOPEN_INNINGS = `
  mutation ReopenInnings($inningsId: uuid!) {
    update_innings_by_pk(
      pk_columns: { id: $inningsId },
      _set: { is_completed: false, completed_reason: null }
    ) { id }
  }
`;

const UPSERT_MATCH_SCORES = `
  mutation UpsertMatchScores($matchId: uuid!, $teamAScore: String, $teamBScore: String) {
    insert_match_scores_one(
      object: { match_id: $matchId, team_a_score: $teamAScore, team_b_score: $teamBScore },
      on_conflict: {
        constraint: match_scores_match_id_key,
        update_columns: [team_a_score, team_b_score, updated_at]
      }
    ) { id }
  }
`;

const GET_INNINGS_BY_PK = `
  query GetInningsByPk($inningsId: uuid!) {
    innings_by_pk(id: $inningsId) {
      id innings_number match_id batting_team_id bowling_team_id
      total_runs total_wickets target is_completed
    }
  }
`;

const GET_ALL_INNINGS_FOR_MATCH = `
  query GetAllInningsForMatch($matchId: uuid!) {
    innings(where: { match_id: { _eq: $matchId } }, order_by: { innings_number: asc }) {
      id innings_number batting_team_id bowling_team_id
      total_runs total_wickets total_overs is_completed
    }
  }
`;

const INSERT_INNINGS = `
  mutation InsertInnings($object: innings_insert_input!) {
    insert_innings_one(object: $object) { id }
  }
`;

const DELETE_BALL_EVENT = `
  mutation DeleteBallEvent($id: uuid!) {
    delete_ball_events_by_pk(id: $id) { id }
  }
`;

const GET_ALL_BALLS_FOR_INNINGS = `
  query GetAllBallsForInnings($inningsId: uuid!) {
    ball_events(
      where: { innings_id: { _eq: $inningsId } }
      order_by: { sequence_number: asc }
    ) {
      id is_wide is_no_ball is_bye is_leg_bye
      runs_scored extra_runs is_wicket is_legal_ball
    }
  }
`;

const UPDATE_MATCH_RESULT = `
  mutation UpdateMatchResult($matchId: uuid!, $winnerId: uuid, $resultText: String!) {
    update_matches_by_pk(
      pk_columns: { id: $matchId },
      _set: { status: "completed", winner_team_id: $winnerId, result_text: $resultText }
    ) { id }
  }
`;

// ── Point Event Queries ─────────────────────────────────────────────────

const GET_MATCH_WITH_TEAMS = `
  query GetMatchWithTeams($matchId: uuid!) {
    matches_by_pk(id: $matchId) {
      id status team_a_id team_b_id tournament_id
      tournament { id created_by }
      team_a { id name }
      team_b { id name }
    }
  }
`;

const GET_MATCH_CONFIG_FULL = `
  query GetMatchConfigForScoring($matchId: uuid!) {
    match_config(where: { match_id: { _eq: $matchId } }, limit: 1) {
      sport_type sets_to_win points_per_set final_set_points
      games_to_win points_per_game
    }
  }
`;

const GET_LAST_POINT = `
  query GetLastPoint($matchId: uuid!, $setNumber: smallint!) {
    point_events(
      where: { match_id: { _eq: $matchId }, set_or_game_number: { _eq: $setNumber } }
      order_by: { point_number: desc }
      limit: 1
    ) {
      id point_number team_a_score team_b_score is_set_point
    }
  }
`;

const GET_SET_RESULTS = `
  query GetSetResults($matchId: uuid!) {
    set_results(where: { match_id: { _eq: $matchId } }, order_by: { set_or_game_number: asc }) {
      set_or_game_number team_a_final_score team_b_final_score winner_team_id
    }
  }
`;

const INSERT_POINT_EVENT = `
  mutation InsertPointEvent($object: point_events_insert_input!) {
    insert_point_events_one(object: $object) { id }
  }
`;

const INSERT_SET_RESULT = `
  mutation InsertSetResult($object: set_results_insert_input!) {
    insert_set_results_one(object: $object) { id }
  }
`;

const DELETE_POINT_EVENT = `
  mutation DeletePointEvent($id: uuid!) {
    delete_point_events_by_pk(id: $id) { id }
  }
`;

const DELETE_SET_RESULT = `
  mutation DeleteSetResult($matchId: uuid!, $setNumber: smallint!) {
    delete_set_results(where: { match_id: { _eq: $matchId }, set_or_game_number: { _eq: $setNumber } }) {
      affected_rows
    }
  }
`;

const UPSERT_MATCH_SCORE_SET = `
  mutation UpsertMatchScoreSet(
    $matchId: uuid!,
    $inningsOrSet: smallint!,
    $teamAScore: String,
    $teamBScore: String,
    $liveNote: String
  ) {
    insert_match_scores_one(
      object: {
        match_id: $matchId,
        innings_or_set: $inningsOrSet,
        team_a_score: $teamAScore,
        team_b_score: $teamBScore,
        live_note: $liveNote,
        is_current: true
      },
      on_conflict: {
        constraint: match_scores_match_id_innings_or_set_key,
        update_columns: [team_a_score, team_b_score, live_note, updated_at]
      }
    ) { id }
  }
`;

const UPSERT_MATCH_SCORE_RESULT = `
  mutation UpsertMatchScoreResult($matchId: uuid!, $result: String!) {
    insert_match_scores_one(
      object: {
        match_id: $matchId,
        innings_or_set: 0,
        result: $result,
        is_current: true
      },
      on_conflict: {
        constraint: match_scores_match_id_innings_or_set_key,
        update_columns: [result, updated_at]
      }
    ) { id }
  }
`;

const COMPLETE_MATCH_POINT = `
  mutation CompleteMatchPoint($matchId: uuid!, $winnerId: uuid!) {
    update_matches_by_pk(
      pk_columns: { id: $matchId },
      _set: { status: "completed", winner_team_id: $winnerId }
    ) { id }
  }
`;

const REOPEN_MATCH = `
  mutation ReopenMatch($matchId: uuid!) {
    update_matches_by_pk(
      pk_columns: { id: $matchId },
      _set: { status: "live", winner_team_id: null }
    ) { id }
  }
`;

// ── Types ────────────────────────────────────────────────────────────────

interface MatchResult {
  matches_by_pk: {
    id: string; status: string; tournament_id: string;
    tournament: { id: string; created_by: string };
  } | null;
}
interface AdminResult { tournament_admins: Array<{ id: string }>; }

interface MatchConfigResult {
  match_config: Array<{ overs_per_innings: number; balls_per_over: number }>;
}

interface BallEvent {
  id: string;
  sequence_number: number;
  over_number: number;
  ball_number: number;
  total_score: number;
  total_wickets: number;
  total_overs_display: string;
  is_legal_ball: boolean;
}

interface BallEventFull {
  id: string;
  is_wide: boolean;
  is_no_ball: boolean;
  is_bye: boolean;
  is_leg_bye: boolean;
  runs_scored: number;
  extra_runs: number;
  is_wicket: boolean;
  is_legal_ball: boolean;
}

interface LastBallResult {
  ball_events: BallEvent[];
}

interface LegalBallCountResult {
  ball_events_aggregate: { aggregate: { count: number } };
}

interface InningsRow {
  id: string;
  innings_number: number;
  match_id: string;
  batting_team_id: string;
  bowling_team_id: string;
  total_runs: number;
  total_wickets: number;
  total_overs?: number;
  target: number | null;
  is_completed: boolean;
}

interface InningsByPkResult {
  innings_by_pk: InningsRow | null;
}

interface AllInningsResult {
  innings: InningsRow[];
}

interface AllBallsResult {
  ball_events: BallEventFull[];
}

interface MatchWithTeamsResult {
  matches_by_pk: {
    id: string; status: string; team_a_id: string; team_b_id: string; tournament_id: string;
    tournament: { id: string; created_by: string };
    team_a: { id: string; name: string };
    team_b: { id: string; name: string };
  } | null;
}

interface MatchConfigFullResult {
  match_config: Array<{
    sport_type: string;
    sets_to_win: number | null;
    points_per_set: number | null;
    final_set_points: number | null;
    games_to_win: number | null;
    points_per_game: number | null;
  }>;
}

interface PointEvent {
  id: string;
  point_number: number;
  team_a_score: number;
  team_b_score: number;
  is_set_point: boolean;
}

interface LastPointResult {
  point_events: PointEvent[];
}

interface SetResultRow {
  set_or_game_number: number;
  team_a_final_score: number;
  team_b_final_score: number;
  winner_team_id: string;
}

interface SetResultsResult {
  set_results: SetResultRow[];
}

// ── Auth Helper ──────────────────────────────────────────────────────────

async function verifyAdmin(
  req: VercelRequest,
  matchId: string
): Promise<{ userId: string; match: NonNullable<MatchResult["matches_by_pk"]> } | { error: string; status: number }> {
  const userId = await verifyJWT(req.headers.authorization);
  if (!userId) return { error: "Unauthorized", status: 401 };

  const matchData = await hasuraAdmin.query<MatchResult>(GET_MATCH_TOURNAMENT, { matchId });
  const match = matchData.matches_by_pk;
  if (!match) return { error: "Match not found", status: 404 };

  const isCreator = match.tournament.created_by === userId;
  let isAdmin = isCreator;
  if (!isAdmin) {
    const adminCheck = await hasuraAdmin.query<AdminResult>(CHECK_TOURNAMENT_ADMIN, {
      tournamentId: match.tournament_id, userId
    });
    isAdmin = adminCheck.tournament_admins.length > 0;
  }
  if (!isAdmin) return { error: "Not authorized for this tournament", status: 403 };

  return { userId, match };
}

// ── Action: config ───────────────────────────────────────────────────────

async function handleConfig(req: VercelRequest, res: VercelResponse) {
  const body = req.body;
  const { matchId, sportType } = body;

  if (!matchId || !sportType) {
    return res.status(400).json({ error: "matchId and sportType are required" });
  }
  if (!["cricket", "volleyball", "badminton"].includes(sportType)) {
    return res.status(400).json({ error: "sportType must be cricket, volleyball, or badminton" });
  }

  const auth = await verifyAdmin(req, matchId);
  if ("error" in auth) return res.status(auth.status).json({ error: auth.error });

  const result = await hasuraAdmin.mutate<{ insert_match_config_one: { id: string } }>(
    UPSERT_MATCH_CONFIG,
    {
      matchId, sportType,
      oversPerInnings: body.oversPerInnings ?? null,
      ballsPerOver: body.ballsPerOver ?? null,
      ballType: body.ballType ?? null,
      pitchType: body.pitchType ?? null,
      tossWinnerTeamId: body.tossWinnerTeamId ?? null,
      tossDecision: body.tossDecision ?? null,
      setsToWin: body.setsToWin ?? null,
      pointsPerSet: body.pointsPerSet ?? null,
      finalSetPoints: body.finalSetPoints ?? null,
      gamesToWin: body.gamesToWin ?? null,
      pointsPerGame: body.pointsPerGame ?? null,
      matchType: body.matchType ?? null,
      shuttlecockType: body.shuttlecockType ?? null,
      courtType: body.courtType ?? null,
      umpire1Name: body.umpire1Name ?? null,
      umpire1Phone: body.umpire1Phone ?? null,
      umpire2Name: body.umpire2Name ?? null,
      umpire2Phone: body.umpire2Phone ?? null,
    }
  );

  // Match stays "upcoming" until first ball/point is recorded
  // Status transition happens in handleBall/handlePoint

  res.status(200).json({ configId: result.insert_match_config_one.id });
}

// ── Action: players ──────────────────────────────────────────────────────

async function handlePlayers(req: VercelRequest, res: VercelResponse) {
  const { matchId, players } = req.body;

  if (!matchId || !players || !Array.isArray(players) || players.length === 0) {
    return res.status(400).json({ error: "matchId and non-empty players array required" });
  }

  for (const p of players) {
    if (!p.playerId || !p.teamId) {
      return res.status(400).json({ error: "Each player must have playerId and teamId" });
    }
  }

  const auth = await verifyAdmin(req, matchId);
  if ("error" in auth) return res.status(auth.status).json({ error: auth.error });

  await hasuraAdmin.mutate(DELETE_MATCH_PLAYERS, { matchId });

  const objects = players.map((p: Record<string, unknown>) => ({
    match_id: matchId,
    team_id: p.teamId,
    player_id: p.playerId,
    batting_order: p.battingOrder ?? null,
    is_keeper: p.isKeeper ?? false,
    is_captain: p.isCaptain ?? false,
    role: p.role ?? null,
  }));

  await hasuraAdmin.mutate(INSERT_MATCH_PLAYERS, { objects });

  res.status(200).json({ count: players.length });
}

// ── Action: ball — record a cricket delivery ────────────────────────────

async function handleBall(req: VercelRequest, res: VercelResponse) {
  const body = req.body;
  const {
    matchId, inningsId, batsmanId, nonStrikerId, bowlerId,
    runsScored = 0, isBoundaryFour = false, isBoundarySix = false,
    isWide = false, isNoBall = false, isBye = false, isLegBye = false,
    extraRuns = 0, isWicket = false, wicketType = null,
    dismissedPlayerId = null, fielderId = null,
  } = body;

  if (!matchId || !inningsId || !batsmanId || !nonStrikerId || !bowlerId) {
    return res.status(400).json({
      error: "matchId, inningsId, batsmanId, nonStrikerId, and bowlerId are required",
    });
  }

  const auth = await verifyAdmin(req, matchId);
  if ("error" in auth) return res.status(auth.status).json({ error: auth.error });

  // Transition to "live" on first ball
  if (auth.match.status === "upcoming") {
    await hasuraAdmin.mutate(UPDATE_MATCH_STATUS, { matchId, status: "live" });
  }

  // Fetch config and last ball in parallel
  const [configData, lastBallData, legalCountData, inningsData] = await Promise.all([
    hasuraAdmin.query<MatchConfigResult>(GET_MATCH_CONFIG, { matchId }),
    hasuraAdmin.query<LastBallResult>(GET_LAST_BALL, { inningsId }),
    hasuraAdmin.query<LegalBallCountResult>(COUNT_LEGAL_BALLS, { inningsId }),
    hasuraAdmin.query<InningsByPkResult>(GET_INNINGS_BY_PK, { inningsId }),
  ]);

  const config = configData.match_config[0];
  if (!config) return res.status(400).json({ error: "Match config not found. Set up config first." });

  const innings = inningsData.innings_by_pk;
  if (!innings) return res.status(404).json({ error: "Innings not found" });
  if (innings.is_completed) return res.status(400).json({ error: "Innings is already completed" });

  const ballsPerOver = config.balls_per_over || 6;
  const oversPerInnings = config.overs_per_innings || 20;

  // Determine if this delivery is legal
  const isLegalBall = !isWide && !isNoBall;

  // Count legal balls so far (before this delivery)
  const legalBallsSoFar = legalCountData.ball_events_aggregate.aggregate.count;

  // Calculate over_number and ball_number
  let overNumber: number;
  let ballNumber: number;

  if (isLegalBall) {
    // This ball is legal, so it's the (legalBallsSoFar + 1)th legal ball
    overNumber = Math.floor(legalBallsSoFar / ballsPerOver);
    ballNumber = (legalBallsSoFar % ballsPerOver) + 1;
  } else {
    // Illegal ball — use same over and ball as last legal ball state
    if (legalBallsSoFar === 0) {
      overNumber = 0;
      ballNumber = 0; // no legal ball yet
    } else {
      overNumber = Math.floor((legalBallsSoFar - 1) / ballsPerOver);
      ballNumber = ((legalBallsSoFar - 1) % ballsPerOver) + 1;
    }
  }

  // Calculate runs for this delivery
  let deliveryRuns: number;
  if (isWide) {
    deliveryRuns = 1 + extraRuns;
  } else if (isNoBall) {
    deliveryRuns = 1 + runsScored + extraRuns;
  } else if (isBye || isLegBye) {
    deliveryRuns = extraRuns;
  } else {
    deliveryRuns = runsScored;
  }

  // Running totals
  const lastBall = lastBallData.ball_events.length > 0 ? lastBallData.ball_events[0] : null;
  const prevScore = lastBall ? lastBall.total_score : 0;
  const prevWickets = lastBall ? lastBall.total_wickets : 0;

  const totalScore = prevScore + deliveryRuns;
  const totalWickets = prevWickets + (isWicket ? 1 : 0);

  // Overs display: after this legal ball
  const legalBallsAfter = isLegalBall ? legalBallsSoFar + 1 : legalBallsSoFar;
  const completedOvers = Math.floor(legalBallsAfter / ballsPerOver);
  const ballsInCurrentOver = legalBallsAfter % ballsPerOver;
  const oversDisplay = ballsInCurrentOver === 0
    ? `${completedOvers}.0`
    : `${completedOvers}.${ballsInCurrentOver}`;

  // Decimal overs for the innings table
  const totalOversDecimal = parseFloat(
    `${completedOvers}.${ballsInCurrentOver}`
  );

  // Sequence number
  const sequenceNumber = lastBall ? lastBall.sequence_number + 1 : 1;

  // Insert ball event
  const insertResult = await hasuraAdmin.mutate<{ insert_ball_events_one: { id: string } }>(
    INSERT_BALL_EVENT,
    {
      object: {
        match_id: matchId,
        innings_id: inningsId,
        over_number: overNumber,
        ball_number: ballNumber,
        sequence_number: sequenceNumber,
        batsman_id: batsmanId,
        non_striker_id: nonStrikerId,
        bowler_id: bowlerId,
        runs_scored: runsScored,
        is_boundary_four: isBoundaryFour,
        is_boundary_six: isBoundarySix,
        is_wide: isWide,
        is_no_ball: isNoBall,
        is_bye: isBye,
        is_leg_bye: isLegBye,
        extra_runs: extraRuns,
        is_wicket: isWicket,
        wicket_type: wicketType,
        dismissed_player_id: dismissedPlayerId,
        fielder_id: fielderId,
        total_score: totalScore,
        total_wickets: totalWickets,
        total_overs_display: oversDisplay,
        is_legal_ball: isLegalBall,
      },
    }
  );

  // Incremental extras breakdown for this delivery
  const incrWides = isWide ? 1 + extraRuns : 0;
  const incrNoBalls = isNoBall ? 1 : 0;
  const incrByes = isBye ? extraRuns : 0;
  const incrLegByes = isLegBye ? extraRuns : 0;
  const incrExtras = incrWides + incrNoBalls + incrByes + incrLegByes;

  // Increment innings totals (use _inc for runs/wickets/extras, _set for overs)
  await hasuraAdmin.mutate(
    `mutation IncrementInningsTotals(
      $inningsId: uuid!,
      $runs: Int!, $wickets: Int!, $overs: numeric!,
      $extras: Int!, $wides: Int!, $noBalls: Int!, $byes: Int!, $legByes: Int!
    ) {
      update_innings_by_pk(
        pk_columns: { id: $inningsId },
        _inc: {
          total_runs: $runs, total_wickets: $wickets,
          total_extras: $extras, extras_wides: $wides,
          extras_no_balls: $noBalls, extras_byes: $byes, extras_leg_byes: $legByes
        },
        _set: { total_overs: $overs }
      ) { id }
    }`,
    {
      inningsId,
      runs: deliveryRuns,
      wickets: isWicket ? 1 : 0,
      overs: totalOversDecimal,
      extras: incrExtras,
      wides: incrWides,
      noBalls: incrNoBalls,
      byes: incrByes,
      legByes: incrLegByes,
    }
  );

  // Update match_scores for backward compatibility
  const scoreText = `${totalScore}-${totalWickets} (${oversDisplay})`;
  const currentScores = await hasuraAdmin.query<{
    match_scores: Array<{ team_a_score: string | null; team_b_score: string | null }>;
  }>(
    `query GetMatchScores($matchId: uuid!) {
      match_scores(where: { match_id: { _eq: $matchId } }, limit: 1) {
        team_a_score team_b_score
      }
    }`,
    { matchId }
  );
  const existing = currentScores.match_scores[0];
  await hasuraAdmin.mutate(UPSERT_MATCH_SCORES, {
    matchId,
    teamAScore: innings.innings_number === 1 ? scoreText : (existing?.team_a_score ?? null),
    teamBScore: innings.innings_number === 2 ? scoreText : (existing?.team_b_score ?? null),
  });

  // Check if innings is complete
  const isOverComplete = isLegalBall && ballNumber === ballsPerOver;
  let isInningsComplete = false;
  let completedReason: string | null = null;

  if (totalWickets >= 10) {
    isInningsComplete = true;
    completedReason = "all_out";
  } else if (legalBallsAfter >= oversPerInnings * ballsPerOver) {
    isInningsComplete = true;
    completedReason = "overs_complete";
  } else if (innings.innings_number === 2 && innings.target !== null && totalScore > innings.target) {
    isInningsComplete = true;
    completedReason = "target_reached";
  }

  if (isInningsComplete && completedReason) {
    await hasuraAdmin.mutate(COMPLETE_INNINGS, { inningsId, reason: completedReason });
  }

  // Check if match is complete (2nd innings finished, or target reached)
  let isMatchComplete = false;
  if (isInningsComplete && innings.innings_number === 2) {
    isMatchComplete = true;
    // Determine winner
    const allInnings = await hasuraAdmin.query<AllInningsResult>(
      GET_ALL_INNINGS_FOR_MATCH, { matchId }
    );
    const firstInnings = allInnings.innings.find(i => i.innings_number === 1);
    const firstInningsTotal = firstInnings ? firstInnings.total_runs : 0;

    let winnerId: string | null = null;
    let resultText = "";

    if (completedReason === "target_reached") {
      winnerId = innings.batting_team_id;
      const wicketsRemaining = 10 - totalWickets;
      resultText = `Won by ${wicketsRemaining} wicket${wicketsRemaining !== 1 ? "s" : ""}`;
    } else {
      // 2nd innings all out or overs complete
      if (totalScore > firstInningsTotal) {
        winnerId = innings.batting_team_id;
        const wicketsRemaining = 10 - totalWickets;
        resultText = `Won by ${wicketsRemaining} wicket${wicketsRemaining !== 1 ? "s" : ""}`;
      } else if (totalScore < firstInningsTotal) {
        winnerId = innings.bowling_team_id;
        const runDiff = firstInningsTotal - totalScore;
        resultText = `Won by ${runDiff} run${runDiff !== 1 ? "s" : ""}`;
      } else {
        winnerId = null;
        resultText = "Match tied";
      }
    }

    await hasuraAdmin.mutate(UPDATE_MATCH_RESULT, {
      matchId,
      winnerId,
      resultText,
    });
  }

  res.status(200).json({
    ballEventId: insertResult.insert_ball_events_one.id,
    overNumber,
    ballNumber,
    totalScore,
    totalWickets,
    oversDisplay,
    isOverComplete,
    isInningsComplete,
    isMatchComplete,
  });
}

// ── Action: undo-ball — undo the last ball event ────────────────────────

async function handleUndoBall(req: VercelRequest, res: VercelResponse) {
  const { matchId, inningsId } = req.body;

  if (!matchId || !inningsId) {
    return res.status(400).json({ error: "matchId and inningsId are required" });
  }

  const auth = await verifyAdmin(req, matchId);
  if ("error" in auth) return res.status(auth.status).json({ error: auth.error });

  // Get the last ball
  const lastBallData = await hasuraAdmin.query<LastBallResult>(GET_LAST_BALL, { inningsId });
  if (lastBallData.ball_events.length === 0) {
    return res.status(400).json({ error: "No balls to undo in this innings" });
  }
  const lastBall = lastBallData.ball_events[0];

  // Delete the last ball
  await hasuraAdmin.mutate(DELETE_BALL_EVENT, { id: lastBall.id });

  // Recalculate innings totals from remaining balls
  const allBallsData = await hasuraAdmin.query<AllBallsResult>(
    GET_ALL_BALLS_FOR_INNINGS, { inningsId }
  );
  const balls = allBallsData.ball_events;

  let totalRuns = 0;
  let totalWickets = 0;
  let totalExtras = 0;
  let extrasWides = 0;
  let extrasNoBalls = 0;
  let extrasByes = 0;
  let extrasLegByes = 0;
  let legalBallCount = 0;

  for (const b of balls) {
    let deliveryRuns = 0;
    if (b.is_wide) {
      deliveryRuns = 1 + b.extra_runs;
      extrasWides += 1 + b.extra_runs;
    } else if (b.is_no_ball) {
      deliveryRuns = 1 + b.runs_scored + b.extra_runs;
      extrasNoBalls += 1;
    } else if (b.is_bye) {
      deliveryRuns = b.extra_runs;
      extrasByes += b.extra_runs;
    } else if (b.is_leg_bye) {
      deliveryRuns = b.extra_runs;
      extrasLegByes += b.extra_runs;
    } else {
      deliveryRuns = b.runs_scored;
    }
    totalRuns += deliveryRuns;
    if (b.is_wicket) totalWickets++;
    if (b.is_legal_ball) legalBallCount++;
    totalExtras += (b.is_wide ? 1 + b.extra_runs : 0)
      + (b.is_no_ball ? 1 : 0)
      + (b.is_bye ? b.extra_runs : 0)
      + (b.is_leg_bye ? b.extra_runs : 0);
  }

  // Get config for balls_per_over
  const configData = await hasuraAdmin.query<MatchConfigResult>(GET_MATCH_CONFIG, { matchId });
  const ballsPerOver = configData.match_config[0]?.balls_per_over || 6;

  const completedOvers = Math.floor(legalBallCount / ballsPerOver);
  const ballsInCurrentOver = legalBallCount % ballsPerOver;
  const oversDisplay = ballsInCurrentOver === 0
    ? `${completedOvers}.0`
    : `${completedOvers}.${ballsInCurrentOver}`;
  const totalOversDecimal = parseFloat(`${completedOvers}.${ballsInCurrentOver}`);

  // Update innings totals (absolute set, not increment)
  await hasuraAdmin.mutate(UPDATE_INNINGS_TOTALS, {
    inningsId,
    totalRuns,
    totalWickets,
    totalOvers: totalOversDecimal,
    totalExtras,
    extrasWides,
    extrasNoBalls,
    extrasByes,
    extrasLegByes,
  });

  // If innings was completed, reopen it
  const inningsData = await hasuraAdmin.query<InningsByPkResult>(GET_INNINGS_BY_PK, { inningsId });
  const innings = inningsData.innings_by_pk;
  if (innings?.is_completed) {
    await hasuraAdmin.mutate(REOPEN_INNINGS, { inningsId });
  }

  // Update match_scores backward compat
  const scoreText = `${totalRuns}-${totalWickets} (${oversDisplay})`;
  const currentScores = await hasuraAdmin.query<{
    match_scores: Array<{ team_a_score: string | null; team_b_score: string | null }>;
  }>(
    `query GetMatchScores($matchId: uuid!) {
      match_scores(where: { match_id: { _eq: $matchId } }, limit: 1) {
        team_a_score team_b_score
      }
    }`,
    { matchId }
  );
  const existing = currentScores.match_scores[0];
  if (innings) {
    await hasuraAdmin.mutate(UPSERT_MATCH_SCORES, {
      matchId,
      teamAScore: innings.innings_number === 1 ? scoreText : (existing?.team_a_score ?? null),
      teamBScore: innings.innings_number === 2 ? scoreText : (existing?.team_b_score ?? null),
    });
  }

  res.status(200).json({
    undone: true,
    lastBallId: lastBall.id,
    newTotalScore: totalRuns,
    newTotalWickets: totalWickets,
    newOversDisplay: oversDisplay,
  });
}

// ── Action: innings — create or complete an innings ─────────────────────

async function handleInnings(req: VercelRequest, res: VercelResponse) {
  const { matchId, subAction } = req.body;

  if (!matchId || !subAction) {
    return res.status(400).json({ error: "matchId and subAction are required" });
  }

  if (!["create", "complete"].includes(subAction)) {
    return res.status(400).json({ error: 'subAction must be "create" or "complete"' });
  }

  const auth = await verifyAdmin(req, matchId);
  if ("error" in auth) return res.status(auth.status).json({ error: auth.error });

  if (subAction === "create") {
    const { inningsNumber, battingTeamId, bowlingTeamId, target = null } = req.body;

    if (!inningsNumber || !battingTeamId || !bowlingTeamId) {
      return res.status(400).json({
        error: "inningsNumber, battingTeamId, and bowlingTeamId are required",
      });
    }

    if (![1, 2].includes(inningsNumber)) {
      return res.status(400).json({ error: "inningsNumber must be 1 or 2" });
    }

    const result = await hasuraAdmin.mutate<{ insert_innings_one: { id: string } }>(
      INSERT_INNINGS,
      {
        object: {
          match_id: matchId,
          innings_number: inningsNumber,
          batting_team_id: battingTeamId,
          bowling_team_id: bowlingTeamId,
          target,
          total_runs: 0,
          total_wickets: 0,
          total_overs: 0,
          total_extras: 0,
          extras_wides: 0,
          extras_no_balls: 0,
          extras_byes: 0,
          extras_leg_byes: 0,
          is_completed: false,
        },
      }
    );

    return res.status(200).json({ inningsId: result.insert_innings_one.id });
  }

  // subAction === "complete"
  const { inningsId, completedReason } = req.body;

  if (!inningsId || !completedReason) {
    return res.status(400).json({ error: "inningsId and completedReason are required" });
  }

  const validReasons = ["all_out", "overs_complete", "target_reached", "declared", "completed"];
  if (!validReasons.includes(completedReason)) {
    return res.status(400).json({
      error: `completedReason must be one of: ${validReasons.join(", ")}`,
    });
  }

  await hasuraAdmin.mutate(COMPLETE_INNINGS, { inningsId, reason: completedReason });

  // Check if this is the 2nd innings — auto-complete the match
  const inningsData = await hasuraAdmin.query<InningsByPkResult>(GET_INNINGS_BY_PK, { inningsId });
  const innings = inningsData.innings_by_pk;

  if (innings && innings.innings_number === 2) {
    const allInnings = await hasuraAdmin.query<AllInningsResult>(
      GET_ALL_INNINGS_FOR_MATCH, { matchId }
    );
    const firstInnings = allInnings.innings.find(i => i.innings_number === 1);
    const firstTotal = firstInnings ? firstInnings.total_runs : 0;
    const secondTotal = innings.total_runs;

    let winnerId: string | null = null;
    let resultText = "";

    if (completedReason === "target_reached") {
      winnerId = innings.batting_team_id;
      const wicketsRemaining = 10 - innings.total_wickets;
      resultText = `Won by ${wicketsRemaining} wicket${wicketsRemaining !== 1 ? "s" : ""}`;
    } else if (secondTotal > firstTotal) {
      winnerId = innings.batting_team_id;
      const wicketsRemaining = 10 - innings.total_wickets;
      resultText = `Won by ${wicketsRemaining} wicket${wicketsRemaining !== 1 ? "s" : ""}`;
    } else if (secondTotal < firstTotal) {
      winnerId = innings.bowling_team_id;
      const runDiff = firstTotal - secondTotal;
      resultText = `Won by ${runDiff} run${runDiff !== 1 ? "s" : ""}`;
    } else {
      winnerId = null;
      resultText = "Match tied";
    }

    await hasuraAdmin.mutate(UPDATE_MATCH_RESULT, {
      matchId,
      winnerId,
      resultText,
    });
  }

  res.status(200).json({ completed: true });
}

// ── Action: point — record a volleyball/badminton point ─────────────────

async function handlePoint(req: VercelRequest, res: VercelResponse) {
  const body = req.body;
  const { matchId, setOrGameNumber, scoringTeamId, servingTeamId, pointType } = body;

  if (!matchId || !setOrGameNumber || !scoringTeamId) {
    return res.status(400).json({
      error: "matchId, setOrGameNumber, and scoringTeamId are required",
    });
  }

  const auth = await verifyAdmin(req, matchId);
  if ("error" in auth) return res.status(auth.status).json({ error: auth.error });

  // Transition to "live" on first point
  if (auth.match.status === "upcoming") {
    await hasuraAdmin.mutate(UPDATE_MATCH_STATUS, { matchId, status: "live" });
  }

  // Fetch match with teams, config, last point, and existing set results in parallel
  const [matchTeamsData, configData, lastPointData, setResultsData] = await Promise.all([
    hasuraAdmin.query<MatchWithTeamsResult>(GET_MATCH_WITH_TEAMS, { matchId }),
    hasuraAdmin.query<MatchConfigFullResult>(GET_MATCH_CONFIG_FULL, { matchId }),
    hasuraAdmin.query<LastPointResult>(GET_LAST_POINT, { matchId, setNumber: setOrGameNumber }),
    hasuraAdmin.query<SetResultsResult>(GET_SET_RESULTS, { matchId }),
  ]);

  const match = matchTeamsData.matches_by_pk;
  if (!match) return res.status(404).json({ error: "Match not found" });

  const config = configData.match_config[0];
  if (!config) return res.status(400).json({ error: "Match config not found. Set up config first." });

  const sportType = config.sport_type;
  if (!["volleyball", "badminton"].includes(sportType)) {
    return res.status(400).json({ error: "Point scoring only applies to volleyball and badminton" });
  }

  // Determine previous scores
  const lastPoint = lastPointData.point_events.length > 0 ? lastPointData.point_events[0] : null;
  const prevA = lastPoint ? lastPoint.team_a_score : 0;
  const prevB = lastPoint ? lastPoint.team_b_score : 0;

  // Calculate new scores
  const isTeamA = scoringTeamId === match.team_a_id;
  const teamAScore = isTeamA ? prevA + 1 : prevA;
  const teamBScore = isTeamA ? prevB : prevB + 1;
  const scoringScore = isTeamA ? teamAScore : teamBScore;
  const otherScore = isTeamA ? teamBScore : teamAScore;
  const lead = scoringScore - otherScore;

  // Point number
  const pointNumber = lastPoint ? lastPoint.point_number + 1 : 1;

  // Check if this point wins the set/game
  let isSetWon = false;

  if (sportType === "volleyball") {
    const setsToWin = config.sets_to_win ?? 2;
    const pointsPerSet = config.points_per_set ?? 25;
    const finalSetPoints = config.final_set_points ?? 15;
    const maxSets = setsToWin * 2 - 1;
    const isFinalSet = setOrGameNumber === maxSets;
    const requiredPoints = isFinalSet ? finalSetPoints : pointsPerSet;

    if (scoringScore >= requiredPoints && lead >= 2) {
      isSetWon = true;
    }
  } else {
    // Badminton
    const pointsPerGame = config.points_per_game ?? 21;
    const hardCap = 30;

    if (scoringScore >= hardCap) {
      // Hard cap: first to 30 wins regardless of lead
      isSetWon = true;
    } else if (scoringScore >= pointsPerGame && lead >= 2) {
      isSetWon = true;
    }
  }

  // Determine set results and match outcome
  let isMatchWon = false;
  let setWinnerId: string | null = null;
  let matchWinnerId: string | null = null;
  let setsWonA = setResultsData.set_results.filter(r => r.winner_team_id === match.team_a_id).length;
  let setsWonB = setResultsData.set_results.filter(r => r.winner_team_id === match.team_b_id).length;

  if (isSetWon) {
    setWinnerId = scoringTeamId;

    // Insert set result
    await hasuraAdmin.mutate<{ insert_set_results_one: { id: string } }>(
      INSERT_SET_RESULT,
      {
        object: {
          match_id: matchId,
          set_or_game_number: setOrGameNumber,
          team_a_final_score: teamAScore,
          team_b_final_score: teamBScore,
          winner_team_id: scoringTeamId,
        },
      }
    );

    // Update sets won counts
    if (isTeamA) { setsWonA++; } else { setsWonB++; }

    // Check if match is won
    const requiredSets = sportType === "volleyball"
      ? (config.sets_to_win ?? 2)
      : (config.games_to_win ?? 2);

    if ((isTeamA && setsWonA >= requiredSets) || (!isTeamA && setsWonB >= requiredSets)) {
      isMatchWon = true;
      matchWinnerId = scoringTeamId;
    }
  }

  // Insert point event
  const insertResult = await hasuraAdmin.mutate<{ insert_point_events_one: { id: string } }>(
    INSERT_POINT_EVENT,
    {
      object: {
        match_id: matchId,
        set_or_game_number: setOrGameNumber,
        point_number: pointNumber,
        scoring_team_id: scoringTeamId,
        team_a_score: teamAScore,
        team_b_score: teamBScore,
        is_set_point: isSetWon,
        is_match_point: isMatchWon,
        serving_team_id: servingTeamId ?? null,
        point_type: pointType ?? null,
      },
    }
  );

  // Update match_scores for backward compatibility
  const setLabel = sportType === "volleyball" ? "Set" : "Game";
  const liveNote = `${setLabel} ${setOrGameNumber}: ${teamAScore}-${teamBScore}`;

  await hasuraAdmin.mutate(UPSERT_MATCH_SCORE_SET, {
    matchId,
    inningsOrSet: setOrGameNumber,
    teamAScore: String(teamAScore),
    teamBScore: String(teamBScore),
    liveNote,
  });

  // If match is won, complete it
  if (isMatchWon && matchWinnerId) {
    await hasuraAdmin.mutate(COMPLETE_MATCH_POINT, { matchId, winnerId: matchWinnerId });

    // Build result text: "Team A won 3-1 (25-19, 23-25, 25-20, 25-18)"
    const allSets = [...setResultsData.set_results, {
      set_or_game_number: setOrGameNumber,
      team_a_final_score: teamAScore,
      team_b_final_score: teamBScore,
      winner_team_id: scoringTeamId,
    }];
    allSets.sort((a, b) => a.set_or_game_number - b.set_or_game_number);

    const winnerName = scoringTeamId === match.team_a_id ? match.team_a.name : match.team_b.name;
    const setScores = allSets.map(s => `${s.team_a_final_score}-${s.team_b_final_score}`).join(", ");
    const resultText = `${winnerName} won ${setsWonA}-${setsWonB} (${setScores})`;

    await hasuraAdmin.mutate(UPSERT_MATCH_SCORE_RESULT, { matchId, result: resultText });
  }

  res.status(200).json({
    pointEventId: insertResult.insert_point_events_one.id,
    teamAScore,
    teamBScore,
    pointNumber,
    isSetWon,
    isMatchWon,
    setWinner: setWinnerId,
    matchWinner: matchWinnerId,
    setsWonA,
    setsWonB,
  });
}

// ── Action: undo-point — undo the last volleyball/badminton point ───────

async function handleUndoPoint(req: VercelRequest, res: VercelResponse) {
  const { matchId, setOrGameNumber } = req.body;

  if (!matchId || !setOrGameNumber) {
    return res.status(400).json({ error: "matchId and setOrGameNumber are required" });
  }

  const auth = await verifyAdmin(req, matchId);
  if ("error" in auth) return res.status(auth.status).json({ error: auth.error });

  // Get the last point for this match + set
  const lastPointData = await hasuraAdmin.query<LastPointResult>(
    GET_LAST_POINT, { matchId, setNumber: setOrGameNumber }
  );

  if (lastPointData.point_events.length === 0) {
    return res.status(400).json({ error: "No points to undo in this set/game" });
  }

  const lastPoint = lastPointData.point_events[0];

  // If the last point was a set point, we need to undo the set result too
  if (lastPoint.is_set_point) {
    // Delete the set result for this set
    await hasuraAdmin.mutate(DELETE_SET_RESULT, { matchId, setNumber: setOrGameNumber });

    // Check if the match was completed — if so, reopen it
    const matchData = await hasuraAdmin.query<MatchWithTeamsResult>(GET_MATCH_WITH_TEAMS, { matchId });
    if (matchData.matches_by_pk?.status === "completed") {
      await hasuraAdmin.mutate(REOPEN_MATCH, { matchId });
    }
  }

  // Delete the point event
  await hasuraAdmin.mutate(DELETE_POINT_EVENT, { id: lastPoint.id });

  // Get the new last point to determine current scores
  const newLastPointData = await hasuraAdmin.query<LastPointResult>(
    GET_LAST_POINT, { matchId, setNumber: setOrGameNumber }
  );

  const newTeamAScore = newLastPointData.point_events.length > 0
    ? newLastPointData.point_events[0].team_a_score
    : 0;
  const newTeamBScore = newLastPointData.point_events.length > 0
    ? newLastPointData.point_events[0].team_b_score
    : 0;

  // Fetch config for label
  const configData = await hasuraAdmin.query<MatchConfigFullResult>(GET_MATCH_CONFIG_FULL, { matchId });
  const sportType = configData.match_config[0]?.sport_type ?? "volleyball";
  const setLabel = sportType === "badminton" ? "Game" : "Set";
  const liveNote = `${setLabel} ${setOrGameNumber}: ${newTeamAScore}-${newTeamBScore}`;

  // Update match_scores backward compat
  await hasuraAdmin.mutate(UPSERT_MATCH_SCORE_SET, {
    matchId,
    inningsOrSet: setOrGameNumber,
    teamAScore: String(newTeamAScore),
    teamBScore: String(newTeamBScore),
    liveNote,
  });

  res.status(200).json({
    undone: true,
    newTeamAScore,
    newTeamBScore,
  });
}

// ── Action: delete-match — delete a match and all related data ───────────

const DELETE_MATCH_CASCADE = `
  mutation DeleteMatch($matchId: uuid!) {
    delete_ball_events(where: { match_id: { _eq: $matchId } }) { affected_rows }
    delete_point_events(where: { match_id: { _eq: $matchId } }) { affected_rows }
    delete_set_results(where: { match_id: { _eq: $matchId } }) { affected_rows }
    delete_innings(where: { match_id: { _eq: $matchId } }) { affected_rows }
    delete_match_scores(where: { match_id: { _eq: $matchId } }) { affected_rows }
    delete_match_players(where: { match_id: { _eq: $matchId } }) { affected_rows }
    delete_match_config(where: { match_id: { _eq: $matchId } }) { affected_rows }
    delete_matches_by_pk(id: $matchId) { id }
  }
`;

async function handleDeleteMatch(req: VercelRequest, res: VercelResponse) {
  const { matchId } = req.body;

  if (!matchId) {
    return res.status(400).json({ error: "matchId is required" });
  }

  const auth = await verifyAdmin(req, matchId);
  if ("error" in auth) return res.status(auth.status).json({ error: auth.error });

  await hasuraAdmin.mutate(DELETE_MATCH_CASCADE, { matchId });

  res.status(200).json({ deleted: true, matchId });
}

// ── Action: delete-tournament ─────────────────────────────────────────────

const DELETE_TOURNAMENT_CASCADE = `
  mutation DeleteTournament($tournamentId: uuid!) {
    delete_ball_events(where: { match: { tournament_id: { _eq: $tournamentId } } }) { affected_rows }
    delete_point_events(where: { match: { tournament_id: { _eq: $tournamentId } } }) { affected_rows }
    delete_set_results(where: { match: { tournament_id: { _eq: $tournamentId } } }) { affected_rows }
    delete_innings(where: { match: { tournament_id: { _eq: $tournamentId } } }) { affected_rows }
    delete_match_scores(where: { match: { tournament_id: { _eq: $tournamentId } } }) { affected_rows }
    delete_match_players(where: { match: { tournament_id: { _eq: $tournamentId } } }) { affected_rows }
    delete_match_config(where: { match: { tournament_id: { _eq: $tournamentId } } }) { affected_rows }
    delete_matches(where: { tournament_id: { _eq: $tournamentId } }) { affected_rows }
    delete_points_table(where: { tournament_id: { _eq: $tournamentId } }) { affected_rows }
    delete_players(where: { team: { tournament_id: { _eq: $tournamentId } } }) { affected_rows }
    delete_teams(where: { tournament_id: { _eq: $tournamentId } }) { affected_rows }
    delete_tournament_admins(where: { tournament_id: { _eq: $tournamentId } }) { affected_rows }
    delete_tournaments_by_pk(id: $tournamentId) { id }
  }
`;

const CHECK_TOURNAMENT_OWNER = `
  query CheckTournamentOwner($tournamentId: uuid!) {
    tournaments_by_pk(id: $tournamentId) {
      id created_by
    }
  }
`;

// ── Action: quick-match ─────────────────────────────────────────────────

const INSERT_TOURNAMENT = `
  mutation InsertTournament(
    $name: String!, $sportId: uuid!, $format: String!,
    $isPublic: Boolean!, $createdBy: uuid!, $metadata: jsonb!
  ) {
    insert_tournaments_one(object: {
      name: $name, sport_id: $sportId, format: $format,
      is_public: $isPublic, created_by: $createdBy, metadata: $metadata
    }) { id }
  }
`;

const INSERT_TOURNAMENT_ADMIN = `
  mutation InsertTournamentAdmin($tournamentId: uuid!, $userId: uuid!) {
    insert_tournament_admins_one(object: {
      tournament_id: $tournamentId, user_id: $userId, role: "admin"
    }) { id }
  }
`;

const INSERT_TEAM = `
  mutation InsertTeam($tournamentId: uuid!, $name: String!) {
    insert_teams_one(object: {
      tournament_id: $tournamentId, name: $name
    }) { id }
  }
`;

const INSERT_MATCH = `
  mutation InsertMatch(
    $tournamentId: uuid!, $teamAId: uuid!, $teamBId: uuid!, $status: String!
  ) {
    insert_matches_one(object: {
      tournament_id: $tournamentId, team_a_id: $teamAId, team_b_id: $teamBId,
      status: $status, match_number: 1
    }) { id }
  }
`;

async function handleQuickMatch(req: VercelRequest, res: VercelResponse) {
  const { sportId, teamAName, teamBName, metadata } = req.body;

  if (!sportId || !teamAName || !teamBName) {
    return res.status(400).json({ error: "sportId, teamAName, teamBName are required" });
  }

  const userId = await verifyJWT(req.headers.authorization);
  if (!userId) return res.status(401).json({ error: "Unauthorized" });

  const tournamentName = `${teamAName} vs ${teamBName}`;
  const tournamentMetadata = {
    ...(metadata || {}),
    type: "quick_match",
    hidden: true,
  };

  // 1. Create tournament
  const tournamentResult = await hasuraAdmin.mutate<{ insert_tournaments_one: { id: string } }>(
    INSERT_TOURNAMENT,
    {
      name: tournamentName,
      sportId,
      format: "knockout",
      isPublic: true,
      createdBy: userId,
      metadata: tournamentMetadata,
    }
  );
  const tournamentId = tournamentResult.insert_tournaments_one.id;

  // 2. Add creator as tournament admin
  await hasuraAdmin.mutate(INSERT_TOURNAMENT_ADMIN, {
    tournamentId,
    userId,
  });

  // 3. Create Team A
  const teamAResult = await hasuraAdmin.mutate<{ insert_teams_one: { id: string } }>(
    INSERT_TEAM,
    { tournamentId, name: teamAName }
  );
  const teamAId = teamAResult.insert_teams_one.id;

  // 4. Create Team B
  const teamBResult = await hasuraAdmin.mutate<{ insert_teams_one: { id: string } }>(
    INSERT_TEAM,
    { tournamentId, name: teamBName }
  );
  const teamBId = teamBResult.insert_teams_one.id;

  // 5. Create match
  const matchResult = await hasuraAdmin.mutate<{ insert_matches_one: { id: string } }>(
    INSERT_MATCH,
    { tournamentId, teamAId, teamBId, status: "upcoming" }
  );
  const matchId = matchResult.insert_matches_one.id;

  res.status(200).json({ tournamentId, matchId, teamAId, teamBId });
}

async function handleDeleteTournament(req: VercelRequest, res: VercelResponse) {
  const { tournamentId } = req.body;
  if (!tournamentId) {
    return res.status(400).json({ error: "tournamentId is required" });
  }

  const userId = await verifyJWT(req.headers.authorization);
  if (!userId) return res.status(401).json({ error: "Unauthorized" });

  // Only tournament creator can delete
  const data = await hasuraAdmin.query<{ tournaments_by_pk: { id: string; created_by: string } | null }>(
    CHECK_TOURNAMENT_OWNER, { tournamentId }
  );
  if (!data.tournaments_by_pk) return res.status(404).json({ error: "Tournament not found" });
  if (data.tournaments_by_pk.created_by !== userId) {
    return res.status(403).json({ error: "Only the tournament creator can delete it" });
  }

  await hasuraAdmin.mutate(DELETE_TOURNAMENT_CASCADE, { tournamentId });
  res.status(200).json({ deleted: true, tournamentId });
}

// ── Main Handler (Router) ────────────────────────────────────────────────

export default async function handler(
  req: VercelRequest,
  res: VercelResponse
): Promise<void> {
  if (req.method === "OPTIONS") { res.status(200).end(); return; }
  if (req.method !== "POST") { res.status(405).json({ error: "Method not allowed" }); return; }

  try {
    const action = req.body?.action as string;

    switch (action) {
      case "config":
        await handleConfig(req, res);
        return;
      case "players":
        await handlePlayers(req, res);
        return;
      case "ball":
        await handleBall(req, res);
        return;
      case "undo-ball":
        await handleUndoBall(req, res);
        return;
      case "innings":
        await handleInnings(req, res);
        return;
      case "point":
        await handlePoint(req, res);
        return;
      case "undo-point":
        await handleUndoPoint(req, res);
        return;
      case "delete-match":
        await handleDeleteMatch(req, res);
        return;
      case "delete-tournament":
        await handleDeleteTournament(req, res);
        return;
      case "quick-match":
        await handleQuickMatch(req, res);
        return;
      default:
        res.status(400).json({
          error: `Unknown action: "${action}". Valid: config, players, ball, undo-ball, innings, point, undo-point, delete-match, delete-tournament, quick-match`,
        });
    }
  } catch (error: unknown) {
    const message = error instanceof Error ? error.message : "Internal server error";
    console.error("scoring error:", error);
    res.status(500).json({ error: message });
  }
}
