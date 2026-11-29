import assert from 'node:assert/strict';

function storage() {
    const values = new Map();
    return { getItem: k => values.has(k) ? values.get(k) : null, setItem: (k,v) => values.set(k,String(v)), removeItem: k => values.delete(k) };
}
const listeners = {};
globalThis.window = { sessionStorage: storage(), localStorage: storage(), addEventListener: (name, fn) => { listeners[name] = fn; } };
globalThis.document = { getElementById: () => null };
let periodic;
globalThis.setInterval = fn => { periodic = fn; return 1; };
const { Storage } = await import('../frontend/src/utils/storage.js');
const { ExamContext } = await import('../frontend/src/context/ExamContext.js');
const { syncAnswers, initAutoSaveNetworkListener } = await import('../frontend/src/hooks/useAutoSave.js');
ExamContext.setAttemptToken('test');
ExamContext.setAnswers({0: 'old'});
Storage.setPendingAnswers({0: 'old'});
let release;
globalThis.fetch = () => new Promise(resolve => { release = resolve; });
const first = syncAnswers();
ExamContext.setAnswers({0: 'new'});
Storage.setPendingAnswers({0: 'new'});
release({ok:true,status:200,json:async () => ({status:'success'})});
await first;
assert.deepEqual(Storage.getPendingAnswers(), {0:'new'}, 'Respons lama tidak boleh menimpa jawaban baru');
globalThis.fetch = async () => ({ok:false,status:500,json:async () => ({status:'error',message:'Server gagal'})});
const failed = await syncAnswers();
assert.equal(failed.ok, false);
assert.equal(failed.status, 500);
assert.deepEqual(Storage.getPendingAnswers(), {0:'new'});
Storage.setPendingSubmission({attempt_token:'test',answers:{0:'new'}});
let retried = 0;
window.executeLiveReload = async silent => { assert.equal(silent, true); retried++; };
initAutoSaveNetworkListener();
await periodic();
await new Promise(resolve => setTimeout(resolve, 0));
assert.equal(retried, 1, 'Pengiriman tertunda harus dicoba ulang tanpa menunggu event online');
assert.ok(Storage.getPendingSubmission(), 'Antrean tidak boleh dihapus sebelum server berhasil menerima');
console.log('Lulus: jawaban terbaru aman, kegagalan server dikenali, dan antrean dicoba ulang.');
