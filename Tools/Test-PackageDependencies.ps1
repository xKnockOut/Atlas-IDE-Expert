<#
.SYNOPSIS
    Prüft die Modulgrenzen in Check-PackageDependencies.ps1 mit absichtlichen
    Verstößen (#1455).

.DESCRIPTION
    Legt eine Kopie von Packages, Application, atlas.json und Tests-Programm in einem temporären Ordner an. Der
    unveränderte Stand muss die Prüfung bestehen. Danach baut jeder Fall einen Verstoß ein (neue Unit mit
    verbotenem uses, Unit ohne den Namen ihres Packages, Rollenmatrix, Adapter-Rollen, Unit ohne Verwender) und erwartet, dass das
    Skript scheitert und den Verstoß nennt. Erlaubte Verweise (Modul -> Base,
    auch auf die Verträge in Base) müssen bestehen. Nach jedem Fall wird die Kopie
    zurückgesetzt.

    Jeder Fall ruft die Prüfung einmal über die ganze Kopie auf (etwa drei Minuten). Mit -Shard und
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
$Source = 'Packages/Atlas.IDE.Base/Source'
$Failures = [System.Collections.Generic.List[string]]::new()
$Touched = @{}
$CaseNumber = 0
if ($Shard -gt $Shards) { throw "Shard $Shard gibt es bei $Shards Teilen nicht." }

$CopyRoot = Join-Path ([IO.Path]::GetTempPath()) ('atlas-modules-' + [Guid]::NewGuid().ToString('N'))
foreach ($Item in 'Packages', 'Application', 'Tests/Atlas.Tests.dpr', 'Tests/Data/Architecture', 'Tools/AdapterRoles.known.txt', 'Tools/UnusedUnits.known.txt', 'atlas.json') {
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

function Get-SourceFolder([string] $Folder) {
    # Ordner unter Source: Host-Rollen und Framework stehen dort direkt, jedes andere erste Segment ist ein
    # Hosted-Feature unter Features.
    if ($Folder -match '^(Foundation|Core|Shell|Adapters|Framework|Platform|Features)(/|$)') { return $Folder }
    return "Features/$Folder"
}

function Add-RoleAllow([string[]] $Entries) {
    # Ergänzt in der Kopie genehmigte Ausnahmen von architecture-role-import.
    $Json = Get-Content -Raw -Encoding UTF8 (Join-Path $CopyRoot 'atlas.json') | ConvertFrom-Json
    $Json.rules.'architecture-role-import'.allow = @($Json.rules.'architecture-role-import'.allow) + $Entries
    Set-CopyText 'atlas.json' ($Json | ConvertTo-Json -Depth 20)
}

function Add-Unit([string] $Folder, [string] $Name, [string[]] $Uses) {
    Add-UnitIn $Source $Folder $Name $Uses
}

function Add-UnitIn([string] $Base, [string] $Folder, [string] $Name, [string[]] $Uses) {
    # Neue Unit unter <Base>/<Folder> mit den angegebenen uses-Einträgen.
    $Clause = ''
    if ($Uses.Count -gt 0) { $Clause = "uses`r`n  " + ($Uses -join ",`r`n  ") + ";`r`n`r`n" }
    Set-CopyText "$Base/$(Get-SourceFolder $Folder)/$Name.pas" "unit $Name;`r`n`r`ninterface`r`n`r`n${Clause}implementation`r`n`r`nend.`r`n"
}

function Add-Implementer([string] $Package, [string] $Folder, [string] $Name, [string] $Uses, [string] $Interface) {
    # Unit mit einer Klasse, die $Interface aus der Unit $Uses implementiert (Rollen Adapters und Providers, #1443).
    $Base = $Source
    if (Test-Path (Join-Path $CopyRoot "Packages/$Package/Source")) { $Base = "Packages/$Package/Source" }
    Set-CopyText "$Base/$(Get-SourceFolder $Folder)/$Name.pas" ("unit $Name;`r`n`r`ninterface`r`n`r`nuses`r`n  $Uses;`r`n`r`ntype`r`n" +
        "  TProbe = class(TInterfacedObject, $Interface)`r`n  end;`r`n`r`nimplementation`r`n`r`nend.`r`n")
}

function Add-ProbeContract([string] $Folder = 'Probe', [string] $Name = 'Atlas.IDE.Base.Probe.Contract') {
    # Vertrag für die Fälle zu Adapters und Providers, unabhängig davon, welche Verträge von Base gerade umziehen:
    # Contract des Hosted-Features Probe von Base, mit 'Foundation' 'Atlas.IDE.Base.Foundation.Probe' ein fremder.
    Set-CopyText "$Source/$(Get-SourceFolder $Folder)/$Name.pas" ("unit $Name;`r`n`r`ninterface`r`n`r`n" +
        "type`r`n  IAtlasProbeTarget = interface`r`n    ['{5B0E2C61-3F7A-4D18-9C4E-8A21B7D6E0F3}']`r`n  end;`r`n`r`n" +
        "implementation`r`n`r`nend.`r`n")
}

function Add-KnownUnused([string] $Name) {
    # Trägt eine Probe-Unit ohne Verwender in die Liste der Kopie ein: Der Fall prüft etwas anderes.
    $Known = [IO.File]::ReadAllText((Join-Path $CopyRoot 'Tools/UnusedUnits.known.txt'))
    Set-CopyText 'Tools/UnusedUnits.known.txt' ($Known + "$Name | Probe`n")
}

function Clear-Package([string] $Package) {
    # Leert ein Modul in der Kopie, damit ein Fall seine Units ohne die vorhandenen aufbaut.
    foreach ($File in Get-ChildItem -Path (Join-Path $CopyRoot "Packages/$Package/Source") -Recurse -File -Filter '*.pas') {
        Remove-CopyFile ($File.FullName.Substring($CopyRoot.Length + 1))
    }
    # Mit den Units fallen auch ihre genehmigten Ausnahmen weg.
    $Json = Get-Content -Raw -Encoding UTF8 (Join-Path $CopyRoot 'atlas.json') | ConvertFrom-Json
    $Json.rules.'architecture-role-import'.allow = @($Json.rules.'architecture-role-import'.allow |
        Where-Object { $_ -notlike "$Package.*" })
    Set-CopyText 'atlas.json' ($Json | ConvertTo-Json -Depth 20)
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
        Add-UnitIn 'Packages/Atlas.IDE.Analysis/Source' 'Shell' 'Atlas.IDE.Analysis.Shell.Probe' @(
            'Atlas.Plugin.Projects.PathMacros', 'Atlas.IDE.Base.Foundation.Rules')
        Add-KnownUnused 'Atlas.IDE.Analysis.Shell.Probe'
    }

    Test-Fails 'Base verwendet ein Modul' 'Base verwendet kein Modul (Atlas.IDE.Tracker)' {
        Add-Unit 'Core/Projects' 'Atlas.IDE.Base.Core.Projects.Probe' @('Atlas.IDE.Tracker.Issues.Contract')
    }

    Test-Passes 'Base verwendet einen eigenen Vertrag' {
        Add-Unit 'Settings' 'Atlas.IDE.Base.Settings.Probe' @('Atlas.IDE.Base.Foundation.Rules')
        Add-KnownUnused 'Atlas.IDE.Base.Settings.Probe'
    }

    Test-Fails 'Modul verwendet ein anderes Modul' 'Modul Atlas.IDE.Analysis verwendet kein anderes Modul (Atlas.IDE.Tracker)' {
        Add-UnitIn 'Packages/Atlas.IDE.Analysis/Source' 'Shell' 'Atlas.IDE.Analysis.Shell.Probe' @('Atlas.IDE.Tracker.Issues.Contract')
    }

    Test-Fails 'Ausnahme der Kompositionswurzel gilt nur für sie' 'Base verwendet kein Modul (Atlas.IDE.Welcome)' {
        Add-Unit 'Core/Projects' 'Atlas.IDE.Base.Core.Projects.Probe' @('Atlas.IDE.Welcome.Page.Providers.Sections')
    }

    Test-Fails 'JSON-Lesehelfer als lokale Kopie' 'TextOf – JSON-Lesehelfer gibt es als TJsonRead' {
        Set-CopyText "$Source/Core/Projects/Atlas.IDE.Base.Core.Projects.Probe.pas" ("unit Atlas.IDE.Base.Core.Projects.Probe;`r`n`r`ninterface`r`n`r`n" +
            "implementation`r`n`r`nuses`r`n  System.JSON;`r`n`r`n" +
            "function TextOf(AObject: TJSONObject; const AName: string): string;`r`nbegin`r`n  Result := '';`r`nend;`r`n`r`nend.`r`n")
    }

    Test-Fails 'Pfadvergleich als lokale Kopie im Kern der Anwendung' 'SamePath – gibt es in Atlas.Text (Kopien-Sperre)' {
        Set-CopyText 'Application/Source/Core/Core.Probe.pas' ("unit Core.Probe;`r`n`r`ninterface`r`n`r`n" +
            "implementation`r`n`r`nfunction SamePath(const A, B: string): Boolean;`r`nbegin`r`n  Result := A = B;`r`nend;`r`n`r`nend.`r`n")
    }

    Test-Passes 'Adapter implementiert einen fremden Contract' {
        Add-ProbeContract 'Foundation' 'Atlas.IDE.Base.Foundation.Probe'
        Add-Implementer 'Atlas.IDE.Base' 'Undo' 'Atlas.IDE.Base.Undo.Adapters.Probe' 'Atlas.IDE.Base.Foundation.Probe' 'IAtlasProbeTarget'
        Add-KnownUnused 'Atlas.IDE.Base.Undo.Adapters.Probe'
    }

    Test-Passes 'Provider implementiert den eigenen Contract' {
        Add-ProbeContract
        Add-Implementer 'Atlas.IDE.Base' 'Probe' 'Atlas.IDE.Base.Probe.Providers.Probe' 'Atlas.IDE.Base.Probe.Contract' 'IAtlasProbeTarget'
        Add-KnownUnused 'Atlas.IDE.Base.Probe.Providers.Probe'
    }

    Test-Fails 'Adapter implementiert den eigenen Contract' 'eigener Contract, das ist die Rolle Providers' {
        Add-ProbeContract
        Add-Implementer 'Atlas.IDE.Base' 'Probe' 'Atlas.IDE.Base.Probe.Adapters.Probe' 'Atlas.IDE.Base.Probe.Contract' 'IAtlasProbeTarget'
    }

    Test-Fails 'Provider implementiert einen fremden Contract' 'fremdes Feature, das ist die Rolle Adapters' {
        Add-ProbeContract 'Foundation' 'Atlas.IDE.Base.Foundation.Probe'
        Add-Implementer 'Atlas.IDE.Base' 'Files' 'Atlas.IDE.Base.Files.Providers.Probe' 'Atlas.IDE.Base.Foundation.Probe' 'IAtlasProbeTarget'
    }

    Test-Fails 'Unit ohne Rolle implementiert einen fremden Contract' 'gehört in eine Unit Atlas.IDE.Base.Undo.Adapters.*' {
        Add-ProbeContract 'Foundation' 'Atlas.IDE.Base.Foundation.Probe'
        Add-Implementer 'Atlas.IDE.Base' 'Undo' 'Atlas.IDE.Base.Undo.Probe' 'Atlas.IDE.Base.Foundation.Probe' 'IAtlasProbeTarget'
    }

    Test-Fails 'Composition implementiert einen fremden Contract' 'gehört in eine Unit Atlas.IDE.Base.Undo.Adapters.*' {
        Add-ProbeContract 'Foundation' 'Atlas.IDE.Base.Foundation.Probe'
        Add-Implementer 'Atlas.IDE.Base' 'Undo' 'Atlas.IDE.Base.Undo.Composition.Probe' 'Atlas.IDE.Base.Foundation.Probe' 'IAtlasProbeTarget'
    }

    Test-Fails 'Shell der Anwendung implementiert einen Contract' 'gehört in einen Host-Adapter Adapters.*' {
        Set-CopyText 'Application/Source/Shell/Shell.Probe.pas' ("unit Shell.Probe;`r`n`r`ninterface`r`n`r`nuses`r`n" +
            "  Atlas.Common.JsonRpc.Contract;`r`n`r`ntype`r`n  TProbe = class(TInterfacedObject, IJsonRpcFeature)`r`n  end;`r`n`r`n" +
            "implementation`r`n`r`nend.`r`n")
    }

    Test-Fails 'Unit ohne Rolle implementiert einen fremden Contract über einen Alias' 'gehört in eine Unit Atlas.IDE.Base.Undo.Adapters.*' {
        Add-ProbeContract 'Foundation' 'Atlas.IDE.Base.Foundation.Probe'
        Set-CopyText "$Source/Features/Undo/Atlas.IDE.Base.Undo.Probe.pas" ("unit Atlas.IDE.Base.Undo.Probe;`r`n`r`ninterface`r`n`r`n" +
            "uses`r`n  Atlas.IDE.Base.Foundation.Probe;`r`n`r`ntype`r`n  IAtlasUndoProbe = IAtlasProbeTarget;`r`n`r`n" +
            "  TProbe = class(TInterfacedObject, IAtlasUndoProbe)`r`n  end;`r`n`r`nimplementation`r`n`r`nend.`r`n")
    }

    Test-Fails 'Fremd implementiertes Interface liegt nicht im Contract' 'gehört in den Contract von Atlas.IDE.Base.Peek' {
        Set-CopyText "$Source/Features/Peek/Atlas.IDE.Base.Peek.ProbeSpi.pas" ("unit Atlas.IDE.Base.Peek.ProbeSpi;`r`n`r`ninterface`r`n`r`n" +
            "type`r`n  IAtlasProbeSpi = interface`r`n  end;`r`n`r`nimplementation`r`n`r`nend.`r`n")
        Add-Implementer 'Atlas.IDE.Base' 'Undo' 'Atlas.IDE.Base.Undo.Adapters.Probe' 'Atlas.IDE.Base.Peek.ProbeSpi' 'IAtlasProbeSpi'
    }

    Test-Fails 'Adapter ohne Interface' 'Adapters ohne Interface aus einem fremden Contract' {
        Add-Unit 'Undo' 'Atlas.IDE.Base.Undo.Adapters.Probe' @()
    }

    Test-Passes 'Internals eines Adapters brauchen kein Interface' {
        Add-ProbeContract 'Foundation' 'Atlas.IDE.Base.Foundation.Probe'
        Add-Implementer 'Atlas.IDE.Base' 'Undo' 'Atlas.IDE.Base.Undo.Adapters.Probe' 'Atlas.IDE.Base.Foundation.Probe' 'IAtlasProbeTarget'
        Add-Unit 'Undo' 'Atlas.IDE.Base.Undo.Adapters.Probe.Internals.Calls' @()
        Add-KnownUnused 'Atlas.IDE.Base.Undo.Adapters.Probe'
        Add-KnownUnused 'Atlas.IDE.Base.Undo.Adapters.Probe.Internals.Calls'
    }

    Test-Fails 'Contract bindet ein Framework ein' 'ein Contract bindet kein Framework ein' {
        Add-Unit 'Probe' 'Atlas.IDE.Base.Probe.Contract' @('Vcl.Controls')
    }

    Test-Fails 'Genehmigte Ausnahme gibt keine Internals frei' 'uses Atlas.IDE.Base.Peek.Internals.Probe – Rollenmatrix' {
        Add-Unit 'Peek' 'Atlas.IDE.Base.Peek.Internals.Probe' @()
        Add-RoleAllow 'Atlas.IDE.Base.Outline.Composition.Probe -> Atlas.IDE.Base.Peek.*'
        Add-Unit 'Outline' 'Atlas.IDE.Base.Outline.Composition.Probe' @('Atlas.IDE.Base.Peek.Internals.Probe')
    }

    Test-Fails 'Genehmigte Ausnahme deckt nichts mehr ab' 'deckt keinen uses-Eintrag mehr ab' {
        Add-RoleAllow 'Atlas.Plugin.Lsp.Contract -> Atlas.IDE.Base.Probe.Providers.*'
    }

    Test-Fails 'Unit trägt nicht den Namen ihres Packages' 'Atlas.Core.Probe.Layered trägt nicht den Namen seines Packages' {
        Add-UnitIn 'Packages/Atlas.IDE.Base/Source' 'Core' 'Atlas.Core.Probe.Layered' @()
    }

    Test-Fails 'Unit trägt den Namen eines anderen Packages' 'Atlas.IDE.Tracker.Probe trägt nicht den Namen seines Packages' {
        Add-HelpUnit 'Topics' 'Atlas.IDE.Tracker.Probe' @()
    }

    Test-Passes 'Modul nach Host-Rollen und Hosted-Features' {
        Clear-Package 'Atlas.IDE.Help'
        Add-HelpUnit 'Shell' 'Atlas.IDE.Help.Shell.Composition' @('Atlas.IDE.Help.Topics.Composition',
            'Atlas.IDE.Help.Topics.Hosting.Pages', 'Atlas.IDE.Base.Foundation.Help')
        Add-HelpUnit 'Topics' 'Atlas.IDE.Help.Topics.Composition' @('Atlas.IDE.Help.Topics.Links')
        Add-HelpUnit 'Topics' 'Atlas.IDE.Help.Topics.Contract' @()
        Add-HelpUnit 'Topics' 'Atlas.IDE.Help.Topics.Links' @('Atlas.IDE.Help.Topics.Contract', 'Atlas.IDE.Help.Foundation.Texts',
            'Atlas.IDE.Base.Foundation.Help', 'Atlas.Plugin.Files.Watcher')
        Add-HelpUnit 'Topics' 'Atlas.IDE.Help.Topics.Hosting.Pages' @('Vcl.Forms', 'ToolsAPI', 'Atlas.IDE.Help.Topics.Contract')
    }

    Test-Fails 'Feature eines Moduls bindet VCL ein' 'Rollenmatrix: Framework aus Root' {
        Clear-Package 'Atlas.IDE.Help'
        Add-HelpUnit 'Topics' 'Atlas.IDE.Help.Topics.Links' @('Vcl.Forms')
    }

    Test-Fails 'Feature eines Moduls verwendet Base außerhalb von Foundation' 'Rollenmatrix: fremdes Hosted-Feature Atlas.IDE.Base.Settings aus Root' {
        Clear-Package 'Atlas.IDE.Help'
        Add-HelpUnit 'Topics' 'Atlas.IDE.Help.Topics.Links' @('Atlas.IDE.Base.Settings.Hosting.Bindings')
    }

    Test-Fails 'Hosted-Features eines Moduls importieren einander nicht' 'Rollenmatrix: fremdes Hosted-Feature Atlas.IDE.Help.Pages aus Root' {
        Clear-Package 'Atlas.IDE.Help'
        Add-HelpUnit 'Topics' 'Atlas.IDE.Help.Topics.Links' @('Atlas.IDE.Help.Pages.Contract')
    }

    Test-Fails 'Shell eines Moduls verwendet ein anderes Modul' 'Rollenmatrix: Fachcode-Package Atlas.IDE.Tracker aus Host-Shell' {
        Clear-Package 'Atlas.IDE.Help'
        Clear-Package 'Atlas.IDE.Tracker'
        Add-UnitIn 'Packages/Atlas.IDE.Tracker/Source' 'Foundation' 'Atlas.IDE.Tracker.Foundation.Issues' @()
        Add-HelpUnit 'Shell' 'Atlas.IDE.Help.Shell.Composition' @('Atlas.IDE.Tracker.Foundation.Issues')
    }

    Test-Fails 'Fachcode-Package ohne Ordner' 'nennt Atlas.IDE.Geplant ohne Ordner' {
        # In "domainPackages", aber ohne Ordner Packages/Atlas.IDE.Geplant.
        $Json = Get-Content -Raw -Encoding UTF8 (Join-Path $CopyRoot 'atlas.json') | ConvertFrom-Json
        foreach ($Rule in 'architecture-role-import', 'architecture-contract-content') {
            $Json.rules.$Rule.domainPackages = @($Json.rules.$Rule.domainPackages) + 'Atlas.IDE.Geplant'
        }
        Set-CopyText 'atlas.json' ($Json | ConvertTo-Json -Depth 20)
    }

    Test-Fails 'Architekturregeln ordnen verschieden ein' '"frameworks" von architecture-role-import' {
        $Json = Get-Content -Raw -Encoding UTF8 (Join-Path $CopyRoot 'atlas.json') | ConvertFrom-Json
        $Json.rules.'architecture-role-import'.frameworks = @($Json.rules.'architecture-role-import'.frameworks) + 'FMX'
        Set-CopyText 'atlas.json' ($Json | ConvertTo-Json -Depth 20)
    }

    Test-Fails 'Behobener Altfall der Adapter-Rollen bleibt stehen' 'adapter-name Atlas.IDE.Undo.Gone TGone IAtlasUndoTarget kommt nicht mehr vor' {
        $Known = [IO.File]::ReadAllText((Join-Path $CopyRoot 'Tools/AdapterRoles.known.txt'))
        Set-CopyText 'Tools/AdapterRoles.known.txt' ($Known + "adapter-name Atlas.IDE.Undo.Gone TGone IAtlasUndoTarget`r`n")
    }

    Test-Fails 'Shell importiert den Root eines Hosted-Features' 'Rollenmatrix: fremde Root aus Host-Shell' {
        Clear-Package 'Atlas.IDE.Help'
        Add-HelpUnit 'Topics' 'Atlas.IDE.Help.Topics.Links' @()
        Add-HelpUnit 'Shell' 'Atlas.IDE.Help.Shell.Composition' @('Atlas.IDE.Help.Topics.Links')
    }

    Test-Fails 'Framework-Feature im Host bindet VCL ein' 'Rollenmatrix: Framework aus Root' {
        Clear-Package 'Atlas.IDE.Help'
        Add-HelpUnit 'Framework' 'Atlas.IDE.Help.Framework.Topics.Links' @('Vcl.Forms')
    }

    Test-Fails 'Hosted-Feature liegt nicht unter Features' 'Atlas.IDE.Help.Probe.Contract gehört unter Packages/Atlas.IDE.Help/Source/Features/' {
        Set-CopyText 'Packages/Atlas.IDE.Help/Source/Probe/Atlas.IDE.Help.Probe.Contract.pas' (
            "unit Atlas.IDE.Help.Probe.Contract;`r`n`r`ninterface`r`n`r`nimplementation`r`n`r`nend.`r`n")
    }

    Test-Fails 'Host-Rolle liegt unter Features' 'Core.Probe gehört unter Application/Source/Core/' {
        Add-UnitIn 'Application/Source' 'Features/Probe' 'Core.Probe' @()
    }

    Test-Fails 'Früherer Ordner Platform' 'Atlas.IDE.Help.Platform.Topics.Links gehört unter Packages/Atlas.IDE.Help/Source/Framework/' {
        Add-HelpUnit 'Platform' 'Atlas.IDE.Help.Platform.Topics.Links' @()
    }

    Test-Fails 'Benutzerordner über eine Konstante' "GetEnvironmentVariable(cLocal) – Benutzerordner liefert TAppData.Local/Roaming" {
        Set-CopyText 'Packages/Atlas.IDE.Help/Source/Foundation/Atlas.IDE.Help.Foundation.Probe.pas' (
            "unit Atlas.IDE.Help.Foundation.Probe;`r`n`r`ninterface`r`n`r`nfunction Folder: string;`r`n`r`n" +
            "implementation`r`n`r`nuses`r`n  System.SysUtils;`r`n`r`nconst`r`n  cLocal = 'LOCALAPPDATA';`r`n`r`n" +
            "function Folder: string;`r`nbegin`r`n  Result := GetEnvironmentVariable(cLocal);`r`nend;`r`n`r`nend.`r`n")
    }

    Test-Fails 'Unit im Package ohne Verwender' 'Atlas.IDE.Base.Settings.Probe hat keinen Verwender im Produktivcode' {
        Add-Unit 'Settings' 'Atlas.IDE.Base.Settings.Probe' @('Atlas.IDE.Base.Foundation.Rules')
    }

    Test-Fails 'Unit der Anwendung nur in der Programmdatei' 'Core.Probe hat keinen Verwender im Produktivcode' {
        Add-UnitIn 'Application/Source' 'Core' 'Core.Probe' @()
        $Program = [IO.File]::ReadAllText((Join-Path $CopyRoot 'Application/AtlasServer.dpr'))
        Set-CopyText 'Application/AtlasServer.dpr' ($Program -replace '(?i)\buses\b', "uses`r`n  Core.Probe in 'Source\Core\Core.Probe.pas',")
    }

    Test-Fails 'Bekannte Unit ohne Verwender ist entfernt' 'Atlas.IDE.Base.Settings.Gone gibt es nicht mehr oder hat einen Verwender' {
        Add-KnownUnused 'Atlas.IDE.Base.Settings.Gone'
    }

    Test-Fails 'Bekannte Unit ohne Verwender braucht einen Grund' 'Atlas.IDE.Base.Settings.Probe steht ohne Grund' {
        Add-Unit 'Settings' 'Atlas.IDE.Base.Settings.Probe' @()
        $Known = [IO.File]::ReadAllText((Join-Path $CopyRoot 'Tools/UnusedUnits.known.txt'))
        Set-CopyText 'Tools/UnusedUnits.known.txt' ($Known + "Atlas.IDE.Base.Settings.Probe`n")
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
