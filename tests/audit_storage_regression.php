<?php
$base = sys_get_temp_dir() . '/examlan-missing-' . bin2hex(random_bytes(8));
define('EXAMLAN_STORAGE', $base);
define('EXAMLAN_DB_FILE', $base . '/db_kuis.json');
require __DIR__ . '/../backend/services/Database.php';
$data = ['questions' => [['id' => 'test']]];
try {
    Database::saveRaw($data);
    fwrite(STDERR, "Penyimpanan gagal tidak dilaporkan.\n");
    exit(1);
} catch (RuntimeException $e) {
    echo "Lulus: kegagalan penyimpanan dilaporkan.\n";
}
