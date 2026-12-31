/// <summary>Inhalt des Fensters „Aufrufstapel“ ohne VCL und Open Tools API: Rahmen, Gruppen und Vergleich mit früheren
/// Stapeln.</summary>
/// <remarks>
/// Inhalt des Fensters „Aufrufstapel“ (#843), ohne VCL und Open Tools API:
///   - Rahmen mit Routine, Parametern (Atlas.IDE.Debugger.Debug.Internals.CallStackParams) und Unit:Zeile.
///   - Zeilen wie bei „Nur eigener Code“ (#578, TAtlasDebugOwnCode.Rows): Bibliotheksrahmen in Folge stehen als eine
///     zugeklappte Gruppe „7 Aufrufe in VCL“ mit der ersten und letzten Routine als Hinweis; aufgeklappte Gruppen
///     merkt sich das Fenster als Startindex.
///   - Suche nach Routine, Unit, Parametername oder -wert, ohne Groß/klein; Gruppen zählen ihre Treffer.
///   - Kopieren als Text (eine Zeile je Rahmen) oder Markdown (Liste mit `Unit.pas:Zeile`), wahlweise nur eigener
///     Code.
///   - Vergleich mit dem Stapel beim letzten Halt an derselben Stelle (TAtlasDebugStackHistory): Rahmen werden von
///     unten (Thread-Start) her verglichen; neue oder andere Rahmen und geänderte Parameter sind markiert.
///   - Herkunft eingereihter Methoden (#859): Hinter dem Rahmen der anonymen Methode stehen eine Überschrift
///     („Eingereiht mit TThread.Queue von Thread 4120“) und der Stapel der Einreihung. Diese Einträge zählen beim
///     Vergleich nicht mit und werden nicht gemerkt.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.CallStackView;

interface

uses
  System.Generics.Collections,
  Atlas.IDE.Debugger.Debug.Contract.CallStack;

type
  TAtlasDebugStackEntry = Atlas.IDE.Debugger.Debug.Contract.CallStack.TAtlasDebugStackEntry;

  /// <summary>Logik zu TAtlasDebugStackEntry (der Record steht im Vertrag).</summary>
  TAtlasDebugStackEntryHelper = record helper for TAtlasDebugStackEntry
    /// <summary>Angezeigte Routine: eigene Beschriftung, sonst der Name aus der Kopfzeile des Rahmens.</summary>
    function Routine: string;
    /// <summary>Unit des Rahmens: Dateiname ohne Pfad, ohne Quelltext der Unit-Teil der Routine.</summary>
    function UnitName: string;
    /// <summary>„Unit1.pas:42“; '' ohne Quelltext.</summary>
    function Location: string;
    /// <summary>Routine mit Parametern („Unit1.TForm1.Import(Anzahl = 5)“).</summary>
    function Text: string;
    /// <summary>Ein Parameter geändert?</summary>
    function ParamsChanged: Boolean;
  end;

  TAtlasDebugStackEntries = Atlas.IDE.Debugger.Debug.Contract.CallStack.TAtlasDebugStackEntries;

  TAtlasDebugStackView = Atlas.IDE.Debugger.Debug.Contract.CallStack.TAtlasDebugStackView;

  /// <summary>Logik zu TAtlasDebugStackView (der Record steht im Vertrag).</summary>
  TAtlasDebugStackViewHelper = record helper for TAtlasDebugStackView
    /// <summary>Ansicht mit je einem Eintrag je Rahmen, ohne Parameter und Gruppen.</summary>
    class function FromFrames(const AFrames: TAtlasDebugFrames): TAtlasDebugStackView; static;
    /// <summary>Rahmen der Einträge in ihrer Reihenfolge.</summary>
    function Frames: TAtlasDebugFrames;
    /// <summary>Stelle des Halts: Datei und Zeile des obersten Rahmens mit Quelltext; '' ohne.</summary>
    function Key: string;
    /// <summary>Zeilen der Anzeige; Bibliotheksrahmen gruppiert, AExpanded: aufgeklappte Gruppen.</summary>
    function Rows(const AExpanded: TArray<Integer>): TAtlasDebugStackRows;
    /// <summary>Trifft AQuery den Rahmen AIndex (Routine, Unit, Parameter)? Leere Suche trifft nichts.</summary>
    function Matches(AIndex: Integer; const AQuery: string): Boolean;
    /// <summary>Treffer unter den Rahmen der Zeile ARow.</summary>
    function Hits(const ARow: TAtlasDebugStackRow; const AQuery: string): Integer;
    /// <summary>Bibliothek einer Gruppe (VCL, RTL, FMX, Windows, …); '' bei gemischten Units.</summary>
    function Area(const ARow: TAtlasDebugStackRow): string;
    /// <summary>Erste und letzte Routine einer Gruppe („A … B“, bei einem Rahmen nur A).</summary>
    function Hint(const ARow: TAtlasDebugStackRow): string;
    /// <summary>Text zum Kopieren: AMarkdown als Liste mit `Unit.pas:Zeile`, AOwnOnly nur eigene Rahmen.</summary>
    function CopyText(AMarkdown, AOwnOnly: Boolean): string;
    /// <summary>Rahmen mit Quelltext, deren Parameter Atlas benennen soll: in sichtbaren Zeilen, noch ohne Namen.
    /// </summary>
    function Unnamed(const ARows: TAtlasDebugStackRows): TArray<Integer>;
    /// <summary>Markiert, was sich gegenüber APrevious geändert hat (von unten her verglichen).</summary>
    procedure CompareWith(const APrevious: TAtlasDebugStackView);
    /// <summary>Herkunft einer eingereihten Methode (#859) hinter dem Eintrag AAfter einfügen: Überschrift
    /// ACaption, dann AFrames ohne die Bibliotheksrahmen unter dem letzten eigenen (Nachrichtenschleife,
    /// Thread-Start). Ohne Einträge davor (AAfter außerhalb) nichts.</summary>
    procedure InsertOrigin(AAfter: Integer; const ACaption: string; const AFrames: TAtlasDebugFrames);
    /// <summary>Stapel ohne die Einträge der Herkunft.</summary>
    function WithoutOrigin: TAtlasDebugStackView;
    /// <summary>Bibliothek zu einem Unit-Namen (Vcl.Controls → VCL, System.Classes → RTL).</summary>
    class function AreaOf(const AUnitName: string): string; static;
  end;

  /// <summary>Stapel beim letzten Halt je Stelle, höchstens cMaxKeys Stellen (die älteste fällt heraus).</summary>
  TAtlasDebugStackHistory = class(TInterfacedObject, IAtlasDebugStackHistory)
  public const
    cMaxKeys = 20;
  private
    FKeys: TList<string>;
    FStacks: TDictionary<string, TAtlasDebugStackView>;
  public
    /// <summary>Leerer Verlauf.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Remember(const AStack: TAtlasDebugStackView);
    /// <inheritdoc/>
    procedure RememberStop(const AStack: TAtlasDebugStackView; AShown, ACurrent: Integer);
    /// <summary>Früherer Stapel zum Schlüssel AKey; False bei leerem oder unbekanntem Schlüssel.</summary>
    function Previous(const AKey: string; out AStack: TAtlasDebugStackView): Boolean;
    /// <summary>Vergisst alle Stapel.</summary>
    procedure Clear;
    /// <summary>Anzahl der gemerkten Stapel.</summary>
    function Count: Integer;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Atlas.Text.PathKeys,
  Atlas.IDE.Debugger.Debug.Internals.CallStack,
  Atlas.IDE.Debugger.Debug.Internals.OwnCode,
  Atlas.IDE.Debugger.Debug.Internals.CallStackParams;

/// <summary>Vergleichswert eines Parameters: der ausgewertete Wert, wenn beide einen haben, sonst der der IDE.
/// </summary>
function SameParam(const A, B: TAtlasCallStackParam): Boolean;
begin
  if (A.Value <> '') and (B.Value <> '') then
  begin
    Result := A.Value = B.Value;
  end
  else
  begin
    Result := A.Raw = B.Raw;
  end;
end;

/// <summary>Indizes der Einträge, die zum Stapel des Threads gehören (ohne Herkunft).</summary>
function ThreadEntries(const AEntries: TAtlasDebugStackEntries): TArray<Integer>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to High(AEntries) do
  begin
    if not AEntries[mIndex].Origin then
    begin
      Result := Result + [mIndex];
    end;
  end;
end;

{ TAtlasDebugStackHistory }

constructor TAtlasDebugStackHistory.Create;
begin
  inherited Create;
  FKeys := TList<string>.Create;
  FStacks := TDictionary<string, TAtlasDebugStackView>.Create;
end;

destructor TAtlasDebugStackHistory.Destroy;
begin
  FreeAndNil(FStacks);
  FreeAndNil(FKeys);
  inherited Destroy;
end;

procedure TAtlasDebugStackHistory.Remember(const AStack: TAtlasDebugStackView);
var
  mKey: string;
begin
  mKey := AStack.Key;
  if mKey = '' then
  begin
    Exit;
  end;
  FKeys.Remove(mKey);
  FKeys.Add(mKey);
  FStacks.AddOrSetValue(mKey, AStack.WithoutOrigin);
  while FKeys.Count > cMaxKeys do
  begin
    FStacks.Remove(FKeys[0]);
    FKeys.Delete(0);
  end;
end;

procedure TAtlasDebugStackHistory.RememberStop(const AStack: TAtlasDebugStackView; AShown, ACurrent: Integer);
begin
  if AShown <> ACurrent then
  begin
    Remember(AStack);
  end;
end;

function TAtlasDebugStackHistory.Previous(const AKey: string; out AStack: TAtlasDebugStackView): Boolean;
begin
  AStack := Default(TAtlasDebugStackView);
  Result := (AKey <> '') and FStacks.TryGetValue(AKey, AStack);
end;

procedure TAtlasDebugStackHistory.Clear;
begin
  FKeys.Clear;
  FStacks.Clear;
end;

function TAtlasDebugStackHistory.Count: Integer;
begin
  Result := FKeys.Count;
end;

{ TAtlasDebugStackEntryHelper }

function TAtlasDebugStackEntryHelper.Routine: string;
begin
  Result := Caption;
  if Result = '' then
  begin
    Result := TAtlasDebugCallStack.RoutineOf(Frame.Header);
  end;
end;

function TAtlasDebugStackEntryHelper.UnitName: string;
var
  mParts: TArray<string>;
  mIndex: Integer;
begin
  Result := '';
  if Caption <> '' then
  begin
    Exit;
  end;
  if Frame.FileName <> '' then
  begin
    // Windows- wie Linux-Trenner (die Tests laufen auch unter Linux).
    Exit(Copy(Frame.FileName, LastDelimiter('\/:', Frame.FileName) + 1, MaxInt));
  end;
  // Ohne Datei: der Teil der Routine vor dem ersten Typ (T…) bzw. vor dem letzten Namen.
  mParts := Routine.Split(['.']);
  for mIndex := 0 to High(mParts) - 1 do
  begin
    if (Length(mParts[mIndex]) > 1) and (mParts[mIndex][1] = 'T') and CharInSet(mParts[mIndex][2], ['A'..'Z']) then
    begin
      Break;
    end;
    if Result <> '' then
    begin
      Result := Result + '.';
    end;
    Result := Result + mParts[mIndex];
  end;
end;

function TAtlasDebugStackEntryHelper.Location: string;
begin
  Result := '';
  if Frame.HasSource then
  begin
    Result := UnitName + ':' + IntToStr(Frame.Line);
  end;
end;

function TAtlasDebugStackEntryHelper.Text: string;
begin
  Result := Routine;
  if Params <> nil then
  begin
    Result := Result + '(' + TAtlasCallStackParams.ListText(Params) + ')';
  end;
end;

function TAtlasDebugStackEntryHelper.ParamsChanged: Boolean;
var
  mParam: TAtlasCallStackParam;
begin
  for mParam in Params do
  begin
    if mParam.Changed then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

{ TAtlasDebugStackViewHelper }

class function TAtlasDebugStackViewHelper.FromFrames(const AFrames: TAtlasDebugFrames): TAtlasDebugStackView;
var
  mIndex: Integer;
begin
  SetLength(Result.Entries, Length(AFrames));
  for mIndex := 0 to High(AFrames) do
  begin
    Result.Entries[mIndex] := Default(TAtlasDebugStackEntry);
    Result.Entries[mIndex].Frame := AFrames[mIndex];
    Result.Entries[mIndex].Params := TAtlasCallStackParams.FromHeader(AFrames[mIndex].Header);
    // Ohne Quelltext oder ohne Werte gibt es nichts zu benennen.
    Result.Entries[mIndex].Named := not AFrames[mIndex].HasSource or (Result.Entries[mIndex].Params = nil);
  end;
end;

function TAtlasDebugStackViewHelper.Frames: TAtlasDebugFrames;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(Entries));
  for mIndex := 0 to High(Entries) do
  begin
    Result[mIndex] := Entries[mIndex].Frame;
  end;
end;

function TAtlasDebugStackViewHelper.Key: string;
var
  mIndex: Integer;
begin
  mIndex := TAtlasDebugCallStack.FirstWithSource(Frames);
  Result := '';
  if mIndex >= 0 then
  begin
    Result := TPathKeys.KeyOf(Entries[mIndex].Frame.FileName) + ':' + IntToStr(Entries[mIndex].Frame.Line);
  end;
end;

function TAtlasDebugStackViewHelper.Rows(const AExpanded: TArray<Integer>): TAtlasDebugStackRows;
begin
  Result := TAtlasDebugOwnCode.Rows(Frames, True, AExpanded);
end;

function TAtlasDebugStackViewHelper.Matches(AIndex: Integer; const AQuery: string): Boolean;
var
  mQuery: string;
  mParam: TAtlasCallStackParam;
begin
  Result := False;
  mQuery := LowerCase(Trim(AQuery));
  if (mQuery = '') or (AIndex < 0) or (AIndex > High(Entries)) then
  begin
    Exit;
  end;
  if LowerCase(Entries[AIndex].Routine).Contains(mQuery) or LowerCase(Entries[AIndex].UnitName).Contains(mQuery) then
  begin
    Exit(True);
  end;
  for mParam in Entries[AIndex].Params do
  begin
    if LowerCase(mParam.Name).Contains(mQuery) or LowerCase(mParam.Shown).Contains(mQuery) then
    begin
      Exit(True);
    end;
  end;
end;

function TAtlasDebugStackViewHelper.Hits(const ARow: TAtlasDebugStackRow; const AQuery: string): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  for mIndex := ARow.First to ARow.First + ARow.Count - 1 do
  begin
    if Matches(mIndex, AQuery) then
    begin
      Inc(Result);
    end;
  end;
end;

function TAtlasDebugStackViewHelper.Area(const ARow: TAtlasDebugStackRow): string;
var
  mIndex: Integer;
  mArea: string;
begin
  Result := '';
  for mIndex := ARow.First to ARow.First + ARow.Count - 1 do
  begin
    mArea := AreaOf(ChangeFileExt(Entries[mIndex].UnitName, ''));
    if mIndex = ARow.First then
    begin
      Result := mArea;
    end
    else if not SameText(mArea, Result) then
    begin
      Exit('');
    end;
  end;
end;

function TAtlasDebugStackViewHelper.Hint(const ARow: TAtlasDebugStackRow): string;
begin
  Result := '';
  if ARow.Count <= 0 then
  begin
    Exit;
  end;
  Result := Entries[ARow.First].Routine;
  if ARow.Count > 1 then
  begin
    Result := Result + ' … ' + Entries[ARow.First + ARow.Count - 1].Routine;
  end;
end;

function TAtlasDebugStackViewHelper.CopyText(AMarkdown, AOwnOnly: Boolean): string;
var
  mLines: TArray<string>;
  mEntry: TAtlasDebugStackEntry;
  mLine: string;
begin
  mLines := nil;
  for mEntry in Entries do
  begin
    if AOwnOnly and not mEntry.Frame.Own then
    begin
      Continue;
    end;
    if AMarkdown then
    begin
      mLine := '- `' + mEntry.Text.Replace('`', '''') + '`';
      if mEntry.Location <> '' then
      begin
        mLine := mLine + ' – `' + mEntry.Location + '`';
      end;
    end
    else
    begin
      mLine := mEntry.Text;
      if mEntry.Location <> '' then
      begin
        mLine := mLine + '  ' + mEntry.Location;
      end;
    end;
    mLines := mLines + [mLine];
  end;
  Result := string.Join(sLineBreak, mLines);
end;

function TAtlasDebugStackViewHelper.Unnamed(const ARows: TAtlasDebugStackRows): TArray<Integer>;
var
  mRow: TAtlasDebugStackRow;
begin
  Result := nil;
  for mRow in ARows do
  begin
    if (mRow.Kind = TAtlasDebugStackRowKind.Frame) and not Entries[mRow.First].Named then
    begin
      Result := Result + [mRow.First];
    end;
  end;
end;

procedure TAtlasDebugStackViewHelper.CompareWith(const APrevious: TAtlasDebugStackView);
var
  mStep, mCurrent, mOld, mParam: Integer;
  mOwn, mOther: TArray<Integer>;
begin
  for mCurrent := 0 to High(Entries) do
  begin
    // Die Herkunft gilt nur für diesen Halt: nie als geändert markiert.
    Entries[mCurrent].Changed := not Entries[mCurrent].Origin;
    for mParam := 0 to High(Entries[mCurrent].Params) do
    begin
      Entries[mCurrent].Params[mParam].Changed := False;
    end;
  end;
  mOwn := ThreadEntries(Entries);
  mOther := ThreadEntries(APrevious.Entries);
  for mStep := 0 to Min(High(mOwn), High(mOther)) do
  begin
    mCurrent := mOwn[High(mOwn) - mStep];
    mOld := mOther[High(mOther) - mStep];
    if not SameText(Entries[mCurrent].Routine, APrevious.Entries[mOld].Routine) then
    begin
      // Ab hier weichen die Stapel ab: Alles darüber ist neu.
      Break;
    end;
    Entries[mCurrent].Changed := False;
    for mParam := 0 to High(Entries[mCurrent].Params) do
    begin
      Entries[mCurrent].Params[mParam].Changed := (mParam > High(APrevious.Entries[mOld].Params)) or
        not SameParam(Entries[mCurrent].Params[mParam], APrevious.Entries[mOld].Params[mParam]);
    end;
  end;
end;

procedure TAtlasDebugStackViewHelper.InsertOrigin(AAfter: Integer; const ACaption: string;
  const AFrames: TAtlasDebugFrames);
var
  mLast, mIndex: Integer;
  mAdded: TAtlasDebugStackEntries;
begin
  if (AAfter < 0) or (AAfter > High(Entries)) then
  begin
    Exit;
  end;
  mLast := High(AFrames);
  while (mLast >= 0) and not AFrames[mLast].Own do
  begin
    Dec(mLast);
  end;
  SetLength(mAdded, mLast + 2);
  mAdded[0] := Default(TAtlasDebugStackEntry);
  mAdded[0].Origin := True;
  mAdded[0].Named := True;
  mAdded[0].Caption := ACaption;
  // Eigene Zeile, keine Gruppe mit Bibliotheksrahmen davor oder danach.
  mAdded[0].Frame.Own := True;
  for mIndex := 0 to mLast do
  begin
    // Parameter gehören zu einem vergangenen Zeitpunkt: weder benennen noch auswerten.
    mAdded[mIndex + 1] := Default(TAtlasDebugStackEntry);
    mAdded[mIndex + 1].Origin := True;
    mAdded[mIndex + 1].Named := True;
    mAdded[mIndex + 1].Frame := AFrames[mIndex];
  end;
  Insert(mAdded, Entries, AAfter + 1);
end;

function TAtlasDebugStackViewHelper.WithoutOrigin: TAtlasDebugStackView;
var
  mIndex: Integer;
begin
  Result := Default(TAtlasDebugStackView);
  for mIndex in ThreadEntries(Entries) do
  begin
    Result.Entries := Result.Entries + [Entries[mIndex]];
  end;
end;

class function TAtlasDebugStackViewHelper.AreaOf(const AUnitName: string): string;
const
  cPrefixes: array[0..6] of string = ('Vcl', 'FMX', 'System', 'SysInit', 'Winapi', 'Data', 'Xml');
  cAreas: array[0..6] of string = ('VCL', 'FMX', 'RTL', 'RTL', 'Windows', 'Data', 'XML');
var
  mFirst: string;
  mIndex: Integer;
begin
  mFirst := AUnitName;
  if Pos('.', mFirst) > 0 then
  begin
    mFirst := Copy(mFirst, 1, Pos('.', mFirst) - 1);
  end;
  for mIndex := 0 to High(cPrefixes) do
  begin
    if SameText(mFirst, cPrefixes[mIndex]) then
    begin
      Exit(cAreas[mIndex]);
    end;
  end;
  Result := mFirst;
end;

end.
