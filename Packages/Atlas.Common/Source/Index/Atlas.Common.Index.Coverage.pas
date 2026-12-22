/// <summary>Index-Lücken (#2993): welche Units aus uses-Listen im Index fehlen, warum, wer sie einbindet und welche
/// Regeln deshalb schweigen.</summary>
/// <remarks>
/// Index-Lücken (#2993): Welche Units aus uses-Listen fehlen im Symbolindex, aus welchem Grund, wer sie einbindet und
/// welche Prüfregeln deshalb schweigen. Viele Regeln prüfen eine Unit nicht (oder nur teilweise), solange eine Unit
/// aus ihrer uses-Liste nicht im Index steht; ein Lauf mit „0 Befunde“ sagt das nicht. Die Auswertung liest die
/// uses-Listen aller Units gegen FindUnit und holt den Grund aus IIndexGaps, den der Builder beim Fehlschlag festhält
/// (Atlas.Common.Index.Gaps). Dazu kommen zwei Arten von Lücken, die der Builder nicht sieht:
/// - Units, die nur in einem inaktiven {$IFDEF}-Zweig einer uses-Liste stehen (TUnitIndex.InactiveUses), und
/// - Units, die zwar im Index stehen, aber mit Parserfehler gelesen wurden (TUnitIndex.ParseErrorLine).
///
/// Die Regeln kennt Atlas.Common nicht: Wer aufruft, übergibt die Regeln, die bei fehlenden Units schweigen
/// (IRuleIndexDependency in Rules.Contract), mit Kennung und ob sie nur teilweise prüfen.
///
/// Textausgabe und JSON: Atlas.Common.Index.Coverage.Report.</remarks>
unit Atlas.Common.Index.Coverage;

interface

uses
  System.SysUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Gaps;

type
{$SCOPEDENUMS ON}
  /// <summary>Welche Units ihre uses-Listen hergeben: Projekt-Units, Bibliotheks-Units (RTL, VCL, Komponenten) oder
  /// beide.</summary>
  TIndexCoverageScope = (Project, Library_, All);

  /// <summary>Wo die einbindende Unit die andere nennt; Inactive: in einem Zweig, der unter den aktuellen Symbolen
  /// nicht gilt.</summary>
  TIndexUsesSection = (Interface_, Implementation_, Inactive);

  /// <summary>Hinweise zur wahrscheinlichen Ursache einer Lücke.</summary>
  TIndexCoverageHint = (NoRuntimeSources, LibraryPathsOff);
{$SCOPEDENUMS OFF}

  TIndexCoverageHints = set of TIndexCoverageHint;

  /// <summary>Regel, die bei Lücken im Index schweigt oder nur teilweise prüft.</summary>
  TIndexDependentRule = record
    Id: string;
    /// <summary>True: prüft nur teilweise (eingeschränkt); False: schweigt ganz.</summary>
    Partial: Boolean;
    /// <summary>Regel AId; APartial: prüft nur teilweise statt gar nicht.</summary>
    class function Make(const AId: string; APartial: Boolean): TIndexDependentRule; static;
  end;

  /// <summary>Eine Unit, die die Lücke einbindet.</summary>
  TIndexGapUser = record
    UnitName: string;
    Section: TIndexUsesSection;
    /// <summary>Einbindende Unit AUnitName mit dem Abschnitt ihrer uses-Liste.</summary>
    class function Make(const AUnitName: string; ASection: TIndexUsesSection): TIndexGapUser; static;
  end;

  TIndexCoverageOptions = record
    Scope: TIndexCoverageScope;
    /// <summary>Nur Lücken, die diese Unit betreffen (Name oder Dateipfad); '' = alle.</summary>
    UnitFilter: string;
    /// <summary>Namespaces des Projekts für Unit-Namen ohne Präfix (Forms → Vcl.Forms).</summary>
    Namespaces: TArray<string>;
    /// <summary>Regeln, die bei Lücken schweigen; leer = ohne Angabe der Folgen.</summary>
    Rules: TArray<TIndexDependentRule>;
    /// <summary>Höchstens so viele einbindende Units je Lücke als Beispiel; 0 = cDefaultExamples.</summary>
    MaxExamples: Integer;
    /// <summary>False: index.libraryPaths ist aus (für den Hinweis).</summary>
    LibraryPathsIndexed: Boolean;
    /// <summary>Stand des Namensindex der Bibliothek für den Bericht.</summary>
    LibraryNames: TLibraryNameStage;
    /// <summary>Bereich Projekt, ohne Filter und Regeln, cDefaultExamples Beispiele, Bibliothekspfade
    /// indiziert.</summary>
    class function Default: TIndexCoverageOptions; static;
  end;

  TIndexCoverageItem = record
    Gap: TIndexGap;
    /// <summary>Zahl der Units, die die Unit einbinden (im gewählten Bereich).</summary>
    Users: Integer;
    /// <summary>Davon Projekt-Units: Für sie schweigen die Regeln.</summary>
    ProjectUsers: Integer;
    Examples: TArray<TIndexGapUser>;
  end;

  TIndexCoverage = record
    UnitCount: Integer;
    /// <summary>Stand des Index (ISymbolIndex.Generation).</summary>
    Generation: Int64;
    /// <summary>Ein Aufbau läuft: Die Liste kann sich noch ändern.</summary>
    Building: Boolean;
    /// <summary>Anzahl der Lücken mit Folgen für Regeln (ohne inaktive Zweige).</summary>
    Missing: Integer;
    Items: TArray<TIndexCoverageItem>;
    /// <summary>Regeln, die wegen dieser Lücken schweigen oder nur teilweise prüfen (TIndexCoverageOptions.Rules);
    /// leer, solange nichts mit Folgen fehlt. Ein inaktiver Zweig ändert für die Regeln nichts.</summary>
    Rules: TArray<TIndexDependentRule>;
    Hints: TIndexCoverageHints;
    /// <summary>Stand des Namensindex der Bibliothek aus den Optionen.</summary>
    LibraryNames: TLibraryNameStage;
  end;

  /// <summary>Kurzer Hinweis für eine geprüfte Unit (get_diagnostics, check_code).</summary>
  TIndexCoverageNote = record
    /// <summary>Units aus uses der geprüften Unit, die im Index fehlen.</summary>
    MissingUnits: Integer;
    /// <summary>Regeln, die deshalb nur teilweise prüfen (Zahl der übergebenen Regeln).</summary>
    Rules: Integer;
    /// <summary>True: Die Zahl gilt für alle Projekt-Units (Prüfung ohne einzelne Datei), nicht für eine Unit.
    /// </summary>
    WholeProject: Boolean;
    /// <summary>Es fehlen Units aus uses (MissingUnits &gt; 0).</summary>
    function Any: Boolean;
  end;

  TIndexCoverageAnalysis = class
  public const
    cDefaultExamples = 3;
  private
    /// <summary>AName steht im Index, direkt oder mit einem der Namensräume aus ANamespaces davor.</summary>
    class function Resolved(const AIndex: ISymbolIndex; const AName: string;
      const ANamespaces: TArray<string>): Boolean; static;
  public
    /// <summary>Wertet die uses-Listen von AIndex nach AOptions aus; Gründe aus dem Index selbst, soweit er
    /// IIndexGaps anbietet.</summary>
    class function Analyze(const AIndex: ISymbolIndex; const AOptions: TIndexCoverageOptions): TIndexCoverage;
      static;
    /// <summary>Zählt die Lücken in den uses-Listen der Unit AUnitName (Name oder Dateipfad), ohne die Liste
    /// aufzubauen; ARuleCount ist die Zahl der Regeln, die bei Lücken nur teilweise prüfen. Leer (Any = False),
    /// wenn die Unit unbekannt ist oder nichts fehlt.</summary>
    class function NoteFor(const AIndex: ISymbolIndex; const AUnitName: string; const ANamespaces: TArray<string>;
      ARuleCount: Integer): TIndexCoverageNote; static;
    /// <summary>Unit zu AUnitName (Name oder Dateipfad); False, wenn der Index sie nicht kennt.</summary>
    class function FindByNameOrFile(const AIndex: ISymbolIndex; const AUnitName: string;
      out AUnit: TUnitIndex): Boolean; static;
  end;

implementation

uses
  System.Generics.Defaults,
  System.Generics.Collections;

type
  /// <summary>Sammelt je Lücke ihre Nutzer.</summary>
  TGapAccumulator = class
  private
    FIndex: ISymbolIndex;
    FOptions: TIndexCoverageOptions;
    FGaps: IIndexGaps;
    FUsers: TObjectDictionary<string, TList<TIndexGapUser>>;
    FProjectUsers: TDictionary<string, Integer>;
    FNames: TDictionary<string, string>;
    FActive: TDictionary<string, Boolean>;
    FErrorUnits: TDictionary<string, TUnitIndex>;
    function InScope(const AUnit: TUnitIndex): Boolean;
    procedure Add(const AName: string; const AUser: TUnitIndex; ASection: TIndexUsesSection);
    procedure AddUses(const AUnit: TUnitIndex);
    procedure Collect;
    function GapOf(const AName: string; AActive: Boolean): TIndexGap;
    function Affects(const AUsers: TList<TIndexGapUser>; const AUnitFilter: string): Boolean;
    function ItemOf(const AKey: string; const AUsers: TList<TIndexGapUser>; AMaxExamples: Integer): TIndexCoverageItem;
    procedure SortItems(const AItems: TList<TIndexCoverageItem>);
    procedure AddHints(var AResult: TIndexCoverage);
  public
    constructor Create(const AIndex: ISymbolIndex; const AOptions: TIndexCoverageOptions);
    destructor Destroy; override;
    function Run: TIndexCoverage;
  end;

{ TIndexDependentRule }

class function TIndexDependentRule.Make(const AId: string; APartial: Boolean): TIndexDependentRule;
begin
  Result.Id := AId;
  Result.Partial := APartial;
end;

{ TIndexGapUser }

class function TIndexGapUser.Make(const AUnitName: string; ASection: TIndexUsesSection): TIndexGapUser;
begin
  Result.UnitName := AUnitName;
  Result.Section := ASection;
end;

{ TIndexCoverageOptions }

class function TIndexCoverageOptions.Default: TIndexCoverageOptions;
begin
  Result := System.Default(TIndexCoverageOptions);
  Result.Scope := TIndexCoverageScope.Project;
  Result.MaxExamples := TIndexCoverageAnalysis.cDefaultExamples;
  Result.LibraryPathsIndexed := True;
end;

{ TIndexCoverageNote }

function TIndexCoverageNote.Any: Boolean;
begin
  Result := MissingUnits > 0;
end;

{ TIndexCoverageAnalysis }

class function TIndexCoverageAnalysis.Resolved(const AIndex: ISymbolIndex; const AName: string;
  const ANamespaces: TArray<string>): Boolean;
var
  mFound: TUnitIndex;
  mNamespace: string;
begin
  Result := AIndex.FindUnit(AName, mFound);
  for mNamespace in ANamespaces do
  begin
    if not Result then
    begin
      Result := AIndex.FindUnit(mNamespace + '.' + AName, mFound);
    end;
  end;
end;

class function TIndexCoverageAnalysis.FindByNameOrFile(const AIndex: ISymbolIndex; const AUnitName: string;
  out AUnit: TUnitIndex): Boolean;
begin
  Result := AIndex.FindUnit(AUnitName, AUnit) or AIndex.FindFile(AUnitName, AUnit);
end;

class function TIndexCoverageAnalysis.Analyze(const AIndex: ISymbolIndex;
  const AOptions: TIndexCoverageOptions): TIndexCoverage;
var
  mAccumulator: TGapAccumulator;
begin
  mAccumulator := TGapAccumulator.Create(AIndex, AOptions);
  try
    Result := mAccumulator.Run;
  finally
    mAccumulator.Free;
  end;
end;

class function TIndexCoverageAnalysis.NoteFor(const AIndex: ISymbolIndex; const AUnitName: string;
  const ANamespaces: TArray<string>; ARuleCount: Integer): TIndexCoverageNote;
var
  mUnit: TUnitIndex;
  mName: string;
begin
  Result := System.Default(TIndexCoverageNote);
  if (AIndex = nil) or not FindByNameOrFile(AIndex, AUnitName, mUnit) then
  begin
    Exit;
  end;
  for mName in mUnit.InterfaceUses + mUnit.ImplementationUses do
  begin
    if not Resolved(AIndex, mName, ANamespaces) then
    begin
      Inc(Result.MissingUnits);
    end;
  end;
  if Result.MissingUnits > 0 then
  begin
    Result.Rules := ARuleCount;
  end;
end;

{ TGapAccumulator }

constructor TGapAccumulator.Create(const AIndex: ISymbolIndex; const AOptions: TIndexCoverageOptions);
begin
  inherited Create;
  FIndex := AIndex;
  FOptions := AOptions;
  Supports(AIndex, IIndexGaps, FGaps);
  FUsers := TObjectDictionary<string, TList<TIndexGapUser>>.Create([doOwnsValues]);
  FProjectUsers := TDictionary<string, Integer>.Create;
  FNames := TDictionary<string, string>.Create;
  FActive := TDictionary<string, Boolean>.Create;
  FErrorUnits := TDictionary<string, TUnitIndex>.Create;
end;

destructor TGapAccumulator.Destroy;
begin
  FErrorUnits.Free;
  FActive.Free;
  FNames.Free;
  FProjectUsers.Free;
  FUsers.Free;
  inherited;
end;

function TGapAccumulator.InScope(const AUnit: TUnitIndex): Boolean;
begin
  case FOptions.Scope of
    TIndexCoverageScope.Project:
      Result := not AUnit.Library_;
    TIndexCoverageScope.Library_:
      Result := AUnit.Library_;
  else
    Result := True;
  end;
end;

procedure TGapAccumulator.Add(const AName: string; const AUser: TUnitIndex; ASection: TIndexUsesSection);
var
  mKey: string;
  mUsers: TList<TIndexGapUser>;
  mUser: TIndexGapUser;
  mCount: Integer;
begin
  mKey := UpperCase(AName);
  if not FUsers.TryGetValue(mKey, mUsers) then
  begin
    mUsers := TList<TIndexGapUser>.Create;
    FUsers.Add(mKey, mUsers);
    FNames.Add(mKey, AName);
  end;
  mUser.UnitName := AUser.UnitName;
  mUser.Section := ASection;
  mUsers.Add(mUser);
  if ASection <> TIndexUsesSection.Inactive then
  begin
    FActive.AddOrSetValue(mKey, True);
  end;
  if not AUser.Library_ then
  begin
    FProjectUsers.TryGetValue(mKey, mCount);
    FProjectUsers.AddOrSetValue(mKey, mCount + 1);
  end;
end;

procedure TGapAccumulator.AddUses(const AUnit: TUnitIndex);
var
  mName: string;
begin
  for mName in AUnit.InterfaceUses do
  begin
    if not TIndexCoverageAnalysis.Resolved(FIndex, mName, FOptions.Namespaces) or
      FErrorUnits.ContainsKey(UpperCase(mName)) then
    begin
      Add(mName, AUnit, TIndexUsesSection.Interface_);
    end;
  end;
  for mName in AUnit.ImplementationUses do
  begin
    if not TIndexCoverageAnalysis.Resolved(FIndex, mName, FOptions.Namespaces) or
      FErrorUnits.ContainsKey(UpperCase(mName)) then
    begin
      Add(mName, AUnit, TIndexUsesSection.Implementation_);
    end;
  end;
  for mName in AUnit.InactiveUses do
  begin
    if not TIndexCoverageAnalysis.Resolved(FIndex, mName, FOptions.Namespaces) then
    begin
      Add(mName, AUnit, TIndexUsesSection.Inactive);
    end;
  end;
end;

procedure TGapAccumulator.Collect;
var
  mUnit: TUnitIndex;
begin
  // Units mit Parserfehler vorab: Wer sie einbindet, gehört zu ihrer Lücke, obwohl sie im Index stehen.
  for mUnit in FIndex.Units do
  begin
    if mUnit.ParseErrorLine > 0 then
    begin
      FErrorUnits.AddOrSetValue(UpperCase(mUnit.UnitName), mUnit);
    end;
  end;
  for mUnit in FIndex.Units do
  begin
    if InScope(mUnit) then
    begin
      AddUses(mUnit);
    end;
  end;
end;

function TGapAccumulator.GapOf(const AName: string; AActive: Boolean): TIndexGap;
var
  mError: TUnitIndex;
begin
  if FErrorUnits.TryGetValue(UpperCase(AName), mError) then
  begin
    Exit(TIndexGap.Make(mError.UnitName, TIndexGapReason.ParseError, '', mError.ParseErrorLine));
  end;
  if (FGaps <> nil) and FGaps.TryGet(AName, Result) then
  begin
    Exit;
  end;
  if not AActive then
  begin
    // Nur in einem inaktiven Zweig eingebunden: Der Builder hat sie nie gesucht.
    Exit(TIndexGap.Make(AName, TIndexGapReason.InactiveBranch));
  end;
  if (FGaps <> nil) and FGaps.Building then
  begin
    Exit(TIndexGap.Make(AName, TIndexGapReason.Building));
  end;
  Result := TIndexGap.Make(AName, TIndexGapReason.NotOnPaths);
end;

function TGapAccumulator.Affects(const AUsers: TList<TIndexGapUser>; const AUnitFilter: string): Boolean;
var
  mUnit: TUnitIndex;
  mUser: TIndexGapUser;
begin
  if AUnitFilter = '' then
  begin
    Exit(True);
  end;
  if not TIndexCoverageAnalysis.FindByNameOrFile(FIndex, AUnitFilter, mUnit) then
  begin
    Exit(False);
  end;
  Result := False;
  for mUser in AUsers do
  begin
    Result := Result or SameText(mUser.UnitName, mUnit.UnitName);
  end;
end;

function TGapAccumulator.ItemOf(const AKey: string; const AUsers: TList<TIndexGapUser>;
  AMaxExamples: Integer): TIndexCoverageItem;
var
  mIndex, mCount: Integer;
begin
  Result := System.Default(TIndexCoverageItem);
  Result.Gap := GapOf(FNames[AKey], FActive.ContainsKey(AKey));
  Result.Users := AUsers.Count;
  FProjectUsers.TryGetValue(AKey, Result.ProjectUsers);
  mCount := AMaxExamples;
  if AUsers.Count < mCount then
  begin
    mCount := AUsers.Count;
  end;
  SetLength(Result.Examples, mCount);
  for mIndex := 0 to mCount - 1 do
  begin
    Result.Examples[mIndex] := AUsers[mIndex];
  end;
end;

procedure TGapAccumulator.SortItems(const AItems: TList<TIndexCoverageItem>);
begin
  // Die meisten Nutzer zuerst, bei Gleichstand nach Name (TList.Sort ist nicht stabil).
  AItems.Sort(TComparer<TIndexCoverageItem>.Construct(
    function(const ALeft, ARight: TIndexCoverageItem): Integer
    begin
      Result := ARight.Users - ALeft.Users;
      if Result = 0 then
      begin
        Result := CompareText(ALeft.Gap.UnitName, ARight.Gap.UnitName);
      end;
    end));
end;

procedure TGapAccumulator.AddHints(var AResult: TIndexCoverage);
var
  mSystem: TUnitIndex;
begin
  if AResult.Missing > 0 then
  begin
    AResult.Rules := Copy(FOptions.Rules);
  end;
  if (AResult.Missing > 0) and not FIndex.FindUnit('System', mSystem) then
  begin
    Include(AResult.Hints, TIndexCoverageHint.NoRuntimeSources);
  end;
  if (AResult.Missing > 0) and not FOptions.LibraryPathsIndexed then
  begin
    Include(AResult.Hints, TIndexCoverageHint.LibraryPathsOff);
  end;
end;

function TGapAccumulator.Run: TIndexCoverage;
var
  mPair: TPair<string, TList<TIndexGapUser>>;
  mItems: TList<TIndexCoverageItem>;
  mItem: TIndexCoverageItem;
  mMax: Integer;
begin
  Result := System.Default(TIndexCoverage);
  Result.UnitCount := FIndex.UnitCount;
  Result.Generation := FIndex.Generation;
  Result.Building := (FGaps <> nil) and FGaps.Building;
  Result.LibraryNames := FOptions.LibraryNames;
  mMax := FOptions.MaxExamples;
  if mMax <= 0 then
  begin
    mMax := TIndexCoverageAnalysis.cDefaultExamples;
  end;
  Collect;
  mItems := TList<TIndexCoverageItem>.Create;
  try
    for mPair in FUsers do
    begin
      if not Affects(mPair.Value, FOptions.UnitFilter) then
      begin
        Continue;
      end;
      mItem := ItemOf(mPair.Key, mPair.Value, mMax);
      if mItem.Gap.Reason <> TIndexGapReason.InactiveBranch then
      begin
        Inc(Result.Missing);
      end;
      mItems.Add(mItem);
    end;
    SortItems(mItems);
    Result.Items := mItems.ToArray;
  finally
    mItems.Free;
  end;
  AddHints(Result);
end;

end.
