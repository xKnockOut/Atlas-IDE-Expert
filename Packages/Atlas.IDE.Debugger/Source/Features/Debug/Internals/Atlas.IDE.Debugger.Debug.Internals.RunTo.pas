/// <summary>Bis hier ausführen per Klick, Kern ohne IDE: Haltepunkte zwischenzeitlich abschalten und
/// zurücksetzen.</summary>
/// <remarks>
/// Bis hier ausführen per Klick (#851), Kern ohne IDE:
/// - Codezeilen: Ob an einer Zeile ausführbarer Code steht, liest
///   Atlas.IDE.Debugger.Debug.Internals.CodeBlocks; TAtlasRunToCode merkt dafür
///   den zerlegten Text.
/// - Haltepunkte überspringen: ToDisable nennt die aktiven Haltepunkte außer
///   am Ziel. Was Atlas für einen Lauf ändert (Ziel angelegt oder
///   eingeschaltet, andere ausgeschaltet), hält TAtlasRunToState fest; als JSON
///   (ToJson/Parse) übersteht es einen Absturz der IDE und wird beim nächsten
///   Start zurückgesetzt.
/// - Einmaliger Haltepunkt: gewöhnlicher Haltepunkt in der Gruppe
///   cAtlasRunToOnceGroup.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.RunTo;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Text.PascalScan.MethodToggle,
  Atlas.IDE.Debugger.Debug.Contract.RunTo;

type
  /// <summary>Regeln für „Bis hier ausführen“ und der gemerkte Zustand der Haltepunkte; hält selbst keinen
  /// Zustand.</summary>
  TAtlasRunTo = class
  public const
    cFormat = 1;
  public
    /// <summary>Gleiche Stelle: Datei ohne Groß-/Kleinschreibung, gleiche Zeile.</summary>
    class function SamePlace(const AFileA: string; ALineA: Integer; const AFileB: string; ALineB: Integer): Boolean;
      static;
    /// <summary>Aktive Haltepunkte aus AStates außer an AFileName/ALine; ihr Zustand vorher ist Enabled.</summary>
    class function ToDisable(const AStates: TAtlasBreakpointStates; const AFileName: string;
      ALine: Integer): TAtlasBreakpointStates; static;
    /// <summary>AStates ohne die Einträge an den Stellen in ADone.</summary>
    class function Without(const AStates, ADone: TAtlasBreakpointStates): TAtlasBreakpointStates; static;
    /// <summary>Was von AState nach dem Zurücksetzen bleibt; ADone sind die gefundenen Haltepunkte. Nach einem Lauf
    /// dieser IDE nichts: Was fehlt, hat der Benutzer gelöscht. AFromFile (Rest nach einem Absturz): was noch fehlt,
    /// wartet, bis die IDE ihre Haltepunkte geladen hat.</summary>
    class function AfterRestore(const AState: TAtlasRunToState; const ADone: TAtlasBreakpointStates;
      AFromFile: Boolean): TAtlasRunToState; static;
    /// <summary>Zustand als JSON-Text zum Ablegen.</summary>
    class function ToJson(const AState: TAtlasRunToState): string; static;
    /// <summary>False bei fremdem Format oder ohne Ziel.</summary>
    class function Parse(const AJson: string; out AState: TAtlasRunToState): Boolean; static;
  end;

  /// <summary>Codezeilen eines Textes als IAtlasRunToCode für das Hosting (#3093).</summary>
  TAtlasRunToCode = class(TInterfacedObject, IAtlasRunToCode)
  private
    FLines: TArray<string>;
    FPlaces: TArray<TAtlasMethodPlace>;
  public
    /// <summary>Codezeilen des Texts AText; Zeilen und Rümpfe werden einmal zerlegt.</summary>
    constructor Create(const AText: string);
    /// <inheritdoc/>
    function IsCode(ALine: Integer): Boolean;
  end;

implementation

uses
  System.Math,
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.Text.Anchors.Line,
  Atlas.Text.PathKeys,
  Atlas.IDE.Debugger.Debug.Internals.CodeBlocks;

{ TAtlasRunTo }

class function TAtlasRunTo.SamePlace(const AFileA: string; ALineA: Integer; const AFileB: string;
  ALineB: Integer): Boolean;
begin
  Result := TPathKeys.Same(AFileA, AFileB) and (ALineA = ALineB);
end;

class function TAtlasRunTo.ToDisable(const AStates: TAtlasBreakpointStates; const AFileName: string;
  ALine: Integer): TAtlasBreakpointStates;
var
  mState: TAtlasBreakpointState;
begin
  Result := nil;
  for mState in AStates do
  begin
    if mState.Enabled and not SamePlace(mState.FileName, mState.Line, AFileName, ALine) then
    begin
      Result := Result + [mState];
    end;
  end;
end;

class function TAtlasRunTo.Without(const AStates, ADone: TAtlasBreakpointStates): TAtlasBreakpointStates;
var
  mState, mDone: TAtlasBreakpointState;
  mFound: Boolean;
begin
  Result := nil;
  for mState in AStates do
  begin
    mFound := False;
    for mDone in ADone do
    begin
      mFound := mFound or SamePlace(mState.FileName, mState.Line, mDone.FileName, mDone.Line);
    end;
    if not mFound then
    begin
      Result := Result + [mState];
    end;
  end;
end;

class function TAtlasRunTo.AfterRestore(const AState: TAtlasRunToState; const ADone: TAtlasBreakpointStates;
  AFromFile: Boolean): TAtlasRunToState;
begin
  Result := AState;
  Result.Changed := Without(AState.Changed, ADone);
  if not AFromFile or ((Result.Changed = nil) and not Result.Created) then
  begin
    Result := Default(TAtlasRunToState);
  end;
end;

function StateJson(const AState: TAtlasBreakpointState): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('file', AState.FileName);
  Result.AddPair('line', TJSONNumber.Create(AState.Line + 1));
  Result.AddPair('enabled', TJSONBool.Create(AState.Enabled));
end;

class function TAtlasRunTo.ToJson(const AState: TAtlasRunToState): string;
var
  mRoot: TJSONObject;
  mList: TJSONArray;
  mState: TAtlasBreakpointState;
begin
  mRoot := TJSONObject.Create;
  try
    mRoot.AddPair('format', TJSONNumber.Create(cFormat));
    mRoot.AddPair('file', AState.FileName);
    mRoot.AddPair('line', TJSONNumber.Create(AState.Line + 1));
    mRoot.AddPair('created', TJSONBool.Create(AState.Created));
    mList := TJSONArray.Create;
    mRoot.AddPair('changed', mList);
    for mState in AState.Changed do
    begin
      mList.AddElement(StateJson(mState));
    end;
    Result := mRoot.ToJSON([]);
  finally
    mRoot.Free;
  end;
end;

/// <summary>Einträge von „changed“ in ARoot.</summary>
function ReadChanged(ARoot: TJSONObject): TAtlasBreakpointStates;
var
  mList: TJSONArray;
  mObject: TJSONObject;
  mIndex: Integer;
begin
  Result := nil;
  mList := TJsonRead.Items(ARoot, 'changed');
  if mList = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mList.Count - 1 do
  begin
    mObject := TJsonRead.AsObject(mList.Items[mIndex]);
    if (mObject <> nil) and (TJsonRead.Text(mObject, 'file') <> '') then
    begin
      Result := Result + [TAtlasBreakpointState.Create(TJsonRead.Text(mObject, 'file'),
        Max(0, TJsonRead.IntOr(mObject, 'line', 1) - 1), TJsonRead.FlagOr(mObject, 'enabled', True))];
    end;
  end;
end;

class function TAtlasRunTo.Parse(const AJson: string; out AState: TAtlasRunToState): Boolean;
var
  mValue: TJSONValue;
  mRoot: TJSONObject;
begin
  AState := Default(TAtlasRunToState);
  mValue := TJSONObject.ParseJSONValue(AJson);
  try
    mRoot := TJsonRead.AsObject(mValue);
    Result := (mRoot <> nil) and (TJsonRead.IntOr(mRoot, 'format', 0) = cFormat);
    if Result then
    begin
      AState.FileName := TJsonRead.Text(mRoot, 'file');
      AState.Line := Max(0, TJsonRead.IntOr(mRoot, 'line', 1) - 1);
      AState.Created := TJsonRead.FlagOr(mRoot, 'created', False);
      AState.Changed := ReadChanged(mRoot);
      Result := AState.Active;
    end;
  finally
    mValue.Free;
  end;
end;

{ TAtlasRunToCode }

constructor TAtlasRunToCode.Create(const AText: string);
begin
  inherited Create;
  FLines := TAtlasLineAnchors.Lines(AText);
  FPlaces := TAtlasMethodToggle.Places(AText);
end;

function TAtlasRunToCode.IsCode(ALine: Integer): Boolean;
begin
  Result := TAtlasCodeBlocks.CodeLine(FLines, FPlaces, ALine);
end;

end.
