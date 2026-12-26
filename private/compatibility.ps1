function Invoke-UnixPSCommand {
    param($Name, [scriptblock]$Body)
    $global:LASTEXITCODE = 0
    try { & $Body } catch {
        if ($global:LASTEXITCODE -eq 0) { $global:LASTEXITCODE = 2 }
        Write-Error -Message "${Name}: $($_.Exception.Message)" -ErrorId "UnixPS.$Name" -Category InvalidOperation
    }
}
function Get-UnixPSCim($Class, $Filter) {
    $params = @{ ClassName=$Class; ErrorAction='Stop' }
    if ($Filter) { $params.Filter=$Filter }
    try { Get-CimInstance @params } catch { throw "Windows provider $Class unavailable: $($_.Exception.Message)" }
}
