/// <summary>Befehlspalette: Befehle aus IDE-Aktionen und Atlas, Verlauf je Benutzer und Rangfolge.</summary>
/// <remarks>
/// Befehlspalette (#502), Teil ohne Open Tools API: Befehle aus IDE-Aktionen
/// und Atlas, Verlauf je Benutzer und Rangfolge. Ausgewählt wird wie in der
/// Vervollständigung (#229: genauer Name, Anfang, Wortanfänge, Teilfolge),
/// gegen die Beschriftung und ersatzweise „Menüpfad Beschriftung“; zuletzt
/// eine einfache Teilfolge ohne Wortgrenzen („bpj“ → „Build Project“), weil
/// Befehle aus mehreren Wörtern bestehen. Zuletzt und
/// häufig genutzte Befehle bekommen einen Zuschlag unter 100 Punkten; ohne
/// Eingabe stehen sie oben, danach alphabetisch.
/// Mit AKeepOrder (Code-Aktionen, #399) bleibt ohne Eingabe die Reihenfolge der
/// Liste, bei Gleichstand ebenso.
/// Der Verlauf (palette.json) wird über TAtlasDataFile gelesen und atomar
/// geschrieben: Eine unbrauchbare Datei liegt danach als .defekt
/// daneben, eine gesperrte bleibt unverändert und wird nicht überschrieben.
/// Zusatzquelle (#1270, Issues in der Palette): IAtlasPaletteSource erfährt
/// jede Eingabe und zeigt ihre Treffer als eigene Gruppe unter den Befehlen
/// (TAtlasPaletteGroup), auch später, wenn die Antwort aus dem Netz kommt.
/// TAtlasPaletteRows bestimmt die Zeilen (Befehle, Überschrift, Status,
/// Einträge), welche wählbar sind und welche Aktion eine Taste auslöst.
/// </remarks>
unit Atlas.Plugin.Commands.Palette;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Files.DataFile,
  Atlas.Plugin.Commands.Contract;

type
  TAtlasCommand = Atlas.Plugin.Commands.Contract.TAtlasCommand;
  TAtlasPaletteAction = Atlas.Plugin.Commands.Contract.TAtlasPaletteAction;
  TAtlasPaletteGroup = Atlas.Plugin.Commands.Contract.TAtlasPaletteGroup;

  /// <summary>Art einer Zeile: Befehl, Überschrift und Status der Zusatzgruppe, Eintrag der Gruppe.</summary>
{$SCOPEDENUMS ON}
  TAtlasPaletteRowKind = (Command, Header, Status, Item);
{$SCOPEDENUMS OFF}

  /// <summary>Zeilen der Palette (#1270): zuerst die Treffer der Befehle, darunter die Zusatzgruppe mit
  /// Überschrift, optionaler Statuszeile und Einträgen. Überschrift und Status sind nicht wählbar.</summary>
  TAtlasPaletteRows = record
  private
    FCommands: Integer;
    FGroup: Boolean;
    FStatus: Boolean;
    FItems: Integer;
  public
    /// <summary>Zeilen für ACommands Treffer und die Zusatzgruppe AGroup.</summary>
    class function Create(ACommands: Integer; const AGroup: TAtlasPaletteGroup): TAtlasPaletteRows; static;
    /// <summary>Anzahl aller Zeilen.</summary>
    function Count: Integer;
    /// <summary>Art der Zeile ARow; AIndex: Befehl in der Trefferliste bzw. Eintrag der Gruppe.</summary>
    function Kind(ARow: Integer; out AIndex: Integer): TAtlasPaletteRowKind;
    /// <summary>Ist die Zeile ARow wählbar (Befehl oder Eintrag der Gruppe, nicht Überschrift oder Status)?</summary>
    function Selectable(ARow: Integer): Boolean;
    /// <summary>Erste wählbare Zeile; -1 ohne.</summary>
    function First: Integer;
    /// <summary>Von AFrom um ADelta weiter, Überschrift und Status in Schrittrichtung übersprungen (am Rand
    /// zurück); AFrom, wenn es keine wählbare Zeile gibt.</summary>
    function Step(AFrom, ADelta: Integer): Integer;
    /// <summary>Zeile, die nach dem Wechsel der Gruppe von AOld zu ANew denselben Eintrag zeigt wie vorher Zeile
    /// ASelected (hinter ACommands Befehlen); -1, wenn dort keiner stand, er fehlt oder es die erste wählbare Zeile
    /// war: Dann hat niemand gewählt.</summary>
    class function Kept(const AOld, ANew: TAtlasPaletteGroup; ACommands, ASelected: Integer): Integer; static;
    /// <summary>Enter auf einem Eintrag: Strg = Start, sonst Umschalt = Browse, sonst Open.</summary>
    class function ActionOf(ACtrl, AShift: Boolean): TAtlasPaletteAction; overload; static;
    /// <summary>Wie oben; Alt+Enter = Toggle (#1884), vor Strg und Umschalt.</summary>
    class function ActionOf(ACtrl, AShift, AAlt: Boolean): TAtlasPaletteAction; overload; static;
  end;

  /// <summary>Eintrag von TAtlasCommandHistory.Recent.</summary>
  TAtlasHistoryItem = record
    Id: string;
    /// <summary>Zuletzt ausgeführt bzw. geöffnet (Ortszeit); 0 bei Einträgen ohne Zeitpunkt.</summary>
    Time: TDateTime;
  end;

  TAtlasCommandHistory = class
  public const
    /// <summary>Vorgabe für Kind.</summary>
    cDefaultKind = 'Verlauf der Befehlspalette';
  private type
    /// <summary>Aufrufe, Reihenfolge und Zeitpunkt der letzten Ausführung eines Befehls.</summary>
    TEntry = record
      Count: Integer;
      Last: Int64;
      Time: TDateTime;
    end;
    /// <summary>Eintrag mit Kennung (für Recent; eigener Name, weil FPC den verschachtelten Typ im Aufruf von
    /// TArray.Sort nicht liest).</summary>
    TEntryPair = TPair<string, TEntry>;
  private
    FEntries: TDictionary<string, TEntry>;
    FTick: Int64;
    /// <summary>Vorhandene Datei, die LoadFromFile nicht lesen konnte: SaveToFile überschreibt sie nicht.</summary>
    FKept: string;
    FKind: string;
  public
    /// <summary>Leerer Verlauf.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Ausführung des Befehls AId jetzt merken.</summary>
    procedure Executed(const AId: string); overload;
    /// <summary>Wie oben mit Zeitpunkt ATime statt jetzt.</summary>
    procedure Executed(const AId: string; ATime: TDateTime); overload;
    /// <summary>AId aus dem Verlauf nehmen (#2288).</summary>
    procedure Remove(const AId: string);
    /// <summary>Höchstens AMax Einträge, zuletzt ausgeführte zuerst (#2288).</summary>
    function Recent(AMax: Integer): TArray<TAtlasHistoryItem>;
    /// <summary>Zuschlag 0..99: zuletzt ausgeführt am meisten, Häufigkeit dazu.</summary>
    function Boost(const AId: string): Integer;
    /// <summary>Übernimmt AText ({"Befehl": [Anzahl, Reihenfolge, Zeitpunkt], …}; der Zeitpunkt als TDateTime
    /// fehlt in älteren Dateien); Einträge anderer Form fallen weg. False, wenn AText kein Objekt ist.</summary>
    function Parse(const AText: string): Boolean;
    /// <summary>Liest über TAtlasDataFile.Load; fehlt die Datei oder ist sie unbrauchbar, beginnt der Verlauf
    /// leer. Ergebnis Kept: Die Datei bleibt unverändert, SaveToFile schreibt sie nicht.</summary>
    function LoadFromFile(const AFileName: string): TAtlasDataLoad;
    /// <summary>Schreibt atomar; False, wenn LoadFromFile die vorhandene Datei nicht lesen konnte.</summary>
    function SaveToFile(const AFileName: string): Boolean;
    /// <summary>Name der Ablage im Protokoll; Vorgabe cDefaultKind (Schnell öffnen nutzt die Klasse auch).
    /// </summary>
    property Kind: string read FKind write FKind;
  end;

  TAtlasCommandPalette = class
  public
    /// <summary>Indizes der passenden Befehle, beste zuerst. AKeepOrder: ohne Eingabe und bei
    /// Gleichstand die Reihenfolge von ACommands statt alphabetisch.</summary>
    class function Order(const ACommands: TArray<TAtlasCommand>; const APattern: string;
      AHistory: TAtlasCommandHistory; AKeepOrder: Boolean): TArray<Integer>; overload; static;
    /// <summary>Wie oben mit AKeepOrder = False.</summary>
    class function Order(const ACommands: TArray<TAtlasCommand>; const APattern: string;
      AHistory: TAtlasCommandHistory): TArray<Integer>; overload; static;
    /// <summary>Beschriftung ohne Kürzelzeichen: "&amp;Datei" → "Datei", "&amp;&amp;" → "&amp;", "..." am Ende
    /// weg.</summary>
    class function CleanCaption(const ACaption: string): string; static;
  end;

implementation

uses
  System.Math,
  System.JSON,
  System.Generics.Defaults,
  Atlas.Text.Fuzzy,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Completion.Matching;

{ TAtlasPaletteRows }

/// <summary>Zeigt Zeile ARow von ARows einen Eintrag von AGroup mit Kennung und Suchtext von AItem?</summary>
function IsSameItem(const ARows: TAtlasPaletteRows; const AGroup: TAtlasPaletteGroup; ARow: Integer;
  const AItem: TAtlasCommand): Boolean;
var
  mIndex: Integer;
begin
  Result := (ARows.Kind(ARow, mIndex) = TAtlasPaletteRowKind.Item) and (AGroup.Items[mIndex].Id = AItem.Id) and
    (AGroup.Items[mIndex].Rewrite = AItem.Rewrite);
end;

class function TAtlasPaletteRows.Create(ACommands: Integer; const AGroup: TAtlasPaletteGroup): TAtlasPaletteRows;
begin
  Result.FCommands := ACommands;
  if Result.FCommands < 0 then
  begin
    Result.FCommands := 0;
  end;
  Result.FGroup := AGroup.Visible;
  Result.FStatus := Result.FGroup and (AGroup.Status <> '');
  Result.FItems := 0;
  if Result.FGroup then
  begin
    Result.FItems := Length(AGroup.Items);
  end;
end;

function TAtlasPaletteRows.Count: Integer;
begin
  Result := FCommands;
  if not FGroup then
  begin
    Exit;
  end;
  Inc(Result, 1 + FItems);
  if FStatus then
  begin
    Inc(Result);
  end;
end;

function TAtlasPaletteRows.Kind(ARow: Integer; out AIndex: Integer): TAtlasPaletteRowKind;
begin
  AIndex := ARow;
  Result := TAtlasPaletteRowKind.Command;
  if ARow < FCommands then
  begin
    Exit;
  end;
  AIndex := ARow - FCommands;
  if AIndex = 0 then
  begin
    Exit(TAtlasPaletteRowKind.Header);
  end;
  Dec(AIndex);
  if FStatus then
  begin
    if AIndex = 0 then
    begin
      Exit(TAtlasPaletteRowKind.Status);
    end;
    Dec(AIndex);
  end;
  Result := TAtlasPaletteRowKind.Item;
end;

function TAtlasPaletteRows.Selectable(ARow: Integer): Boolean;
var
  mIndex: Integer;
begin
  Result := (ARow >= 0) and (ARow < Count) and
    (Kind(ARow, mIndex) in [TAtlasPaletteRowKind.Command, TAtlasPaletteRowKind.Item]);
end;

function TAtlasPaletteRows.First: Integer;
var
  mRow: Integer;
begin
  for mRow := 0 to Count - 1 do
  begin
    if Selectable(mRow) then
    begin
      Exit(mRow);
    end;
  end;
  Result := -1;
end;

function TAtlasPaletteRows.Step(AFrom, ADelta: Integer): Integer;
var
  mRow, mDirection: Integer;
begin
  Result := AFrom;
  if (Count = 0) or (ADelta = 0) then
  begin
    Exit;
  end;
  mDirection := Sign(ADelta);
  mRow := EnsureRange(AFrom + ADelta, 0, Count - 1);
  while (mRow >= 0) and (mRow < Count) and not Selectable(mRow) do
  begin
    Inc(mRow, mDirection);
  end;
  // Am Rand nur Überschrift oder Status: zurück zur nächsten wählbaren Zeile.
  if (mRow < 0) or (mRow >= Count) then
  begin
    mRow := EnsureRange(AFrom + ADelta, 0, Count - 1);
    while (mRow >= 0) and (mRow < Count) and not Selectable(mRow) do
    begin
      Dec(mRow, mDirection);
    end;
  end;
  if (mRow >= 0) and (mRow < Count) then
  begin
    Result := mRow;
  end;
end;

class function TAtlasPaletteRows.Kept(const AOld, ANew: TAtlasPaletteGroup; ACommands, ASelected: Integer): Integer;
var
  mRows: TAtlasPaletteRows;
  mItem, mIndex: Integer;
begin
  Result := -1;
  mRows := Create(ACommands, AOld);
  if (ASelected <= mRows.First) or not mRows.Selectable(ASelected) or
    (mRows.Kind(ASelected, mItem) <> TAtlasPaletteRowKind.Item) then
  begin
    Exit;
  end;
  mRows := Create(ACommands, ANew);
  for mIndex := mRows.Count - 1 downto 0 do
  begin
    if IsSameItem(mRows, ANew, mIndex, AOld.Items[mItem]) then
    begin
      Result := mIndex;
    end;
  end;
end;

class function TAtlasPaletteRows.ActionOf(ACtrl, AShift: Boolean): TAtlasPaletteAction;
begin
  if ACtrl then
  begin
    Result := TAtlasPaletteAction.Start;
  end
  else if AShift then
  begin
    Result := TAtlasPaletteAction.Browse;
  end
  else
  begin
    Result := TAtlasPaletteAction.Open;
  end;
end;

class function TAtlasPaletteRows.ActionOf(ACtrl, AShift, AAlt: Boolean): TAtlasPaletteAction;
begin
  if AAlt then
  begin
    Exit(TAtlasPaletteAction.Toggle);
  end;
  Result := ActionOf(ACtrl, AShift);
end;

{ TAtlasCommandHistory }

constructor TAtlasCommandHistory.Create;
begin
  inherited Create;
  FEntries := TDictionary<string, TEntry>.Create;
  FKind := cDefaultKind;
end;

destructor TAtlasCommandHistory.Destroy;
begin
  FEntries.Free;
  inherited;
end;

procedure TAtlasCommandHistory.Executed(const AId: string);
begin
  Executed(AId, Now);
end;

procedure TAtlasCommandHistory.Executed(const AId: string; ATime: TDateTime);
var
  mEntry: TEntry;
begin
  if not FEntries.TryGetValue(AId, mEntry) then
  begin
    mEntry := Default(TEntry);
  end;
  Inc(mEntry.Count);
  Inc(FTick);
  mEntry.Last := FTick;
  mEntry.Time := ATime;
  FEntries.AddOrSetValue(AId, mEntry);
end;

procedure TAtlasCommandHistory.Remove(const AId: string);
begin
  FEntries.Remove(AId);
end;

function TAtlasCommandHistory.Recent(AMax: Integer): TArray<TAtlasHistoryItem>;
var
  mPairs: TArray<TEntryPair>;
  mIndex: Integer;
begin
  Result := nil;
  if AMax <= 0 then
  begin
    Exit;
  end;
  mPairs := FEntries.ToArray;
  // Last ist je Eintrag eindeutig: Die Sortierung ist ohne weiteres Merkmal eindeutig.
  TArray.Sort<TEntryPair>(mPairs, TComparer<TEntryPair>.Construct(
    function(const A, B: TEntryPair): Integer
    begin
      Result := CompareValue(B.Value.Last, A.Value.Last);
      if Result = 0 then
      begin
        Result := CompareStr(A.Key, B.Key);
      end;
    end));
  SetLength(Result, Min(AMax, Length(mPairs)));
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex].Id := mPairs[mIndex].Key;
    Result[mIndex].Time := mPairs[mIndex].Value.Time;
  end;
end;

function TAtlasCommandHistory.Boost(const AId: string): Integer;
const
  // Zuletzt ausgeführt: bis cRecentBoost, je späterem Befehl cRecentStep weniger; Häufigkeit: je Aufruf
  // cCountStep, höchstens cCountBoost. Zusammen bleibt der Zuschlag unter 100.
  cRecentBoost = 70;
  cRecentStep = 10;
  cCountBoost = 29;
  cCountStep = 3;
var
  mEntry: TEntry;
begin
  Result := 0;
  if not FEntries.TryGetValue(AId, mEntry) then
  begin
    Exit;
  end;
  // Der zuletzt ausgeführte Befehl steht vorn, Häufigkeit gibt etwas dazu.
  Result := Max(0, cRecentBoost - Integer(FTick - mEntry.Last) * cRecentStep) +
    Min(cCountBoost, mEntry.Count * cCountStep);
end;

function TAtlasCommandHistory.Parse(const AText: string): Boolean;
const
  // Index des Zeitpunkts in der Wertliste eines Eintrags (#2288).
  cTimeIndex = 2;
var
  mRoot: TJSONValue;
  mPair: TJSONPair;
  mValues: TJSONArray;
  mEntry: TEntry;
begin
  FEntries.Clear;
  FTick := 0;
  mRoot := TJSONObject.ParseJSONValue(AText);
  try
    Result := mRoot is TJSONObject;
    if not Result then
    begin
      Exit;
    end;
    for mPair in TJSONObject(mRoot) do
    begin
      // Ein kurzes oder falsch getyptes Paar wird übergangen, statt das Lesen mit einer Ausnahme abzubrechen.
      if not (mPair.JsonValue is TJSONArray) then
      begin
        Continue;
      end;
      mValues := TJSONArray(mPair.JsonValue);
      if (mValues.Count < 2) or not mValues.Items[0].TryGetValue<Integer>(mEntry.Count) or
        not mValues.Items[1].TryGetValue<Int64>(mEntry.Last) then
      begin
        Continue;
      end;
      // Zeitpunkt (#2288) erst ab drei Werten; ältere Dateien haben ihn nicht.
      mEntry.Time := 0;
      if (mValues.Count > cTimeIndex) and not mValues.Items[cTimeIndex].TryGetValue<Double>(Double(mEntry.Time)) then
      begin
        mEntry.Time := 0;
      end;
      FEntries.AddOrSetValue(mPair.JsonString.Value, mEntry);
      FTick := Max(FTick, mEntry.Last);
    end;
  finally
    mRoot.Free;
  end;
end;

function TAtlasCommandHistory.LoadFromFile(const AFileName: string): TAtlasDataLoad;
begin
  FEntries.Clear;
  FTick := 0;
  FKept := '';
  Result := TAtlasDataFile.Load(AFileName, FKind,
    function(const AText: string): Boolean
    begin
      Result := Parse(AText);
    end);
  if not TAtlasDataFile.Writable(Result) then
  begin
    FKept := AFileName;
  end;
  if Result <> TAtlasDataLoad.Loaded then
  begin
    FEntries.Clear;
    FTick := 0;
  end;
end;

function TAtlasCommandHistory.SaveToFile(const AFileName: string): Boolean;
var
  mRoot: TJSONObject;
  mPair: TPair<string, TEntry>;
begin
  Result := not TPathKeys.Same(AFileName, FKept);
  if not Result then
  begin
    Exit;
  end;
  mRoot := TJSONObject.Create;
  try
    for mPair in FEntries do
    begin
      mRoot.AddPair(mPair.Key, TJSONArray.Create.Add(mPair.Value.Count).Add(mPair.Value.Last).Add(
        Double(mPair.Value.Time)));
    end;
    TAtlasDataFile.Write(AFileName, mRoot.ToJSON);
  finally
    mRoot.Free;
  end;
end;

/// <summary>Alle Zeichen von APattern kommen in AText in dieser Reihenfolge vor (Großschreibung egal).</summary>

const
  cScoreLoose = 100;

{ TAtlasCommandPalette }

class function TAtlasCommandPalette.Order(const ACommands: TArray<TAtlasCommand>; const APattern: string;
  AHistory: TAtlasCommandHistory): TArray<Integer>;
begin
  Result := Order(ACommands, APattern, AHistory, False);
end;

class function TAtlasCommandPalette.CleanCaption(const ACaption: string): string;
const
  cDots = '...';
  cEllipsis = '…';
var
  mIndex: Integer;
begin
  Result := '';
  mIndex := 1;
  while mIndex <= Length(ACaption) do
  begin
    if ACaption[mIndex] = '&' then
    begin
      if (mIndex < Length(ACaption)) and (ACaption[mIndex + 1] = '&') then
      begin
        Result := Result + '&';
        Inc(mIndex);
      end;
    end
    else
    begin
      Result := Result + ACaption[mIndex];
    end;
    Inc(mIndex);
  end;
  Result := Trim(Result);
  if Result.EndsWith(cDots) then
  begin
    Result := TrimRight(Copy(Result, 1, Length(Result) - Length(cDots)));
  end
  else if Result.EndsWith(cEllipsis) then
  begin
    Result := TrimRight(Copy(Result, 1, Length(Result) - Length(cEllipsis)));
  end;
end;

/// <summary>Treffergüte von ACommand zu APattern: Beschriftung, ersatzweise mit Menüpfad ("projekt erz" findet
/// „Erzeugen“ unter „Projekt“, halbe Güte), zuletzt lose als Teilfolge; NoMatch ohne Treffer.</summary>
function MatchScore(const APattern: string; const ACommand: TAtlasCommand): Integer;
begin
  Result := TAtlasCompletionMatcher.Score(APattern, ACommand.Caption);
  if (Result = TAtlasCompletionMatcher.cNoMatch) and (ACommand.Path <> '') then
  begin
    Result := TAtlasCompletionMatcher.Score(APattern, ACommand.Path + ' ' + ACommand.Caption);
    if Result <> TAtlasCompletionMatcher.cNoMatch then
    begin
      Result := Result div 2;
    end;
  end;
  if (Result = TAtlasCompletionMatcher.cNoMatch) and
    TTextFuzzy.IsSubsequence(APattern.Replace(' ', ''), ACommand.Caption) then
  begin
    Result := cScoreLoose;
  end;
end;

/// <summary>Reihenfolge der Treffer: ohne Muster nach Verlauf, sonst nach Güte und Verlauf; bei Gleichstand nach
/// Beschriftung (nicht mit AKeepOrder), zuletzt nach Index.</summary>
function OrderComparer(const ACommands: TArray<TAtlasCommand>; const AScores, ABoosts: TArray<Integer>;
  const APattern: string; AKeepOrder: Boolean): IComparer<Integer>;
begin
  Result := TComparer<Integer>.Construct(
    function(const A, B: Integer): Integer
    begin
      if APattern = '' then
      begin
        Result := ABoosts[B] - ABoosts[A];
      end
      else
      begin
        Result := (AScores[B] + ABoosts[B]) - (AScores[A] + ABoosts[A]);
      end;
      if (Result = 0) and not AKeepOrder then
      begin
        Result := CompareText(ACommands[A].Caption, ACommands[B].Caption);
      end;
      if Result = 0 then
      begin
        Result := A - B;
      end;
    end);
end;

class function TAtlasCommandPalette.Order(const ACommands: TArray<TAtlasCommand>; const APattern: string;
  AHistory: TAtlasCommandHistory; AKeepOrder: Boolean): TArray<Integer>;
var
  mScores, mBoosts: TArray<Integer>;
  mFound: TList<Integer>;
  mIndex, mScore: Integer;
begin
  SetLength(mScores, Length(ACommands));
  SetLength(mBoosts, Length(ACommands));
  mFound := TList<Integer>.Create;
  try
    for mIndex := 0 to High(ACommands) do
    begin
      mScore := MatchScore(APattern, ACommands[mIndex]);
      if mScore = TAtlasCompletionMatcher.cNoMatch then
      begin
        Continue;
      end;
      mScores[mIndex] := mScore;
      if AHistory <> nil then
      begin
        mBoosts[mIndex] := AHistory.Boost(ACommands[mIndex].Id);
      end;
      mFound.Add(mIndex);
    end;
    mFound.Sort(OrderComparer(ACommands, mScores, mBoosts, APattern, AKeepOrder));
    Result := mFound.ToArray;
  finally
    mFound.Free;
  end;
end;

end.