/// <summary>Baum des Fensters „Atlas-Selbsttest“ als Rechnung ohne VCL: Zeilen Bereich → Szenario nach Filtern, Knöpfe,
/// Zusammenfassung.</summary>
/// <remarks>
/// Baum des Fensters „Atlas-Selbsttest“ (#3638, Variante B) als Rechnung ohne VCL: Aus den Szenarien und ihren
/// Ergebnissen entstehen die Zeilen (Bereich → Szenario) nach den Filtern „nur fehlgeschlagene“ und Suchtext. Ein
/// Bereich trägt das Ergebnis seiner Szenarien (ein Fehlschlag färbt ihn rot), die Zahl der gezeigten Szenarien und die
/// Summe der Zeiten. Bei sehr vielen Szenarien sind nur die Bereiche mit Fehlschlag oder Lauf aufgeklappt. Dazu die
/// Zusammenfassung für die Statuszeile und die Auswahl für „Ausgewählte ausführen“ und „Fehlgeschlagene ausführen“.
/// </remarks>
unit Atlas.IDE.SelfTest.Scenarios.Hosting.Tree;

interface

uses
  Atlas.IDE.SelfTest.Scenarios.Contract;

type
{$SCOPEDENUMS ON}
  TAtlasSelfTestRowKind = (Area, Scenario);
{$SCOPEDENUMS OFF}

  /// <summary>Eine Zeile des Baums. Index: bei einem Szenario dessen Index in der Liste der Szenarien, bei einem
  /// Bereich der des ersten gezeigten; Parent: Zeile des Bereichs (-1 bei einem Bereich); Count: Zahl der gezeigten
  /// Szenarien eines Bereichs; Outcome und DurationMs: Ergebnis und Zeit des Szenarios, beim Bereich das gemeinsame
  /// Ergebnis und die Summe.</summary>
  TAtlasSelfTestRow = record
    Kind: TAtlasSelfTestRowKind;
    Index: Integer;
    Parent: Integer;
    Area: string;
    Count: Integer;
    Outcome: TAtlasScenarioOutcome;
    DurationMs: Integer;
    Expanded: Boolean;
  end;

  /// <summary>Zählung der Ergebnisse für die Statuszeile. Total ist die Zahl der Szenarien.</summary>
  TAtlasSelfTestSummary = record
    Total: Integer;
    Passed: Integer;
    Failed: Integer;
    Invalid: Integer;
    Manual: Integer;
    NotRun: Integer;
    Running: Integer;
    TotalMs: Int64;
  end;

  /// <summary>Welche Knöpfe bedienbar sind. Ausführen und Bericht nie während eines Laufs, „Anhalten“ nur dann.
  /// </summary>
  TAtlasSelfTestButtons = record
    RunAll: Boolean;
    RunFailed: Boolean;
    RunSelected: Boolean;
    SaveReport: Boolean;
    Stop: Boolean;
  end;

  TAtlasSelfTestTree = class
  public const
    /// <summary>Ab so vielen gezeigten Szenarien klappen nur noch Bereiche mit Fehlschlag oder Lauf auf.</summary>
    cManyScenarios = 40;
  public
    /// <summary>Zeilen für AScenarios mit AResults (gleicher Index; fehlende Ergebnisse gelten als NotRun).
    /// AOnlyFailed zeigt nur Szenarien mit Fehlschlag oder Fehler in der Datei, ASearch (ohne Groß- und
    /// Kleinschreibung) nur solche, in deren Kennung, Titel oder Bereich er vorkommt.</summary>
    class function Build(const AScenarios: TArray<TAtlasScenario>; const AResults: TArray<TAtlasScenarioResult>;
      AOnlyFailed: Boolean; const ASearch: string): TArray<TAtlasSelfTestRow>; static;
    /// <summary>Kommt ASearch (leer = alle) in Kennung, Titel oder Bereich von AScenario vor?</summary>
    class function Matches(const AScenario: TAtlasScenario; const ASearch: string): Boolean; static;
    /// <summary>Fehlschlag oder Fehler in der Datei?</summary>
    class function IsFailure(AOutcome: TAtlasScenarioOutcome): Boolean; static;
    /// <summary>Gemeinsames Ergebnis: Fehlschlag, sonst ungültig, sonst läuft, sonst nicht gelaufen, sonst
    /// bestanden, sonst (nur Handschritte) Manual.</summary>
    class function AreaOutcome(const AOutcomes: TArray<TAtlasScenarioOutcome>): TAtlasScenarioOutcome; static;
    /// <summary>Indizes der Szenarien unter Zeile ARow: das Szenario selbst oder die gezeigten eines Bereichs.
    /// Leer bei ungültiger Zeile.</summary>
    class function ScenariosOf(const ARows: TArray<TAtlasSelfTestRow>; ARow: Integer): TArray<Integer>; static;
    /// <summary>Indizes der Szenarien mit Fehlschlag oder Fehler in der Datei.</summary>
    class function FailedOf(const AResults: TArray<TAtlasScenarioResult>): TArray<Integer>; static;
    /// <summary>Zeile des Szenarios mit Index AIndex; -1, wenn es nicht gezeigt wird.</summary>
    class function RowOf(const ARows: TArray<TAtlasSelfTestRow>; AIndex: Integer): Integer; static;
    /// <summary>Zählt die Szenarien nach Ergebnis (bestanden, fehlgeschlagen, ungültig, von Hand, nicht gelaufen) für
    /// die Statuszeile.</summary>
    class function Summarize(const AScenarios: TArray<TAtlasScenario>; const AResults: TArray<TAtlasScenarioResult>):
      TAtlasSelfTestSummary; static;
    /// <summary>Zustand der Knöpfe bei AScenarioCount Szenarien mit AResults, ASelectedCount ausgewählten und
    /// ARunning für einen laufenden Lauf: „Alle“ braucht Szenarien, „Fehlgeschlagene“ einen Fehlschlag,
    /// „Ausgewählte“ eine Auswahl, „Bericht“ mindestens ein Ergebnis.</summary>
    class function Buttons(AScenarioCount: Integer; const AResults: TArray<TAtlasScenarioResult>;
      ASelectedCount: Integer; ARunning: Boolean): TAtlasSelfTestButtons; static;
    /// <summary>Text der Zeile: bei einem Bereich „Name (Anzahl)“, bei einem Szenario „Kennung Titel“ (ohne Kennung
    /// der Titel, ohne beides der Dateiname der Szenariodatei).</summary>
    class function RowText(const ARow: TAtlasSelfTestRow; const AScenarios: TArray<TAtlasScenario>): string; static;
    /// <summary>Zeit rechts in der Zeile („312 ms“); leer, wenn das Szenario nicht gelaufen ist, läuft, von Hand
    /// geprüft wird oder ungültig ist (bei einem Bereich mit gleichem Ergebnis aller Szenarien).</summary>
    class function TimeText(const ARow: TAtlasSelfTestRow): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Texts;

/// <summary>Ergebnis des Szenarios AIndex; ohne Eintrag NotRun.</summary>
function OutcomeAt(const AResults: TArray<TAtlasScenarioResult>; AIndex: Integer): TAtlasScenarioOutcome;
begin
  Result := TAtlasScenarioOutcome.NotRun;
  if (AIndex >= 0) and (AIndex < Length(AResults)) then
  begin
    Result := AResults[AIndex].Outcome;
  end;
end;

function DurationAt(const AResults: TArray<TAtlasScenarioResult>; AIndex: Integer): Integer;
begin
  Result := 0;
  if (AIndex >= 0) and (AIndex < Length(AResults)) then
  begin
    Result := AResults[AIndex].DurationMs;
  end;
end;

{ TAtlasSelfTestTree }

class function TAtlasSelfTestTree.IsFailure(AOutcome: TAtlasScenarioOutcome): Boolean;
begin
  Result := (AOutcome = TAtlasScenarioOutcome.Failed) or (AOutcome = TAtlasScenarioOutcome.Invalid);
end;

class function TAtlasSelfTestTree.Matches(const AScenario: TAtlasScenario; const ASearch: string): Boolean;
var
  mSearch: string;
begin
  mSearch := Trim(ASearch);
  Result := (mSearch = '') or (Pos(LowerCase(mSearch), LowerCase(AScenario.Id)) > 0) or
    (Pos(LowerCase(mSearch), LowerCase(AScenario.Title)) > 0) or
    (Pos(LowerCase(mSearch), LowerCase(AScenario.Area)) > 0);
end;

class function TAtlasSelfTestTree.AreaOutcome(const AOutcomes: TArray<TAtlasScenarioOutcome>):
  TAtlasScenarioOutcome;
var
  mOutcome: TAtlasScenarioOutcome;
  mSeen: set of TAtlasScenarioOutcome;
begin
  mSeen := [];
  for mOutcome in AOutcomes do
  begin
    Include(mSeen, mOutcome);
  end;
  if TAtlasScenarioOutcome.Failed in mSeen then
  begin
    Result := TAtlasScenarioOutcome.Failed;
  end
  else if TAtlasScenarioOutcome.Invalid in mSeen then
  begin
    Result := TAtlasScenarioOutcome.Invalid;
  end
  else if TAtlasScenarioOutcome.Running in mSeen then
  begin
    Result := TAtlasScenarioOutcome.Running;
  end
  else if TAtlasScenarioOutcome.NotRun in mSeen then
  begin
    Result := TAtlasScenarioOutcome.NotRun;
  end
  else if TAtlasScenarioOutcome.Passed in mSeen then
  begin
    Result := TAtlasScenarioOutcome.Passed;
  end
  else
  begin
    Result := TAtlasScenarioOutcome.Manual;
  end;
end;

/// <summary>Indizes der Szenarien, die die Filter durchlassen.</summary>
function ShownIndices(const AScenarios: TArray<TAtlasScenario>; const AResults: TArray<TAtlasScenarioResult>;
  AOnlyFailed: Boolean; const ASearch: string): TArray<Integer>;
var
  mIndex, mCount: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AScenarios));
  mCount := 0;
  for mIndex := 0 to High(AScenarios) do
  begin
    if TAtlasSelfTestTree.Matches(AScenarios[mIndex], ASearch) and
      (not AOnlyFailed or TAtlasSelfTestTree.IsFailure(OutcomeAt(AResults, mIndex))) then
    begin
      Result[mCount] := mIndex;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

/// <summary>Bereiche in der Reihenfolge ihres ersten Szenarios.</summary>
function AreasOf(const AScenarios: TArray<TAtlasScenario>; const AShown: TArray<Integer>): TArray<string>;
var
  mAreas: TList<string>;
  mSeen: THashSet<string>;
  mIndex: Integer;
begin
  mAreas := TList<string>.Create;
  mSeen := THashSet<string>.Create;
  try
    for mIndex in AShown do
    begin
      if mSeen.Add(AScenarios[mIndex].Area) then
      begin
        mAreas.Add(AScenarios[mIndex].Area);
      end;
    end;
    Result := mAreas.ToArray;
  finally
    mSeen.Free;
    mAreas.Free;
  end;
end;

/// <summary>Die Zeilen eines Bereichs: erst die Bereichszeile (an Stelle AAreaRow im Baum), danach seine
/// gezeigten Szenarien.</summary>
function AreaRows(const AScenarios: TArray<TAtlasScenario>; const AResults: TArray<TAtlasScenarioResult>;
  const AShown: TArray<Integer>; const AArea: string; AAreaRow: Integer): TArray<TAtlasSelfTestRow>;
var
  mRows: TList<TAtlasSelfTestRow>;
  mOutcomes: TList<TAtlasScenarioOutcome>;
  mAreaRec, mRow: TAtlasSelfTestRow;
  mIndex: Integer;
begin
  mAreaRec := Default(TAtlasSelfTestRow);
  mAreaRec.Kind := TAtlasSelfTestRowKind.Area;
  mAreaRec.Parent := -1;
  mAreaRec.Area := AArea;
  mAreaRec.Index := -1;
  mRows := TList<TAtlasSelfTestRow>.Create;
  mOutcomes := TList<TAtlasScenarioOutcome>.Create;
  try
    for mIndex in AShown do
    begin
      if AScenarios[mIndex].Area <> AArea then
      begin
        Continue;
      end;
      mRow := Default(TAtlasSelfTestRow);
      mRow.Kind := TAtlasSelfTestRowKind.Scenario;
      mRow.Index := mIndex;
      mRow.Parent := AAreaRow;
      mRow.Area := AArea;
      mRow.Outcome := OutcomeAt(AResults, mIndex);
      mRow.DurationMs := DurationAt(AResults, mIndex);
      mRows.Add(mRow);
      mOutcomes.Add(mRow.Outcome);
      if mAreaRec.Index < 0 then
      begin
        mAreaRec.Index := mIndex;
      end;
      Inc(mAreaRec.Count);
      Inc(mAreaRec.DurationMs, mRow.DurationMs);
    end;
    mAreaRec.Outcome := TAtlasSelfTestTree.AreaOutcome(mOutcomes.ToArray);
    mRows.Insert(0, mAreaRec);
    Result := mRows.ToArray;
  finally
    mOutcomes.Free;
    mRows.Free;
  end;
end;

class function TAtlasSelfTestTree.Build(const AScenarios: TArray<TAtlasScenario>;
  const AResults: TArray<TAtlasScenarioResult>; AOnlyFailed: Boolean; const ASearch: string):
  TArray<TAtlasSelfTestRow>;
var
  mShown: TArray<Integer>;
  mRows: TList<TAtlasSelfTestRow>;
  mArea: string;
  mAreaRow: Integer;
  mAreaRows: TArray<TAtlasSelfTestRow>;
begin
  mShown := ShownIndices(AScenarios, AResults, AOnlyFailed, ASearch);
  mRows := TList<TAtlasSelfTestRow>.Create;
  try
    for mArea in AreasOf(AScenarios, mShown) do
    begin
      mAreaRow := mRows.Count;
      mAreaRows := AreaRows(AScenarios, AResults, mShown, mArea, mAreaRow);
      mAreaRows[0].Expanded := (Length(mShown) < cManyScenarios) or IsFailure(mAreaRows[0].Outcome) or
        (mAreaRows[0].Outcome = TAtlasScenarioOutcome.Running);
      mRows.AddRange(mAreaRows);
    end;
    Result := mRows.ToArray;
  finally
    mRows.Free;
  end;
end;

class function TAtlasSelfTestTree.ScenariosOf(const ARows: TArray<TAtlasSelfTestRow>; ARow: Integer):
  TArray<Integer>;
var
  mList: TList<Integer>;
  mIndex: Integer;
begin
  Result := nil;
  if (ARow < 0) or (ARow > High(ARows)) then
  begin
    Exit;
  end;
  if ARows[ARow].Kind = TAtlasSelfTestRowKind.Scenario then
  begin
    Result := TArray<Integer>.Create(ARows[ARow].Index);
    Exit;
  end;
  mList := TList<Integer>.Create;
  try
    for mIndex := 0 to High(ARows) do
    begin
      if (ARows[mIndex].Kind = TAtlasSelfTestRowKind.Scenario) and (ARows[mIndex].Parent = ARow) then
      begin
        mList.Add(ARows[mIndex].Index);
      end;
    end;
    Result := mList.ToArray;
  finally
    mList.Free;
  end;
end;

class function TAtlasSelfTestTree.FailedOf(const AResults: TArray<TAtlasScenarioResult>): TArray<Integer>;
var
  mList: TList<Integer>;
  mIndex: Integer;
begin
  mList := TList<Integer>.Create;
  try
    for mIndex := 0 to High(AResults) do
    begin
      if IsFailure(AResults[mIndex].Outcome) then
      begin
        mList.Add(mIndex);
      end;
    end;
    Result := mList.ToArray;
  finally
    mList.Free;
  end;
end;

class function TAtlasSelfTestTree.Buttons(AScenarioCount: Integer; const AResults: TArray<TAtlasScenarioResult>;
  ASelectedCount: Integer; ARunning: Boolean): TAtlasSelfTestButtons;
var
  mResult: TAtlasScenarioResult;
  mHasResult: Boolean;
begin
  mHasResult := False;
  for mResult in AResults do
  begin
    mHasResult := mHasResult or (mResult.Outcome <> TAtlasScenarioOutcome.NotRun);
  end;
  Result.RunAll := not ARunning and (AScenarioCount > 0);
  Result.RunFailed := not ARunning and (Length(FailedOf(AResults)) > 0);
  Result.RunSelected := not ARunning and (ASelectedCount > 0);
  Result.SaveReport := not ARunning and mHasResult;
  Result.Stop := ARunning;
end;

class function TAtlasSelfTestTree.RowOf(const ARows: TArray<TAtlasSelfTestRow>; AIndex: Integer): Integer;
var
  mRow: Integer;
begin
  Result := -1;
  for mRow := 0 to High(ARows) do
  begin
    if (ARows[mRow].Kind = TAtlasSelfTestRowKind.Scenario) and (ARows[mRow].Index = AIndex) then
    begin
      Result := mRow;
      Exit;
    end;
  end;
end;

class function TAtlasSelfTestTree.RowText(const ARow: TAtlasSelfTestRow; const AScenarios: TArray<TAtlasScenario>):
  string;
var
  mScenario: TAtlasScenario;
begin
  if ARow.Kind = TAtlasSelfTestRowKind.Area then
  begin
    Result := TAtlasSelfTestHostingTexts.Fmt(TAtlasSelfTestHostingTextId.AreaEntry, [ARow.Area, ARow.Count]);
    Exit;
  end;
  Result := '';
  if (ARow.Index < 0) or (ARow.Index > High(AScenarios)) then
  begin
    Exit;
  end;
  mScenario := AScenarios[ARow.Index];
  if (mScenario.Id <> '') and (mScenario.Title <> '') then
  begin
    Result := TAtlasSelfTestHostingTexts.Fmt(TAtlasSelfTestHostingTextId.ScenarioEntry,
      [mScenario.Id, mScenario.Title]);
  end
  else if mScenario.Title <> '' then
  begin
    Result := mScenario.Title;
  end
  else if mScenario.Id <> '' then
  begin
    Result := mScenario.Id;
  end
  else
  begin
    Result := ExtractFileName(mScenario.SourceFile);
  end;
end;

class function TAtlasSelfTestTree.TimeText(const ARow: TAtlasSelfTestRow): string;
begin
  Result := '';
  if (ARow.Outcome = TAtlasScenarioOutcome.Passed) or (ARow.Outcome = TAtlasScenarioOutcome.Failed) then
  begin
    Result := TAtlasSelfTestHostingTexts.Fmt(TAtlasSelfTestHostingTextId.DurationMs, [ARow.DurationMs]);
  end;
end;

class function TAtlasSelfTestTree.Summarize(const AScenarios: TArray<TAtlasScenario>;
  const AResults: TArray<TAtlasScenarioResult>): TAtlasSelfTestSummary;
var
  mIndex: Integer;
begin
  Result := Default(TAtlasSelfTestSummary);
  Result.Total := Length(AScenarios);
  for mIndex := 0 to High(AScenarios) do
  begin
    case OutcomeAt(AResults, mIndex) of
      TAtlasScenarioOutcome.Passed: Inc(Result.Passed);
      TAtlasScenarioOutcome.Failed: Inc(Result.Failed);
      TAtlasScenarioOutcome.Invalid: Inc(Result.Invalid);
      TAtlasScenarioOutcome.Manual: Inc(Result.Manual);
      TAtlasScenarioOutcome.Running: Inc(Result.Running);
    else
      Inc(Result.NotRun);
    end;
    Inc(Result.TotalMs, DurationAt(AResults, mIndex));
  end;
end;

end.
