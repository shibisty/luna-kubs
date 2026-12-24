<#
luna.ps1 - Luna on minikube (Windows, the Hyper-V driver).

  .\luna.ps1 start            minikube, the images (first time), secrets (first time), the
                              manifests, the hosts file; waits until every service is up
  .\luna.ps1 stop             stops minikube (the data stays)
  .\luna.ps1 restart          stop + start
  .\luna.ps1 restart auth     restarts one service (auth, dashboard, pages, files, forms, vault, nginx)
  .\luna.ps1 build [svc...]   builds images inside minikube and restarts those services
                              (all of them without names)
  .\luna.ps1 seed             db:seed --only Platform in the dashboard
  .\luna.ps1 status           minikube, the pods, the health of every host
  .\luna.ps1 logs <svc>       follows a service's log
  .\luna.ps1 test [svc...]    the Go tests of the services (all without names) against the
                              cluster's postgres: a port-forward, a database test_<svc> each;
                              the output also goes to test-results.log

start.bat, stop.bat and restart.bat run the first three. Hyper-V and the hosts file need an
administrator: the script asks for one (UAC) when it runs without.

nginx listens on the minikube VM's own ports 80 and 443 (hostPort, k8s/local/nginx.yaml), so
*.luna.local point at `minikube ip` in the hosts file: no tunnel, no port-forward. The VM's
address may change after a restart; start writes it again each time.
#>
param(
    [Parameter(Position = 0)][string]$Command = "status",
    [Parameter(Position = 1, ValueFromRemainingArguments = $true)][string[]]$Names
)

# Every kubectl call names the minikube context, so a DigitalOcean context made current by
# `doctl kubernetes cluster kubeconfig save` is never touched from here.
# Continue: Windows PowerShell turns a native command's stderr into errors, which Stop would
# make fatal; every command's exit code is checked instead (Run).
$ErrorActionPreference = "Continue"
$Root = $PSScriptRoot
$Hosts = @("auth.luna.local", "dashboard.luna.local", "pages.luna.local", "files.luna.local", "forms.luna.local")
$Services = @("auth", "dashboard", "pages", "files", "forms", "vault")
$Known = @("auth", "dashboard", "pages", "files", "forms", "vault", "nginx", "postgres")
$SecretNames = @("POSTGRES_PASSWORD", "AUTH_DB_PASSWORD", "DASHBOARD_DB_PASSWORD", "PAGES_DB_PASSWORD",
    "FILES_DB_PASSWORD", "FORMS_DB_PASSWORD", "VAULT_DB_PASSWORD", "AUTH_JWT_SECRET", "LUNA_SERVICE_TOKEN", "VAULT_DASHBOARD_TOKEN")

function Info($msg) { Write-Host "luna: $msg" -ForegroundColor Cyan }
function Fail($msg) { Write-Host "luna: $msg" -ForegroundColor Red; exit 1 }

function Test-Admin {
    $id = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
    return $id.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

# Hyper-V and the hosts file: run again as an administrator, in a window that stays open.
function Require-Admin {
    if (Test-Admin) { return }
    Info "an administrator is needed (Hyper-V, the hosts file): asking Windows"
    $argList = @("-NoExit", "-ExecutionPolicy", "Bypass", "-File", "`"$PSCommandPath`"", $Command) + @($Names | Where-Object { $_ })
    Start-Process powershell -Verb RunAs -ArgumentList $argList -WorkingDirectory $Root
    exit 0
}

function Run($exe, [string[]]$a) {
    & $exe @a
    if ($LASTEXITCODE -ne 0) { Fail "$exe $($a -join ' ') failed ($LASTEXITCODE)" }
}

function Minikube-Running {
    $s = (& minikube status --format "{{.Host}}" 2>$null) -join ""
    return $s -match "Running"
}

function Use-MinikubeDocker {
    # docker in this window builds inside minikube: no `minikube image load` (which needs
    # wmic, gone from current Windows).
    & minikube -p minikube docker-env --shell powershell | Invoke-Expression
}

function Env-Value([string]$file, [string]$name) {
    if (-not (Test-Path $file)) { return "" }
    foreach ($l in Get-Content $file) {
        if ($l -match "^\s*$name\s*=(.*)$") { return $Matches[1].Trim().Trim('"', "'") }
    }
    return ""
}

function Ensure-Secrets {
    # Generates what k8s\local\secrets.env lacks: everything the first time, a new service's
    # password and tokens later (an existing value is never replaced).
    $file = Join-Path $Root "k8s\local\secrets.env"
    if (-not (Test-Path $file)) { Copy-Item (Join-Path $Root "k8s\local\secrets.env.example") $file }
    $missing = @($SecretNames | Where-Object { -not (Env-Value $file $_) })
    if ($missing.Count -gt 0) {
        Info "k8s\local\secrets.env: generating $($missing -join ', ')"
        Push-Location (Join-Path $Root "luna-cli")
        try {
            foreach ($n in $missing) { Run go @("run", ".", "key:generate", "--env", "../k8s/local/secrets.env", "--name", $n) }
        } finally { Pop-Location }
    }
    # luna-vault's master key: a Secret of its own (k8s\local\vault.env, git-ignored).
    $vault = Join-Path $Root "k8s\local\vault.env"
    if (-not (Env-Value $vault "VAULT_MASTER_KEYS")) {
        $b = New-Object byte[] 32
        [System.Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($b)
        $key = "v1:" + [Convert]::ToBase64String($b)
        $lines = Get-Content (Join-Path $Root "k8s\local\vault.env.example") | ForEach-Object {
            if ($_ -match "^VAULT_MASTER_KEYS=") { "VAULT_MASTER_KEYS=$key" } else { $_ }
        }
        Set-Content -Path $vault -Value $lines -Encoding ASCII
        Info "k8s\local\vault.env: a new master key for luna-vault (back it up: without it server vaults are lost)"
    }
}

function Ensure-Databases {
    # A service added after the postgres volume was made needs its database: 10-luna.sh is
    # idempotent. The changed Secret restarts postgres first, so wait for it.
    Run kubectl @("--context", "minikube", "-n", "luna", "rollout", "status", "statefulset/postgres", "--timeout=300s")
    $script = Get-Content (Join-Path $Root "postgres\docker-entrypoint-initdb.d\10-luna.sh") -Raw
    $script = $script -replace "`r`n", "`n"
    # PowerShell ends what it pipes to a native command with CRLF: bash would run a last line
    # "\r" and fail (127) after the work is done, so stop before it.
    $script = $script.TrimEnd() + "`nexit 0`n"
    $script | & kubectl --context minikube -n luna exec -i postgres-0 -c postgres -- bash -s
    if ($LASTEXITCODE -ne 0) { Fail "creating the service databases in postgres-0 failed" }
    # A service whose migrate init container failed meanwhile starts again at once.
    foreach ($s in $Services) {
        $ready = (& kubectl --context minikube -n luna get "deploy/luna-$s" -o "jsonpath={.status.readyReplicas}" 2>$null) -join ""
        if (-not $ready) { & kubectl --context minikube -n luna rollout restart "deploy/luna-$s" *> $null }
    }
}

function Test-Luna([string[]]$names) {
    if (-not (Minikube-Running)) { Fail "minikube is not running: start.bat first" }
    foreach ($n in $names) { if ($Services -notcontains $n) { Fail "unknown service $n ($($Services -join ', '))" } }
    $pw = Env-Value (Join-Path $Root "k8s\local\secrets.env") "POSTGRES_PASSWORD"
    if (-not $pw) { Fail "no POSTGRES_PASSWORD in k8s\local\secrets.env" }
    $port = 55432
    $pf = Start-Process kubectl -ArgumentList @("--context", "minikube", "-n", "luna", "port-forward", "svc/postgres", "${port}:5432") -PassThru -WindowStyle Hidden
    $failed = @()
    try {
        Start-Sleep -Seconds 3
        foreach ($n in $names) {
            $db = "test_$n"
            $has = (& kubectl --context minikube -n luna exec postgres-0 -c postgres -- psql -U auth -d auth_db -tAc "SELECT 1 FROM pg_database WHERE datname = '$db'") -join ""
            if ($has.Trim() -ne "1") {
                & kubectl --context minikube -n luna exec postgres-0 -c postgres -- psql -U auth -d auth_db -c "CREATE DATABASE $db" | Out-Null
            }
            $env:TEST_DATABASE_DSN = "postgres://auth:$([uri]::EscapeDataString($pw))@127.0.0.1:$port/$($db)?sslmode=require"
            Info "luna-$($n): go test against $db"
            Push-Location (Join-Path $Root "luna-$n")
            try {
                & gtr run test
                if ($LASTEXITCODE -ne 0) { $failed += $n }
            } finally { Pop-Location }
        }
    } finally {
        Remove-Item Env:TEST_DATABASE_DSN -ErrorAction SilentlyContinue
        if ($pf -and -not $pf.HasExited) { Stop-Process -Id $pf.Id -Force }
    }
    if ($failed.Count -gt 0) { Fail "tests failed: $($failed -join ', ')" }
    Info "tests passed: $($names -join ', ')"
}

function Images-Missing {
    Use-MinikubeDocker
    foreach ($img in "luna-dashboard:local", "luna-auth:local", "luna-pages:local", "luna-files:local", "luna-forms:local", "luna-vault:local", "luna-nginx:local", "luna-postgres:18") {
        & docker image inspect $img *> $null
        if ($LASTEXITCODE -ne 0) { return $true }
    }
    return $false
}

function Build([string[]]$names) {
    Use-MinikubeDocker
    Push-Location $Root
    try {
        if ($names.Count -eq 0) {
            Info "building every image inside minikube"
            Run docker @("compose", "build")
        } else {
            $svc = $names | ForEach-Object { if ($_ -in "postgres", "nginx") { $_ } else { "luna-$_" } }
            Info "building $($svc -join ', ') inside minikube"
            Run docker (@("compose", "build") + $svc)
        }
    } finally { Pop-Location }
}

function Update-HostsFile {
    $ip = ((& minikube ip) -join "").Trim()
    if (-not $ip) { Fail "minikube ip gave no address" }
    $file = "$env:SystemRoot\System32\drivers\etc\hosts"
    $begin, $end = "# luna (minikube) begin", "# luna (minikube) end"
    $lines = Get-Content $file
    $out = New-Object System.Collections.Generic.List[string]
    $inside = $false
    foreach ($l in $lines) {
        if ($l -eq $begin) { $inside = $true; continue }
        if ($l -eq $end) { $inside = $false; continue }
        if ($inside) { continue }
        # an older line for the same names (compose: 127.0.0.1) is commented out
        $parts = ($l -split "\s+") | Select-Object -Skip 1
        if (-not $l.TrimStart().StartsWith("#") -and ($parts | Where-Object { $Hosts -contains $_ })) {
            $out.Add("# $l   (luna.ps1: replaced by the minikube block)")
            continue
        }
        $out.Add($l)
    }
    $out.Add($begin)
    $out.Add("$ip  $($Hosts -join ' ')")
    $out.Add($end)
    Set-Content -Path $file -Value $out -Encoding ASCII
    & ipconfig /flushdns *> $null
    Info "hosts: $($Hosts -join ', ') -> $ip"
}

function Wait-Ready {
    Info "waiting for the services"
    foreach ($s in $Services + "nginx") {
        Run kubectl @("--context", "minikube", "-n", "luna", "rollout", "status", "deploy/luna-$s", "--timeout=300s")
    }
}

function Health {
    foreach ($h in $Hosts) {
        $r = (& curl.exe -sk --max-time 5 "https://$h/healthz") -join ""
        if ($r -match '"ok"') { Write-Host ("  {0,-24} ok" -f $h) -ForegroundColor Green }
        else { Write-Host ("  {0,-24} {1}" -f $h, ($(if ($r) { $r } else { "no answer" }))) -ForegroundColor Yellow }
    }
}

function Start-Luna {
    Require-Admin
    if (-not (Minikube-Running)) {
        Info "starting minikube"
        Run minikube @("start")
    }
    Ensure-Secrets
    if (Images-Missing) { Build @() }
    Info "applying k8s\local"
    Run kubectl @("--context", "minikube", "apply", "-k", (Join-Path $Root "k8s\local"))
    Ensure-Databases
    Wait-Ready
    Update-HostsFile
    Health
    Info "up: https://dashboard.luna.local (self-signed certificate)"
}

function Stop-Luna {
    Require-Admin
    Info "stopping minikube (the data stays)"
    Run minikube @("stop")
}

switch ($Command) {
    "start" { Start-Luna }
    "stop" { Stop-Luna }
    "restart" {
        if ($Names.Count -gt 0) {
            foreach ($n in $Names) {
                if ($Known -notcontains $n) { Fail "unknown service $n ($($Known -join ', '))" }
                $kind = if ($n -eq "postgres") { "statefulset/postgres" } else { "deploy/luna-$n" }
                Run kubectl @("--context", "minikube", "-n", "luna", "rollout", "restart", $kind)
                Run kubectl @("--context", "minikube", "-n", "luna", "rollout", "status", $kind, "--timeout=300s")
            }
        } else {
            Stop-Luna
            Start-Luna
        }
    }
    "build" {
        Require-Admin
        Build $Names
        $targets = if ($Names.Count -gt 0) { $Names } else { $Services + "nginx" }
        foreach ($n in $targets) {
            if ($n -eq "postgres") { continue } # its data: restart it on purpose (restart postgres)
            Run kubectl @("--context", "minikube", "-n", "luna", "rollout", "restart", "deploy/luna-$n")
        }
        foreach ($n in $targets) {
            if ($n -ne "postgres") { Run kubectl @("--context", "minikube", "-n", "luna", "rollout", "status", "deploy/luna-$n", "--timeout=300s") }
        }
    }
    "seed" { Run kubectl @("--context", "minikube", "-n", "luna", "exec", "deploy/luna-dashboard", "-c", "luna-dashboard", "--", "/app", "db:seed", "--only", "Platform") }
    "status" {
        & minikube status
        if (Minikube-Running) {
            & kubectl --context minikube -n luna get pods
            Health
        }
    }
    "logs" {
        if ($Names.Count -eq 0) { Fail "logs <service>" }
        & kubectl --context minikube -n luna logs -f "deploy/luna-$($Names[0])"
    }
    "test" {
        $targets = if ($Names.Count -gt 0) { $Names } else { $Services }
        Test-Luna $targets *>&1 | Tee-Object -FilePath (Join-Path $Root "test-results.log")
    }
    default { Fail "unknown command $($Command): start, stop, restart [service], build [services], seed, status, logs <service>, test [services]" }
}
