/// <summary>Werte der Einstellungen der Build-Pipeline: Prüfung vor dem Compile, Release-Wächter, Stückliste und
/// Build-Vergleich.</summary>
/// <remarks>
/// Werte der Einstellungen der Build-Pipeline (#529, #533, #1455), ohne VCL und
/// Open Tools API: build.gate, build.gateTimeoutMs, build.releaseConfigs,
/// build.releaseChecks, build.releaseDebugUnits, build.releaseVersionSource,
/// build.sbom, build.sbomFormat und build.summary.sizePercent/durationPercent.
/// In Atlas.Plugin, weil Atlas.Plugin.Settings sie auch ohne das Modul
/// atlas.buildpipeline liest; Prüfung vor dem Kompilieren und Release-Wächter
/// (Modul) werten sie aus.
/// Textform von build.releaseChecks: durch Komma getrennt „name“ (an), „-name“
/// (aus), mit Sollwert „name=off“ bzw. „name=on“ (auch „-name=on“). Fehlende
/// Namen gelten mit ihrer Vorgabe (alle an, Sollwerte aus, nur optimization an
/// und runtimePackages „wie Debug“, #2301); unbekannte entfallen. Normalized
/// schreibt alle in fester Reihenfolge. runtimePackages kennt außer off und on
/// den Sollwert asDebug: Release soll sich nicht von der Konfiguration Debug
/// unterscheiden.
/// build.releaseDebugUnits (#2301): Masken (* ersetzt beliebig viele Zeichen) der
/// Units, die nur zum Entwickeln gehören und in der uses der .dpr in
/// {$IFDEF DEBUG} stehen sollen, durch Komma getrennt (auch ["a", "b"]).
/// </remarks>
unit Atlas.Plugin.Build.PipelineSettings;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract.Gate;

type
{$SCOPEDENUMS ON}
  /// <summary>Einzeln abschaltbare Prüfung (build.releaseChecks).</summary>
  TAtlasReleaseCheck = (DebugDefine, DebugInfo, StackFrames, Assertions, RangeChecks, OverflowChecks, Optimization,
    DebugDcus, RuntimePackages, MemoryLeaks, DebugUnits, VersionInfo, VersionMatches, OutputFolder, DpiAware, MapFile,
    Sbom, BuildEvents);
{$SCOPEDENUMS OFF}

  /// <summary>build.gate (#529), aus dem Vertrag.</summary>
  TAtlasBuildGate = Atlas.Plugin.Build.Contract.Gate.TAtlasBuildGate;

  TAtlasReleaseCheckSetting = record
    Enabled: Boolean;
    /// <summary>Sollwert der Compileroption (nur für Prüfungen mit Sollwert): True = an.</summary>
    Expected: Boolean;
    /// <summary>Soll „wie in der Konfiguration Debug“ (nur runtimePackages, Vorgabe); Expected gilt dann nicht.
    /// </summary>
    FollowsDebug: Boolean;
  end;

  TAtlasReleaseChecks = record
    Items: array[TAtlasReleaseCheck] of TAtlasReleaseCheckSetting;
    /// <summary>Alle an, Sollwerte aus (Optimierung an, Laufzeit-Packages wie Debug).</summary>
    class function Defaults: TAtlasReleaseChecks; static;
    /// <summary>Liest die Textform (siehe Kopf); fehlende Namen mit Vorgabe, unbekannte entfallen.</summary>
    class function Parse(const AText: string): TAtlasReleaseChecks; static;
    /// <summary>Textform in fester Reihenfolge mit allen Prüfungen.</summary>
    function ToText: string;
    /// <summary>Parse und ToText in einem: einheitliche Schreibweise für die Ablage.</summary>
    class function Normalized(const AText: string): string; static;
  end;

  TAtlasBuildPipelineSettings = class
  public const
    cReleaseConfiguration = 'Release';
    cCheckNames: array[TAtlasReleaseCheck] of string = ('debugDefine', 'debugInfo', 'stackFrames', 'assertions',
      'rangeChecks', 'overflowChecks', 'optimization', 'debugDcus', 'runtimePackages', 'memoryLeaks', 'debugUnits',
      'versionInfo', 'versionMatches', 'outputFolder', 'dpiAware', 'mapFile', 'sbom', 'buildEvents');
    /// <summary>Prüfungen mit Sollwert (Compileroptionen).</summary>
    cHasTarget: array[TAtlasReleaseCheck] of Boolean = (False, True, True, True, True, True, True, True, True, False,
      False, False, False, False, False, True, False, False);
    /// <summary>Vorgabe des Sollwerts; True = an.</summary>
    cDefaultExpected: array[TAtlasReleaseCheck] of Boolean = (False, False, False, False, False, False, True, False,
      False, False, False, False, False, False, False, True, False, False);
    /// <summary>Prüfungen, deren Sollwert auch „wie Debug“ sein kann (und es von Haus aus ist).</summary>
    cCanFollowDebug: array[TAtlasReleaseCheck] of Boolean = (False, False, False, False, False, False, False, False,
      True, False, False, False, False, False, False, False, False, False);
    /// <summary>Schreibweise des Sollwerts „wie Debug“ in build.releaseChecks.</summary>
    cFollowsDebugName = 'asDebug';
    /// <summary>Sollwert von mapFile (#2642): „detailliert“ (an) oder „Publics“ (aus) genügen.</summary>
    cMapDetailed = 'detailed';
    cMapPublics = 'publics';
    /// <summary>build.releaseVersionSource (#2642): Der jüngste Tag am HEAD statt einer Konstanten.</summary>
    cVersionSourceTag = 'tag';
    /// <summary>build.sbom (#3617): aus oder nach jedem erfolgreichen Release-Build; build.sbomFormat: CycloneDX 1.6
    /// oder SPDX 3.0.1.</summary>
    cSbomOff = 'off';
    cSbomAfterRelease = 'afterRelease';
    cSbomCycloneDx = 'cyclonedx';
    cSbomSpdx = 'spdx';
    /// <summary>build.releaseDebugUnits: Vorgabe.</summary>
    cDefaultDebugUnits = 'TestInsight.*';
    cGateNames: array[TAtlasBuildGate] of string = ('off', 'warn', 'block');
    /// <summary>build.gateTimeoutMs: Vorgabe und Grenzen.</summary>
    cGateDefaultTimeoutMs = 300;
    cGateMinTimeoutMs = 50;
    cGateMaxTimeoutMs = 10000;
    /// <summary>build.summary.sizePercent und build.summary.durationPercent (#2637): Vorgaben und Grenzen in Prozent.
    /// </summary>
    cCompareDefaultSizePercent = 10;
    cCompareDefaultDurationPercent = 50;
    cCompareMinPercent = 1;
    cCompareMaxPercent = 1000;
  public
    /// <summary>"off", "warn" oder "block" (Groß-/Kleinschreibung egal); sonst off.</summary>
    class function GateOf(const AText: string): TAtlasBuildGate; static;
    /// <summary>Konfigurationen durch Komma oder Semikolon getrennt, ohne Leere und Doppelte; Schreibweise der
    /// ersten Nennung.</summary>
    class function ConfigurationList(const AText: string): TArray<string>; static;
    /// <summary>Einheitliche Schreibweise von build.releaseConfigs: Liste durch ", " getrennt.</summary>
    class function NormalizedConfigurations(const AText: string): string; static;
    /// <summary>Masken aus build.releaseDebugUnits (#2301), wie ConfigurationList.</summary>
    class function DebugUnitList(const AText: string): TArray<string>; static;
    /// <summary>Einheitliche Schreibweise von build.releaseDebugUnits: Liste durch ", " getrennt.</summary>
    class function NormalizedDebugUnits(const AText: string): string; static;
    /// <summary>build.releaseVersionSource (#2642): "tag" oder der Pfad einer Konstanten (Unit.Typ.Name, Unit.Name);
    /// sonst '' (keine Prüfung).</summary>
    class function NormalizedVersionSource(const AText: string): string; static;
    /// <summary>build.sbom (#3617): "off" oder "afterRelease" (Groß-/Kleinschreibung egal); sonst off.</summary>
    class function NormalizedSbom(const AText: string): string; static;
    /// <summary>build.sbomFormat (#3617): "cyclonedx" oder "spdx"; sonst cyclonedx.</summary>
    class function NormalizedSbomFormat(const AText: string): string; static;
    /// <summary>Ist build.sbom = afterRelease?</summary>
    class function SbomIsOn(const AText: string): Boolean; static;
    /// <summary>Ist die Quelle der Tag (und keine Konstante)?</summary>
    class function VersionSourceIsTag(const AText: string): Boolean; static;
  end;

implementation

{ TAtlasReleaseChecks }

class function TAtlasReleaseChecks.Defaults: TAtlasReleaseChecks;
var
  mCheck: TAtlasReleaseCheck;
begin
  for mCheck := Low(TAtlasReleaseCheck) to High(TAtlasReleaseCheck) do
  begin
    Result.Items[mCheck].Enabled := True;
    Result.Items[mCheck].Expected := TAtlasBuildPipelineSettings.cDefaultExpected[mCheck];
    Result.Items[mCheck].FollowsDebug := TAtlasBuildPipelineSettings.cCanFollowDebug[mCheck];
  end;
end;

function CheckOf(const AName: string; out ACheck: TAtlasReleaseCheck): Boolean;
var
  mCheck: TAtlasReleaseCheck;
begin
  for mCheck := Low(TAtlasReleaseCheck) to High(TAtlasReleaseCheck) do
  begin
    if SameText(AName, TAtlasBuildPipelineSettings.cCheckNames[mCheck]) then
    begin
      ACheck := mCheck;
      Exit(True);
    end;
  end;
  ACheck := TAtlasReleaseCheck.DebugDefine;
  Result := False;
end;

/// <summary>Sollwert aus dem Wort hinter dem „=“: an/true/1, bei mapFile auch „detailed“.</summary>
function TargetExpected(ACheck: TAtlasReleaseCheck; const ATarget: string): Boolean;
begin
  Result := SameText(ATarget, 'on') or SameText(ATarget, 'true') or (ATarget = '1') or
    ((ACheck = TAtlasReleaseCheck.MapFile) and SameText(ATarget, TAtlasBuildPipelineSettings.cMapDetailed));
end;

/// <summary>Wort hinter dem „=“ für den Sollwert: on/off, bei mapFile detailed/publics.</summary>
function TargetWord(ACheck: TAtlasReleaseCheck; AExpected: Boolean): string;
const
  cWords: array[Boolean] of string = ('off', 'on');
  cMapWords: array[Boolean] of string = (TAtlasBuildPipelineSettings.cMapPublics,
    TAtlasBuildPipelineSettings.cMapDetailed);
begin
  if ACheck = TAtlasReleaseCheck.MapFile then
  begin
    Result := cMapWords[AExpected];
  end
  else
  begin
    Result := cWords[AExpected];
  end;
end;

class function TAtlasReleaseChecks.Parse(const AText: string): TAtlasReleaseChecks;
var
  mPart, mName, mTarget: string;
  mEnabled: Boolean;
  mEquals: Integer;
  mCheck: TAtlasReleaseCheck;
begin
  Result := Defaults;
  for mPart in AText.Split([',', ';']) do
  begin
    mName := Trim(mPart);
    mEnabled := True;
    if mName.StartsWith('-') or mName.StartsWith('!') then
    begin
      mEnabled := False;
      mName := Trim(Copy(mName, 2, MaxInt));
    end;
    mTarget := '';
    mEquals := Pos('=', mName);
    if mEquals > 0 then
    begin
      mTarget := Trim(Copy(mName, mEquals + 1, MaxInt));
      mName := Trim(Copy(mName, 1, mEquals - 1));
    end;
    if not CheckOf(mName, mCheck) then
    begin
      Continue;
    end;
    Result.Items[mCheck].Enabled := mEnabled;
    if TAtlasBuildPipelineSettings.cHasTarget[mCheck] and (mTarget <> '') then
    begin
      Result.Items[mCheck].FollowsDebug := TAtlasBuildPipelineSettings.cCanFollowDebug[mCheck] and
        SameText(mTarget, TAtlasBuildPipelineSettings.cFollowsDebugName);
      Result.Items[mCheck].Expected := TargetExpected(mCheck, mTarget);
    end;
  end;
end;

function TAtlasReleaseChecks.ToText: string;
var
  mCheck: TAtlasReleaseCheck;
  mItem: string;
begin
  Result := '';
  for mCheck := Low(TAtlasReleaseCheck) to High(TAtlasReleaseCheck) do
  begin
    mItem := TAtlasBuildPipelineSettings.cCheckNames[mCheck];
    if not Items[mCheck].Enabled then
    begin
      mItem := '-' + mItem;
    end;
    if Items[mCheck].FollowsDebug and TAtlasBuildPipelineSettings.cCanFollowDebug[mCheck] then
    begin
      mItem := mItem + '=' + TAtlasBuildPipelineSettings.cFollowsDebugName;
    end
    else if TAtlasBuildPipelineSettings.cHasTarget[mCheck] then
    begin
      mItem := mItem + '=' + TargetWord(mCheck, Items[mCheck].Expected);
    end;
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + mItem;
  end;
end;

class function TAtlasReleaseChecks.Normalized(const AText: string): string;
begin
  Result := Parse(AText).ToText;
end;

{ TAtlasBuildPipelineSettings }

class function TAtlasBuildPipelineSettings.GateOf(const AText: string): TAtlasBuildGate;
var
  mGate: TAtlasBuildGate;
begin
  for mGate := Low(TAtlasBuildGate) to High(TAtlasBuildGate) do
  begin
    if SameText(Trim(AText), cGateNames[mGate]) then
    begin
      Exit(mGate);
    end;
  end;
  Result := TAtlasBuildGate.Off;
end;

class function TAtlasBuildPipelineSettings.ConfigurationList(const AText: string): TArray<string>;
var
  mPart, mName, mKnown: string;
  mSeen: Boolean;
begin
  Result := nil;
  for mPart in AText.Split([',', ';']) do
  begin
    mName := Trim(mPart);
    // JSON-artige Eingabe ["Release", "Ship"] verträgt die Liste auch.
    mName := Trim(StringReplace(StringReplace(StringReplace(mName, '"', '', [rfReplaceAll]), '[', '',
      [rfReplaceAll]), ']', '', [rfReplaceAll]));
    if mName = '' then
    begin
      Continue;
    end;
    mSeen := False;
    for mKnown in Result do
    begin
      if SameText(mKnown, mName) then
      begin
        mSeen := True;
      end;
    end;
    if not mSeen then
    begin
      Result := Result + [mName];
    end;
  end;
end;

class function TAtlasBuildPipelineSettings.NormalizedConfigurations(const AText: string): string;
begin
  Result := string.Join(', ', ConfigurationList(AText));
end;

class function TAtlasBuildPipelineSettings.DebugUnitList(const AText: string): TArray<string>;
begin
  Result := ConfigurationList(AText);
end;

/// <summary>Ist AName ein Bezeichner (Buchstabe oder _ vorn, dann Buchstaben, Ziffern, _)?</summary>
function IsIdentifier(const AName: string): Boolean;
var
  mIndex: Integer;
begin
  Result := AName <> '';
  for mIndex := 1 to Length(AName) do
  begin
    Result := Result and (CharInSet(AName[mIndex], ['A'..'Z', 'a'..'z', '_']) or
      ((mIndex > 1) and CharInSet(AName[mIndex], ['0'..'9'])));
  end;
end;

class function TAtlasBuildPipelineSettings.NormalizedVersionSource(const AText: string): string;
var
  mPart: string;
  mParts: TArray<string>;
begin
  Result := Trim(AText);
  if SameText(Result, cVersionSourceTag) then
  begin
    Exit(cVersionSourceTag);
  end;
  mParts := Result.Split(['.']);
  // Mindestens Unit und Name; jeder Teil ein Bezeichner.
  if Length(mParts) < 2 then
  begin
    Exit('');
  end;
  for mPart in mParts do
  begin
    if not IsIdentifier(mPart) then
    begin
      Exit('');
    end;
  end;
end;

class function TAtlasBuildPipelineSettings.NormalizedSbom(const AText: string): string;
begin
  Result := cSbomOff;
  if SameText(Trim(AText), cSbomAfterRelease) then
  begin
    Result := cSbomAfterRelease;
  end;
end;

class function TAtlasBuildPipelineSettings.NormalizedSbomFormat(const AText: string): string;
begin
  Result := cSbomCycloneDx;
  if SameText(Trim(AText), cSbomSpdx) then
  begin
    Result := cSbomSpdx;
  end;
end;

class function TAtlasBuildPipelineSettings.SbomIsOn(const AText: string): Boolean;
begin
  Result := NormalizedSbom(AText) = cSbomAfterRelease;
end;

class function TAtlasBuildPipelineSettings.VersionSourceIsTag(const AText: string): Boolean;
begin
  Result := SameText(Trim(AText), cVersionSourceTag);
end;

class function TAtlasBuildPipelineSettings.NormalizedDebugUnits(const AText: string): string;
begin
  Result := string.Join(', ', DebugUnitList(AText));
end;

end.
