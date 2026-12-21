# Smoke test Kasbon BE (auth + sync + admin reset) terhadap server lokal.
# Persiapan (di sesi PowerShell yang sama, nilai TIDAK ditampilkan skrip ini):
#   $env:INVITE_CODE = '<isi INVITE_CODE dari .env>'
#   $env:ADMIN_SECRET = '<isi ADMIN_SECRET dari .env>'
# Server harus hidup: di folder kasbon-be jalankan "npm run dev".
# Jalankan: .\scripts\smoke-test.ps1   (atau -Base http://localhost:3000)
# Tiap request memakai x-real-ip unik agar rate limit per IP tidak menumpuk antar request/run.
# Catatan: tiap jalan membuat 2 akun baru dengan email acak (batas register 10 per 15 menit).
param([string]$Base = 'http://localhost:3000')
$ErrorActionPreference = 'Stop'
if (-not $env:INVITE_CODE -or -not $env:ADMIN_SECRET) {
  throw 'Isi $env:INVITE_CODE dan $env:ADMIN_SECRET dulu (lihat komentar di atas file).'
}
$script:pass = 0; $script:fail = 0; $script:pushed = @{}

$ipSeed = [guid]::NewGuid().ToString('N').Substring(0, 4)
$script:ipSeq = 0
function NewIp() {
  $script:ipSeq++
  $a = ([Convert]::ToInt32($ipSeed.Substring(0, 2), 16) % 200) + 10
  $b = ([Convert]::ToInt32($ipSeed.Substring(2, 2), 16) % 200) + 10
  return "10.$a.$b.$(($script:ipSeq % 200) + 10)"
}

function Ok($nama, [bool]$cond, $info = '') {
  if ($cond) { $script:pass++; Write-Host "PASS  $nama" -ForegroundColor Green }
  else { $script:fail++; Write-Host "FAIL  $nama  $info" -ForegroundColor Red }
}
function Info($teks) { Write-Host "INFO  $teks" -ForegroundColor Yellow }

function Api($method, $path, $body = $null, $headers = @{}) {
  $h = @{}
  if ($null -ne $headers) { foreach ($k in $headers.Keys) { $h[$k] = $headers[$k] } }
  $h['x-real-ip'] = NewIp
  $p = @{ Uri = "$Base$path"; Method = $method; ContentType = 'application/json'; UseBasicParsing = $true; Headers = $h }
  if ($null -ne $body) { $p.Body = ($body | ConvertTo-Json -Depth 10) }
  try {
    $r = Invoke-WebRequest @p
    $b = $null; try { $b = $r.Content | ConvertFrom-Json } catch {}
    return @{ Status = [int]$r.StatusCode; Body = $b }
  } catch {
    $status = 0; $content = $null
    $resp = $_.Exception.Response
    if ($resp) { $status = [int]$resp.StatusCode }
    if ($_.ErrorDetails -and $_.ErrorDetails.Message) { $content = $_.ErrorDetails.Message }
    elseif ($resp -and $resp.GetResponseStream) {
      try { $sr = New-Object IO.StreamReader($resp.GetResponseStream()); $content = $sr.ReadToEnd() } catch {}
    }
    $b = $null; try { $b = $content | ConvertFrom-Json } catch {}
    return @{ Status = $status; Body = $b }
  }
}
function Is4xx($r) { return ($r.Status -ge 400 -and $r.Status -lt 500) }
function Now($menit = 0) {
  return (Get-Date).ToUniversalTime().AddMinutes($menit).ToString("yyyy-MM-dd'T'HH:mm:ss'Z'", [Globalization.CultureInfo]::InvariantCulture)
}
function NewDebt($id, $nama, $upd) {
  return @{ id = $id; arah = 'piutang'; nama = $nama; nominal_total = 1000; tanggal_pinjam = '2026-01-01'; jatuh_tempo = '2026-01-05'
            pengingat_h3 = $true; pengingat_h1 = $true; pengingat_h0 = $true; created_at = $upd; updated_at = $upd }
}
function NewPay($id, $debtId, $upd) {
  return @{ id = $id; debt_id = $debtId; nominal = 500; tanggal = '2026-01-02'; created_at = $upd; updated_at = $upd }
}
function PushSync($auth, $debts, $pays) {
  $r = Api POST '/sync/push' @{ debts = @($debts); payments = @($pays) } $auth
  if ($r.Body -and $r.Body.accepted) {
    foreach ($i in @($r.Body.accepted.debts)) { if ($i) { $script:pushed[$i] = 1 } }
    foreach ($i in @($r.Body.accepted.payments)) { if ($i) { $script:pushed[$i] = 1 } }
  }
  return $r
}
function NewId() { return [guid]::NewGuid().ToString() }
function Accepted($r, $id) { return ($r.Body -and $r.Body.accepted -and ((@($r.Body.accepted.debts) + @($r.Body.accepted.payments)) -contains $id)) }
function PullAll($auth, $limit) {
  $seen = @{}; $dupe = $false; $cursor = $null; $iter = 0; $more = $false
  do {
    $iter++
    $q = "/sync/pull?limit=$limit"; if ($cursor) { $q += "&cursor=$cursor" }
    $pg = Api GET $q $null $auth
    foreach ($x in (@($pg.Body.debts) + @($pg.Body.payments))) {
      if ($null -ne $x) { if ($seen.ContainsKey($x.id)) { $dupe = $true }; $seen[$x.id] = $x }
    }
    $cursor = $pg.Body.next_cursor; $more = [bool]$pg.Body.has_more
  } while ($more -and $iter -lt 40)
  return @{ Seen = $seen; Dupe = $dupe; Iter = $iter; Selesai = (-not $more) }
}

Write-Host "== Smoke test Kasbon BE: $Base ==" -ForegroundColor Cyan

# 1. Health
$h = Api GET '/health'
Ok 'health 200' ($h.Status -eq 200) "status=$($h.Status) (server hidup?)"
if ($h.Status -ne 200) { throw 'Server tidak merespons. Jalankan npm run dev dulu.' }

# 2. Register + login
$suf = [guid]::NewGuid().ToString('N').Substring(0, 8)
$emailA = "uji.a.$suf@example.com"; $passA = 'Aa1-' + [guid]::NewGuid().ToString('N').Substring(0, 16)
$emailB = "uji.b.$suf@example.com"; $passB = 'Bb2-' + [guid]::NewGuid().ToString('N').Substring(0, 16)

$r = Api POST '/auth/register' @{ nama = 'Uji A'; email = $emailA; password = $passA; invite_code = 'kode-salah-salah' }
Ok 'register: kode undangan salah ditolak (4xx)' (Is4xx $r) "status=$($r.Status)"
$r = Api POST '/auth/register' @{ nama = 'Uji A'; email = $emailA; password = $passA; invite_code = $env:INVITE_CODE }
Ok 'register A berhasil (201)' ($r.Status -eq 201) "status=$($r.Status)"
if ($r.Status -ne 201) { throw 'Register gagal; periksa INVITE_CODE, atau tunggu 15 menit bila kena pembatasan.' }
$r = Api POST '/auth/register' @{ nama = 'Uji A'; email = $emailA; password = $passA; invite_code = $env:INVITE_CODE }
Ok 'register: email ganda ditolak (4xx)' (Is4xx $r) "status=$($r.Status)"
$r = Api POST '/auth/register' @{ nama = 'Uji Pendek'; email = "pendek.$suf@example.com"; password = 'abc'; invite_code = $env:INVITE_CODE }
Ok 'register: password terlalu pendek ditolak (4xx)' (Is4xx $r) "status=$($r.Status)"

$r = Api POST '/auth/login' @{ email = $emailA; password = 'password-yang-salah-1' }
Ok 'login: password salah ditolak (401)' ($r.Status -eq 401) "status=$($r.Status)"
$login = Api POST '/auth/login' @{ email = $emailA; password = $passA }
Ok 'login A berhasil (200)' ($login.Status -eq 200) "status=$($login.Status)"
$auth = @{ Authorization = "Bearer $($login.Body.access_token)" }
$ref1 = $login.Body.refresh_token
# Simpan refresh token A untuk pengecekan setelah admin reset.
$refA = $ref1

# User B disiapkan lebih awal agar uji rotasi refresh tidak menambah login A.
$r = Api POST '/auth/register' @{ nama = 'Uji B'; email = $emailB; password = $passB; invite_code = $env:INVITE_CODE }
Ok 'register B berhasil (201)' ($r.Status -eq 201) "status=$($r.Status)"
$loginB = Api POST '/auth/login' @{ email = $emailB; password = $passB }
$authB = @{ Authorization = "Bearer $($loginB.Body.access_token)" }
$refB = $loginB.Body.refresh_token

$me0 = Api GET '/me'
Ok '/me tanpa token ditolak (401)' ($me0.Status -eq 401) "status=$($me0.Status)"
$me = Api GET '/me' $null $auth
Ok '/me dengan token (200) dan email cocok' ($me.Status -eq 200 -and $me.Body.email -eq $emailA) "status=$($me.Status)"
Ok '/me tidak membocorkan password_hash' ($me.Body -and ($me.Body.PSObject.Properties.Name -notcontains 'password_hash'))

# 3. Refresh: rotasi, toleransi, reuse (memakai token B)
$rf1 = Api POST '/auth/refresh' @{ refresh_token = $refB }
Ok 'refresh pertama (200)' ($rf1.Status -eq 200) "status=$($rf1.Status)"
$rf2 = Api POST '/auth/refresh' @{ refresh_token = $refB }
Ok 'refresh token lama dalam masa toleransi (200, satu kali)' ($rf2.Status -eq 200) "status=$($rf2.Status)"
$rf3 = Api POST '/auth/refresh' @{ refresh_token = $refB }
Ok 'refresh token lama ketiga kali ditolak (401)' ($rf3.Status -eq 401) "status=$($rf3.Status)"
$latest = if ($rf1.Status -eq 200) { $rf1.Body.refresh_token } else { $refB }
$rf4 = Api POST '/auth/refresh' @{ refresh_token = $latest }
Ok 'reuse mencabut seluruh family (token terbaru ikut ditolak, 401)' ($rf4.Status -eq 401) "status=$($rf4.Status)"

# $auth dan $refA dari login A tetap dipakai untuk tes berikutnya.

# 4. Sync push: merge "yang lebih baru menang"
$d1 = NewId; $t0 = Now -10
$p = PushSync $auth @(NewDebt $d1 'Satu' $t0) @()
Ok 'push: catatan baru diterima' (Accepted $p $d1) "status=$($p.Status)"
$p = PushSync $auth @(NewDebt $d1 'Satu' $t0) @()
Ok 'push: updated_at sama dilewati' (-not (Accepted $p $d1))
$p = PushSync $auth @(NewDebt $d1 'Satu-lama' (Now -60)) @()
Ok 'push: updated_at lebih lama dilewati' (-not (Accepted $p $d1))
$p = PushSync $auth @(NewDebt $d1 'Satu-baru' (Now 0)) @()
Ok 'push: updated_at lebih baru diterima' (Accepted $p $d1)
$pay1 = NewId
$p = PushSync $auth @() @(NewPay $pay1 $d1 (Now 0))
Ok 'push: pembayaran untuk catatan sendiri diterima' (Accepted $p $pay1)
$payX = NewId
$p = PushSync $auth @() @(NewPay $payX (NewId) (Now 0))
Ok 'push: pembayaran untuk catatan yang tidak ada ditolak' (-not (Accepted $p $payX))
$dBad = NewId
$p = PushSync $auth @(@{ id = $dBad; arah = 'salah'; nama = 'X'; nominal_total = 1; tanggal_pinjam = '2026-01-01'; jatuh_tempo = '2026-01-05'; pengingat_h3 = $true; pengingat_h1 = $true; pengingat_h0 = $true; created_at = (Now 0); updated_at = (Now 0) }) @()
Ok 'push: arah tidak valid ditolak' (-not (Accepted $p $dBad))
$dNeg = NewId; $neg = NewDebt $dNeg 'Negatif' (Now 0); $neg.nominal_total = -5
$p = PushSync $auth @($neg) @()
Ok 'push: nominal negatif ditolak' (-not (Accepted $p $dNeg))
$dTgl = NewId; $tgl = NewDebt $dTgl 'TanggalSalah' (Now 0); $tgl.jatuh_tempo = '2026-02-31'
$p = PushSync $auth @($tgl) @()
Ok 'push: tanggal kalender tidak sah (31 Feb) ditolak' (-not (Accepted $p $dTgl))
$dFut = NewId
$p = PushSync $auth @(NewDebt $dFut 'Masa depan' (Now 2880)) @()
if (Accepted $p $dFut) { Info 'updated_at 2 hari di masa depan DITERIMA (sebaiknya ditolak; lihat Tahap 5-fix butir 1)' }
else { Info 'updated_at 2 hari di masa depan ditolak (baik)' }

# 5. Pull dengan kursor dan limit kecil (campur debts dan payments)
$ids = @(); for ($n = 0; $n -lt 3; $n++) { $ids += (NewId) }
$pays = @(); for ($n = 0; $n -lt 3; $n++) { $pays += (NewId) }
$debts = @(); foreach ($i in $ids) { $debts += (NewDebt $i "Lot-$i" (Now 0)) }
$pyl = @(); $k = 0; foreach ($i in $pays) { $pyl += (NewPay $i $ids[$k] (Now 0)); $k++ }
$p = PushSync $auth $debts $pyl
Ok 'push: 3 catatan dan 3 pembayaran sekaligus diterima' ((Accepted $p $ids[0]) -and (Accepted $p $pays[2]))
$pull = PullAll $auth 2
Ok 'pull limit=2: selesai (tidak berputar tanpa akhir)' ($pull.Selesai) "iterasi=$($pull.Iter)"
Ok 'pull limit=2: tidak ada baris ganda' (-not $pull.Dupe)
Ok 'pull limit=2: semua baris yang diterima terambil' ($pull.Seen.Count -eq $script:pushed.Count) "terambil=$($pull.Seen.Count) diterima=$($script:pushed.Count)"
$row = $pull.Seen[$d1]
Ok 'pull: isi baris terbaru benar (nama Satu-baru)' ($row -and $row.nama -eq 'Satu-baru')
$pullBig = PullAll $auth 200
Ok 'pull limit=200: jumlah sama dengan limit kecil' ($pullBig.Seen.Count -eq $pull.Seen.Count)

# 6. Isolasi antar pengguna (user B sudah disiapkan di bagian 2)
$pb = PullAll $authB 50
Ok 'B tidak melihat data A (pull kosong)' ($pb.Seen.Count -eq 0) "terlihat=$($pb.Seen.Count)"
$p = PushSync $authB @(NewDebt $d1 'Dibajak' (Now 5)) @()
Ok 'B tidak bisa menimpa catatan A (id sama ditolak/dilewati)' (-not (Accepted $p $d1))
$payB = NewId
$p = PushSync $authB @() @(NewPay $payB $d1 (Now 5))
Ok 'B tidak bisa menambah pembayaran ke catatan A' (-not (Accepted $p $payB))
$pa = PullAll $auth 200
Ok 'data A tetap utuh setelah upaya B' ($pa.Seen[$d1].nama -eq 'Satu-baru' -and $pa.Seen.Count -eq $pull.Seen.Count)

# 7. Reset admin
$bad = Api POST '/auth/admin-reset' @{ email = $emailA } @{ 'X-Admin-Secret' = 'rahasia-salah-salah-salah-salah' }
Ok 'admin reset: secret salah ditolak (4xx)' (Is4xx $bad) "status=$($bad.Status)"
$none = Api POST '/auth/admin-reset' @{ email = $emailA }
Ok 'admin reset: tanpa header ditolak (4xx)' (Is4xx $none) "status=$($none.Status)"
$reset = Api POST '/auth/admin-reset' @{ email = $emailA } @{ 'X-Admin-Secret' = $env:ADMIN_SECRET }
Ok 'admin reset: secret benar (200) dan password sementara ada' ($reset.Status -eq 200 -and $reset.Body.temporary_password) "status=$($reset.Status)"
$tmp = $reset.Body.temporary_password
$old = Api POST '/auth/login' @{ email = $emailA; password = $passA }
Ok 'password lama tidak berlaku setelah reset (401)' ($old.Status -eq 401) "status=$($old.Status)"
$rfOld = Api POST '/auth/refresh' @{ refresh_token = $refA }
Ok 'refresh token lama dicabut setelah reset (401)' ($rfOld.Status -eq 401) "status=$($rfOld.Status)"
$new = Api POST '/auth/login' @{ email = $emailA; password = $tmp }
Ok 'login dengan password sementara berhasil (200)' ($new.Status -eq 200) "status=$($new.Status)"

# 8. Logout
$lo = Api POST '/auth/logout' @{ refresh_token = $new.Body.refresh_token }
Ok 'logout (200)' ($lo.Status -eq 200) "status=$($lo.Status)"
$after = Api POST '/auth/refresh' @{ refresh_token = $new.Body.refresh_token }
Ok 'refresh setelah logout ditolak (401)' ($after.Status -eq 401) "status=$($after.Status)"

Write-Host ''
$warna = if ($script:fail -eq 0) { 'Green' } else { 'Red' }
Write-Host "HASIL: $($script:pass) lulus, $($script:fail) gagal" -ForegroundColor $warna
Write-Host 'Skrip tidak mencetak token atau password. Kirim ke Claude hanya baris FAIL dan INFO bila ada.'
