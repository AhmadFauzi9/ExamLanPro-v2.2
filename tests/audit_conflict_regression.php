<?php
$dir = sys_get_temp_dir() . '/examlan-conflict-' . bin2hex(random_bytes(8));
mkdir($dir);
define('EXAMLAN_STORAGE', $dir);
define('EXAMLAN_DB_FILE', $dir . '/db_kuis.json');
define('EXAMLAN_BACKUP_DIR', $dir . '/backups');
define('DEFAULT_TEACHER_HASH', 'test');
define('TOKEN_ROTATION_INTERVAL', 600);
require __DIR__ . '/../backend/helpers/Utils.php';
require __DIR__ . '/../backend/services/Database.php';
$initial = ['questions'=>[['id'=>'test']], 'students'=>[], 'results'=>[], 'audit_logs'=>[], 'settings'=>['require_student_password'=>true]];
file_put_contents(EXAMLAN_DB_FILE, json_encode($initial));
$first = Database::load();
$other = $first;
$other['results'][] = ['id'=>'other'];
file_put_contents(EXAMLAN_DB_FILE, json_encode($other));
$first['students'][] = ['nis'=>'test'];
try { Database::save($first); throw new Exception('Benturan tidak terdeteksi.'); }
catch (RuntimeException $e) {
    $actual = json_decode(file_get_contents(EXAMLAN_DB_FILE), true);
    if (($actual['results'][0]['id'] ?? '') !== 'other') throw new Exception('Data tersimpan ditimpa.');
    echo "Lulus: perubahan yang berbenturan ditolak tanpa menimpa hasil lain.\n";
}
