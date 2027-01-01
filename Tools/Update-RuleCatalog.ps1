<#
.SYNOPSIS
    Erzeugt aus dem Regelkatalog die eingebettete Unit und die Benutzerdokumentation.

.DESCRIPTION
    Einzige Quelle ist Packages/Atlas.Common/Katalog/regelkatalog.json mit den
    Übersetzungen regelkatalog.<sprache>.json (#145). Daraus entstehen:

    - Application/Source/Features/Rules/Internals/Rules.Internals.Catalog.Data.pas und die Teil-Units
      Rules.Internals.Catalog.Data.<Sprache>.<Gruppe>.pas (je Regelgruppe, compiler je Stufe)
    - docs/Regeln.md und docs/en/Rules.md (#1458)
    - die Regelzahlen in README.md, README_DE.md und den Seiten Code-Analyse (docs/features)

    Zusätzlich wird geprüft, dass jede implementierte Regel (TRuleDescriptor.Create
    und die RuleId-Konstanten) im Katalog steht, jede Katalogregel implementiert ist
    und jede Regel Name, Beschreibung, beide Beispiele und eine bekannte Gruppe
    (#909) hat. Optionen (options) brauchen Name, bekannten Typ und Beschreibung.
    "safeFix" (#1352) ist Pflicht und muss ein Wahrheitswert sein; Regeln.md
    nennt die Regeln mit Sammelkorrektur. "profiles" (#145) nennt die
    mitgelieferten Profile ohne Kategorie-Profile ("standard", "strict"), in
    denen die Regel läuft; "strict" muss dabei sein. Ohne "standard" ist die
    Regel experimentell, Regeln.md sagt das.
    Regeln.md listet die Regeln nach Gruppen und je Regel ihre Optionen. Jede Option
    steht mit passendem Typ in schemas/atlas.schema.json, ihre Vorgabe besteht das
    Schema, und jede Regeloption des Schemas gehört zu einer Katalogregel.

    Mit -Check wird nichts geschrieben; Exit-Code 1, wenn die erzeugten Dateien
    veraltet sind oder eine Prüfung fehlschlägt.

.EXAMPLE
    pwsh Tools/Update-RuleCatalog.ps1
    pwsh Tools/Update-RuleCatalog.ps1 -Check
#>
[CmdletBinding()]
param(
    [string] $Root = (Split-Path -Parent $PSScriptRoot),
    [switch] $Check
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$CatalogDir = Join-Path $Root 'Packages/Atlas.Common/Katalog'
$SourceDir = Join-Path $Root 'Application/Source/Features'
$UnitPath = Join-Path $SourceDir 'Rules/Internals/Rules.Internals.Catalog.Data.pas'
$DocPath = Join-Path $Root 'docs/Regeln.md'
$DocPathEn = Join-Path $Root 'docs/en/Rules.md'
$Utf8Bom = New-Object System.Text.UTF8Encoding($true)

$Problems = New-Object System.Collections.Generic.List[string]

function Read-Text([string] $Path) {
    [System.IO.File]::ReadAllText($Path)
}

$BaseText = Read-Text (Join-Path $CatalogDir 'regelkatalog.json')
$Base = $BaseText | ConvertFrom-Json
$Overlays = [ordered]@{}
foreach ($File in Get-ChildItem $CatalogDir -Filter 'regelkatalog.*.json' | Sort-Object Name) {
    $Language = $File.Name -replace '^regelkatalog\.(.+)\.json$', '$1'
    $Overlays[$Language] = Read-Text $File.FullName
}

# Gruppen der Einstellungsseite und des Fensters „Atlas-Prüfung“ (#909), Reihenfolge wie TRuleGroup.
$GroupNames = [ordered]@{
    'find-bugs' = 'Fehler finden'; 'exceptions' = 'Exceptions'; 'threads' = 'Threads'; 'database' = 'Datenbank'
    'compiler' = 'Compiler vorab'; 'robustness' = 'Robustheit und Muster'; 'migration' = 'Migration'
    'performance' = 'Performance'
    'security' = 'Sicherheit'; 'components' = 'Komponenten'; 'forms' = 'Formulare und Daten'
    'architecture' = 'Architektur'; 'style' = 'Stil und Metriken'; 'packages' = 'Packages und Tests'
    'internal' = 'Atlas intern'
}
$LevelNames = @{
    'A' = 'A (Parser genügt)'
    'B' = 'B (Namensauflösung über Units)'
    'T' = 'T (braucht Ausdruckstypen; mit "group:compiler": {"typeLevel": "off"} abschaltbar)'
}
$OptionKinds = @('integer', 'boolean', 'string', 'string-list', 'number-list', 'object-list', 'json')

# Vollständigkeit der Einträge
foreach ($Rule in $Base.rules) {
    foreach ($Field in 'id', 'name', 'category', 'severity', 'group', 'description', 'bad', 'good') {
        if (-not ($Rule.PSObject.Properties.Name -contains $Field) -or [string]::IsNullOrWhiteSpace($Rule.$Field)) {
            $Problems.Add("Regel '$($Rule.id)': Feld '$Field' fehlt")
        }
    }
    if (($Rule.PSObject.Properties.Name -contains 'group') -and -not $GroupNames.Contains([string]$Rule.group)) {
        $Problems.Add("Regel '$($Rule.id)': unbekannte Gruppe '$($Rule.group)'")
    }
    if ($Rule.PSObject.Properties.Name -contains 'options') {
        foreach ($Option in @($Rule.options)) {
            foreach ($Field in 'name', 'type', 'description') {
                if (-not ($Option.PSObject.Properties.Name -contains $Field) -or [string]::IsNullOrWhiteSpace($Option.$Field)) {
                    $Problems.Add("Regel '$($Rule.id)': Option ohne '$Field'")
                }
            }
            if (($Option.PSObject.Properties.Name -contains 'type') -and ($OptionKinds -notcontains $Option.type)) {
                $Problems.Add("Regel '$($Rule.id)': Option '$($Option.name)' hat unbekannten Typ '$($Option.type)'")
            }
            # Tabelle der Seite Prüfregeln (#1133): Spalten mit Namen.
            if (($Option.PSObject.Properties.Name -contains 'type') -and ($Option.type -eq 'object-list') -and
                (-not ($Option.PSObject.Properties.Name -contains 'columns') -or @($Option.columns | Where-Object { [string]::IsNullOrWhiteSpace($_.name) }).Count -gt 0 -or @($Option.columns).Count -eq 0)) {
                $Problems.Add("Regel '$($Rule.id)': Option '$($Option.name)' braucht 'columns' mit Namen")
            }
        }
    }
    # Compilermeldungen, denen die Regel entspricht (#938), z. B. F2069.
    if ($Rule.PSObject.Properties.Name -contains 'compilerCodes') {
        foreach ($Code in @($Rule.compilerCodes)) {
            if ([string]$Code -cnotmatch '^[EFWHX]\d{4}$') {
                $Problems.Add("Regel '$($Rule.id)': ungültiger Compilercode '$Code'")
            }
        }
    }
    # Stufe der Compilerregeln (#1024): A Parser, B Namensauflösung, T Ausdruckstypen.
    if (($Rule.PSObject.Properties.Name -contains 'level') -and (@('A', 'B', 'T') -cnotcontains [string]$Rule.level)) {
        $Problems.Add("Regel '$($Rule.id)': ungültige Stufe '$($Rule.level)' (erlaubt A, B, T)")
    }
    # Sammelkorrektur (#1352): "safeFix" ist Pflicht (#145) und ein Wahrheitswert.
    if (-not ($Rule.PSObject.Properties.Name -contains 'safeFix')) {
        $Problems.Add("Regel '$($Rule.id)': Feld 'safeFix' fehlt")
    }
    elseif (-not ($Rule.safeFix -is [bool])) {
        $Problems.Add("Regel '$($Rule.id)': 'safeFix' muss true oder false sein")
    }
    # Profile (#145, #146): nur standard und strict, strict immer (es schaltet alle Regeln ein).
    if ($Rule.PSObject.Properties.Name -contains 'profiles') {
        $RuleProfiles = @($Rule.profiles)
        if (-not ($Rule.profiles -is [array]) -or $RuleProfiles.Count -eq 0 -or
            @($RuleProfiles | Where-Object { @('standard', 'strict') -notcontains [string]$_ }).Count -gt 0 -or
            @($RuleProfiles | Where-Object { [string]$_ -eq 'strict' }).Count -eq 0) {
            $Problems.Add("Regel '$($Rule.id)': 'profiles' erlaubt nur ""standard"" und ""strict"", ""strict"" immer")
        }
    }
    # Gegenregeln (#1025): Ist eine davon an, meldet die Regel nichts.
    if ($Rule.PSObject.Properties.Name -contains 'overriddenBy') {
        foreach ($Other in @($Rule.overriddenBy)) {
            if (-not ($Base.rules | Where-Object { $_.id -eq $Other })) {
                $Problems.Add("Regel '$($Rule.id)': unbekannte Gegenregel '$Other'")
            }
        }
    }
}

# Abgleich mit dem Quelltext
$CatalogIds = @($Base.rules | ForEach-Object { $_.id })
$Implemented = New-Object System.Collections.Generic.HashSet[string]
# Regeln gibt es auch außerhalb von Atlas.Common (Plugin-Packages, Server), z. B. duplicate-routine-body.
$ImplementationDirs = @(Get-ChildItem (Join-Path $Root 'Packages') -Directory |
    ForEach-Object { Join-Path $_.FullName 'Source' } | Where-Object { Test-Path $_ }) +
    @(Join-Path $Root 'Application/Source' | Where-Object { Test-Path $_ })
foreach ($File in Get-ChildItem $ImplementationDirs -Recurse -Filter '*.pas') {
    $Text = Read-Text $File.FullName
    foreach ($Match in [regex]::Matches($Text, "TRuleDescriptor\.Create\(\s*'([^']+)'")) {
        [void]$Implemented.Add($Match.Groups[1].Value)
    }
    foreach ($Match in [regex]::Matches($Text, "\w+RuleId\s*=\s*'([^']+)'")) {
        [void]$Implemented.Add($Match.Groups[1].Value)
    }
}
foreach ($Id in $Implemented) {
    if ($CatalogIds -notcontains $Id) { $Problems.Add("Regel '$Id' ist implementiert, fehlt aber im Katalog") }
}
foreach ($Id in $CatalogIds) {
    if (-not $Implemented.Contains($Id)) { $Problems.Add("Regel '$Id' steht im Katalog, ist aber nicht implementiert") }
}

# Abgleich mit dem Schema (#145): Jede Option einer Regel steht in schemas/atlas.schema.json unter
# rules.<id> mit passendem Typ, ihre Vorgabe besteht das Schema, und die Beschreibung nennt die Regel
# (oder ein Muster wie metric-*). Umgekehrt gehört jede Option des Schemas außer severity und exclude
# zu mindestens einer Regel des Katalogs. So zeigen Editoren dieselben Optionen, die Regeln.md nennt.
$SchemaPath = Join-Path $Root 'schemas/atlas.schema.json'
$Schema = Read-Text $SchemaPath | ConvertFrom-Json -AsHashtable
$SchemaOptions = $Schema['properties']['rules']['additionalProperties']['oneOf'] |
    Where-Object { $_['type'] -eq 'object' } | ForEach-Object { $_['properties'] } | Select-Object -First 1
$GenericOptions = @('severity', 'exclude')
$UsedOptions = New-Object System.Collections.Generic.HashSet[string]

function Get-ItemTypes($Property) {
    if (-not $Property.ContainsKey('items')) { return @() }
    $Items = $Property['items']
    if ($Items.ContainsKey('anyOf')) { return @($Items['anyOf'] | ForEach-Object { $_['type'] }) }
    @($Items['type'])
}

function Test-OptionType([string] $Kind, $Property) {
    $Type = @($Property['type'])
    $ItemTypes = Get-ItemTypes $Property
    switch ($Kind) {
        'integer' { return $Type -contains 'integer' }
        'boolean' { return $Type -contains 'boolean' }
        'string' { return $Type -contains 'string' }
        'string-list' { return ($Type -contains 'array') -and ($ItemTypes -contains 'string') }
        'number-list' { return ($Type -contains 'array') -and (($ItemTypes -contains 'number') -or ($ItemTypes -contains 'integer')) }
        'object-list' { return ($Type -contains 'array') -and ($ItemTypes -contains 'object') }
        default { return $true }
    }
}

function Test-RuleNamed([string] $Text, [string] $Id) {
    if ($Text -match "(?<![\w-])$([regex]::Escape($Id))(?![\w-])") { return $true }
    foreach ($Match in [regex]::Matches($Text, '(?<![\w-])([a-z][a-z0-9-]*-)\*')) {
        if ($Id.StartsWith($Match.Groups[1].Value)) { return $true }
    }
    $false
}

foreach ($Rule in $Base.rules) {
    if (-not ($Rule.PSObject.Properties.Name -contains 'options')) { continue }
    foreach ($Option in @($Rule.options)) {
        $Name = [string]$Option.name
        [void]$UsedOptions.Add($Name)
        if (-not $SchemaOptions.ContainsKey($Name)) {
            $Problems.Add("Regel '$($Rule.id)': Option '$Name' fehlt in schemas/atlas.schema.json (rules.<id>)")
            continue
        }
        $Property = $SchemaOptions[$Name]
        if (-not (Test-OptionType ([string]$Option.type) $Property)) {
            $Problems.Add("Regel '$($Rule.id)': Option '$Name' ist im Katalog '$($Option.type)', im Schema nicht")
        }
        if ($GenericOptions -notcontains $Name) {
            foreach ($Key in 'description', 'x-description-en') {
                if (-not $Property.ContainsKey($Key) -or -not (Test-RuleNamed ([string]$Property[$Key]) ([string]$Rule.id))) {
                    $Problems.Add("Schema-Option '$Name': '$Key' nennt die Regel '$($Rule.id)' nicht")
                }
            }
        }
        if ($Option.PSObject.Properties.Name -contains 'default') {
            $Wrapper = @{ '$schema' = 'http://json-schema.org/draft-07/schema#'; type = 'object'; properties = @{ v = $Property } }
            $Value = @{ v = $Option.default } | ConvertTo-Json -Depth 20 -Compress
            if (-not (Test-Json -Json $Value -Schema ($Wrapper | ConvertTo-Json -Depth 50 -Compress) -ErrorAction SilentlyContinue)) {
                $Problems.Add("Regel '$($Rule.id)': Vorgabe der Option '$Name' besteht das Schema nicht")
            }
            # Teilen sich Regeln eine Option mit verschiedenen Vorgaben, nennt das Schema keine; sonst dieselbe.
            $Sharing = @($Base.rules | Where-Object { ($_.PSObject.Properties.Name -contains 'options') -and
                    @($_.options | Where-Object { $_.name -eq $Name }).Count -gt 0 })
            if ($Property.ContainsKey('default') -and $Sharing.Count -eq 1 -and
                (($Property['default'] | ConvertTo-Json -Depth 20 -Compress) -ne ($Option.default | ConvertTo-Json -Depth 20 -Compress))) {
                $Problems.Add("Regel '$($Rule.id)': Vorgabe der Option '$Name' weicht im Schema vom Katalog ab")
            }
        }
    }
}
foreach ($Name in $SchemaOptions.Keys) {
    if (($GenericOptions -notcontains $Name) -and -not $UsedOptions.Contains($Name)) {
        $Problems.Add("Schema-Option '$Name' gehört zu keiner Regel des Katalogs; im Katalog unter options eintragen")
    }
}

foreach ($Language in $Overlays.Keys) {
    $Overlay = $Overlays[$Language] | ConvertFrom-Json
    foreach ($Id in $CatalogIds) {
        if (-not ($Overlay.rules | Where-Object { $_.id -eq $Id })) {
            $Problems.Add("Regel '$Id' fehlt in der Übersetzung '$Language'")
        }
    }
}

# Eingebettete Units. Je Katalog konstante Arrays mit einer JSON-Zeile je Element, zur Laufzeit mit #10 verbunden.
# Ein einziger Ausdruck aus über 5000 mit + verketteten Literalen je Katalog lässt den Compiler
# der IDE (32 Bit) aus dem Speicher laufen (F2046 „Zu wenig Arbeitsspeicher“). Die Regeln stehen deshalb in Teil-Units je
# Gruppe der Einstellungsseite (#909), Rules.Internals.Catalog.Data.<Sprache>.<Gruppe>, die Gruppe compiler
# zusätzlich nach Stufe geteilt (CompilerSyntax, CompilerNames, CompilerTypes). So bleibt jede Unit unter der Grenze
# von metric-unit-length (2000), und der Name sagt, welche Regeln sie enthält. Rules.Internals.Catalog.Data fügt
# über Rules.Internals.Catalog.Data.<Sprache> die Teile in der Reihenfolge der Gruppen zusammen; innerhalb einer Gruppe gilt die Reihenfolge des Katalogs.
$PartLimit = 1900
$PartPrefix = 'Rules.Internals.Catalog.Data.'
$CompilerLevelParts = [ordered]@{ 'A' = 'CompilerSyntax'; 'B' = 'CompilerNames'; 'T' = 'CompilerTypes' }
# Kennungen der Regeln, die find-bugs im Teil Ownership abgibt (Wortteile der Kennung, getrennt durch -).
$OwnershipPattern = '(^|-)(free|freed|leak|leaked|owned|owner|destroy|destructor|dangling)(-|$)'
# Dazu die Regeln zu Besitz und Lebensdauer, deren Kennung es nicht verrät.
$OwnershipRules = @('anonymous-method-self-cycle', 'create-result-discarded', 'create-to-const-interface-param',
    'create-without-assignment', 'event-handler-not-unhooked', 'interface-cycle-without-weak', 'interface-object-mixed',
    'multiple-create-in-try')

function ConvertTo-DelphiLine([string] $Line) {
    $Chunks = for ($I = 0; $I -lt [Math]::Max(1, $Line.Length); $I += 200) {
        "'" + ($Line.Substring($I, [Math]::Min(200, $Line.Length - $I)) -replace "'", "''") + "'"
    }
    # Jedes Stück in eine eigene Zeile: Delphi bricht bei mehr als 1023 Zeichen je Zeile ab (F2069).
    '    ' + (@($Chunks) -join " +`r`n    ")
}

# Texte der Elemente von "rules" in $Text, unverändert aus der Datei, in der Reihenfolge des Katalogs.
function Get-RuleTexts([string] $Text, [string] $Source) {
    $Texts = New-Object System.Collections.Generic.List[string]
    $Depth = 0
    $InString = $false
    $Escaped = $false
    $Start = -1
    for ($I = 0; $I -lt $Text.Length; $I++) {
        $Char = $Text[$I]
        if ($InString) {
            if ($Escaped) { $Escaped = $false }
            elseif ($Char -eq '\') { $Escaped = $true }
            elseif ($Char -eq '"') { $InString = $false }
            continue
        }
        if ($Char -eq '"') { $InString = $true; continue }
        if ($Char -eq '{' -or $Char -eq '[') {
            $Depth++
            if ($Depth -eq 3 -and $Char -eq '{') { $Start = $I }
        }
        elseif ($Char -eq '}' -or $Char -eq ']') {
            if ($Depth -eq 3 -and $Char -eq '}') { $Texts.Add($Text.Substring($Start, $I - $Start + 1)) }
            $Depth--
        }
    }
    $Parsed = $Text | ConvertFrom-Json
    if ((@($Parsed.PSObject.Properties.Name) -join ',') -ne 'rules' -or $Texts.Count -ne @($Parsed.rules).Count) {
        $Problems.Add("Katalog\${Source}: erwartet ein Objekt nur mit ""rules"" und je Regel ein Objekt")
    }
    , $Texts
}

# Name des Teils einer Regel: die Gruppe in Pascal-Schreibweise (find-bugs -> FindBugs), compiler nach Stufe.
function Get-PartName($Rule) {
    if ($Rule.group -eq 'compiler') {
        return $CompilerLevelParts[[string]$Rule.level]
    }
    # find-bugs füllt eine Unit bis zur Grenze: Regeln zu Freigabe und Besitz von Objekten (Leck-Regeln) stehen im
    # Teil Ownership.
    if ($Rule.group -eq 'find-bugs' -and
        (([string]$Rule.id) -match $OwnershipPattern -or $OwnershipRules -contains [string]$Rule.id)) {
        return 'Ownership'
    }
    (@(([string]$Rule.group) -split '-') | ForEach-Object { $_.Substring(0, 1).ToUpperInvariant() + $_.Substring(1) }) -join ''
}

# Reihenfolge der Teile: Gruppen wie auf der Einstellungsseite, compiler als seine drei Stufen.
$PartOrder = foreach ($Group in $GroupNames.Keys) {
    if ($Group -eq 'compiler') { $CompilerLevelParts.Values }
    else {
        Get-PartName ([pscustomobject]@{ group = $Group; id = '' })
        if ($Group -eq 'find-bugs') { 'Ownership' }
    }
}
$PartOfRule = @{}
foreach ($Rule in $Base.rules) {
    $PartOfRule[[string]$Rule.id] = Get-PartName $Rule
}

# Kopf einer erzeugten Unit (#4023): /// <summary> mit $UnitSummary, $Remarks als <remarks>, dann unit.
function Unit-Head([string] $UnitName, [string] $UnitSummary, [string[]] $Remarks) {
    "/// <summary>$UnitSummary</summary>`r`n/// <remarks>`r`n" +
    (@($Remarks | ForEach-Object { "/// $_`r`n" }) -join '') + "/// </remarks>`r`nunit $UnitName;`r`n"
}

function New-PartUnit([string] $Name, [string] $Part, [string] $Const, [string] $Source, $Lines) {
    $Remarks = @("Erzeugt von Tools/Update-RuleCatalog.ps1 aus Katalog\$Source.", 'Nicht von Hand ändern.')
    $Ignore = ''
    # Nur Teile mit einer echten http://-Adresse (Beispiel "bad" der Regel) unterdrücken die Regel, sonst meldet
    # unused-suppression die wirkungslose Unterdrückung. Die Unterdrückung bleibt ein //-Kommentar.
    if (@($Lines | Where-Object { $_ -match 'http://(?!localhost|127\.|\[::1\])\w' }).Count -gt 0) {
        $Remarks += 'Die Beispiele "bad" zeigen absichtlich unsichere URLs (#1109).'
        $Ignore = "`r`n// lsp-ignore-file: security-insecure-http`r`n"
    }
    $Pascal = @($Lines | ForEach-Object { ConvertTo-DelphiLine $_ })
    (Unit-Head $Name "Regeln des Teils $Part aus $Source für den eingebetteten Regelkatalog." $Remarks) +
    $Ignore + "`r`ninterface`r`n`r`nconst`r`n" +
    "  /// <summary>JSON-Zeilen der Regeln des Teils $Part, Regeln durch Komma getrennt.</summary>`r`n" +
    "  ${Const}: array[0..$($Pascal.Count - 1)] of string = (`r`n" + ($Pascal -join ",`r`n") + ");`r`n`r`n" +
    "implementation`r`n`r`nend.`r`n"
}

# Kürzel der Kataloge: En für den Grundkatalog, sonst die Sprache mit großem Anfangsbuchstaben (De).
$Catalogs = [ordered]@{ 'En' = @{ Source = 'regelkatalog.json'; Text = $BaseText } }
foreach ($Language in $Overlays.Keys) {
    $Key = $Language.Substring(0, 1).ToUpperInvariant() + $Language.Substring(1)
    $Catalogs[$Key] = @{ Source = "regelkatalog.$Language.json"; Text = $Overlays[$Language] }
}
$PartUnits = [ordered]@{}
$PartConsts = @{}
$PartUnitOfConst = @{}
foreach ($Key in $Catalogs.Keys) {
    $Source = $Catalogs[$Key].Source
    $Grouped = @{}
    foreach ($RuleText in (Get-RuleTexts $Catalogs[$Key].Text $Source)) {
        $Id = [string](($RuleText | ConvertFrom-Json).id)
        if (-not $PartOfRule.ContainsKey($Id)) {
            $Problems.Add("Katalog\${Source}: Regel '$Id' fehlt im Grundkatalog")
            continue
        }
        $Part = $PartOfRule[$Id]
        if (-not $Grouped.ContainsKey($Part)) { $Grouped[$Part] = New-Object System.Collections.Generic.List[string] }
        $Grouped[$Part].Add($RuleText)
    }
    $Consts = @()
    foreach ($Part in $PartOrder) {
        if (-not $Grouped.ContainsKey($Part)) { continue }
        # Regeln eines Teils mit Komma getrennt; die Kommas zwischen den Teilen setzt Catalog.Data.
        $Lines = @(($Grouped[$Part] -join ",`n") -replace "`r", '' -split "`n")
        $Name = "$PartPrefix$Key.$Part"
        $Const = "cCatalogLines$Key$Part"
        $PartUnits[$Name] = New-PartUnit $Name $Part $Const $Source $Lines
        $PartUnitOfConst[$Const] = $Name
        $Size = @($PartUnits[$Name] -split "`n").Count
        if ($Size -gt $PartLimit) {
            $Problems.Add("$Name hat $Size Zeilen (höchstens $PartLimit): die Gruppe in Get-PartName weiter nach Inhalt teilen")
        }
        $Consts += $Const
    }
    $PartConsts[$Key] = $Consts
}

# Je Sprache eine Unit Rules.Internals.Catalog.Data.<Sprache>, die ihre Teile zum JSON zusammenfügt; so bindet
# keine Unit mehr als 30 Units ein (metric-uses-count).
function New-LanguageUnit([string] $Key, [string] $Source) {
    $Name = "$PartPrefix$Key"
    $Text = New-Object System.Text.StringBuilder
    [void]$Text.Append((Unit-Head $Name "Regelkatalog aus $Source als JSON, zusammengesetzt aus den Teil-Units." @(
        "Erzeugt von Tools/Update-RuleCatalog.ps1 aus Katalog\$Source.",
        "Nicht von Hand ändern. Die Regeln stehen in den Teil-Units $Name.*: eine je Gruppe, compiler nach Stufe",
        'geteilt; aus find-bugs stehen die Regeln zu Besitz und Freigabe im Teil Ownership.')))
    [void]$Text.Append("`r`ninterface`r`n`r`n")
    [void]$Text.Append("/// <summary>Der Katalog aus $Source als JSON, Regeln nach Gruppen geordnet.</summary>`r`n")
    [void]$Text.Append("function RuleCatalog${Key}Json: string;`r`n`r`nimplementation`r`n`r`nuses`r`n  System.SysUtils,`r`n  ")
    [void]$Text.Append((@($PartConsts[$Key]) | ForEach-Object { $PartUnitOfConst[$_] }) -join ",`r`n  ")
    [void]$Text.Append(";`r`n`r`n/// <summary>Zeilen mit #10 verbunden, auch nach der letzten.</summary>`r`nfunction Joined(const ALines: array of string): string;`r`nbegin`r`n  Result := string.Join(#10, ALines) + #10;`r`nend;`r`n`r`n")
    [void]$Text.Append("function RuleCatalog${Key}Json: string;`r`nbegin`r`n  Result := '{' + #10 + '  ""rules"": [' + #10 +`r`n    ")
    [void]$Text.Append((@($PartConsts[$Key]) | ForEach-Object { "Joined($_)" }) -join " + ',' + #10 +`r`n    ")
    [void]$Text.Append(" +`r`n    '  ]' + #10 + '}' + #10;`r`nend;`r`n`r`nend.`r`n")
    $Text.ToString()
}
$LanguageUnits = [ordered]@{}
foreach ($Key in $Catalogs.Keys) {
    $LanguageUnits["$PartPrefix$Key"] = New-LanguageUnit $Key $Catalogs[$Key].Source
}

$Unit = New-Object System.Text.StringBuilder
$UnitSummary = 'Eingebetteter Regelkatalog: Grundkatalog und Übersetzungen als JSON.'
[void]$Unit.Append((Unit-Head 'Rules.Internals.Catalog.Data' $UnitSummary @(
    'Erzeugt von Tools/Update-RuleCatalog.ps1 aus Katalog\regelkatalog*.json.',
    "Nicht von Hand ändern. Je Sprache eine Unit $PartPrefix* (etwa ${PartPrefix}De),",
    'die Regeln je Gruppe in deren Teil-Units.')))
[void]$Unit.Append("`r`ninterface`r`n`r`n")
[void]$Unit.Append("/// <summary>Englischer Grundkatalog als JSON.</summary>`r`nfunction RuleCatalogBaseJson: string;`r`n")
[void]$Unit.Append("/// <summary>Übersetzung als JSON, '' für unbekannte Sprachen.</summary>`r`nfunction RuleCatalogOverlayJson(const ALanguage: string): string;`r`n`r`n")
[void]$Unit.Append("implementation`r`n`r`nuses`r`n  System.SysUtils")
foreach ($Name in $LanguageUnits.Keys) {
    [void]$Unit.Append(",`r`n  $Name")
}
[void]$Unit.Append(";`r`n`r`n")
[void]$Unit.Append("function RuleCatalogBaseJson: string;`r`nbegin`r`n  Result := RuleCatalogEnJson;`r`nend;`r`n`r`n")
[void]$Unit.Append("function RuleCatalogOverlayJson(const ALanguage: string): string;`r`nbegin`r`n")
foreach ($Language in $Overlays.Keys) {
    $Key = $Language.Substring(0, 1).ToUpperInvariant() + $Language.Substring(1)
    [void]$Unit.Append("  if SameText(ALanguage, '$Language') then`r`n  begin`r`n    Exit(RuleCatalog${Key}Json);`r`n  end;`r`n")
}
[void]$Unit.Append("  Result := '';`r`nend;`r`n`r`nend.`r`n")
foreach ($Name in $LanguageUnits.Keys) {
    $PartUnits[$Name] = $LanguageUnits[$Name]
}
$UnitText = $Unit.ToString()

# Benutzerdokumentation: docs/Regeln.md (deutsch, Übersetzung aus regelkatalog.de.json) und docs/en/Rules.md
# (englisch, Grundkatalog), beide mit den Beispielen des Grundkatalogs (#1458).
$DocTexts = @{
    'de' = @{
        Title = 'Prüfregeln'; Generated = 'Erzeugt von ``Tools/Update-RuleCatalog.ps1`` aus dem Regelkatalog. Nicht von Hand ändern.'
        Other = '*English version: [en/Rules.md](en/Rules.md)*'
        Groups = 'Gruppen'; Group = 'Gruppe'; RulesHead = 'Regeln'; RuleCol = 'Regel'; NameCol = 'Name'; CategoryCol = 'Kategorie'; SeverityCol = 'Schweregrad'
        Anchor = 'gruppe'; InGroup = 'Gruppe'; Compiler = 'Entspricht der Compilermeldung {0}.'; Level = 'Stufe {0}.'
        SafeFix = 'Sammelkorrektur: Die sichere Korrektur lässt sich projektweit anwenden (`--fix {0}`, MCP `fix_findings`, Befehl ' + [char]0x201E + 'Alle sicheren Treffer korrigieren ' + [char]0x2026 + [char]0x201C + ').'
        Experimental = 'Experimentell: Die Regel läuft nur im Profil `strict` oder wenn sie unter `rules` einen Schweregrad bekommt.'
        Overridden = 'Schweigt, solange {0} an ist.'; Or = ' oder '
        OptionHead = '| Option | Typ | Vorgabe | Bedeutung |'; Bad = 'Mit Treffer:'; Good = 'Richtig:'
        Categories = @{ 'bug' = 'Bug'; 'vulnerability' = 'Schwachstelle'; 'code-smell' = 'Code Smell'; 'security-hotspot' = 'Sicherheits-Hotspot' }
        Severities = @{ 'error' = 'Fehler'; 'warning' = 'Warnung'; 'information' = 'Information'; 'hint' = 'Hinweis' }
        GroupNames = $GroupNames; Levels = $LevelNames
    }
    'en' = @{
        Title = 'Check rules'; Generated = 'Generated by ``Tools/Update-RuleCatalog.ps1`` from the rule catalog. Do not edit by hand.'
        Other = '*Deutsche Fassung: [Regeln.md](../Regeln.md)*'
        Groups = 'Groups'; Group = 'Group'; RulesHead = 'Rules'; RuleCol = 'Rule'; NameCol = 'Name'; CategoryCol = 'Category'; SeverityCol = 'Severity'
        Anchor = 'group'; InGroup = 'Group'; Compiler = 'Matches the compiler message {0}.'; Level = 'Level {0}.'
        SafeFix = 'Bulk fix: the safe fix can be applied project-wide (`--fix {0}`, MCP `fix_findings`, command "Fix all safe findings ' + [char]0x2026 + '").'
        Experimental = 'Experimental: the rule runs only in the `strict` profile or when it gets a severity under `rules`.'
        Overridden = 'Silent while {0} is on.'; Or = ' or '
        OptionHead = '| Option | Type | Default | Meaning |'; Bad = 'Flagged:'; Good = 'Correct:'
        Categories = @{ 'bug' = 'Bug'; 'vulnerability' = 'Vulnerability'; 'code-smell' = 'Code smell'; 'security-hotspot' = 'Security hotspot' }
        Severities = @{ 'error' = 'Error'; 'warning' = 'Warning'; 'information' = 'Information'; 'hint' = 'Hint' }
        GroupNames = [ordered]@{
            'find-bugs' = 'Find bugs'; 'exceptions' = 'Exceptions'; 'threads' = 'Threads'; 'database' = 'Database'
            'compiler' = 'Compiler ahead'; 'robustness' = 'Robustness and patterns'; 'migration' = 'Migration'
            'performance' = 'Performance'
            'security' = 'Security'; 'components' = 'Components'; 'forms' = 'Forms and data'
            'architecture' = 'Architecture'; 'style' = 'Style and metrics'; 'packages' = 'Packages and tests'
            'internal' = 'Atlas internal'
        }
        Levels = @{
            'A' = 'A (the parser is enough)'
            'B' = 'B (name resolution across units)'
            'T' = 'T (needs expression types; can be turned off with "group:compiler": {"typeLevel": "off"})'
        }
    }
}

function New-RulesDoc([string] $Language) {
    $T = $DocTexts[$Language]
    $Translation = if ($Language -ne 'en' -and $Overlays.Contains($Language)) { $Overlays[$Language] | ConvertFrom-Json } else { $null }
    $Doc = New-Object System.Text.StringBuilder
    [void]$Doc.Append("# $($T.Title)`r`n`r`n$($T.Other)`r`n`r`n")
    [void]$Doc.Append("$($T.Generated -replace '``', '`')`r`n`r`n")
    $Rows = foreach ($Rule in $Base.rules) {
        $Translated = if ($Translation) { $Translation.rules | Where-Object { $_.id -eq $Rule.id } | Select-Object -First 1 } else { $null }
        $Name = if ($Translated -and $Translated.PSObject.Properties.Name -contains 'name') { $Translated.name } else { $Rule.name }
        $Description = if ($Translated -and $Translated.PSObject.Properties.Name -contains 'description') { $Translated.description } else { $Rule.description }
        $Options = @()
        if ($Rule.PSObject.Properties.Name -contains 'options') {
            $Options = foreach ($Option in @($Rule.options)) {
                $Text = $Option.description
                if ($Translated -and $Translated.PSObject.Properties.Name -contains 'options') {
                    $Match = @($Translated.options) | Where-Object { $_.name -eq $Option.name } | Select-Object -First 1
                    if ($Match) { $Text = $Match.description }
                }
                $Default = if ($Option.PSObject.Properties.Name -contains 'default') { ConvertTo-Json -InputObject $Option.default -Compress -Depth 8 } else { '' }
                [pscustomobject]@{ Name = $Option.name; Kind = $Option.type; Default = $Default; Description = $Text }
            }
        }
        [pscustomobject]@{ Rule = $Rule; Name = $Name; Description = $Description; Options = @($Options) }
    }
    # Gruppen (#909) in der Reihenfolge der Einstellungsseite, darin die Reihenfolge des Katalogs.
    [void]$Doc.Append("## $($T.Groups)`r`n`r`n| $($T.Group) | $($T.RulesHead) |`r`n|---|---|`r`n")
    foreach ($Group in $T.GroupNames.Keys) {
        $InGroup = @($Rows | Where-Object { $_.Rule.group -eq $Group })
        if ($InGroup.Count -eq 0) { continue }
        [void]$Doc.Append("| [$($T.GroupNames[$Group])](#$($T.Anchor)-$Group) | $($InGroup.Count) |`r`n")
    }
    foreach ($Group in $T.GroupNames.Keys) {
        $InGroup = @($Rows | Where-Object { $_.Rule.group -eq $Group })
        if ($InGroup.Count -eq 0) { continue }
        [void]$Doc.Append("`r`n<a id=""$($T.Anchor)-$Group""></a>`r`n### $($T.GroupNames[$Group])`r`n`r`n")
        [void]$Doc.Append("| $($T.RuleCol) | $($T.NameCol) | $($T.CategoryCol) | $($T.SeverityCol) |`r`n|---|---|---|---|`r`n")
        foreach ($Row in $InGroup) {
            [void]$Doc.Append("| [``$($Row.Rule.id)``](#$($Row.Rule.id)) | $($Row.Name) | $($T.Categories[$Row.Rule.category]) | $($T.Severities[$Row.Rule.severity]) |`r`n")
        }
    }
    [void]$Doc.Append("`r`n## $($T.RulesHead)`r`n")
    foreach ($Row in $Rows) {
        [void]$Doc.Append("`r`n<a id=""$($Row.Rule.id)""></a>`r`n### $($Row.Rule.id)`r`n`r`n")
        [void]$Doc.Append("**$($Row.Name)** · $($T.Categories[$Row.Rule.category]) · $($T.Severities[$Row.Rule.severity]) · $($T.InGroup) $($T.GroupNames[[string]$Row.Rule.group])`r`n`r`n")
        [void]$Doc.Append("$($Row.Description)`r`n`r`n")
        if ($Row.Rule.PSObject.Properties.Name -contains 'compilerCodes') {
            [void]$Doc.Append(($T.Compiler -f ((@($Row.Rule.compilerCodes) | ForEach-Object { '`' + $_ + '`' }) -join ', ')) + "`r`n`r`n")
        }
        if ($Row.Rule.PSObject.Properties.Name -contains 'level') {
            [void]$Doc.Append(($T.Level -f $T.Levels[[string]$Row.Rule.level]) + "`r`n`r`n")
        }
        if (($Row.Rule.PSObject.Properties.Name -contains 'safeFix') -and $Row.Rule.safeFix) {
            [void]$Doc.Append(($T.SafeFix -f $Row.Rule.id) + "`r`n`r`n")
        }
        if (($Row.Rule.PSObject.Properties.Name -contains 'profiles') -and (@($Row.Rule.profiles) -notcontains 'standard')) {
            [void]$Doc.Append($T.Experimental + "`r`n`r`n")
        }
        if ($Row.Rule.PSObject.Properties.Name -contains 'overriddenBy') {
            [void]$Doc.Append(($T.Overridden -f ((@($Row.Rule.overriddenBy) | ForEach-Object { '[`' + $_ + '`](#' + $_ + ')' }) -join $T.Or)) + "`r`n`r`n")
        }
        if ($Row.Options.Count -gt 0) {
            [void]$Doc.Append("$($T.OptionHead)`r`n|---|---|---|---|`r`n")
            foreach ($Option in $Row.Options) {
                [void]$Doc.Append("| ``$($Option.Name)`` | $($Option.Kind) | ``$($Option.Default)`` | $($Option.Description) |`r`n")
            }
            [void]$Doc.Append("`r`n")
        }
        [void]$Doc.Append("$($T.Bad)`r`n`r`n``````pascal`r`n$($Row.Rule.bad -replace "`n", "`r`n")`r`n```````r`n`r`n")
        [void]$Doc.Append("$($T.Good)`r`n`r`n``````pascal`r`n$($Row.Rule.good -replace "`n", "`r`n")`r`n```````r`n")
    }
    $Doc.ToString()
}
$DocText = New-RulesDoc 'de'
$DocTextEn = New-RulesDoc 'en'

function Sync-File([string] $Path, [string] $Content) {
    $Current = if (Test-Path $Path) { Read-Text $Path } else { $null }
    # Zeilenenden hängen vom Checkout ab (.gitattributes, autocrlf) und zählen nicht.
    if ($null -ne $Current -and ($Current -replace "`r", '') -ceq ($Content -replace "`r", '')) { return }
    if ($Check) {
        $Problems.Add("$Path ist veraltet; pwsh Tools/Update-RuleCatalog.ps1 ausführen")
    }
    else {
        [System.IO.File]::WriteAllText($Path, $Content, $Utf8Bom)
        Write-Host "Geschrieben: $Path"
    }
}

Sync-File $UnitPath $UnitText
foreach ($Name in $PartUnits.Keys) {
    Sync-File (Join-Path $SourceDir "Rules/Internals/$Name.pas") $PartUnits[$Name]
}
# Teil-Units, die der Katalog nicht mehr braucht, und Teile, die im Package fehlen.
foreach ($File in Get-ChildItem (Join-Path $SourceDir 'Rules/Internals') -Filter "$PartPrefix*.pas") {
    if (($File.BaseName -match '^Rules\.Internals\.Catalog\.Data\.[\w.]+$') -and -not $PartUnits.Contains($File.BaseName)) {
        if ($Check) {
            $Problems.Add("$($File.Name) gehört nicht mehr zum Katalog; pwsh Tools/Update-RuleCatalog.ps1 ausführen")
        }
        else {
            Remove-Item $File.FullName
        }
    }
}
$ProgramDir = Join-Path $Root 'Application'
$Dpk = Read-Text (Join-Path $ProgramDir 'AtlasServer.dpr')
$Dproj = Read-Text (Join-Path $ProgramDir 'AtlasServer.dproj')
foreach ($Name in $PartUnits.Keys) {
    if (-not $Dpk.Contains("$Name in 'Source\Features\Rules\Internals\$Name.pas'")) {
        $Problems.Add("$Name fehlt in AtlasServer.dpr")
    }
    if (-not $Dproj.Contains("Source\Features\Rules\Internals\$Name.pas")) {
        $Problems.Add("$Name fehlt in AtlasServer.dproj (DCCReference)")
    }
}
Sync-File $DocPath $DocText
Sync-File $DocPathEn $DocTextEn

# Regelzahlen in README.md und README_DE.md kommen aus dem Katalog. Von Hand gepflegt liefen sie bei parallelen
# Branches auseinander, und ein Zusammenführen hinterließ Zahlenreihen wie „170 74 73 … 279“; das Muster
# \d+( \d+)* repariert auch die.
$Counts = @{ 'bug' = 0; 'code-smell' = 0; 'vulnerability' = 0; 'security-hotspot' = 0 }
foreach ($Rule in $Base.rules) {
    if (-not $Counts.ContainsKey($Rule.category)) {
        $Problems.Add("Regel $($Rule.id): unbekannte Kategorie $($Rule.category)")
        continue
    }
    $Counts[$Rule.category]++
}
$Total = @($Base.rules).Count
$Number = '\d+(?: \d+)*'
$Security = $Counts['vulnerability'] + $Counts['security-hotspot']
$FourEn = @{ Find = "\*\*$Number check rules\*\* in four categories: $Number bugs, $Number code smells, $Number vulnerabilities, $Number security hotspots";
    Text = "**$Total check rules** in four categories: $($Counts['bug']) bugs, $($Counts['code-smell']) code smells, $($Counts['vulnerability']) vulnerabilities, $($Counts['security-hotspot']) security hotspots" }
$FourDe = @{ Find = "\*\*$Number Prüfregeln\*\* in vier Kategorien: $Number Fehler, $Number Code-Smells, $Number Schwachstellen, $Number Sicherheits-Hotspots";
    Text = "**$Total Prüfregeln** in vier Kategorien: $($Counts['bug']) Fehler, $($Counts['code-smell']) Code-Smells, $($Counts['vulnerability']) Schwachstellen, $($Counts['security-hotspot']) Sicherheits-Hotspots" }
# Kurzüberblick im README, ausführlich auf den Funktionsseiten (docs/features, #1458).
$ReadmeCounts = @(
    @{ File = 'README.md'; Patterns = @(
        @{ Find = "with $Number check rules,"; Text = "with $Total check rules," },
        @{ Find = "\*\*$Number check rules\*\* while you type: $Number bugs, $Number code smells, $Number security rules";
           Text = "**$Total check rules** while you type: $($Counts['bug']) bugs, $($Counts['code-smell']) code smells, $Security security rules" }) },
    @{ File = 'docs/features/en/Code-analysis.md'; Patterns = @($FourEn) },
    @{ File = 'README_DE.md'; Patterns = @(
        @{ Find = "mit $Number Prüfregeln,"; Text = "mit $Total Prüfregeln," },
        @{ Find = "\*\*$Number Prüfregeln\*\* schon beim Tippen: $Number Fehler, $Number Code-Smells, $Number Sicherheitsregeln";
           Text = "**$Total Prüfregeln** schon beim Tippen: $($Counts['bug']) Fehler, $($Counts['code-smell']) Code-Smells, $Security Sicherheitsregeln" }) },
    @{ File = 'docs/features/de/Code-Analyse.md'; Patterns = @($FourDe) }
)
$Utf8 = New-Object System.Text.UTF8Encoding($false)
foreach ($Readme in $ReadmeCounts) {
    $Path = Join-Path $Root $Readme.File
    $Text = Read-Text $Path
    $New = $Text
    foreach ($Pattern in $Readme.Patterns) {
        $Found = [regex]::Matches($New, $Pattern.Find).Count
        if ($Found -ne 1) {
            $Problems.Add("$($Readme.File): Stelle für die Regelzahl ($($Pattern.Text)) $Found-mal statt einmal gefunden")
            continue
        }
        $New = [regex]::Replace($New, $Pattern.Find, { param($Match) $Pattern.Text })
    }
    if ($New -ceq $Text) { continue }
    if ($Check) {
        $Problems.Add("$($Readme.File): Regelzahlen veraltet; pwsh Tools/Update-RuleCatalog.ps1 ausführen")
    }
    else {
        [System.IO.File]::WriteAllText($Path, $New, $Utf8)
        Write-Host "Geschrieben: $Path"
    }
}

if ($Problems.Count -gt 0) {
    $Problems | ForEach-Object { Write-Host "FEHLER: $_" }
    exit 1
}
Write-Host 'Regelkatalog in Ordnung.'
exit 0
