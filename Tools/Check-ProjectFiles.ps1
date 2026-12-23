<#
.SYNOPSIS
    Prüft, dass MSBuild alle Projektdateien (.dproj, .groupproj) lesen kann, ihre Units findet und jede Unit eines
    Packages darin steht.

.DESCRIPTION
    Die Delphi-IDE übergeht manche Fehler in Projektdateien, MSBuild nicht.
    AtlasUpdate baut das Plugin für Delphi 12 mit MSBuild aus dem Quelltext
    (#1519); 2.0.0-beta.1 scheiterte dort mit MSB4066, weil drei
    DCCReference-Zeilen mitten in einem Formular-Eintrag standen.

    Geprüft wird:
    - Jede Projektdatei ist gültiges XML.
    - DCCReference steht direkt in einer ItemGroup und hat Include.
    - Jede Unit in DCCReference gibt es; FPC liest die Projektdateien nicht,
      ohne diese Prüfung fällt eine falsche Angabe erst beim Bau mit Delphi auf.
    - Elemente innerhalb eines Eintrags (Metadaten wie Form, FormType) haben
      keine Attribute und heißen nicht DCCReference.
    - Jede Unit unter Packages/<Package>/Source steht in der contains-Klausel
      der .dpk und als DCCReference in der .dproj. Sonst bricht Delphi mit F2613
      ab oder meldet W1033; Free Pascal baut die IDE-Packages nicht und merkt es
      nicht.
    - .dpk bzw. .dpr und ihre .dproj nennen dieselben Units, und jede genannte
      Datei ist vorhanden (sonst F1026).
    - Eine Unit mit gleichnamiger .dfm nennt ihr Formular: {Name: TFrame} in
      der .dpk bzw. .dpr, <Form> in der .dproj. Sonst ergänzt die IDE es beim
      nächsten Speichern und erzeugt eine fremde Änderung.

    Exit-Code 0: keine Verstöße, 1: mindestens ein Verstoß.

.EXAMPLE
    pwsh Tools/Check-ProjectFiles.ps1

.EXAMPLE
    pwsh Tools/Check-ProjectFiles.ps1 -SelfTest
#>
[CmdletBinding()]
param(
    [string] $Root = (Split-Path -Parent $PSScriptRoot),
    [switch] $SelfTest
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Get-Violations([string] $Text, [string] $Folder) {
    $Found = [System.Collections.Generic.List[string]]::new()
    $Xml = [xml]::new()
    try {
        $Xml.LoadXml($Text)
    } catch {
        $Found.Add("kein gültiges XML: $($_.Exception.Message)")
        return $Found
    }
    foreach ($Group in $Xml.GetElementsByTagName('ItemGroup')) {
        foreach ($Item in $Group.ChildNodes) {
            if ($Item.NodeType -ne [Xml.XmlNodeType]::Element) {
                continue
            }
            if ($Item.LocalName -eq 'DCCReference' -and -not $Item.HasAttribute('Include')) {
                $Found.Add('DCCReference ohne Include')
            } elseif ($Item.LocalName -eq 'DCCReference' -and $Folder) {
                $Include = $Item.GetAttribute('Include')
                $Path = Join-Path $Folder $Include.Replace('\', [IO.Path]::DirectorySeparatorChar)
                if ($Include -notlike '*.dcp' -and -not [IO.File]::Exists($Path)) {
                    $Found.Add("DCCReference auf eine fehlende Datei: $Include")
                }
            }
            foreach ($Meta in $Item.ChildNodes) {
                if ($Meta.NodeType -ne [Xml.XmlNodeType]::Element) {
                    continue
                }
                $Name = "<$($Meta.LocalName)> in <$($Item.LocalName) Include=""$($Item.GetAttribute('Include'))"">"
                if ($Meta.LocalName -eq 'DCCReference') {
                    $Found.Add("$Name (Eintrag im Eintrag)")
                } elseif ($Meta.Attributes.Count -gt 0) {
                    $Found.Add("$Name mit Attribut (MSB4066)")
                }
            }
        }
    }
    foreach ($Reference in $Xml.GetElementsByTagName('DCCReference')) {
        if ($Reference.ParentNode.LocalName -notin 'ItemGroup', 'DCCReference') {
            $Found.Add("DCCReference außerhalb einer ItemGroup (in <$($Reference.ParentNode.LocalName)>)")
        }
    }
    $Found
}

function Get-SourceUnits([string] $Text) {
    # Units mit Pfad ("Name in 'Pfad'") aus .dpk oder .dpr.
    $Code = [regex]::Replace($Text, '(?s)\{.*?\}|\(\*.*?\*\)|//[^\r\n]*', ' ')
    @([regex]::Matches($Code, "([A-Za-z_][\w.]*)\s+in\s+'[^']*'") | ForEach-Object { $_.Groups[1].Value })
}

function Get-ProjectUnits([string] $Text) {
    # Units der DCCReference-Einträge einer .dproj, ohne Ordner und Endung.
    @([regex]::Matches($Text, '<DCCReference Include="([^"]+)\.pas"') |
        ForEach-Object { ($_.Groups[1].Value -split '[\\/]')[-1] })
}

function Get-Missing([string[]] $Expected, [string[]] $Actual) {
    # Namen aus $Expected, die in $Actual fehlen; ohne Groß-/Kleinschreibung wie Delphi.
    $Known = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($Name in $Actual) { $null = $Known.Add($Name) }
    @($Expected | Where-Object { $_ -and -not $Known.Contains($_) } | Select-Object -Unique)
}

function Get-DeadPaths([string] $File, [string] $Pattern) {
    # Einträge einer .dpk, .dpr oder .dproj, deren Datei es nicht gibt (F1026).
    $Comments = if ($File.EndsWith('.dproj')) { '(?s)<!--.*?-->' } else { '(?s)\{.*?\}|\(\*.*?\*\)|//[^\r\n]*' }
    $Code = [regex]::Replace([IO.File]::ReadAllText($File), $Comments, ' ')
    foreach ($Match in [regex]::Matches($Code, $Pattern)) {
        $Path = $Match.Groups[1].Value
        $Full = Join-Path ([IO.Path]::GetDirectoryName($File)) $Path.Replace('\', [IO.Path]::DirectorySeparatorChar)
        if (-not [IO.File]::Exists($Full)) { "$([IO.Path]::GetFileName($File)): Datei $Path fehlt (F1026)" }
    }
}

function Get-DeadEntries([string] $Source, [string] $Project) {
    Get-DeadPaths $Source "[A-Za-z_][\w.]*\s+in\s+'([^']+\.pas)'"
    Get-DeadPaths $Project '<DCCReference Include="([^"]+\.pas)"'
}

function Get-IncompleteFiles([string] $Folder) {
    # Packages ohne Eintrag für eine ihrer Units und Programme, deren .dpr und .dproj verschiedene Units nennen.
    $Packages = Join-Path $Folder 'Packages'
    if (Test-Path $Packages) {
        foreach ($Dpk in Get-ChildItem -Path $Packages -Recurse -File -Filter '*.dpk') {
            $Source = Join-Path $Dpk.DirectoryName 'Source'
            if (-not (Test-Path $Source)) { continue }
            $Units = @(Get-ChildItem -Path $Source -Recurse -File -Filter '*.pas' | ForEach-Object { $_.BaseName })
            $InSource = @(Get-SourceUnits ([IO.File]::ReadAllText($Dpk.FullName)))
            $Project = [IO.Path]::ChangeExtension($Dpk.FullName, '.dproj')
            if (-not (Test-Path $Project)) { "$($Dpk.Name): $($Dpk.BaseName).dproj fehlt"; continue }
            $InProject = @(Get-ProjectUnits ([IO.File]::ReadAllText($Project)))
            Get-Missing ($Units + $InProject) $InSource |
                ForEach-Object { "$($Dpk.Name): $_ fehlt unter contains (F2613 oder W1033)" }
            Get-Missing ($Units + $InSource) $InProject |
                ForEach-Object { "$($Dpk.BaseName).dproj: DCCReference für $_ fehlt" }
            Get-DeadEntries $Dpk.FullName $Project
        }
    }
    foreach ($Name in 'Application', 'Tests') {
        $Programs = Join-Path $Folder $Name
        if (-not (Test-Path $Programs)) { continue }
        foreach ($Dpr in Get-ChildItem -Path $Programs -File -Filter '*.dpr') {
            $Project = [IO.Path]::ChangeExtension($Dpr.FullName, '.dproj')
            if (-not (Test-Path $Project)) { continue }
            $InSource = Get-SourceUnits ([IO.File]::ReadAllText($Dpr.FullName))
            $InProject = Get-ProjectUnits ([IO.File]::ReadAllText($Project))
            Get-Missing $InSource $InProject | ForEach-Object { "$($Dpr.BaseName).dproj: DCCReference für $_ fehlt" }
            Get-Missing $InProject $InSource | ForEach-Object { "$($Dpr.Name): $_ fehlt in uses, steht aber in der .dproj" }
            Get-DeadEntries $Dpr.FullName $Project
        }
    }
}

function Get-MissingForms([string] $Path) {
    # Units einer .dpk oder .dpr mit gleichnamiger .dfm, deren Eintrag dort oder in der .dproj das Formular nicht nennt.
    $Project = [IO.Path]::ChangeExtension($Path, '.dproj')
    $ProjectText = if (Test-Path $Project) { [IO.File]::ReadAllText($Project) } else { '' }
    $Code = [regex]::Replace([IO.File]::ReadAllText($Path), '//[^\r\n]*', '')
    foreach ($Entry in [regex]::Matches($Code, "([A-Za-z_][\w.]*)\s+in\s+'([^']+)\.pas'[ \t]*(\{\s*\w+[^}]*\})?")) {
        $Form = Join-Path ([IO.Path]::GetDirectoryName($Path)) ($Entry.Groups[2].Value.Replace('\', '/') + '.dfm')
        if (-not (Test-Path $Form)) { continue }
        $Unit = $Entry.Groups[1].Value
        if (-not $Entry.Groups[3].Success) { "$([IO.Path]::GetFileName($Path)): $Unit ohne {Formular: Klasse}" }
        $Include = [regex]::Escape($Entry.Groups[2].Value + '.pas')
        if ($ProjectText -and ($ProjectText -notmatch "<DCCReference Include=""$Include"">\s*<Form>")) {
            "$([IO.Path]::GetFileName($Project)): $Unit ohne <Form>"
        }
    }
}

function Get-FormlessEntries([string] $Folder) {
    # Get-MissingForms für alle Packages und die Programme unter Application und Tests.
    foreach ($Name in 'Packages', 'Application', 'Tests') {
        $Path = Join-Path $Folder $Name
        if (-not (Test-Path $Path)) { continue }
        Get-ChildItem -Path $Path -Recurse -File -Include '*.dpk', '*.dpr' | Sort-Object FullName |
            ForEach-Object { Get-MissingForms $_.FullName }
    }
}

function Test-FormlessEntries {
    # Selbsttest: Formular an beiden Stellen genannt, an beiden vergessen, Unit ohne .dfm.
    $Folder = Join-Path ([IO.Path]::GetTempPath()) ('atlas-forms-' + [Guid]::NewGuid().ToString('N'))
    try {
        New-Item -ItemType Directory -Force (Join-Path $Folder 'Tests/Src') | Out-Null
        foreach ($Unit in 'X.Good', 'X.Bad') { [IO.File]::WriteAllText((Join-Path $Folder "Tests/Src/$Unit.dfm"), '') }
        [IO.File]::WriteAllText((Join-Path $Folder 'Tests/Run.dpr'),
            "uses`n  X.Good in 'Src\X.Good.pas' {Good: TFrame},`n  X.Bad in 'Src\X.Bad.pas', // {Bad: TFrame}`n  X.Plain in 'Src\X.Plain.pas';")
        [IO.File]::WriteAllText((Join-Path $Folder 'Tests/Run.dproj'),
            '<DCCReference Include="Src\X.Good.pas"><Form>Good</Form></DCCReference><DCCReference Include="Src\X.Bad.pas"/>')
        $Got = @(Get-FormlessEntries $Folder) -join '|'
        if ($Got -cne 'Run.dpr: X.Bad ohne {Formular: Klasse}|Run.dproj: X.Bad ohne <Form>') {
            Write-Host "FEHLER: Einträge ohne Formular: [$Got]"
            return $false
        }
        return $true
    } finally {
        Remove-Item -Recurse -Force $Folder
    }
}

function Test-IncompleteFiles {
    # Selbsttest: Package mit einer Unit zu wenig in .dpk und .dproj, Programm mit abweichender .dproj.
    $Folder = Join-Path ([IO.Path]::GetTempPath()) ('atlas-projects-' + [Guid]::NewGuid().ToString('N'))
    try {
        $Package = Join-Path $Folder 'Packages/Probe'
        New-Item -ItemType Directory -Force (Join-Path $Package 'Source/Shell'), (Join-Path $Folder 'Tests') | Out-Null
        foreach ($Unit in 'Probe.A', 'Shell/Probe.B', 'Shell/Probe.C') {
            [IO.File]::WriteAllText((Join-Path $Package "Source/$Unit.pas"), '')
        }
        [IO.File]::WriteAllText((Join-Path $Package 'Probe.dpk'),
            "contains`n  probe.a in 'Source\Probe.A.pas', // Probe.C in 'Source\Shell\Probe.C.pas'`n  Probe.B in 'Source\Shell\Probe.B.pas',`n  Alt in '..\Alt.pas';")
        [IO.File]::WriteAllText((Join-Path $Package 'Probe.dproj'),
            '<DCCReference Include="Source\Probe.A.pas"/><DCCReference Include="Source\Shell\Probe.C.pas"><Form>F</Form></DCCReference>')
        foreach ($Unit in 'X.One', 'X.Two', 'X.Three') { [IO.File]::WriteAllText((Join-Path $Folder "Tests/$Unit.pas"), '') }
        [IO.File]::WriteAllText((Join-Path $Folder 'Tests/Leer.dpr'), 'begin end.')
        [IO.File]::WriteAllText((Join-Path $Folder 'Tests/Leer.dproj'), '<Project/>')
        [IO.File]::WriteAllText((Join-Path $Folder 'Tests/Run.dpr'), "uses`n  X.One in 'X.One.pas',`n  X.Two in 'X.Two.pas';")
        [IO.File]::WriteAllText((Join-Path $Folder 'Tests/Run.dproj'),
            '<DCCReference Include="X.One.pas"/><DCCReference Include="Falsch\X.Three.pas"/>')
        $Expected = @('Probe.dpk: Probe.C fehlt unter contains (F2613 oder W1033)', 'Probe.dproj: DCCReference für Probe.B fehlt',
            'Probe.dproj: DCCReference für Alt fehlt', 'Probe.dpk: Datei ..\Alt.pas fehlt (F1026)',
            'Run.dproj: DCCReference für X.Two fehlt', 'Run.dpr: X.Three fehlt in uses, steht aber in der .dproj',
            'Run.dproj: Datei Falsch\X.Three.pas fehlt (F1026)')
        $Got = @(Get-IncompleteFiles $Folder)
        if (($Got -join '|') -cne ($Expected -join '|')) {
            Write-Host "FEHLER: fehlende Einträge: [$($Got -join '; ')] statt [$($Expected -join '; ')]"
            return $false
        }
        return $true
    } finally {
        Remove-Item -Recurse -Force $Folder
    }
}

if ($SelfTest) {
    $Head = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><ItemGroup>'
    $Tail = '</ItemGroup></Project>'
    $Cases = @(
        @{ Text = '<DCCReference Include="a.pas"/><DCCReference Include="b.pas"><Form>F</Form></DCCReference>'; Count = 0 },
        @{ Text = '<DCCReference Include="b.pas"><DCCReference Include="c.pas"/><Form>F</Form></DCCReference>'; Count = 1 },
        @{ Text = '<DCCReference Include="b.pas"><DCCReference/></DCCReference>'; Count = 1 },
        @{ Text = '<DCCReference Include="b.pas"><Form Name="x">F</Form></DCCReference>'; Count = 1 },
        @{ Text = '<DCCReference/>'; Count = 1 }
    )
    $Failed = 0
    foreach ($Case in $Cases) {
        $Got = @(Get-Violations ($Head + $Case.Text + $Tail)).Count
        if ($Got -ne $Case.Count) {
            Write-Host "FEHLER: $($Case.Text): $Got statt $($Case.Count) Verstöße"
            $Failed++
        }
    }
    $Folder = [IO.Path]::GetDirectoryName($PSCommandPath)
    foreach ($Case in @(
            @{ Text = '<DCCReference Include="Check-ProjectFiles.ps1"/><DCCReference Include="rtl.dcp"/>'; Count = 0 },
            @{ Text = '<DCCReference Include="..\Tools\"/><DCCReference Include="Fehlt.pas"/>'; Count = 2 }
        )) {
        $Got = @(Get-Violations ($Head + $Case.Text + $Tail) $Folder).Count
        if ($Got -ne $Case.Count) {
            Write-Host "FEHLER: $($Case.Text): $Got statt $($Case.Count) Verstöße"
            $Failed++
        }
    }
    if (@(Get-Violations '<Project><ItemGroup>').Count -ne 1) {
        Write-Host 'FEHLER: ungültiges XML nicht erkannt'
        $Failed++
    }
    if (-not (Test-IncompleteFiles)) {
        $Failed++
    }
    if (-not (Test-FormlessEntries)) {
        $Failed++
    }
    if ($Failed -gt 0) {
        exit 1
    }
    Write-Host 'Selbsttest der Projektdatei-Prüfung bestanden.' -ForegroundColor Green
    exit 0
}

$Violations = [System.Collections.Generic.List[string]]::new()
$Files = @(Get-ChildItem -Path $Root -Recurse -File -Include '*.dproj', '*.groupproj' |
    Where-Object { $_.FullName -notmatch '[\\/](\.git|Output|__history)[\\/]' })
foreach ($File in $Files) {
    $Relative = [IO.Path]::GetRelativePath($Root, $File.FullName)
    foreach ($Violation in @(Get-Violations ([IO.File]::ReadAllText($File.FullName)) $File.DirectoryName)) {
        $Violations.Add("${Relative}: $Violation")
    }
}

foreach ($Violation in @(Get-IncompleteFiles $Root) + @(Get-FormlessEntries $Root)) {
    $Violations.Add($Violation)
}

if ($Violations.Count -gt 0) {
    Write-Host 'Projektdateien, an denen der Delphi-Bau scheitert oder die die IDE beim Speichern ändert:' -ForegroundColor Red
    $Violations | ForEach-Object { Write-Host "  $_" }
    exit 1
}
Write-Host "$($Files.Count) Projektdateien für MSBuild lesbar und vollständig." -ForegroundColor Green
exit 0
