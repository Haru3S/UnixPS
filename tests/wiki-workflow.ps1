# SPDX-License-Identifier: GPL-3.0-or-later
# Run the actual workflow Bash against a denying Git double, never a network.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$bash = Join-Path $env:ProgramFiles 'Git/bin/bash.exe'
if (-not (Test-Path -LiteralPath $bash)) { throw 'Workflow fixtures require Git for Windows Bash.' }
$fixture = Join-Path $PSScriptRoot ('.tmp-wiki-auth-' + [guid]::NewGuid().ToString('N'))
$encoding = [Text.UTF8Encoding]::new($false)
function Run-Bash([string]$Command, [string]$Token) {
    $info = [Diagnostics.ProcessStartInfo]::new()
    $info.FileName = $bash
    $info.Arguments = '-c "' + $Command.Replace('"', '\"') + '"'
    $info.WorkingDirectory = $fixture
    $info.UseShellExecute = $false
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    $info.EnvironmentVariables['WIKI_TOKEN'] = $Token
    $process = [Diagnostics.Process]::Start($info)
    try {
        $output = $process.StandardOutput.ReadToEnd() + $process.StandardError.ReadToEnd()
        $process.WaitForExit()
        return [pscustomobject]@{ Code = $process.ExitCode; Output = $output }
    } finally { $process.Dispose() }
}
try {
    $null = New-Item -ItemType Directory -Path $fixture, "$fixture/mock", "$fixture/tmp" -Force
    $workflow = [IO.File]::ReadAllText((Join-Path $root '.github/workflows/wiki.yml'))
    $match = [regex]::Match($workflow, '(?ms)^              run: \|\r?\n(?<body>.*)\z')
    if (-not $match.Success) { throw 'Workflow Bash block not found.' }
    $body = [regex]::Replace($match.Groups['body'].Value, '(?m)^                  ', '').Replace("`r`n", "`n")
    [IO.File]::WriteAllText("$fixture/publication.sh", $body, $encoding)
    $mock = @'
#!/bin/bash
set -eu
case "$*" in
    *rev-parse*) printf '%s\n' '1234567890123456789012345678901234567890' ;;
    *clone*)
        [[ "$*" == *'https://github.com/Haru3S/UnixPS.wiki.git'* ]] || exit 90
        [[ "$*" != *"$WIKI_TOKEN"* ]] || exit 91
        [[ "$*" == *'credential.helper='* ]] || exit 92
        [[ "$GIT_CONFIG_GLOBAL" == /dev/null && "$GIT_CONFIG_NOSYSTEM" == 1 ]] || exit 93
        [[ "$("$GIT_ASKPASS" 'Username for GitHub:')" == 'x-access-token' ]] || exit 94
        [[ "$("$GIT_ASKPASS" 'Password for GitHub:')" == "$WIKI_TOKEN" ]] || exit 95
        printf '%s\n' 'credential-protocol-ok' > "$RUNNER_TEMP/probe"
        echo 'Fixture authentication denied.' >&2
        exit 128 ;;
    *) echo 'Unexpected Git operation.' >&2; exit 96 ;;
esac
'@
    [IO.File]::WriteAllText("$fixture/mock/git", $mock.Replace("`r`n", "`n")+"`n", $encoding)
    $syntax = Run-Bash 'bash -n ./publication.sh' ''
    if ($syntax.Code) { throw "Invalid workflow shell syntax: $($syntax.Output)" }
    $command = 'export PATH="$PWD/mock:$PATH" RUNNER_TEMP="$PWD/tmp" GITHUB_WORKSPACE="$PWD"; chmod +x ./mock/git; bash ./publication.sh'
    $missing = Run-Bash $command ''
    if ($missing.Code -eq 0 -or -not $missing.Output.Contains('WIKI_TOKEN is required.')) { throw 'Missing token was not refused.' }
    $dummy = 'fixture-' + [guid]::NewGuid().ToString('N')
    $denied = Run-Bash $command $dummy
    if ($denied.Code -ne 128 -or -not $denied.Output.Contains('Fixture authentication denied.')) { throw "Auth denial was not propagated: $($denied.Output)" }
    if (-not (Test-Path "$fixture/tmp/probe")) { throw 'Credential protocol checks did not pass.' }
    if ($denied.Output.Contains($dummy)) { throw 'Fixture secret appeared in output.' }
    if (@(Get-ChildItem "$fixture/tmp" -Filter 'wiki-askpass.*').Count) { throw 'Askpass was not removed after failure.' }
    foreach ($file in Get-ChildItem $fixture -File -Recurse) {
        if ([IO.File]::ReadAllText($file.FullName).Contains($dummy)) { throw 'Fixture secret persisted on disk.' }
    }
    Write-Output 'Workflow Bash syntax, missing secret, denied authentication, credential protocol, output/disk secrecy and failure cleanup passed. No network access.'
} finally {
    $full = [IO.Path]::GetFullPath($fixture)
    if ($full.StartsWith($PSScriptRoot + [IO.Path]::DirectorySeparatorChar) -and (Test-Path -LiteralPath $full)) {
        Remove-Item -LiteralPath $full -Recurse -Force
    }
}
