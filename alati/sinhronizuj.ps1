# Pokrece Rojo server i svakih 15 sekundi povlaci nove izmene sa GitHub-a.
# Dok ovaj prozor radi, sve sto niti posalju na GitHub stize u Studio samo od sebe
# (u Studiju Rojo plugin mora biti povezan: Rojo -> Connect).
# Zaustavljanje: zatvori prozor ili Ctrl+C.
$ErrorActionPreference = 'Continue'
$repo = Split-Path -Parent $PSScriptRoot
Set-Location $repo
$env:Path = "$env:USERPROFILE\.rokit\bin;$env:Path"

Write-Host "Jelka Horor: Rojo + automatsko povlacenje sa GitHub-a" -ForegroundColor Cyan
git pull --ff-only origin main
# Skripte moraju imati LF kraj reda (inace Studio dobija \r u kodu). Jednom prepise radne fajlove.
if ((git config core.autocrlf) -ne 'false') {
    if (-not (git status --porcelain)) {
        git config core.autocrlf false
        git rm -q --cached -r .
        git reset -q --hard HEAD
        Write-Host "Krajevi redova podeseni na LF." -ForegroundColor Green
    } else {
        Write-Host "Ima lokalnih izmena, krajeve redova ne diram." -ForegroundColor Yellow
    }
}
$rojo = Start-Process -FilePath "rojo" -ArgumentList "serve" -NoNewWindow -PassThru
try {
    while (-not $rojo.HasExited) {
        Start-Sleep -Seconds 15
        $pre = git rev-parse HEAD
        $izlaz = git pull --ff-only --quiet origin main 2>&1 | Out-String
        if ($LASTEXITCODE -ne 0) {
            Write-Host "[git] Povlacenje nije uspelo: $izlaz" -ForegroundColor Yellow
        } else {
            $posle = git rev-parse HEAD
            if ($pre -ne $posle) {
                Write-Host ("[git] {0} nove izmene stigle:" -f (Get-Date -Format HH:mm:ss)) -ForegroundColor Green
                git log --oneline "$pre..$posle"
            }
        }
    }
} finally {
    if (-not $rojo.HasExited) { Stop-Process -Id $rojo.Id }
}
