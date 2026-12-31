/// <summary>Neue Hinweise und Warnungen in der gerade getippten Routine erst nach einer Tipp-Pause zeigen.</summary>
/// <remarks>
/// Neue Hinweise und Warnungen in der gerade getippten Routine erst nach einer Tipp-Pause zeigen (#2573), die
/// Entscheidung ohne VCL und Open Tools API. Beim Tippen einer neuen Routine melden Regeln halb fertigen Code
/// (unused-local, result-not-set, missing-begin-end); die Anzeige hält solche Befunde zurück, bis
/// - seit der letzten Änderung problems.typingHoldMs vergangen sind (Ruhe), oder
/// - die Schreibmarke die Routine verlässt, oder
/// - die Datei gespeichert wird, oder
/// - der Befund so lange wartet wie die doppelte Ruhezeit (Obergrenze: Ändert sich die Meldung beim Tippen, gilt der
///   Befund als neu und wartet erneut, erscheint aber spätestens dann).
/// Zurückgehalten wird nur, was neu ist, in der bearbeiteten Routine liegt und von der Art her gewählt ist
/// (problems.typingHoldSeverity: nur Hinweise oder Hinweise und Warnungen; Fehler nie). Neu ist ein Befund, den die
/// Anzeige noch nicht zeigt: Zeigt sie zu Regel und Meldung weniger Befunde, als die Antwort enthält, gelten die
/// überzähligen in der Routine als neu. Die Prüfung läuft wie bisher; die Anzeige (Speicher der Probleme) bekommt
/// nur die gefilterte Liste und bei der Freigabe die zurückgehaltene Antwort (Take).
/// Die Routine kommt als Zeilenbereich: bei einer Änderung innerhalb des bekannten Bereichs bleibt er (das Ende wandert
/// mit), sonst fragt Edited über ALocate (Gliederung); ohne Antwort gelten die geänderten Zeilen ±1 samt dem
/// vorigen Bereich, solange der noch gehalten wird (eine neue Routine, die die Gliederung noch nicht kennt).
/// Alle Zeiten kommen als ANow (ms) von außen; mit problems.update save oder manual hat nichts eine Wirkung
/// (Configure mit 0).
/// </remarks>
unit Atlas.Plugin.Problems.Internals.TypingHold;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Settings.ProblemsTypingHold;

type
  /// <summary>Gliederung: Rumpf der Routine, in der die Zeile (0-basiert) liegt; unbekannt ohne.</summary>
  TAtlasHoldLocate = reference to function(ALine: Integer): TAtlasLineRange;

  TAtlasTypingHold = class
  private type
    TState = class
      FFileName: string;
      FHasEdit: Boolean;
      FModified: Boolean;
      /// <summary>Bearbeitete Routine im aktuellen Text und im Text der letzten Anfrage.</summary>
      FRange: TAtlasLineRange;
      FPullRange: TAtlasLineRange;
      FChangedAt: UInt64;
      FHeld: Boolean;
      FHeldSince: UInt64;
      FPendingText: string;
      FPendingId: string;
      FPending: TArray<TAtlasProblem>;
    end;
  private
    FStates: TObjectDictionary<string, TState>;
    FMs: Cardinal;
    FSeverity: TAtlasTypingHoldSeverity;
    /// <summary>Zustand von AFileName (ohne Groß-/Kleinschreibung); nil ohne.</summary>
    function Find(const AFileName: string): TState;
    /// <summary>Zustand von AFileName, bei Bedarf neu angelegt.</summary>
    function Ensure(const AFileName: string): TState;
    /// <summary>Wird ein Befund dieser Art zurückgehalten?</summary>
    function Holds(const AProblem: TAtlasProblem): Boolean;
    /// <summary>Indizes der Befunde von AReport, die zurückgehalten werden.</summary>
    function HeldIndexes(const ARange: TAtlasLineRange; const AReport, AShown: TArray<TAtlasProblem>): TArray<Integer>;
    /// <summary>AReport ohne die Befunde mit den Indizes AHeld.</summary>
    class function WithoutIndexes(const AReport: TArray<TAtlasProblem>; const AHeld: TArray<Integer>):
      TArray<TAtlasProblem>; static;
  public
    /// <summary>Ohne Zustände, ausgeschaltet; zurückgehalten werden Hinweise und Warnungen.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Einstellungen übernehmen; AMs = 0 schaltet aus (und vergisst alles).</summary>
    procedure Configure(AMs: Integer; ASeverity: TAtlasTypingHoldSeverity);
    /// <summary>Ist das Zurückhalten an (Ruhezeit über 0)?</summary>
    function Enabled: Boolean;
    /// <summary>Der Text von AFileName hat sich in den Zeilen AFirst bis ALast (neuer Text) geändert, ADelta Zeilen
    /// mehr (negativ: weniger); ALocate liefert die Routine, wenn die Änderung außerhalb des bekannten Bereichs liegt.
    /// </summary>
    procedure Edited(const AFileName: string; AFirst, ALast, ADelta: Integer; const ALocate: TAtlasHoldLocate;
      ANow: UInt64);
    /// <summary>Eine Anfrage für AFileName geht hinaus: Die Antwort gilt für den Text jetzt, also für die Routine
    /// jetzt.</summary>
    procedure Pulled(const AFileName: string);
    /// <summary>Hält die Anzeige jetzt Befunde von AFileName zurück (Änderung vor weniger als der Ruhezeit,
    /// Obergrenze nicht erreicht)?</summary>
    function Active(const AFileName: string; ANow: UInt64): Boolean;
    /// <summary>Die Befunde von AReport (Antwort zum Text AText mit Ergebnis-Id AResultId), die die Anzeige jetzt
    /// bekommt; AShown: was sie jetzt zeigt. Merkt sich die Antwort, wenn etwas zurückgehalten wird.</summary>
    function Filter(const AFileName, AText, AResultId: string; const AReport, AShown: TArray<TAtlasProblem>;
      ANow: UInt64): TArray<TAtlasProblem>;
    /// <summary>Etwas von AFileName ist zurückgehalten.</summary>
    function Holding(const AFileName: string): Boolean;
    /// <summary>Die bearbeitete Routine von AFileName im aktuellen Text; unbekannt ohne Änderung.</summary>
    function RangeOf(const AFileName: string): TAtlasLineRange;
    /// <summary>Soll das Zurückgehaltene jetzt erscheinen? ACaretLine: Zeile der Schreibmarke (0-basiert, -1
    /// unbekannt); AModified: der Puffer ist ungespeichert. Merkt sich AModified für das nächste Mal.</summary>
    function ReleaseDue(const AFileName: string; ACaretLine: Integer; AModified: Boolean; ANow: UInt64): Boolean;
    /// <summary>Zurückgehaltene Antwort holen und die Datei freigeben: Sie wird ohne neue Änderung nicht wieder
    /// zurückgehalten. False, wenn nichts gehalten wird.</summary>
    function Take(const AFileName: string; out AText, AResultId: string; out AProblems: TArray<TAtlasProblem>):
      Boolean;
    /// <summary>Dateien, von denen etwas zurückgehalten wird.</summary>
    function HeldFiles: TArray<string>;
    /// <summary>Gehaltenes von AFileName verwerfen, die Änderungen bleiben (die Antwort hatte nichts Neues).
    /// </summary>
    procedure Drop(const AFileName: string);
    /// <summary>Vergisst den Zustand von AFileName.</summary>
    procedure Forget(const AFileName: string);
    /// <summary>Vergisst alle Zustände.</summary>
    procedure Clear;
  end;

implementation

uses
  System.Math,
  Atlas.Text.PathKeys;

const
  cAtlasSource = 'Atlas';

/// <summary>Zähler zu AKey, 0 ohne Eintrag (TryGetValue lässt den Wert je nach Compiler stehen).</summary>
function CountOf(ACounts: TDictionary<string, Integer>; const AKey: string): Integer;
begin
  if not ACounts.TryGetValue(AKey, Result) then
  begin
    Result := 0;
  end;
end;

{ TAtlasTypingHold }

constructor TAtlasTypingHold.Create;
begin
  inherited Create;
  FStates := TObjectDictionary<string, TState>.Create([doOwnsValues]);
  FSeverity := TAtlasTypingHoldSeverity.HintsAndWarnings;
end;

destructor TAtlasTypingHold.Destroy;
begin
  FreeAndNil(FStates);
  inherited Destroy;
end;

procedure TAtlasTypingHold.Configure(AMs: Integer; ASeverity: TAtlasTypingHoldSeverity);
begin
  FMs := Cardinal(TAtlasTypingHoldSetting.ClampMs(AMs));
  FSeverity := ASeverity;
  if FMs = 0 then
  begin
    FStates.Clear;
  end;
end;

function TAtlasTypingHold.Enabled: Boolean;
begin
  Result := FMs > 0;
end;

function TAtlasTypingHold.Find(const AFileName: string): TState;
begin
  if not FStates.TryGetValue(TPathKeys.KeyOf(AFileName), Result) then
  begin
    Result := nil;
  end;
end;

function TAtlasTypingHold.Ensure(const AFileName: string): TState;
begin
  Result := Find(AFileName);
  if Result = nil then
  begin
    Result := TState.Create;
    Result.FFileName := AFileName;
    FStates.Add(TPathKeys.KeyOf(AFileName), Result);
  end;
end;

procedure TAtlasTypingHold.Edited(const AFileName: string; AFirst, ALast, ADelta: Integer;
  const ALocate: TAtlasHoldLocate; ANow: UInt64);
var
  mState: TState;
  mRange, mNear: TAtlasLineRange;
begin
  if not Enabled then
  begin
    Exit;
  end;
  mState := Ensure(AFileName);
  if mState.FRange.Contains(AFirst) then
  begin
    // Weitergetippt in der Routine: Das Ende wandert mit.
    mState.FRange.Last := Max(mState.FRange.First, mState.FRange.Last + ADelta);
  end
  else
  begin
    mRange := TAtlasLineRange.Unknown;
    if Assigned(ALocate) then
    begin
      mRange := ALocate(AFirst);
    end;
    if not mRange.Known then
    begin
      mNear := TAtlasLineRange.Create(Max(0, AFirst - 1), Max(AFirst, ALast) + 1);
      mRange := mNear;
      // Eine neue Routine kennt die Gliederung noch nicht: Die zuletzt getippten Zeilen gehören noch dazu.
      if mState.FHasEdit and (ANow - mState.FChangedAt < FMs) then
      begin
        mRange := mState.FRange.Union(mNear);
      end;
    end;
    mState.FRange := mRange;
  end;
  mState.FHasEdit := True;
  mState.FModified := True;
  mState.FChangedAt := ANow;
end;

procedure TAtlasTypingHold.Pulled(const AFileName: string);
var
  mState: TState;
begin
  mState := Find(AFileName);
  if mState <> nil then
  begin
    mState.FPullRange := mState.FRange;
  end;
end;

function TAtlasTypingHold.Active(const AFileName: string; ANow: UInt64): Boolean;
var
  mState: TState;
begin
  mState := Find(AFileName);
  Result := Enabled and (mState <> nil) and mState.FHasEdit and (ANow - mState.FChangedAt < FMs) and
    (not mState.FHeld or (ANow - mState.FHeldSince < 2 * UInt64(FMs)));
end;

function TAtlasTypingHold.Holds(const AProblem: TAtlasProblem): Boolean;
begin
  Result := SameText(AProblem.Source, cAtlasSource) and not AProblem.Unnecessary;
  if not Result then
  begin
    Exit;
  end;
  case AProblem.Severity of
    TAtlasProblemSeverity.Error:
      Result := False;
    TAtlasProblemSeverity.Warning:
      Result := FSeverity = TAtlasTypingHoldSeverity.HintsAndWarnings;
  else
    Result := True;
  end;
end;

function TAtlasTypingHold.HeldIndexes(const ARange: TAtlasLineRange; const AReport, AShown: TArray<TAtlasProblem>):
  TArray<Integer>;
var
  mCount: TDictionary<string, Integer>;
  mInside: TObjectDictionary<string, TList<Integer>>;
  mList: TList<Integer>;
  mIndex: Integer;
  mKey: string;
  mPair: TPair<string, TList<Integer>>;
begin
  Result := nil;
  mCount := TDictionary<string, Integer>.Create;
  mInside := TObjectDictionary<string, TList<Integer>>.Create([doOwnsValues]);
  try
    // Je Regel und Meldung: wie viele die Anzeige zeigt (minus) und wie viele die Antwort enthält (plus).
    for mIndex := 0 to High(AShown) do
    begin
      if Holds(AShown[mIndex]) then
      begin
        mKey := AShown[mIndex].Code + '|' + AShown[mIndex].Message;
        mCount.AddOrSetValue(mKey, CountOf(mCount, mKey) - 1);
      end;
    end;
    for mIndex := 0 to High(AReport) do
    begin
      if not Holds(AReport[mIndex]) then
      begin
        Continue;
      end;
      mKey := AReport[mIndex].Code + '|' + AReport[mIndex].Message;
      mCount.AddOrSetValue(mKey, CountOf(mCount, mKey) + 1);
      if ARange.Contains(AReport[mIndex].StartLine) then
      begin
        if not mInside.TryGetValue(mKey, mList) then
        begin
          mList := TList<Integer>.Create;
          mInside.Add(mKey, mList);
        end;
        mList.Add(mIndex);
      end;
    end;
    for mPair in mInside do
    begin
      // Neu sind die überzähligen, und zwar die hinteren der Routine.
      for mIndex := Max(0, mPair.Value.Count - Max(0, CountOf(mCount, mPair.Key))) to mPair.Value.Count - 1 do
      begin
        Result := Result + [mPair.Value[mIndex]];
      end;
    end;
  finally
    mInside.Free;
    mCount.Free;
  end;
end;

class function TAtlasTypingHold.WithoutIndexes(const AReport: TArray<TAtlasProblem>; const AHeld: TArray<Integer>):
  TArray<TAtlasProblem>;
var
  mIndex, mHeld: Integer;
  mSkip: Boolean;
begin
  Result := nil;
  for mIndex := 0 to High(AReport) do
  begin
    mSkip := False;
    for mHeld in AHeld do
    begin
      mSkip := mSkip or (mHeld = mIndex);
    end;
    if not mSkip then
    begin
      Result := Result + [AReport[mIndex]];
    end;
  end;
end;

function TAtlasTypingHold.Filter(const AFileName, AText, AResultId: string;
  const AReport, AShown: TArray<TAtlasProblem>; ANow: UInt64): TArray<TAtlasProblem>;
var
  mState: TState;
  mHeld: TArray<Integer>;
begin
  Result := AReport;
  mState := Find(AFileName);
  if not Active(AFileName, ANow) then
  begin
    Drop(AFileName);
    Exit;
  end;
  mHeld := HeldIndexes(mState.FPullRange, AReport, AShown);
  if Length(mHeld) = 0 then
  begin
    Drop(AFileName);
    Exit;
  end;
  if not mState.FHeld then
  begin
    mState.FHeld := True;
    mState.FHeldSince := ANow;
  end;
  mState.FPendingText := AText;
  mState.FPendingId := AResultId;
  mState.FPending := AReport;
  Result := WithoutIndexes(AReport, mHeld);
end;

function TAtlasTypingHold.Holding(const AFileName: string): Boolean;
var
  mState: TState;
begin
  mState := Find(AFileName);
  Result := (mState <> nil) and mState.FHeld;
end;

function TAtlasTypingHold.RangeOf(const AFileName: string): TAtlasLineRange;
var
  mState: TState;
begin
  mState := Find(AFileName);
  Result := TAtlasLineRange.Unknown;
  if mState <> nil then
  begin
    Result := mState.FRange;
  end;
end;

function TAtlasTypingHold.ReleaseDue(const AFileName: string; ACaretLine: Integer; AModified: Boolean;
  ANow: UInt64): Boolean;
var
  mState: TState;
begin
  mState := Find(AFileName);
  Result := False;
  if mState = nil then
  begin
    Exit;
  end;
  if mState.FHeld then
  begin
    Result := (ANow - mState.FChangedAt >= FMs) or (ANow - mState.FHeldSince >= 2 * UInt64(FMs)) or
      (mState.FModified and not AModified) or
      ((ACaretLine >= 0) and mState.FRange.Known and not mState.FRange.Contains(ACaretLine));
  end;
  mState.FModified := AModified;
end;

function TAtlasTypingHold.Take(const AFileName: string; out AText, AResultId: string;
  out AProblems: TArray<TAtlasProblem>): Boolean;
var
  mState: TState;
begin
  AText := '';
  AResultId := '';
  AProblems := nil;
  mState := Find(AFileName);
  Result := (mState <> nil) and mState.FHeld;
  if not Result then
  begin
    Exit;
  end;
  AText := mState.FPendingText;
  AResultId := mState.FPendingId;
  AProblems := mState.FPending;
  Drop(AFileName);
  // Erst die nächste Änderung hält wieder zurück.
  mState.FHasEdit := False;
end;

function TAtlasTypingHold.HeldFiles: TArray<string>;
var
  mState: TState;
begin
  Result := nil;
  for mState in FStates.Values do
  begin
    if mState.FHeld then
    begin
      Result := Result + [mState.FFileName];
    end;
  end;
end;

procedure TAtlasTypingHold.Drop(const AFileName: string);
var
  mState: TState;
begin
  mState := Find(AFileName);
  if mState <> nil then
  begin
    mState.FHeld := False;
    mState.FHeldSince := 0;
    mState.FPendingText := '';
    mState.FPendingId := '';
    mState.FPending := nil;
  end;
end;

procedure TAtlasTypingHold.Forget(const AFileName: string);
begin
  FStates.Remove(TPathKeys.KeyOf(AFileName));
end;

procedure TAtlasTypingHold.Clear;
begin
  FStates.Clear;
end;

end.
