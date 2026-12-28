<#
.SYNOPSIS
    Gemeinsames zu den Testprojekten für Update-TestProjects.ps1 und Check-TestCoverage.ps1 (#4385).

.DESCRIPTION
    Wird mit . eingebunden und führt selbst nichts aus: uses-Klauseln lesen, die Packages im Suchpfad eines Projekts
    bestimmen und verfolgen, welche Units eine Menge von Units erreicht.
#>

# Verwendete Units je Datei; beide Testprojekte erreichen zum großen Teil dieselben.
$script:UsedUnits = @{}

# Namen aus allen uses-Klauseln eines Quelltexts.
function Get-UsedUnits([string] $Text) {
    # Zeichenketten zuerst (in einem Zug, damit „//“ oder „{“ darin kein Kommentar beginnt): Beispiele im Regelkatalog
    # nennen „uses ToolsAPI“ in Texten.
    $plain = [regex]::Replace($Text, "(?s)'(?:[^'\r\n]|'')*'|\{.*?\}|\(\*.*?\*\)|//[^\n]*", ' ')
    $units = @()
    foreach ($clause in [regex]::Matches($plain, '(?is)\buses\b(.*?);')) {
        foreach ($name in $clause.Groups[1].Value -split ',') {
            $unit = ($name.Trim() -split '\s+')[0]
            if ($unit) { $units += $unit }
        }
    }
    return $units
}

function Get-UsedUnitsOfFile([string] $Path) {
    if (-not $script:UsedUnits.ContainsKey($Path)) {
        $script:UsedUnits[$Path] = @(Get-UsedUnits ([IO.File]::ReadAllText($Path)))
    }
    return $script:UsedUnits[$Path]
}

# Packages, deren Dcu-Ordner im Suchpfad der dproj steht: Ihre Units findet Delphi ohne Eintrag im Projekt.
function Get-SearchPathPackages([string] $DprojText) {
    foreach ($path in [regex]::Matches($DprojText, '<DCC_UnitSearchPath>([^<]*)</DCC_UnitSearchPath>')) {
        foreach ($entry in $path.Groups[1].Value -split ';') {
            if ($entry -match '\\Dcu\\([\w.]+)\\?$') { $Matches[1] }
        }
    }
}

# Quellordner der Packages, deren Units im Projekt stehen müssen (#2309): alle außer denen im Suchpfad und Atlas.Linux,
# das unter Windows nicht übersetzt wird.
function Get-ListedPackageFolders([string] $Root, [string] $DprojText) {
    $onSearchPath = @(Get-SearchPathPackages $DprojText)
    Get-ChildItem -Path (Join-Path $Root 'Packages') -Directory |
        Where-Object { $onSearchPath -notcontains $_.Name -and $_.Name -ne 'Atlas.Linux' } |
        ForEach-Object { Join-Path $_.FullName 'Source' } | Where-Object { Test-Path $_ }
}

# Ergänzt $Reached (Name klein -> woher) um alle Units aus $Files (Name klein -> Datei), die die Dateien $Sources und die
# schon enthaltenen Units über uses erreichen, auch über weitere Units hinweg.
function Add-ReachedUnits([hashtable] $Reached, [hashtable] $Files, $Sources, [string] $Root) {
    $queue = [System.Collections.Generic.Queue[object]]::new()
    foreach ($key in $Reached.Keys) { $queue.Enqueue($Files[$key]) }
    foreach ($file in $Sources) { $queue.Enqueue($file) }
    while ($queue.Count -gt 0) {
        $file = $queue.Dequeue()
        foreach ($unit in Get-UsedUnitsOfFile $file.FullName) {
            $key = $unit.ToLowerInvariant()
            if ($Files.ContainsKey($key) -and -not $Reached.ContainsKey($key)) {
                $Reached[$key] = [IO.Path]::GetRelativePath($Root, $file.FullName).Replace('\', '/')
                $queue.Enqueue($Files[$key])
            }
        }
    }
}
