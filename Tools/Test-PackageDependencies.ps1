<#
.SYNOPSIS
    Prüft die Modulgrenzen in Check-PackageDependencies.ps1 mit absichtlichen
    Verstößen (#1455).

.DESCRIPTION
    Legt eine Kopie von Packages, Application, atlas.json, Tests-Programm und
    Zuordnung (Tools/UnitAssignment*.tsv) in einem temporären Ordner an. Der unveränderte Stand muss die
    Prüfung bestehen. Danach baut jeder Fall einen Verstoß ein (neue Unit mit
    verbotenem uses, fehlende oder veraltete Zeile der Zuordnung, Abweichung
    ohne Begründung, unsortierte Zeile, behobener bekannter Verstoß) und erwartet, dass das
    Skript scheitert und den Verstoß nennt. Erlaubte Verweise (Modul -> Base,
    auch auf die Verträge in Base) müssen bestehen. Nach jedem Fall wird die Kopie
    zurückgesetzt.

    Jeder Fall ruft die Prüfung einmal über die ganze Kopie auf (etwa zwei Minuten). Mit -Shard und
    -Shards läuft nur jeder Shards-te Fall ab Nummer Shard; die CI verteilt die Fälle so auf mehrere
    Jobs (package-dependencies.yml, Job modulgrenzen).

.EXAMPLE
    pwsh Tools/Test-PackageDependencies.ps1

.EXAMPLE
    pwsh Tools/Test-PackageDependencies.ps1 -Shard 2 -Shards 4
#>
[CmdletBinding()]
param(
    [string] $Root = (Split-Path -Parent $PSScriptRoot),
    # Teil (1 bis Shards), der laufen soll; die Fälle werden reihum verteilt.
    [ValidateRange(1, 64)] [int] $Shard = 1,
    [ValidateRange(1, 64)] [int] $Shards = 1
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$Script = Join-Path $PSScriptRoot 'Check-PackageDependencies.ps1'
$Assignment = 'Tools/UnitAssignment.tsv'
$Boundaries = 'Tools/UnitAssignment.Boundaries.tsv'
$Source = 'Packages/Atlas.IDE.Base/Source'
$Failures = [System.Collections.Generic.List[string]]::new()
$Touched = @{}
$CaseNumber = 0
if ($Shard -gt $Shards) { throw "Shard $Shard gibt es bei $Shards Teilen nicht." }

$CopyRoot = Join-Path ([IO.Path]::GetTempPath()) ('atlas-modules-' + [Guid]::NewGuid().ToString('N'))
foreach ($Item in 'Packages', 'Application', 'Tests/Atlas.Tests.dpr', 'Tests/Data/Architecture', 'Tools/AdapterRoles.known.txt', $Assignment, 'Tools/UnitAssignment.Folders.tsv', $Boundaries, 'atlas.json') {
    $From = Join-Path $Root $Item
    if (-not (Test-Path $From)) { continue }
    $To = Join-Path $CopyRoot $Item
    New-Item -ItemType Directory -Force (Split-Path -Parent $To) | Out-Null
    Copy-Item -Recurse $From $To
}

function Set-CopyText([string] $Relative, [string] $Text) {
    # Schreibt eine Datei der Kopie und merkt sich den alten Stand für Reset-Copy.
    $Path = Join-Path $CopyRoot $Relative
    if (-not $Touched.ContainsKey($Path)) {
        $Old = $null
        if (Test-Path $Path) { $Old = [IO.File]::ReadAllText($Path) }
        $Touched[$Path] = $Old
    }
    New-Item -ItemType Directory -Force (Split-Path -Parent $Path) | Out-Null
    [IO.File]::WriteAllText($Path, $Text, [Text.UTF8Encoding]::new($true))
}

function Remove-CopyFile([string] $Relative) {
    # Löscht eine Datei der Kopie; Reset-Copy legt sie wieder an.
    $Path = Join-Path $CopyRoot $Relative
    if (-not $Touched.ContainsKey($Path)) { $Touched[$Path] = [IO.File]::ReadAllText($Path) }
    Remove-Item -Force $Path
}

function Reset-Copy {
    foreach ($Path in @($Touched.Keys)) {
        if ($null -eq $Touched[$Path]) { Remove-Item -Force $Path }
        else { [IO.File]::WriteAllText($Path, $Touched[$Path], [Text.UTF8Encoding]::new($false)) }
    }
    $Touched.Clear()
}

function Add-Unit([string] $Folder, [string] $Name, [string[]] $Uses) {
    Add-UnitIn $Source $Folder $Name $Uses
}

function Add-UnitIn([string] $Base, [string] $Folder, [string] $Name, [string[]] $Uses) {
    # Neue Unit unter <Base>/<Folder> mit den angegebenen uses-Einträgen.
    $Clause = ''
    if ($Uses.Count -gt 0) { $Clause = "uses`r`n  " + ($Uses -join ",`r`n  ") + ";`r`n`r`n" }
    Set-CopyText "$Base/$Folder/$Name.pas" "unit $Name;`r`n`r`ninterface`r`n`r`n${Clause}implementation`r`n`r`nend.`r`n"
}

function Add-AssignmentRow([string] $Package, [string] $Name, [string] $File, [string] $Reason, [switch] $Unsorted) {
    # Fügt eine Zeile der Zuordnung an ihrer sortierten Stelle ein (nach Package und Unit), mit -Unsorted ans Ende.
    $Path = Join-Path $CopyRoot $Assignment
    $Lines = [Collections.Generic.List[string]]::new([IO.File]::ReadAllLines($Path))
    $Key = "$Package`t$Name"
    $Index = $Lines.Count
    if (-not $Unsorted) {
        $Index = 1
        while ($Index -lt $Lines.Count -and
            [StringComparer]::OrdinalIgnoreCase.Compare(($Lines[$Index].Split("`t")[0..1] -join "`t"), $Key) -lt 0) { $Index++ }
    }
    $Lines.Insert($Index, "$Package`t$Name`t$File`t$Reason")
    Set-CopyText $Assignment (($Lines -join "`n") + "`n")
}

function Add-BoundaryRow([string] $Kind, [string] $From, [string] $To, [string] $Reason) {
    $Text = [IO.File]::ReadAllText((Join-Path $CopyRoot $Boundaries))
    Set-CopyText $Boundaries ($Text + "$Kind`t$From`t$To`t$Reason`n")
}

function Add-Assigned([string] $Package, [string] $Folder, [string] $Name, [string[]] $Uses) {
    # Ein Modul mit eigenem Package-Ordner (#1456) hat seine Quellen dort, sonst liegen sie noch im Kern.
    $Base = $Source
    if (Test-Path (Join-Path $CopyRoot "Packages/$Package/Source")) { $Base = "Packages/$Package/Source" }
    Add-UnitIn $Base $Folder $Name $Uses
    Add-AssignmentRow $Package $Name "$Folder/$Name.pas" 'Probe für Test-PackageDependencies'
}

function Add-Implementer([string] $Package, [string] $Folder, [string] $Name, [string] $Uses, [string] $Interface) {
    # Unit mit einer Klasse, die $Interface aus der Unit $Uses implementiert (Rollen Adapters und Providers, #1443).
    Add-Assigned $Package $Folder $Name @()
    $Base = $Source
    if (Test-Path (Join-Path $CopyRoot "Packages/$Package/Source")) { $Base = "Packages/$Package/Source" }
    Set-CopyText "$Base/$Folder/$Name.pas" ("unit $Name;`r`n`r`ninterface`r`n`r`nuses`r`n  $Uses;`r`n`r`ntype`r`n" +
        "  TProbe = class(TInterfacedObject, $Interface)`r`n  end;`r`n`r`nimplementation`r`n`r`nend.`r`n")
}

function Add-ProbeContract {
    # Eigener Contract eines Base-Features für die Fälle zu Adapters und Providers; unabhängig davon,
    # welche Verträge von Base gerade umziehen.
    Add-Assigned 'Atlas.IDE.Base' 'Core/Probe' 'Atlas.Core.Probe.Contract' @()
    $Base = $Source
    if (Test-Path (Join-Path $CopyRoot 'Packages/Atlas.IDE.Base/Source')) { $Base = 'Packages/Atlas.IDE.Base/Source' }
    Set-CopyText "$Base/Core/Probe/Atlas.Core.Probe.Contract.pas" ("unit Atlas.Core.Probe.Contract;`r`n`r`ninterface`r`n`r`n" +
        "type`r`n  IAtlasProbeTarget = interface`r`n    ['{5B0E2C61-3F7A-4D18-9C4E-8A21B7D6E0F3}']`r`n  end;`r`n`r`n" +
        "implementation`r`n`r`nend.`r`n")
}

function Get-LayerPackages {
    return @((Get-Content -Raw -Encoding UTF8 (Join-Path $CopyRoot 'atlas.json') | ConvertFrom-Json).rules.'architecture-role-import'.layerPackages)
}

function Set-LayerPackages([string[]] $Packages, [switch] $RoleImportOnly) {
    # Setzt "layerPackages" beider Architekturregeln der Kopie (mit -RoleImportOnly nur architecture-role-import).
    $Json = Get-Content -Raw -Encoding UTF8 (Join-Path $CopyRoot 'atlas.json') | ConvertFrom-Json
    foreach ($Rule in 'architecture-role-import', 'architecture-contract-content') {
        if ($RoleImportOnly -and $Rule -ne 'architecture-role-import') { continue }
        $Json.rules.$Rule.layerPackages = @($Packages)
    }
    Set-CopyText 'atlas.json' ($Json | ConvertTo-Json -Depth 20)
}

function Switch-Package([string] $Package) {
    # Stellt ein Modul in der Kopie um: aus "layerPackages" streichen, Units mit Schichtnamen und ihre Zeilen der
    # Zuordnung entfernen. Neue Units heißen danach <Package>.*.
    Set-LayerPackages @(Get-LayerPackages | Where-Object { $_ -ne $Package })
    foreach ($File in Get-ChildItem -Path (Join-Path $CopyRoot "Packages/$Package/Source") -Recurse -File -Filter '*.pas') {
        Remove-CopyFile ($File.FullName.Substring($CopyRoot.Length + 1))
    }
    $Lines = @([IO.File]::ReadAllLines((Join-Path $CopyRoot $Assignment)) | Where-Object { -not $_.StartsWith("$Package`t") })
    Set-CopyText $Assignment (($Lines -join "`n") + "`n")
}

function Add-HelpUnit([string] $Folder, [string] $Name, [string[]] $Uses) {
    Add-UnitIn 'Packages/Atlas.IDE.Help/Source' $Folder $Name $Uses
}

function Invoke-Check {
    $Output = & pwsh -NoProfile -File $Script -Root $CopyRoot 2>&1 | Out-String
    return @{ Code = $LASTEXITCODE; Output = $Output }
}

function Test-Mine {
    # Zählt den Fall und sagt, ob er in diesen Teil gehört.
    $script:CaseNumber++
    return (($script:CaseNumber - 1) % $Shards) -eq ($Shard - 1)
}

function Test-Fails([string] $Name, [string] $Expected, [scriptblock] $Break) {
    if (-not (Test-Mine)) { return }
    try {
        & $Break
        $Result = Invoke-Check
        if ($Result.Code -eq 0) { $Failures.Add("${Name}: Prüfung bestand trotz Verstoß") }
        elseif ($Result.Output -notlike "*$Expected*") { $Failures.Add("${Name}: erwartet [$Expected], erhalten:`n$($Result.Output)") }
        else { Write-Host "ok: $Name" }
    }
    finally { Reset-Copy }
}

function Test-Passes([string] $Name, [scriptblock] $Change) {
    if (-not (Test-Mine)) { return }
    try {
        & $Change
        $Result = Invoke-Check
        if ($Result.Code -ne 0) { $Failures.Add("${Name}: Prüfung schlug fehl:`n$($Result.Output)") }
        else { Write-Host "ok: $Name" }
    }
    finally { Reset-Copy }
}

try {
    Test-Passes 'Unveränderter Stand' {}

    Test-Passes 'Modul verwendet Base und einen Vertrag aus Base' {
        # Analysis ist nach Host-Rollen umgestellt: Die Shell-Unit braucht keine Zeile der Zuordnung.
        Add-UnitIn 'Packages/Atlas.IDE.Analysis/Source' 'Shell' 'Atlas.IDE.Analysis.Shell.Probe' @(
            'Atlas.Plugin.Projects.VersionControl', 'Atlas.IDE.Base.Foundation.Rules')
    }

    Test-Fails 'Base verwendet ein Modul' 'Base verwendet kein Modul (Atlas.IDE.Tracker)' {
        Add-Assigned 'Atlas.IDE.Base' 'Core/Projects' 'Atlas.Core.Projects.Probe' @('Atlas.IDE.Tracker.Issues.Contract')
    }

    Test-Passes 'Base verwendet einen eigenen Vertrag' {
        Add-Assigned 'Atlas.IDE.Base' 'IDE/Settings' 'Atlas.IDE.Settings.Probe' @('Atlas.IDE.Base.Foundation.Rules')
    }

    Test-Fails 'Modul verwendet ein anderes Modul' 'Modul Atlas.IDE.Analysis verwendet kein anderes Modul (Atlas.IDE.Tracker)' {
        Add-Assigned 'Atlas.IDE.Analysis' 'Core' 'Atlas.Core.Analysis.Probe' @('Atlas.IDE.Tracker.Issues.Contract')
    }

    Test-Fails 'Ausnahme der Kompositionswurzel gilt nur für sie' 'Base verwendet kein Modul (Atlas.IDE.Welcome)' {
        Add-Assigned 'Atlas.IDE.Base' 'Core/Projects' 'Atlas.Core.Projects.Probe' @('Atlas.IDE.Welcome.Page.Sections')
    }

    Test-Fails 'Unit fehlt in der Zuordnung' 'Atlas.Core.Projects.Probe (Core/Projects/Atlas.Core.Projects.Probe.pas) fehlt in der Zuordnung' {
        Add-Unit 'Core/Projects' 'Atlas.Core.Projects.Probe' @()
    }

    Test-Fails 'Zeile ohne Unit' 'Atlas.Core.Projects.Gone gibt es nicht mehr' {
        Add-AssignmentRow 'Atlas.IDE.Base' 'Atlas.Core.Projects.Gone' 'Core/Projects/Atlas.Core.Projects.Gone.pas' 'Ordner `Core/Projects`'
    }

    Test-Fails 'Abweichung von der Ordnertabelle ohne Begründung' 'die Ordnertabelle sagt Atlas.IDE.Base' {
        Add-Unit 'Core/Projects' 'Atlas.Core.Projects.Probe' @()
        Add-AssignmentRow 'Atlas.IDE.Tracker' 'Atlas.Core.Projects.Probe' 'Core/Projects/Atlas.Core.Projects.Probe.pas' 'Ordner `Core/Projects`'
    }

    Test-Fails 'Unsortierte Zeile der Zuordnung' 'Atlas.Core.Projects.Probe steht nicht sortiert' {
        Add-Unit 'Core/Projects' 'Atlas.Core.Projects.Probe' @()
        Add-AssignmentRow 'Atlas.IDE.Base' 'Atlas.Core.Projects.Probe' 'Core/Projects/Atlas.Core.Projects.Probe.pas' 'Ordner `Core/Projects`' -Unsorted
    }

    Test-Fails 'Zeile mit fehlender Spalte' 'erwartet 4 Spalten' {
        $Text = [IO.File]::ReadAllText((Join-Path $CopyRoot $Assignment))
        Set-CopyText $Assignment ($Text + "Atlas.IDE.Base`tAtlas.Core.Projects.Probe`n")
    }

    Test-Fails 'JSON-Lesehelfer als lokale Kopie' 'TextOf – JSON-Lesehelfer gibt es als TJsonRead' {
        Add-Assigned 'Atlas.IDE.Base' 'Core/Projects' 'Atlas.Core.Projects.Probe' @()
        Set-CopyText "$Source/Core/Projects/Atlas.Core.Projects.Probe.pas" ("unit Atlas.Core.Projects.Probe;`r`n`r`ninterface`r`n`r`n" +
            "implementation`r`n`r`nuses`r`n  System.JSON;`r`n`r`n" +
            "function TextOf(AObject: TJSONObject; const AName: string): string;`r`nbegin`r`n  Result := '';`r`nend;`r`n`r`nend.`r`n")
    }

    Test-Fails 'Behobener bekannter Verstoß bleibt stehen' 'Atlas.Plugin.Projects.VersionControl -> Atlas.IDE.Tracker kommt nicht mehr vor' {
        Add-BoundaryRow 'Verstoß' 'Atlas.Plugin.Projects.VersionControl' 'Atlas.IDE.Tracker' 'Probe'
    }
    Test-Passes 'Adapter implementiert einen fremden Contract' {
        Add-ProbeContract
        Add-Implementer 'Atlas.IDE.Base' 'IDE/Undo' 'Atlas.IDE.Undo.Adapters.Probe' 'Atlas.Core.Probe.Contract' 'IAtlasProbeTarget'
    }

    Test-Passes 'Provider implementiert den eigenen Contract' {
        Add-ProbeContract
        Add-Implementer 'Atlas.IDE.Base' 'Core/Probe' 'Atlas.Core.Probe.Providers.Probe' 'Atlas.Core.Probe.Contract' 'IAtlasProbeTarget'
    }

    Test-Fails 'Adapter implementiert den eigenen Contract' 'eigener Contract, das ist die Rolle Providers' {
        Add-ProbeContract
        Add-Implementer 'Atlas.IDE.Base' 'Core/Probe' 'Atlas.Core.Probe.Adapters.Probe' 'Atlas.Core.Probe.Contract' 'IAtlasProbeTarget'
    }

    Test-Fails 'Provider implementiert einen fremden Contract' 'fremdes Feature, das ist die Rolle Adapters' {
        Add-ProbeContract
        Add-Implementer 'Atlas.IDE.Base' 'Core/Files' 'Atlas.Core.Files.Providers.Probe' 'Atlas.Core.Probe.Contract' 'IAtlasProbeTarget'
    }

    Test-Fails 'Unit ohne Rolle implementiert einen fremden Contract' 'gehört in eine Unit Atlas.IDE.Undo.Adapters.*' {
        Add-ProbeContract
        Add-Implementer 'Atlas.IDE.Base' 'IDE/Undo' 'Atlas.IDE.Undo.Probe' 'Atlas.Core.Probe.Contract' 'IAtlasProbeTarget'
    }

    Test-Fails 'Composition implementiert einen fremden Contract' 'gehört in eine Unit Atlas.IDE.Undo.Adapters.*' {
        Add-ProbeContract
        Add-Implementer 'Atlas.IDE.Base' 'IDE/Undo' 'Atlas.IDE.Undo.Composition.Probe' 'Atlas.Core.Probe.Contract' 'IAtlasProbeTarget'
    }

    Test-Fails 'Unit ohne Rolle implementiert einen fremden Contract über einen Alias' 'gehört in eine Unit Atlas.IDE.Undo.Adapters.*' {
        Add-ProbeContract
        Add-Assigned 'Atlas.IDE.Base' 'IDE/Undo' 'Atlas.IDE.Undo.Probe' @()
        Set-CopyText "$Source/IDE/Undo/Atlas.IDE.Undo.Probe.pas" ("unit Atlas.IDE.Undo.Probe;`r`n`r`ninterface`r`n`r`n" +
            "uses`r`n  Atlas.Core.Probe.Contract;`r`n`r`ntype`r`n  IAtlasUndoProbe = IAtlasProbeTarget;`r`n`r`n" +
            "  TProbe = class(TInterfacedObject, IAtlasUndoProbe)`r`n  end;`r`n`r`nimplementation`r`n`r`nend.`r`n")
    }

    Test-Fails 'Fremd implementiertes Interface liegt nicht im Contract' 'gehört in den Contract von Atlas.Core.Projects' {
        Add-Assigned 'Atlas.IDE.Base' 'Core/Projects' 'Atlas.Core.Projects.ProbeSpi' @()
        Set-CopyText "$Source/Core/Projects/Atlas.Core.Projects.ProbeSpi.pas" ("unit Atlas.Core.Projects.ProbeSpi;`r`n`r`ninterface`r`n`r`n" +
            "type`r`n  IAtlasProbeSpi = interface`r`n  end;`r`n`r`nimplementation`r`n`r`nend.`r`n")
        Add-Implementer 'Atlas.IDE.Base' 'IDE/Undo' 'Atlas.IDE.Undo.Adapters.Probe' 'Atlas.Core.Projects.ProbeSpi' 'IAtlasProbeSpi'
    }

    Test-Fails 'Adapter ohne Interface' 'Adapters ohne Interface aus einem fremden Contract' {
        Add-Assigned 'Atlas.IDE.Base' 'IDE/Undo' 'Atlas.IDE.Undo.Adapters.Probe' @()
    }

    Test-Fails 'Contract bindet ein Framework ein' 'ein Contract bindet kein Framework ein' {
        Add-Assigned 'Atlas.IDE.Base' 'Core/Projects' 'Atlas.Core.Projects.Probe.Contract' @('Vcl.Controls')
    }

    Test-Fails 'Vertrag der UI-Schicht verwendet VCL ohne Einzelausnahme' 'ein Contract bindet kein Framework ein' {
        Add-Assigned 'Atlas.IDE.Base' 'UI/Settings' 'Atlas.UI.Settings.Probe.Contract' @('Vcl.Controls')
    }

    Test-Fails 'Genehmigte Ausnahme gibt keine Internals frei' 'Rollenmatrix: fremde Internals aus Composition' {
        Add-Assigned 'Atlas.IDE.Base' 'IDE/CodeInsight' 'Atlas.IDE.CodeInsight.Composition.Probe' @()
        Add-Assigned 'Atlas.IDE.Base' 'Core/Projects' 'Atlas.Core.Projects.Internals.Probe' @()
        $Json = [IO.File]::ReadAllText((Join-Path $CopyRoot 'atlas.json'))
        Set-CopyText 'atlas.json' ($Json.Replace('"Atlas.Plugin.Lsp.Contract -> Atlas.Text.Json"',
            ('"Atlas.Plugin.Lsp.Contract -> Atlas.Text.Json", ' +
            '"Atlas.IDE.CodeInsight.Composition.Probe -> Atlas.Core.*"')))
        $Base = 'Packages/Atlas.IDE.Base/Source/IDE/CodeInsight'
        Set-CopyText "$Base/Atlas.IDE.CodeInsight.Composition.Probe.pas" ("unit Atlas.IDE.CodeInsight.Composition.Probe;`r`n`r`n" +
            "interface`r`n`r`nuses`r`n  Atlas.Core.Projects.Internals.Probe;`r`n`r`nimplementation`r`n`r`nend.`r`n")
    }

    Test-Fails 'Genehmigte Ausnahme deckt nichts mehr ab' 'deckt keinen uses-Eintrag mehr ab' {
        $Json = [IO.File]::ReadAllText((Join-Path $CopyRoot 'atlas.json'))
        Set-CopyText 'atlas.json' ($Json.Replace('"Atlas.Plugin.Lsp.Contract -> Atlas.Text.Json"',
            ('"Atlas.Plugin.Lsp.Contract -> Atlas.Text.Json", ' +
            '"Atlas.Plugin.Lsp.Contract -> Atlas.Core.Probe.Providers.*"')))
    }

    # Ein Package, das noch Schichtnamen trägt: das erste in "layerPackages" außer Base, sonst Base selbst (seit alle
    # Module umgestellt sind, #3093).
    $Layered = @(@(Get-LayerPackages | Where-Object { $_ -ne 'Atlas.IDE.Base' }) + 'Atlas.IDE.Base')[0]
    Test-Fails 'Umgestelltes Package trägt noch Schichtnamen' "trägt einen Schichtnamen; $Layered steht nicht mehr in `"layerPackages`"" {
        # Base trägt seit #3093 keine Schichtnamen mehr: eine Unit mit Schichtnamen anlegen, damit der Fall greift.
        Add-UnitIn "Packages/$Layered/Source" 'Core' 'Atlas.Core.Probe.Layered' @()
        Set-LayerPackages @(Get-LayerPackages | Where-Object { $_ -ne $Layered })
    }

    Test-Passes 'Umgestelltes Package nach Host-Rollen und Hosted-Features, ohne Zeilen der Zuordnung' {
        Switch-Package 'Atlas.IDE.Help'
        Add-HelpUnit 'Shell' 'Atlas.IDE.Help.Shell.Composition' @('Atlas.IDE.Help.Topics.Links',
            'Atlas.IDE.Help.Topics.Hosting.Pages', 'Atlas.IDE.Base.Foundation.Help', 'Atlas.Core.Settings.Contract')
        Add-HelpUnit 'Topics' 'Atlas.IDE.Help.Topics.Contract' @()
        Add-HelpUnit 'Topics' 'Atlas.IDE.Help.Topics.Links' @('Atlas.IDE.Help.Topics.Contract', 'Atlas.IDE.Help.Foundation.Texts',
            'Atlas.IDE.Base.Foundation.Help', 'Atlas.Plugin.Files.Watcher')
        Add-HelpUnit 'Topics' 'Atlas.IDE.Help.Topics.Hosting.Pages' @('Vcl.Forms', 'ToolsAPI', 'Atlas.IDE.Help.Topics.Contract')
    }

    Test-Fails 'Feature eines umgestellten Moduls bindet VCL ein' 'Rollenmatrix: Framework aus Root' {
        Switch-Package 'Atlas.IDE.Help'
        Add-HelpUnit 'Topics' 'Atlas.IDE.Help.Topics.Links' @('Vcl.Forms')
    }

    Test-Fails 'Feature eines umgestellten Moduls verwendet Base außerhalb von Foundation' 'Rollenmatrix: fremdes Hosted-Feature Atlas.Core.Settings aus Root' {
        Switch-Package 'Atlas.IDE.Help'
        Add-HelpUnit 'Topics' 'Atlas.IDE.Help.Topics.Links' @('Atlas.Core.Settings.Contract')
    }

    Test-Fails 'Hosted-Features eines Moduls importieren einander nicht' 'Rollenmatrix: fremdes Hosted-Feature Atlas.IDE.Help.Pages aus Root' {
        Switch-Package 'Atlas.IDE.Help'
        Add-HelpUnit 'Topics' 'Atlas.IDE.Help.Topics.Links' @('Atlas.IDE.Help.Pages.Contract')
    }

    Test-Fails 'Umgestelltes Modul verwendet ein anderes umgestelltes Modul' 'Rollenmatrix: Fachcode-Package Atlas.IDE.Tracker aus Host-Shell' {
        Switch-Package 'Atlas.IDE.Help'
        Switch-Package 'Atlas.IDE.Tracker'
        Add-UnitIn 'Packages/Atlas.IDE.Tracker/Source' 'Foundation' 'Atlas.IDE.Tracker.Foundation.Issues' @()
        Add-HelpUnit 'Shell' 'Atlas.IDE.Help.Shell.Composition' @('Atlas.IDE.Tracker.Foundation.Issues')
    }

    # Ein Modul aus "layerPackages" hat Schichtnamen; die Rollenmatrix liest sie als Base, die Modulgrenze fängt es.
    # Seit alle Module umgestellt sind (nur noch Base in "layerPackages", #3093), gibt es den Fall nicht mehr.
    if ($Layered -ne 'Atlas.IDE.Base') {
        # Die Unit kommt aus dem Package, das noch Schichtnamen trägt (übersteht Umstellungen anderer Module).
        $LayeredUnit = @(Get-ChildItem -Path (Join-Path $CopyRoot "Packages/$Layered/Source") -Recurse -File -Filter '*.pas' |
            Where-Object { $_.BaseName -like 'Atlas.Core.*' -or $_.BaseName -like 'Atlas.UI.*' } |
            Sort-Object BaseName | ForEach-Object { $_.BaseName })[0]
        Test-Fails 'Umgestelltes Modul verwendet ein Modul mit Schichtnamen' "uses $LayeredUnit – Modulgrenze" {
            Switch-Package 'Atlas.IDE.Help'
            Add-HelpUnit 'Shell' 'Atlas.IDE.Help.Shell.Composition' @($LayeredUnit)
        }
    }

    Test-Fails 'Zeile der Zuordnung für eine Unit mit Package im Namen' 'Atlas.IDE.Help.Topics.Links trägt sein Package im Namen' {
        Switch-Package 'Atlas.IDE.Help'
        Add-HelpUnit 'Topics' 'Atlas.IDE.Help.Topics.Links' @()
        Add-AssignmentRow 'Atlas.IDE.Help' 'Atlas.IDE.Help.Topics.Links' 'Topics/Atlas.IDE.Help.Topics.Links.pas' 'Probe'
    }

    Test-Fails 'layerPackages nennt kein Fachcode-Package' '"layerPackages" nennt Atlas.IDE.Gibtsnicht' {
        Set-LayerPackages (@(Get-LayerPackages) + 'Atlas.IDE.Gibtsnicht')
    }

    Test-Fails 'Geplantes Modul ohne Ordner nicht mehr in layerPackages' 'nennt Atlas.IDE.Geplant ohne Ordner' {
        # Geplantes Modul: in "domainPackages", noch ohne Ordner Packages/Atlas.IDE.Geplant und ohne "layerPackages".
        $Json = Get-Content -Raw -Encoding UTF8 (Join-Path $CopyRoot 'atlas.json') | ConvertFrom-Json
        foreach ($Rule in 'architecture-role-import', 'architecture-contract-content') {
            $Json.rules.$Rule.domainPackages = @($Json.rules.$Rule.domainPackages) + 'Atlas.IDE.Geplant'
        }
        Set-CopyText 'atlas.json' ($Json | ConvertTo-Json -Depth 20)
    }

    Test-Fails 'Architekturregeln ordnen verschieden ein' '"layerPackages" von architecture-role-import' {
        Set-LayerPackages @(Get-LayerPackages | Where-Object { $_ -ne $Layered }) -RoleImportOnly
    }

    Test-Fails 'Behobener Altfall der Adapter-Rollen bleibt stehen' 'adapter-name Atlas.IDE.Undo.Gone TGone IAtlasUndoTarget kommt nicht mehr vor' {
        $Known = [IO.File]::ReadAllText((Join-Path $CopyRoot 'Tools/AdapterRoles.known.txt'))
        Set-CopyText 'Tools/AdapterRoles.known.txt' ($Known + "adapter-name Atlas.IDE.Undo.Gone TGone IAtlasUndoTarget`r`n")
    }
}
finally {
    Remove-Item -Recurse -Force $CopyRoot
}

if ($Failures.Count -gt 0) {
    Write-Host 'Modulgrenzen: Selbsttest fehlgeschlagen:' -ForegroundColor Red
    $Failures | ForEach-Object { Write-Host "  $_" }
    exit 1
}
$Suffix = ''
if ($Shards -gt 1) { $Suffix = " (Teil $Shard von $Shards)" }
Write-Host "Modulgrenzen: alle Fälle wie erwartet$Suffix." -ForegroundColor Green
exit 0
