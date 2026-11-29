<?php
/**
 * ExamLAN Pro - Authentication Middleware
 */

class AuthMiddleware {
    public static function teacherOnly(bool $allowPasswordChange = false): void {
        $timeout = TEACHER_SESSION_TIMEOUT;
        if (
            empty($_SESSION['teacher_authenticated']) ||
            empty($_SESSION['teacher_last_activity']) ||
            (time() - (int)$_SESSION['teacher_last_activity'] > $timeout)
        ) {
            $_SESSION = [];
            Response::forbidden('Akses guru ditolak. Silakan login sebagai guru.');
        }
        $_SESSION['teacher_last_activity'] = time();
        if (!$allowPasswordChange && empty(Database::load()['teacher_password_changed'])) {
            Response::error('Password awal harus diganti sebelum menggunakan fitur guru.', 403, ['must_change_password' => true]);
        }
    }

    public static function isTeacher(): bool {
        $timeout = TEACHER_SESSION_TIMEOUT;
        return !empty($_SESSION['teacher_authenticated']) &&
               !empty($_SESSION['teacher_last_activity']) &&
               (time() - (int)$_SESSION['teacher_last_activity'] <= $timeout);
    }
}
