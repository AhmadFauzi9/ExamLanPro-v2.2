<?php
header('Content-Type: application/json');
if (($_GET['action'] ?? '') === 'submit_result') {
    http_response_code(500);
    echo json_encode(['status' => 'error', 'message' => 'Data gagal disimpan di server. Periksa penyimpanan dan coba lagi.']);
} else {
    echo json_encode(['questions' => [], 'students' => [], 'settings' => ['require_student_password' => true]]);
}
