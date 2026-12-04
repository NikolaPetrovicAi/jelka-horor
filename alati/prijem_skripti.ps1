# Jednokratni alat: prima skripte koje Studio salje (izvoz_iz_studija.luau)
# i upisuje ih u src/. Slusa samo na localhost. Zaustavlja se kad stigne /kraj.
param([int]$Port = 34999)
$repo = Split-Path -Parent $PSScriptRoot
$utf8 = New-Object System.Text.UTF8Encoding($false)
$l = New-Object System.Net.HttpListener
$l.Prefixes.Add("http://localhost:$Port/")
$l.Start()
Write-Host "Cekam skripte na http://localhost:$Port/ ..."
$broj = 0
while ($true) {
    $c = $l.GetContext()
    $put = $c.Request.Headers["X-Putanja"]
    $odg = "ok"
    if ($c.Request.Url.AbsolutePath -eq "/kraj") {
        $odg = "primljeno $broj"
        $b = $utf8.GetBytes($odg); $c.Response.OutputStream.Write($b, 0, $b.Length); $c.Response.Close()
        break
    }
    if (-not $put -or -not $put.StartsWith("src/") -or $put.Contains("..")) {
        $c.Response.StatusCode = 400; $odg = "losa putanja"
    } else {
        $r = New-Object System.IO.StreamReader($c.Request.InputStream, $utf8)
        $tekst = $r.ReadToEnd()
        $cilj = Join-Path $repo ($put -replace '/', '\')
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $cilj) | Out-Null
        [System.IO.File]::WriteAllText($cilj, $tekst, $utf8)
        $broj++
        Write-Host "  $put ($($tekst.Length) znakova)"
    }
    $b = $utf8.GetBytes($odg); $c.Response.OutputStream.Write($b, 0, $b.Length); $c.Response.Close()
}
$l.Stop()
Write-Host "Gotovo, primljeno fajlova: $broj"
