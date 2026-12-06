$ErrorActionPreference = 'Stop'
$testRoot = Join-Path ([System.IO.Path]::GetTempPath()) ('examlan-audit-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $testRoot | Out-Null
New-Item -ItemType Directory -Path (Join-Path $testRoot 'backend\storage') -Force | Out-Null
foreach ($folder in @('config', 'controllers', 'helpers', 'middleware', 'services')) {
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot "..\backend\$folder") -Destination (Join-Path $testRoot "backend\$folder") -Recurse
}
Copy-Item -LiteralPath (Join-Path $PSScriptRoot '..\backend\bootstrap.php') -Destination (Join-Path $testRoot 'backend\bootstrap.php')
Copy-Item -LiteralPath (Join-Path $PSScriptRoot '..\backend\Router.php') -Destination (Join-Path $testRoot 'backend\Router.php')
Copy-Item -LiteralPath (Join-Path $PSScriptRoot '..\api.php') -Destination (Join-Path $testRoot 'api.php')
$dbPath = Join-Path $testRoot 'backend\storage\db_kuis.json'
$token = 'test-attempt-token'
$sha = [System.Security.Cryptography.SHA256]::Create()
$key = -join ($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($token)) | ForEach-Object { $_.ToString('x2') })
$now = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
$quiz = @{ id='test'; title='Test'; status='ACTIVE'; duration=30; questions=@(@{type='mc'; question='Test'; options=@('a','b'); answer=0}, @{type='mc'; question='Test 2'; options=@('a','b'); answer=0}) }
$attempt = @{ token=$token; token_hash=$key; nis='123456'; name='Test'; class='7A'; quiz_id='test'; question_order=@(0,1); option_order=@{ '0'=@(0,1); '1'=@(0,1) }; answers=@{ '0'=0 }; started_at=$now; ends_at=$now+1800; updated_at=$now }
$db = @{ questions=@($quiz,@{id='empty';title='Kosong';duration=30;status='DRAFT';questions=@()}); students=@(@{nis='123456';name='Test';class='7A';password='TEST12'}); results=@(); active_attempts=@{}; student_sessions=@{}; settings=@{require_student_password=$true}; teacher_password_changed=$true; audit_logs=@(); trash=@{results=@();students=@();quizzes=@()} }
$db.teacher_password_hash = '$2y$12$Id0m0N5GLQeEaxfBCE9HW.vUv.C3bJR/BrJ6MPJKGmPTbGFX2ZC1m'
$db.results = @(@{id='review-test'; nis='654321'; code='test'; review_token='review-token'; breakdowns=@(@{question='test'})}, @{id='review-test-2'; nis='765432'; code='test'; review_token='review-token-2'; breakdowns=@()})
$db.active_attempts[$key] = $attempt
$db.student_sessions['123456'] = @{nis='123456'; name='Test'; class='7A'; ip='127.0.0.1'; status='WORKING'; attempt_token_hash=$key; last_seen=$now}
[System.IO.File]::WriteAllText($dbPath, ($db | ConvertTo-Json -Depth 50), (New-Object System.Text.UTF8Encoding($false)))
$port = 19000 + (Get-Random -Minimum 0 -Maximum 1000)
$server = Start-Process -FilePath 'E:\xampp\php\php.exe' -ArgumentList @('-S', "127.0.0.1:$port", '-t', $testRoot) -WindowStyle Hidden -PassThru
function Invoke-TestApi($action, $body) {
    try { $response = Invoke-WebRequest -Uri "http://127.0.0.1:$port/api.php?action=$action" -Method Post -ContentType 'application/json' -Body ($body | ConvertTo-Json -Depth 20 -Compress) -UseBasicParsing; return @{code=[int]$response.StatusCode; data=($response.Content | ConvertFrom-Json)} }
    catch { $response=$_.Exception.Response; if (!$response) { throw }; $reader=New-Object System.IO.StreamReader($response.GetResponseStream()); return @{code=[int]$response.StatusCode; data=($reader.ReadToEnd() | ConvertFrom-Json)} }
}
try {
    $ready = $false
    for ($i=0; $i -lt 30; $i++) { try { Invoke-WebRequest -Uri "http://127.0.0.1:$port/api.php?action=get_public_settings" -UseBasicParsing | Out-Null; $ready=$true; break } catch { Start-Sleep -Milliseconds 100 } }
    if (!$ready) { throw 'Server pengujian gagal dimulai.' }
    $identity = Invoke-TestApi 'lookup_student_identity' @{nis='123456'}
    if ($identity.code -ne 200 -or $identity.data.student.name -ne 'Test' -or $identity.data.student.class -ne '7A' -or $identity.data.student.PSObject.Properties.Name.Count -ne 2) { throw 'Pencarian identitas tidak mengembalikan data yang tepat dan terbatas.' }
    $missingIdentity = Invoke-TestApi 'lookup_student_identity' @{nis='999999'}
    if ($missingIdentity.code -ne 404) { throw 'NIS tidak terdaftar tidak ditolak.' }
    Write-Output 'Lulus: pencarian NIS hanya mengembalikan nama dan kelas.'
    $login = Invoke-WebRequest -Uri "http://127.0.0.1:$port/api.php?action=teacher_login" -Method Post -ContentType 'application/json' -Body '{"password":"admin123"}' -SessionVariable teacherSession -UseBasicParsing
    if (($login.Content | ConvertFrom-Json).status -ne 'success') { throw 'Login guru uji gagal.' }
    foreach ($archived in @($true, $false)) {
        $archiveBody = @{quiz_id='test'; archived=$archived} | ConvertTo-Json -Compress
        $archiveRes = Invoke-WebRequest -Uri "http://127.0.0.1:$port/api.php?action=set_result_archive" -Method Post -ContentType 'application/json' -Body $archiveBody -WebSession $teacherSession -UseBasicParsing
        if (($archiveRes.Content | ConvertFrom-Json).status -ne 'success') { throw 'Gagal mengubah status arsip.' }
        $archiveDb = Get-Content -Raw -LiteralPath $dbPath | ConvertFrom-Json
        $actual = [bool]$archiveDb.archived_result_quizzes.test
        if ($actual -ne $archived -or @($archiveDb.results).Count -ne 2 -or @($archiveDb.questions | Where-Object id -eq 'test')[0].status -ne 'ACTIVE') { throw 'Arsip mengubah data hasil atau status paket.' }
    }
    Write-Output 'Lulus: arsip dan pemulihan tidak mengubah hasil atau status paket.'
    foreach ($change in @(@{quiz_id='test';status='DRAFT';expected_status='ACTIVE'}, @{quiz_id='test';status='ACTIVE';expected_status='DRAFT'})) {
        $changed = Invoke-WebRequest -Uri "http://127.0.0.1:$port/api.php?action=set_quiz_status" -Method Post -ContentType 'application/json' -Body ($change | ConvertTo-Json -Compress) -WebSession $teacherSession -UseBasicParsing
        if (($changed.Content | ConvertFrom-Json).quiz_status -ne $change.status) { throw 'Perubahan status paket gagal.' }
    }
    try {
        $invalid = @{quiz_id='empty';status='ACTIVE';expected_status='DRAFT'} | ConvertTo-Json -Compress
        Invoke-WebRequest -Uri "http://127.0.0.1:$port/api.php?action=set_quiz_status" -Method Post -ContentType 'application/json' -Body $invalid -WebSession $teacherSession -UseBasicParsing | Out-Null
        throw 'Paket tanpa soal seharusnya tidak dapat diaktifkan.'
    } catch { if (!$_.Exception.Response -or [int]$_.Exception.Response.StatusCode -ne 400) { throw } }
    $saved = Get-Content -Raw -LiteralPath $dbPath | ConvertFrom-Json
    if (($saved.questions | Where-Object id -eq 'empty').status -ne 'DRAFT' -or @($saved.questions | Where-Object id -eq 'test')[0].questions.Count -ne 2) { throw 'Perubahan status mengubah data paket lain.' }
    Write-Output 'Lulus: ubah status paket aktif/draf dan validasi paket kosong.'
    $bulk = @{items=@(@{nis='654321';quiz_id='test'},@{nis='765432';quiz_id='test'},@{nis='654321';quiz_id='test'});attempts=2;reason='uji'} | ConvertTo-Json -Depth 10 -Compress
    $bulkResult = Invoke-WebRequest -Uri "http://127.0.0.1:$port/api.php?action=allow_retake_bulk" -Method Post -ContentType 'application/json' -Body $bulk -WebSession $teacherSession -UseBasicParsing
    if (($bulkResult.Content | ConvertFrom-Json).count -ne 2) { throw 'Izin terpilih tidak menghindari duplikasi siswa dan paket.' }
    $saved = Get-Content -Raw -LiteralPath $dbPath | ConvertFrom-Json
    if ($saved.retake_permissions.'654321_test'.remaining -ne 2 -or $saved.retake_permissions.'765432_test'.remaining -ne 2) { throw 'Izin ujian ulang terpilih gagal disimpan.' }
    try {
        $invalidBulk = @{items=@(@{nis='654321';quiz_id='test'},@{nis='000000';quiz_id='test'});attempts=4} | ConvertTo-Json -Depth 10 -Compress
        Invoke-WebRequest -Uri "http://127.0.0.1:$port/api.php?action=allow_retake_bulk" -Method Post -ContentType 'application/json' -Body $invalidBulk -WebSession $teacherSession -UseBasicParsing | Out-Null
        throw 'Hasil terpilih yang tidak tersedia seharusnya ditolak.'
    } catch {
        if (!$_.Exception.Response -or [int]$_.Exception.Response.StatusCode -ne 409) { throw }
    }
    $saved = Get-Content -Raw -LiteralPath $dbPath | ConvertFrom-Json
    if ($saved.retake_permissions.'654321_test'.remaining -ne 2) { throw 'Izin berubah meskipun pengajuan massal ditolak.' }
    Write-Output 'Lulus: izin ujian ulang terpilih, deduplikasi, dan penolakan atomik.'
    $health = Invoke-WebRequest -Uri "http://127.0.0.1:$port/api.php?action=system_status" -WebSession $teacherSession -UseBasicParsing
    $healthData = $health.Content | ConvertFrom-Json
    if ($healthData.status -ne 'success' -or @($healthData.checks).Count -ne 6 -or !($healthData.checks | Where-Object { $_.name -eq 'Database' -and $_.ok })) { throw 'Pemeriksaan status server tidak valid.' }
    Write-Output 'Lulus: status server memeriksa API, database, penyimpanan, ruang, sesi, dan cadangan.'
    foreach ($payload in @(@{quiz_id='all';enabled=$true}, @{quiz_id='test';enabled=$false})) {
        $answer = Invoke-WebRequest -Uri "http://127.0.0.1:$port/api.php?action=set_review_state" -Method Post -ContentType 'application/json' -Body ($payload | ConvertTo-Json -Compress) -WebSession $teacherSession -UseBasicParsing
        if (($answer.Content | ConvertFrom-Json).status -ne 'success') { throw 'Pengaturan pembahasan gagal.' }
    }
    $review = Invoke-WebRequest -Uri "http://127.0.0.1:$port/api.php?action=get_review&token=review-token" -UseBasicParsing
    if (($review.Content | ConvertFrom-Json).allowed) { throw 'Pembahasan paket yang ditutup masih terbuka.' }
    Write-Output 'Lulus: pembahasan paket tertutup setelah semua paket dibuka.'
    $res = Invoke-TestApi 'student_logout' @{nis='123456';attempt_token=$token}
    if ($res.code -ne 200) { throw 'Logout gagal.' }
    $res = Invoke-TestApi 'get_attempt' @{}
    $saved = Get-Content -Raw -LiteralPath $dbPath | ConvertFrom-Json
    if (!$saved.active_attempts.$key -or @($saved.active_attempts.$key.answers)[0] -ne 0) { throw 'Logout menghapus progres.' }
    $res = Invoke-TestApi 'student_login' @{nis='123456';password='TEST12';quiz_id='test'}
    if (!$res.data.resume_attempt -or @($res.data.attempt.answers)[0] -ne 0) { throw 'Resume tidak mengembalikan jawaban.' }
    $res = Invoke-TestApi 'submit_result' @{attempt_token=$token;force_submit=$true;answers=@{ '0'=0 }}
    if ($res.code -ne 400) { throw 'Force submit sebelum waktu habis tidak ditolak.' }
    $saved = Get-Content -Raw -LiteralPath $dbPath | ConvertFrom-Json
    $saved.active_attempts.$key.ends_at = $now - 10
    [System.IO.File]::WriteAllText($dbPath, ($saved | ConvertTo-Json -Depth 50), (New-Object System.Text.UTF8Encoding($false)))
    $res = Invoke-TestApi 'save_attempt_answers' @{attempt_token=$token;answers=@{ '0'=1; '1'=1 }}
    if ($res.code -ne 403) { throw 'Jawaban setelah waktu habis tidak ditolak.' }
    $res = Invoke-TestApi 'submit_result' @{attempt_token=$token;answers=@{ '0'=1; '1'=1 }}
    if ($res.code -ne 200 -or $res.data.wrong -ne 2) { throw 'Jawaban tertunda tidak dinilai setelah waktu habis.' }
    $saved = Get-Content -Raw -LiteralPath $dbPath | ConvertFrom-Json
    if (!$saved.results[0].late_answer_sync -or !$saved.active_attempts.$key.late_answer_sync) { throw 'Penanda sinkronisasi terlambat tidak tersimpan.' }
    $dashboard = Invoke-WebRequest -Uri "http://127.0.0.1:$port/api.php?action=teacher_dashboard" -WebSession $teacherSession -UseBasicParsing
    $mon = ($dashboard.Content | ConvertFrom-Json).monitoring | Where-Object { $_.nis -eq '123456' }
    if (!$mon.late_answer_sync) { throw 'Penanda sinkronisasi terlambat tidak muncul di data monitoring.' }
    Write-Output 'Lulus: jawaban tertunda dikirim dan dinilai setelah waktu habis tanpa perpanjangan.'
    Write-Output 'Lulus: logout dan resume, force submit, batas waktu, dan pengumpulan memakai jawaban server.'
    for ($i=0; $i -lt 18; $i++) {
        $lookup = Invoke-TestApi 'lookup_student_identity' @{nis='999999'}
        if ($lookup.code -ne 404) { throw 'Batas pencarian identitas terlalu cepat diterapkan.' }
    }
    $lookup = Invoke-TestApi 'lookup_student_identity' @{nis='123456'}
    if ($lookup.code -ne 429) { throw 'Batas pencarian identitas tidak diterapkan.' }
    Write-Output 'Lulus: pencarian identitas dibatasi per alamat jaringan.'
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'fixtures\failing_router.php') -Destination (Join-Path $testRoot 'backend\Router.php') -Force
    $res = Invoke-TestApi 'simulasi_gagal_simpan' @{}
    if ($res.code -ne 500 -or $res.data.status -ne 'error' -or $res.data.message -notmatch 'gagal disimpan') { throw 'API tidak mengembalikan pesan kegagalan penyimpanan.' }
    Write-Output 'Lulus: API mengembalikan HTTP 500 dan pesan gagal ketika penyimpanan gagal.'
    Write-Output "Salinan pengujian: $testRoot"
} finally {
    if ($server -and !$server.HasExited) { Stop-Process -Id $server.Id }
}
