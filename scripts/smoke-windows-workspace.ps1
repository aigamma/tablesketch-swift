#requires -Version 5.1
param(
    [Parameter(Mandatory = $true)]
    [string] $AppDirectory
)

$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSEdition -ne 'Desktop') {
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $PSCommandPath -AppDirectory $AppDirectory
    exit $LASTEXITCODE
}

function Assert-Check([bool] $Condition, [string] $Message) {
    if (-not $Condition) { throw $Message }
}

function Assert-Rejected([scriptblock] $Operation, [string] $ExpectedError) {
    try {
        $null = & $Operation
    } catch {
        $reason = $_.Exception.GetBaseException().Message
        if ($reason -notmatch $ExpectedError) { throw "Unexpected rejection. $reason" }
        return
    }
    throw "Expected the operation to fail with '$ExpectedError'."
}

$application = (Resolve-Path -LiteralPath (Join-Path $AppDirectory 'TableSketch.exe')).ProviderPath
$assembly = [Reflection.Assembly]::LoadFrom($application)
$workspaceType = $assembly.GetType('SketchWorkspace', $true)
$saveName = 'TableSketch-smoke-' + [Guid]::NewGuid().ToString('N') + '.json'
$savePath = Join-Path ([IO.Path]::GetTempPath()) $saveName

try {
    $workspace = [Activator]::CreateInstance($workspaceType, [object[]] @($savePath))
    Assert-Check ($workspace.Document.tables.Count -eq 3) 'The sample must have three tables.'
    Assert-Check ($workspace.Document.links.Count -eq 2) 'The sample must have two relationships.'

    # Start with the README example, then add a row that exercises UTF-8 and an unmatched spin count.
    $unicodeNote = 'Caf' + [char] 0x00e9 + ' session'
    $csv = @(
        'album_id,spin_count,note'
        '1,3,Play the opener again'
        '2,2,"Quiet intro, loud finish"'
        "1,99,$unicodeNote"
    ) -join [Environment]::NewLine
    $id = $workspace.Import('listening_notes', $csv)
    $table = $workspace.Document.tables | Where-Object { $_.id -ceq $id }
    Assert-Check (-not [string]::IsNullOrEmpty($id)) 'Import must return a table ID.'
    Assert-Check ($workspace.Document.tables.Count -eq 4 -and $table.name -ceq 'listening_notes') 'The imported table is missing.'
    Assert-Check ($table.rows.Count -eq 3 -and $table.fields.Count -eq 3) 'The imported table has incorrect dimensions.'
    Assert-Check ($table.rows[1][2] -ceq 'Quiet intro, loud finish') 'The quoted comma did not round-trip.'
    Assert-Check ($table.rows[2][2] -ceq $unicodeNote) 'The UTF-8 cell did not round-trip.'
    Assert-Check ($table.fields[0].type -ceq 'INTEGER') 'The album ID column needs an integer type.'

    $workspace.Link($id, 'album_id', 'albums', 'id')
    $linkedTable = $workspace.Document.tables | Where-Object { $_.id -ceq $id }
    $link = $workspace.Document.links | Where-Object {
        $_.fromTable -ceq $id -and $_.fromField -ceq 'album_id' -and
            $_.toTable -ceq 'albums' -and $_.toField -ceq 'id'
    }
    Assert-Check ($workspace.Document.links.Count -eq 3 -and $null -ne $link) 'The imported table must link to albums.id.'
    Assert-Check ($linkedTable.fields[0].key -ceq 'FK') 'The source field needs a foreign key designation.'

    $expected = ConvertTo-Json -InputObject $workspace.Document -Depth 20 -Compress
    Assert-Rejected { $workspace.Import('LISTENING_NOTES', $csv) } 'already exists'
    Assert-Check ((ConvertTo-Json -InputObject $workspace.Document -Depth 20 -Compress) -ceq $expected) 'A rejected duplicate changed the workspace.'
    Assert-Rejected { $workspace.Link($id, 'spin_count', 'albums', 'id') } 'no match'
    Assert-Check ((ConvertTo-Json -InputObject $workspace.Document -Depth 20 -Compress) -ceq $expected) 'A rejected relationship changed the workspace.'

    $reopened = [Activator]::CreateInstance($workspaceType, [object[]] @($savePath))
    Assert-Check ((ConvertTo-Json -InputObject $reopened.Document -Depth 20 -Compress) -ceq $expected) 'Reopening the saved workspace changed its contents.'
    Write-Output 'Packaged Windows workspace passed sample, import, linking, rejection, and persistence checks.'
} finally {
    if (Test-Path -LiteralPath $savePath -PathType Leaf) { Remove-Item -LiteralPath $savePath }
}
