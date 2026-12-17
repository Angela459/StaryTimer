# Run after building a signed release. Attach update.json alongside the APK
# to keep in-app downloads available when the GitHub API is rate-limited.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$pubspec = Get-Content -Raw -LiteralPath (Join-Path $root 'pubspec.yaml')
if ($pubspec -notmatch '(?m)^version:\s*(\d+\.\d+\.\d+)\+\d+\s*$') {
    throw 'Expected version: X.Y.Z+N in pubspec.yaml'
}
$tag = 'v' + $Matches[1]
$file = Get-Item -LiteralPath (Join-Path $root 'build/app/outputs/flutter-apk/app-release.apk')
$asset = "StaryTimer-$tag.apk"
$manifest = @{
    tag_name = $tag
    draft = $false
    prerelease = $false
    assets = @(@{
        name = $asset
        state = 'uploaded'
        size = $file.Length
        digest = 'sha256:' + (Get-FileHash -Algorithm SHA256 -LiteralPath $file.FullName).Hash.ToLowerInvariant()
        browser_download_url = "https://github.com/Angela459/StaryTimer/releases/download/$tag/$asset"
    })
} | ConvertTo-Json -Depth 4 -Compress
$output = Join-Path $file.Directory.FullName 'update.json'
[IO.File]::WriteAllText($output, $manifest, [Text.UTF8Encoding]::new($false))
Write-Output $output
