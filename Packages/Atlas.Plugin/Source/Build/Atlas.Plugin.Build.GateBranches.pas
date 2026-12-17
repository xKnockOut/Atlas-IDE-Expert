/// <summary>Stufe der Prüfung vor dem Compile je Branch (build.gateByBranch).</summary>
/// <remarks>
/// Stufe der Prüfung vor dem Compile je Branch (#2634), ohne VCL und Open Tools API: Die Einstellung
/// build.gateByBranch ordnet Branch-Mustern eine Stufe (off, warn, block) zu; Prüfung (#529) und Release-Wächter
/// (#533) nutzen dieselbe ermittelte Stufe. Reine Funktionen, der Compile fragt nie selbst git oder svn.
/// - Textform: „Muster=Stufe“ durch Semikolon, Komma oder Zeilenwechsel getrennt, etwa
///   „main=block; release/*=block; claude/*=off“. Muster mit * wie bei issues.branchPattern (Groß-/Kleinschreibung
///   egal); ohne * muss der ganze Name passen. Zeilen mit unbekannter Stufe oder leerem Muster entfallen.
/// - Die erste passende Zeile gilt, nicht die genaueste. Ohne Treffer, ohne Branch (abgehängter HEAD, keine
///   Versionsverwaltung) gilt build.gate.
/// - Branch-Name: Git unverändert; SVN der Ordner unter branches/ bzw. tags/, sonst der Pfad („trunk“), damit
///   dieselbe Zuordnung für beide gilt.
/// - Team: In atlas.json des Projekts unter build.gateByBranch als Objekt Muster → Stufe in der Reihenfolge der
///   Datei; hat das Projekt eine gültige Zuordnung, überdeckt sie die persönliche ganz.
/// </remarks>
unit Atlas.Plugin.Build.GateBranches;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.PipelineSettings;

type
  /// <summary>Eine Zeile der Zuordnung: Branch-Muster und Stufe.</summary>
  TAtlasGateBranchRule = record
    Pattern: string;
    Gate: TAtlasBuildGate;
  end;

  TAtlasGateBranchRules = TArray<TAtlasGateBranchRule>;

  /// <summary>Geltende Stufe für einen Lauf und woher sie kommt.</summary>
  TAtlasGateLevel = record
    Gate: TAtlasBuildGate;
    /// <summary>Branch, für den eine Zeile der Zuordnung gegriffen hat; '' = es gilt build.gate.</summary>
    Branch: string;
    /// <summary>Muster der Zeile, die gegriffen hat; '' ohne.</summary>
    Pattern: string;
    /// <summary>Stammt die Stufe aus der Zuordnung nach Branch?</summary>
    function ByBranch: Boolean;
  end;

  TAtlasGateBranches = class
  public
    /// <summary>Zeilen der Textform; ungültige entfallen.</summary>
    class function Parse(const AText: string): TAtlasGateBranchRules; static;
    /// <summary>Textform der Zeilen: „Muster=stufe; Muster=stufe“.</summary>
    class function ToText(const ARules: TAtlasGateBranchRules): string; static;
    /// <summary>Parse und ToText in einem: einheitliche Schreibweise für die Ablage.</summary>
    class function Normalized(const AText: string): string; static;
    /// <summary>Name des Branchs für die Zuordnung: AKind = "git" oder "svn" (Projekt-Zusammenfassung), ABranch wie
    /// dort; '' ohne Versionsverwaltung oder bei abgehängtem HEAD.</summary>
    class function BranchName(const AKind, ABranch: string): string; static;
    /// <summary>Stufe für ABranch: erste passende Zeile, sonst ADefault (build.gate).</summary>
    class function Resolve(const ARules: TAtlasGateBranchRules; const ABranch: string;
      ADefault: TAtlasBuildGate): TAtlasGateLevel; static;
    /// <summary>Zuordnung aus dem Text von atlas.json (Textform); '' ohne gültige Zeile oder bei kaputter Datei.
    /// </summary>
    class function FromProjectFile(const AFileText: string): string; static;
    /// <summary>Wirksame Zuordnung: die des Projekts, wenn sie gültige Zeilen hat, sonst die persönliche
    /// (jeweils normalisiert).</summary>
    class function Effective(const AProject, APersonal: string): string; static;
    /// <summary>Stufe für einen Lauf aus allen Quellen: Zuordnung des Projekts (AProjectMapping, aus
    /// FromProjectFile) vor der persönlichen (APersonalMapping), Branch aus AKind und ABranch der
    /// Projekt-Zusammenfassung, ADefault = build.gate.</summary>
    class function LevelFor(const AProjectMapping, APersonalMapping, AKind, ABranch: string;
      ADefault: TAtlasBuildGate): TAtlasGateLevel; static;
  end;

implementation

uses
  System.JSON,
  Atlas.Text.Json,
  Atlas.Text.Jsonc,
  Atlas.Text.Wildcards;

const
  cProjectSection = 'build';
  cProjectKey = 'gateByBranch';
  cSvnBranches = 'branches/';
  cSvnTags = 'tags/';

/// <summary>Stufe zum Namen; False bei unbekanntem.</summary>
function TryGateOf(const AText: string; out AGate: TAtlasBuildGate): Boolean;
var
  mGate: TAtlasBuildGate;
begin
  AGate := TAtlasBuildGate.Off;
  Result := False;
  for mGate := Low(TAtlasBuildGate) to High(TAtlasBuildGate) do
  begin
    if SameText(Trim(AText), TAtlasBuildPipelineSettings.cGateNames[mGate]) then
    begin
      AGate := mGate;
      Exit(True);
    end;
  end;
end;

{ TAtlasGateLevel }

function TAtlasGateLevel.ByBranch: Boolean;
begin
  Result := Branch <> '';
end;

{ TAtlasGateBranches }

class function TAtlasGateBranches.Parse(const AText: string): TAtlasGateBranchRules;
var
  mPart, mPattern: string;
  mEquals: Integer;
  mRule: TAtlasGateBranchRule;
begin
  Result := nil;
  for mPart in AText.Split([';', ',', #10, #13]) do
  begin
    mEquals := Pos('=', mPart);
    if mEquals = 0 then
    begin
      Continue;
    end;
    mPattern := Trim(Copy(mPart, 1, mEquals - 1));
    if (mPattern = '') or not TryGateOf(Copy(mPart, mEquals + 1, MaxInt), mRule.Gate) then
    begin
      Continue;
    end;
    mRule.Pattern := mPattern;
    Result := Result + [mRule];
  end;
end;

class function TAtlasGateBranches.ToText(const ARules: TAtlasGateBranchRules): string;
var
  mRule: TAtlasGateBranchRule;
begin
  Result := '';
  for mRule in ARules do
  begin
    if Result <> '' then
    begin
      Result := Result + '; ';
    end;
    Result := Result + mRule.Pattern + '=' + TAtlasBuildPipelineSettings.cGateNames[mRule.Gate];
  end;
end;

class function TAtlasGateBranches.Normalized(const AText: string): string;
begin
  Result := ToText(Parse(AText));
end;

class function TAtlasGateBranches.BranchName(const AKind, ABranch: string): string;
var
  mPath: string;
begin
  Result := '';
  if SameText(AKind, 'git') then
  begin
    Result := Trim(ABranch);
  end
  else if SameText(AKind, 'svn') then
  begin
    mPath := Trim(ABranch).Replace('\', '/');
    while mPath.StartsWith('/') do
    begin
      mPath := Copy(mPath, 2, MaxInt);
    end;
    while mPath.EndsWith('/') do
    begin
      mPath := Copy(mPath, 1, Length(mPath) - 1);
    end;
    if mPath.StartsWith(cSvnBranches, True) then
    begin
      mPath := Copy(mPath, Length(cSvnBranches) + 1, MaxInt);
    end
    else if mPath.StartsWith(cSvnTags, True) then
    begin
      mPath := Copy(mPath, Length(cSvnTags) + 1, MaxInt);
    end;
    Result := mPath;
  end;
end;

class function TAtlasGateBranches.Resolve(const ARules: TAtlasGateBranchRules; const ABranch: string;
  ADefault: TAtlasBuildGate): TAtlasGateLevel;
var
  mRule: TAtlasGateBranchRule;
begin
  Result.Gate := ADefault;
  Result.Branch := '';
  Result.Pattern := '';
  if ABranch = '' then
  begin
    Exit;
  end;
  for mRule in ARules do
  begin
    if TTextWildcards.Match(mRule.Pattern, ABranch, True) then
    begin
      Result.Gate := mRule.Gate;
      Result.Branch := ABranch;
      Result.Pattern := mRule.Pattern;
      Exit;
    end;
  end;
end;

function MappingText(AMapping: TJSONObject): string;
var
  mText: TStringBuilder;
  mPair: TJSONPair;
begin
  mText := TStringBuilder.Create;
  try
    if AMapping <> nil then
    begin
      for mPair in AMapping do
      begin
        if mPair.JsonValue is TJSONString then
        begin
          mText.Append(mPair.JsonString.Value).Append('=').Append(TJSONString(mPair.JsonValue).Value).Append(';');
        end;
      end;
    end;
    Result := mText.ToString;
  finally
    mText.Free;
  end;
end;

class function TAtlasGateBranches.FromProjectFile(const AFileText: string): string;
var
  mRoot: TJSONObject;
begin
  Result := '';
  mRoot := TJsonRead.ParseObject(TJsoncScanner.StripComments(AFileText));
  if mRoot = nil then
  begin
    Exit;
  end;
  try
    Result := Normalized(MappingText(TJsonRead.AsObject(TJsonRead.Value(
      TJsonRead.AsObject(TJsonRead.Value(mRoot, cProjectSection)), cProjectKey))));
  finally
    mRoot.Free;
  end;
end;

class function TAtlasGateBranches.Effective(const AProject, APersonal: string): string;
begin
  Result := Normalized(AProject);
  if Result = '' then
  begin
    Result := Normalized(APersonal);
  end;
end;

class function TAtlasGateBranches.LevelFor(const AProjectMapping, APersonalMapping, AKind, ABranch: string;
  ADefault: TAtlasBuildGate): TAtlasGateLevel;
begin
  Result := Resolve(Parse(Effective(AProjectMapping, APersonalMapping)), BranchName(AKind, ABranch), ADefault);
end;

end.
