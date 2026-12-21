<?php
// Exercise the actual template with coverage, profiling and a local DBGp client.
function check(bool $condition, string $message): void {
    if (!$condition) { throw new RuntimeException($message); }
}
check(extension_loaded('xdebug'), 'Xdebug is not loaded');
check(ini_get('xdebug.mode') === 'develop,coverage,debug,profile', 'Xdebug modes changed');
check(ini_get('xdebug.log') === '', 'Dedicated Xdebug logger must use its default');
$directory = sys_get_temp_dir().'/xdebug-test-'.bin2hex(random_bytes(6));
mkdir($directory, 0700);
$server = stream_socket_server('tcp://127.0.0.1:0', $errno, $error);
check($server !== false, 'Cannot start local DBGp listener: '.$error);
$address = stream_socket_get_name($server, false);
$port = substr(strrchr($address, ':'), 1);
file_put_contents($directory.'/fixture.php', <<<'CODE'
<?php
function doublePositive(int $value): int {
    if ($value > 0) {
        return $value * 2;
    }
    return 0;
}
doublePositive(2);
CODE);
file_put_contents($directory.'/child.php', <<<'CODE'
<?php
xdebug_start_code_coverage(XDEBUG_CC_UNUSED | XDEBUG_CC_DEAD_CODE);
require __DIR__.'/fixture.php';
$data = xdebug_get_code_coverage()[__DIR__.'/fixture.php'] ?? [];
xdebug_stop_code_coverage();
if (!in_array(1, $data, true) || !in_array(-1, $data, true)) {
    throw new RuntimeException('Executed and unexecuted coverage lines missing');
}
if (!xdebug_get_profiler_filename()) {
    throw new RuntimeException('Triggered profiler did not start');
}
echo "coverage-and-profile-ok\n";
CODE);
$process = null;
try {
    $environment = getenv();
    $environment['XDEBUG_TRIGGER'] = 'validation';
    $environment['XDEBUG_CONFIG'] = "client_host=127.0.0.1 client_port=$port connect_timeout_ms=1000";
    $process = proc_open([PHP_BINARY, '-d', "xdebug.output_dir=$directory", $directory.'/child.php'],
        [0 => ['pipe', 'r'], 1 => ['pipe', 'w'], 2 => ['pipe', 'w']], $pipes, null, $environment);
    check(is_resource($process), 'Cannot start debuggee');
    fclose($pipes[0]);
    $client = stream_socket_accept($server, 10);
    check($client !== false, 'No DBGp connection received');
    stream_set_timeout($client, 10);
    $initial = '';
    while (!str_contains($initial, '</init>')) {
        $chunk = fread($client, 4096);
        check($chunk !== false && $chunk !== '', 'Incomplete DBGp init packet');
        $initial .= $chunk;
    }
    check(str_contains($initial, 'protocol_version="1.0"'), 'Unexpected DBGp protocol');
    fwrite($client, "detach -i 1\0");
    while (!feof($client)) {
        fread($client, 4096);
        check(!stream_get_meta_data($client)['timed_out'], 'DBGp detach timed out');
    }
    fclose($client);
    $deadline = microtime(true) + 10;
    do {
        $state = proc_get_status($process);
        if (!$state['running']) { break; }
        usleep(10000);
    } while (microtime(true) < $deadline);
    check(!$state['running'], 'Debuggee did not exit after detach');
    $output = stream_get_contents($pipes[1]);
    $errors = stream_get_contents($pipes[2]);
    fclose($pipes[1]); fclose($pipes[2]);
    $status = proc_close($process); $process = null;
    check($status === 0, "Debuggee exited with $status: $errors");
    check(trim($output) === 'coverage-and-profile-ok', 'Coverage/profile check failed: '.$output);
    $profiles = glob($directory.'/cachegrind.out.*');
    check(count($profiles) === 1, 'Expected one profiler artifact');
    $profile = file_get_contents($profiles[0]);
    if (str_starts_with($profile, "\x1f\x8b")) { $profile = gzdecode($profile); }
    check(is_string($profile) && str_contains($profile, 'events:'), 'Invalid profiler artifact');
    echo "Xdebug DBGp handshake, coverage and triggered profiling passed.\n";
} finally {
    if (is_resource($process)) { proc_terminate($process, 9); proc_close($process); }
    fclose($server);
    foreach (glob($directory.'/*') as $file) { unlink($file); }
    rmdir($directory);
}
