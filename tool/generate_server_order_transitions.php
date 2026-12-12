#!/usr/bin/env php
<?php

/**
 * P04-FL-02 / P04-P4-03 -- THE SERVER'S OWN ANSWERS, EXTRACTED BY RUNNING ITS OWN CLASS.
 * =================================================================================================
 *
 * WHAT THIS REPLACES, AND WHY IT HAD TO BE REPLACED.
 *
 * `test/models/order_status_transitions_test.dart` opened by saying it asserts every one of the 81
 * `(from, to)` pairs *"against the server's matrix"*. It did not. It carried a SECOND hand-written
 * copy of the five server tables and a hand-written re-implementation of the composition, in a
 * local function called `_serverPermits`, and compared one transcription against another. A drift
 * that the author of the drift transcribed into both places passed. The Laravel repository's own
 * generator for the reverse direction says it in terms:
 *
 *     "The app side has its own test over the transcription. **It does not read the server's
 *      code**: it carries a SECOND hand-written copy of the matrix in its own `_ServerRules`
 *      class, so a drift that the author of the drift transcribed into both places passes there."
 *
 * CLAUDE.md's rule is flat: a duplicated figure is only safe if something checks it. Two copies and
 * nothing between them is the shape that rule exists to forbid.
 *
 * -------------------------------------------------------------------------------------------------
 * WHY A PHP GENERATOR THAT **EXECUTES** THE SERVER CLASS, RATHER THAN CONSUMING THE EXISTING JSON
 * -------------------------------------------------------------------------------------------------
 *
 * The existing manifest `tests/Support/ApiContract/manifests/flutter-order-transitions.json` runs
 * the OTHER WAY. Its own header names its source as
 * `StoreSyria_app98/lib/core/model/order_status_transitions.dart`: it is a snapshot of what THIS
 * app transcribes, extracted by the server lane so that the SERVER's CI can compare it against the
 * PHP constants. Consuming it here would compare this app's predicate against a snapshot of this
 * app's own tables -- circular, and green by construction. So it is deliberately not consumed.
 *
 * Three ways to get the server's rules into a Dart test were available and this is the third:
 *
 *   1. transcribe them again -- what was there, and what is being removed;
 *   2. extract the five TABLES from the PHP text and re-implement the COMPOSITION in Dart -- better,
 *      but the composition is where the subtlety lives (an echo is not judged at all, an
 *      ungoverned word is refused only out of a forward-only state, two rules are total and never
 *      reach the matrix), so the remaining transcription would be the risky half;
 *   3. **load `FulfilmentStateMachine` and ask it.** It has ZERO `use` imports and its only
 *      framework dependency is `__()` on the refusal sentences, so a 4-line stub is the whole
 *      bootstrap -- no Laravel, no container, no database. `matrix()` is public and its docblock
 *      says what it is for: *"The whole matrix, for a test that wants to assert it rather than
 *      re-derive it."*
 *
 * So this script computes every verdict by calling the server's own three methods in the server's
 * own order, and the Dart test reads the ANSWERS as data. No composition is transcribed anywhere.
 *
 * -------------------------------------------------------------------------------------------------
 * THE COMPOSITION IS PINNED BY ITS SOURCE TEXT, BECAUSE THAT PART CANNOT BE EXECUTED HERE
 * -------------------------------------------------------------------------------------------------
 *
 * The order of the three calls lives in `Api\DashboardController::updateStatus`, which cannot be
 * loaded without the framework. So the one thing this script assumes is checked against the
 * controller's own bytes instead: the three calls must appear in that method, in that order, inside
 * the `$deliveredStatusChanges` guard. If the server re-orders them, adds a fourth or drops one,
 * this script EXITS NON-ZERO and names what moved rather than quietly emitting a matrix that is no
 * longer the server's.
 *
 * COMMENTS ARE STRIPPED WITH `token_get_all()` BEFORE ANY TEXT SEARCH, which is not hygiene: it is
 * CLAUDE.md's census-reads-comments trap, hit eight times in that repository. `updateStatus`'s own
 * docblocks quote the composition line by line while explaining it, and `FulfilmentStateMachine`'s
 * prose quotes its own table rows, so a regex over raw bytes would read prose about a rule as the
 * rule.
 *
 * -------------------------------------------------------------------------------------------------
 * WHAT THIS CANNOT SEE, STATED RATHER THAN PAPERED OVER
 * -------------------------------------------------------------------------------------------------
 *
 * The emitted artifact is committed, because the Flutter test runner has no PHP and no Laravel
 * checkout. A committed snapshot can go stale, and `flutter-endpoints.json` once did -- by three
 * endpoints, all three of them order endpoints that had just moved. Two mitigations, both real:
 *
 *   - this script has a `--verify` mode that re-computes and exits non-zero on any difference, so
 *     refreshing is one command and checking is the same command;
 *   - the reverse ratchet already exists in the Laravel repository and runs in ITS CI, which is
 *     where `PERMITTED` is actually edited.
 *
 * What neither covers is this app changing its own predicate AND its own snapshot in one commit.
 * That is the residue, it is named here, and it is strictly smaller than the residue of the two
 * hand-written copies this replaces.
 *
 * USAGE
 *
 *     php tool/generate_server_order_transitions.php [/path/to/syriastore98]
 *     php tool/generate_server_order_transitions.php [/path/to/syriastore98] --verify
 */

const SCHEMA = 'server-order-transitions/1';

$args = array_slice($argv, 1);
$verify = in_array('--verify', $args, true);
$args = array_values(array_filter($args, static fn (string $a): bool => $a !== '--verify'));

$repo = rtrim($args[0] ?? '/home/user/syriastore98', '/');
$out = dirname(__DIR__) . '/test/contract/server-order-transitions.json';

$machineFile = $repo . '/app/Support/Orders/FulfilmentStateMachine.php';
$controllerFile = $repo . '/app/Http/Controllers/Api/DashboardController.php';

foreach ([$machineFile, $controllerFile] as $file) {
    if (! is_file($file)) {
        fwrite(STDERR, "No such file: {$file}\n");
        fwrite(STDERR, "Usage: {$argv[0]} /path/to/syriastore98 [--verify]\n");
        exit(1);
    }
}

/**
 * The source of a PHP file with every comment removed.
 *
 * `token_get_all()` and not a regex: a `/* *\/` regex cannot tell a comment from a string literal
 * holding those characters, and this repository's rule is the tokenizer.
 */
function strippedSource(string $file): string
{
    $out = '';

    foreach (token_get_all((string) file_get_contents($file)) as $token) {
        if (is_array($token)) {
            if ($token[0] === T_COMMENT || $token[0] === T_DOC_COMMENT) {
                continue;
            }

            $out .= $token[1];

            continue;
        }

        $out .= $token;
    }

    return $out;
}

/** Whitespace collapsed, so that a re-wrap of the source is not reported as a change. */
function collapse(string $text): string
{
    return trim((string) preg_replace('/\s+/', ' ', $text));
}

function fail(string $message): void
{
    fwrite(STDERR, "FAIL: {$message}\n");
    exit(1);
}

/*
 * -------------------------------------------------------------------------------------------------
 * 1. THE COMPOSITION, PINNED AGAINST THE CONTROLLER'S OWN BYTES.
 * -------------------------------------------------------------------------------------------------
 */
$controller = collapse(strippedSource($controllerFile));

$guard = '$deliveredStatusChanges = $hasDeliveredStatus && $oldDeliveredStatus !== (int) $newDeliveredStatus;';

if (! str_contains($controller, $guard)) {
    fail(
        "the `\$deliveredStatusChanges` guard is not in DashboardController::updateStatus as this "
        . "script assumes it. An echo may no longer be exempt from judgement. Expected to find: {$guard}"
    );
}

$composition = '$fulfilmentRefusal = \App\Support\Orders\FulfilmentStateMachine::refusalForLeaving($order->delivered_status) '
    . '?? \App\Support\Orders\FulfilmentStateMachine::refusalForTargetState( $order->delivered_status, $newDeliveredStatus ) '
    . '?? \App\Support\Orders\FulfilmentStateMachine::refusalFor( $order->delivered_status, '
    . 'self::FULFILMENT_WORD_FOR_STATUS[$newDeliveredStatus] ?? null );';

if (! str_contains($controller, collapse($composition))) {
    fail(
        'the three-call composition in DashboardController::updateStatus is not the one this script '
        . "computes with. Re-read the method and update this script. Expected: {$composition}"
    );
}

/*
 * -------------------------------------------------------------------------------------------------
 * 2. `FULFILMENT_WORD_FOR_STATUS`, resolved through the machine's own constants.
 * -------------------------------------------------------------------------------------------------
 *
 * The constant is PRIVATE on a controller that cannot be loaded without the framework, so its
 * entries are read out of the stripped source and every name on both sides is resolved through
 * `FulfilmentStateMachine`'s real constants. A name that does not exist there is a hard failure
 * rather than a silently dropped row.
 */
if (preg_match('/private const FULFILMENT_WORD_FOR_STATUS = \[(.*?)\];/s', $controller, $m) !== 1) {
    fail('could not find `private const FULFILMENT_WORD_FOR_STATUS` in DashboardController');
}

$wordBlock = $m[1];

/*
 * -------------------------------------------------------------------------------------------------
 * 3. LOAD THE MACHINE. A `__()` STUB IS THE WHOLE BOOTSTRAP.
 * -------------------------------------------------------------------------------------------------
 *
 * The sentences are never compared here -- only whether a refusal came back at all -- so returning
 * the key unchanged is both sufficient and what Laravel itself does for a key with no catalogue
 * entry, which `FulfilmentStateMachine`'s own message docblock records.
 */
if (! function_exists('__')) {
    function __($key, $replace = [], $locale = null)
    {
        return $key;
    }
}

require $machineFile;

$machine = \App\Support\Orders\FulfilmentStateMachine::class;

if (! class_exists($machine)) {
    fail("requiring {$machineFile} did not define {$machine}");
}

$reflection = new ReflectionClass($machine);
$constants = $reflection->getConstants();

$constant = static function (string $name) use ($constants, $machine) {
    if (! array_key_exists($name, $constants)) {
        fail("{$machine} has no constant {$name}");
    }

    return $constants[$name];
};

$wordForStatus = [];

preg_match_all(
    '/FulfilmentStateMachine::(\w+)\s*=>\s*\\\\?App\\\\Support\\\\Orders\\\\FulfilmentStateMachine::(\w+)/',
    $wordBlock,
    $pairs,
    PREG_SET_ORDER
);

foreach ($pairs as $pair) {
    $wordForStatus[(string) $constant($pair[1])] = (string) $constant($pair[2]);
}

if ($wordForStatus === []) {
    fail('FULFILMENT_WORD_FOR_STATUS parsed to an empty map');
}

/*
 * -------------------------------------------------------------------------------------------------
 * 4. EVERY VERDICT, BY ASKING THE SERVER'S OWN METHODS IN THE SERVER'S OWN ORDER.
 * -------------------------------------------------------------------------------------------------
 */
$permits = static function (int $from, int $to) use ($machine, $wordForStatus): bool {
    /* `$deliveredStatusChanges`: an echo never reaches the machine at all. */
    if ($from === $to) {
        return true;
    }

    $refusal = $machine::refusalForLeaving($from)
        ?? $machine::refusalForTargetState($from, $to)
        ?? $machine::refusalFor($from, $wordForStatus[$to] ?? null);

    return $refusal === null;
};

/*
 * The nine values `orders.delivered_status` names, plus two it does not so that the unrecognised
 * arm is measured rather than assumed. `-1` and `99` stand in for the literal `'-'` one shipped
 * handler writes, which reaches a client as an int or not at all.
 */
$column = array_values(array_unique(array_map('intval', array_keys($machine::matrix()))));
sort($column);
$offColumn = [-1, 99];

$verdicts = [];

/*
 * CAST TO OBJECTS, AND THIS IS NOT COSMETIC. PHP turns the string key `'0'` into the INTEGER 0, so
 * a row keyed `'0'...'8'` becomes a LIST and `json_encode` emits a JSON ARRAY, while the outer map
 * -- whose keys run 0..8 and then -1 and 99 -- stays an OBJECT. The Dart reader would then be
 * handed two different JSON types for the two levels of the same structure and its lookup for
 * `0 -> 1` would miss. Measured: the first run of this generator did exactly that and the test
 * failed with "no recorded verdict for 0 -> 1". `ShipmentPayload` records the same hazard on the
 * wire -- an array whose keys are '0', '1' encodes as an array and one keyed '0', '2' as an object.
 */
foreach ([...$column, ...$offColumn] as $from) {
    $row = [];

    foreach ($column as $to) {
        $row[(string) $to] = $permits($from, $to);
    }

    $verdicts[(string) $from] = (object) $row;
}

$verdicts = (object) $verdicts;

/*
 * -------------------------------------------------------------------------------------------------
 * 5. THE ARTIFACT.
 * -------------------------------------------------------------------------------------------------
 */
$commit = trim((string) @shell_exec('git -C ' . escapeshellarg($repo) . ' rev-parse HEAD 2>/dev/null'));

$matrix = [];

foreach ($machine::matrix() as $state => $words) {
    $matrix[(string) $state] = array_values($words);
}

$document = [
    '_schema' => SCHEMA,
    '_comment' => 'GENERATED by tool/generate_server_order_transitions.php. The ANSWERS the Laravel '
        . 'order-status door gives, computed by loading App\\Support\\Orders\\FulfilmentStateMachine '
        . 'and calling its own three refusal methods in the order Api\\DashboardController::updateStatus '
        . 'composes them. Do not hand-edit: regenerate against a syriastore98 checkout, and use '
        . '--verify to check it.',
    '_server_source' => [
        'app/Support/Orders/FulfilmentStateMachine.php' => hash_file('sha256', $machineFile),
        'app/Http/Controllers/Api/DashboardController.php' => hash_file('sha256', $controllerFile),
    ],
    '_server_commit' => $commit === '' ? null : $commit,
    '_composition' => collapse($composition),
    '_echo_guard' => $guard,
    'column_values' => $column,
    'off_column_values' => $offColumn,
    'terminal' => array_values((array) $constant('TERMINAL')),
    'forward_only' => array_values((array) $constant('FORWARD_ONLY')),
    'unwritable_targets' => array_values((array) $constant('UNWRITABLE_TARGETS')),
    'word_for_status' => $wordForStatus,
    'permitted' => $matrix,
    'verdicts' => $verdicts,
];

$json = json_encode($document, JSON_PRETTY_PRINT | JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE) . "\n";

/*
 * THE RULE-BEARING KEYS, WHICH ARE WHAT `--verify` COMPARES -- AND THE CONTROL RUN IS WHAT FOUND
 * THE NEED FOR THE DISTINCTION.
 *
 * The first `--verify` implementation compared the whole file byte for byte, and the CONTROL for
 * the mutation test -- an UNMUTATED copy of the two server files in a scratch directory -- reported
 * STALE, because the copy is not a git checkout so `_server_commit` was null. The mutant and the
 * control were then indistinguishable, which is the false reading this repository's own discipline
 * exists to catch: a verifier that cries wolf on a provenance difference is one a developer stops
 * running, and the next real drift goes unseen.
 *
 * A comment-only edit to `DashboardController` is the same hazard with a sha256 instead of a
 * commit: the rules have not moved and the hash has. So `_server_commit`, `_server_source` and
 * `_comment` are PROVENANCE and are reported separately; everything below is a RULE and a
 * difference in it is a failure.
 */
const RULE_KEYS = [
    '_schema',
    '_composition',
    '_echo_guard',
    'column_values',
    'off_column_values',
    'terminal',
    'forward_only',
    'unwritable_targets',
    'word_for_status',
    'permitted',
    'verdicts',
];

if ($verify) {
    if (! is_file($out)) {
        fail("{$out} does not exist. Run this script without --verify to create it.");
    }

    $committed = json_decode((string) file_get_contents($out), true);

    if (! is_array($committed)) {
        fail("{$out} is not readable JSON. Run this script without --verify to rewrite it.");
    }

    $fresh = json_decode($json, true);
    $moved = [];

    foreach (RULE_KEYS as $key) {
        if (($committed[$key] ?? null) !== ($fresh[$key] ?? null)) {
            $moved[] = $key;
        }
    }

    $pairs = array_sum(array_map(static fn ($row): int => count((array) $row), (array) $verdicts));

    if ($moved !== []) {
        fail(
            "the committed artifact is STALE against {$repo}: " . implode(', ', $moved)
            . ". The server's rules have moved. Re-run this script without --verify, read the diff, "
            . 'and fix the Dart predicate it reddens.'
        );
    }

    if ((string) file_get_contents($out) !== $json) {
        fwrite(STDOUT,
            "OK: every rule matches the server at {$repo} ({$pairs} verdicts). Only PROVENANCE "
            . "differs (commit or file hashes), which is not a rule change -- re-run without "
            . "--verify to refresh it.\n");
        exit(0);
    }

    fwrite(STDOUT, "OK: the committed artifact matches the server at {$repo} ({$pairs} verdicts).\n");
    exit(0);
}

file_put_contents($out, $json);

$pairs = array_sum(array_map(static fn ($row): int => count((array) $row), (array) $verdicts));
fwrite(STDOUT, "Wrote {$out}: {$pairs} verdicts over " . count((array) $verdicts) . " from-states.\n");
