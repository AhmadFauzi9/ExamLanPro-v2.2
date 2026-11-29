/**
 * ExamLAN Pro - Auto-Save & Offline Answer Synchronization Hook
 */

import { ExamContext } from '../context/ExamContext.js';
import { examApi } from '../api/examApi.js';
import { Storage } from '../utils/storage.js';
import { setText } from '../utils/dom.js';

let saveIndicatorTimer = null;
let saveInFlight = null;
let recoveryInFlight = false;

export function setSaveStatus(text, color = 'text-slate-500') {
    ExamContext.setSaveStatus(text, color);
    const el = document.getElementById('save-status');
    if (el) {
        el.textContent = text;
        el.className = `text-xs font-medium ${color}`;
    }
}

export function queueAnswerSave() {
    clearTimeout(saveIndicatorTimer);
    // Persist locally before debounce/network work so a refresh while offline cannot drop the latest answer.
    Storage.setPendingAnswers(ExamContext.studentAnswers);
    setSaveStatus('⟳ Menyimpan…', 'text-brand-600');
    saveIndicatorTimer = setTimeout(syncAnswers, 500);
}

export async function syncAnswers() {
    if (saveInFlight) {
        await saveInFlight;
        return syncAnswers();
    }
    const attemptToken = ExamContext.attemptToken;
    const answers = JSON.parse(JSON.stringify(ExamContext.studentAnswers || {}));
    if (!attemptToken) return { ok: false, message: 'Sesi ujian tidak tersedia.' };

    saveInFlight = (async () => {
    try {
        const res = await examApi.saveAnswers(attemptToken, answers);
        if (!res.ok) {
            if (res.status === 403) {
                setSaveStatus('Waktu habis — hubungi pengawas jika jawaban belum tersimpan', 'text-amber-600');
                return { ok: false, status: res.status, message: res.data?.message || 'Waktu ujian telah habis.' };
            }
            setSaveStatus('⚠ Gagal menyimpan ke server — jawaban tersimpan lokal', 'text-amber-600');
            return { ok: false, status: res.status, message: res.data?.message || res.error || 'Gagal menyimpan jawaban.' };
        }
        // Simpan backup di sessionStorage (BUKAN localStorage demi privasi & keamanan lab)
        if (JSON.stringify(answers) === JSON.stringify(ExamContext.studentAnswers || {})) {
            setSaveStatus('✓ Jawaban tersimpan', 'text-emerald-600');
        }
        return { ok: true };
    } catch (e) {
        // Simpan cadangan di sessionStorage jika koneksi LAN terputus
        setSaveStatus('⚠ Server belum merespons — jawaban tersimpan lokal', 'text-amber-600');
        return { ok: false, status: 0, message: e.message };
    }
    })();
    try { return await saveInFlight; } finally { saveInFlight = null; }
}

export function initAutoSaveNetworkListener() {
    const recover = async () => {
        if (recoveryInFlight) return;
        recoveryInFlight = true;
        try {
            if (!ExamContext.attemptToken && Storage.getActiveAttempt()?.token && typeof window.restoreActiveAttemptAfterRefresh === 'function') {
                await window.restoreActiveAttemptAfterRefresh();
            }

            // 1. Cek apakah ada antrean pengiriman ujian yang tertunda (pending submission)
            const pendingSub = Storage.getPendingSubmission();
            if (pendingSub && typeof window.executeLiveReload === 'function') {
                await window.executeLiveReload(true);
                return;
            }

            // 2. Sinkronkan jawaban lokal yang tertunda
            const pending = Storage.getPendingAnswers();
            if (pending && ExamContext.attemptToken) {
                ExamContext.setAnswers(pending);
                await syncAnswers();
            }
        } catch (e) {
            console.warn('Gagal sinkronisasi jawaban offline:', e);
        } finally {
            recoveryInFlight = false;
        }
    };
    window.addEventListener('online', recover);
    setInterval(() => {
        if (Storage.getPendingSubmission() || (!ExamContext.attemptToken && Storage.getActiveAttempt()?.token)) recover();
    }, 10000);
}
