/**
 * ExamLAN Pro - Authentication & Student Profile API
 */

import { apiRequest } from './apiClient.js';

export const authApi = {
    async lookupStudentIdentity(nis) {
        return apiRequest('lookup_student_identity', { method: 'POST', data: { nis } });
    },
    /**
     * Mengambil paket kuis dan data siswa terdaftar (tanpa kunci jawaban)
     */
    async getStudentData() {
        return apiRequest('get_student_data');
    },

    /**
     * Memvalidasi login siswa atau token resume ujian
     */
    async studentLogin(payload) {
        return apiRequest('student_login', {
            method: 'POST',
            data: payload
        });
    },

    async studentLogout(payload) {
        return apiRequest('student_logout', {
            method: 'POST',
            data: payload,
            keepalive: true
        });
    }
};
