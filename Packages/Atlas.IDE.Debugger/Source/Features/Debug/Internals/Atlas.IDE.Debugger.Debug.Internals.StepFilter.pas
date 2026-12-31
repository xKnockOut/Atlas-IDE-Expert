/// <summary>Schrittfilter beim Hineinspringen, Kern ohne VCL und Open Tools API: Antworten, Urteil und
/// Ablauf.</summary>
/// <remarks>
/// Schrittfilter beim Hineinspringen (#850), Kern ohne VCL und Open Tools API:
/// - Antworten des Servers lesen: atlas.server.stepFilter (Routine an einer
///   Zeile mit Namen Unit.Klasse.Methode und Arten) und
///   atlas.server.stepFilterCounts (Treffer für das Fenster „Schrittfilter“).
/// - Urteil: Gefiltert ist eine Routine, wenn debug.stepFilters an ist und eine
///   ihrer Arten in debug.stepFilters.kinds steht oder ein Muster aus
///   debug.stepFilters.patterns passt (Atlas.Text.StepFilter). Arten gehen vor,
///   in fester Reihenfolge; dann das erste passende Muster.
/// - Ablauf eines Schritts (TAtlasStepFilterRun): F7 merkt die Tiefe des
///   Aufrufstapels. Führt der Halt danach tiefer (neue Routine) und ist sie
///   gefiltert, läuft Atlas „Bis zur Rückkehr“; zurück in der Ausgangsroutine
///   (gleiche Tiefe) springt Atlas erneut hinein, als hätte man dort F7
///   gedrückt: in den nächsten Aufruf derselben Anweisung bzw. auf die nächste
///   Zeile. Hält das Programm beim Zurückkehren tiefer (Haltepunkt in der
///   gefilterten Routine) oder flacher, bleibt der Halt stehen. Höchstens
///   MaxSkips Routinen je F7.
/// - Zwischenspeicher je Debug-Sitzung: Antwort je Datei und Zeile (nach F7
///   steht die IDE am begin der Routine; der Code ändert sich während der
///   Sitzung nicht).</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.StepFilter;

interface

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.IDE.Debugger.Debug.Contract.StepFilter;

type
  TAtlasStepFilter = class
  public const
    cCommand = cAtlasStepFilterCommand;
    cCountsCommand = cAtlasStepFilterCountsCommand;
    /// <summary>So viele gefilterte Routinen überspringt Atlas je F7 höchstens.</summary>
    cMaxSkips = cAtlasStepFilterMaxSkips;
  public
    /// <summary>Optionen aus den Einstellungen debug.stepFilters, .kinds und .patterns.</summary>
    class function OptionsOf(AEnabled: Boolean; const AKinds, APatterns: string): TAtlasStepFilterOptions; static;
    /// <summary>JSON-Argumente [uri, line] für Command.</summary>
    class function Arguments(const AUri: string; ALine: Integer): string; static;
    /// <summary>JSON-Argumente [[Muster …]] für CountsCommand.</summary>
    class function CountsArguments(const APatterns: TArray<string>): string; static;
    /// <summary>Antwort von Command; False bei fremdem Format. Found False = keine Routine an der Zeile.</summary>
    class function ReadRoutine(AJson: TJSONValue; out ARoutine: TAtlasStepRoutine): Boolean; static;
    /// <summary>Antwort von CountsCommand; False bei fremdem Format. Fehlende Muster zählen 0.</summary>
    class function ReadCounts(AJson: TJSONValue; APatternCount: Integer; out ACounts: TAtlasStepCounts): Boolean;
      static;
    /// <summary>Wird ARoutine beim Hineinspringen übersprungen, und warum?</summary>
    class function Verdict(const AOptions: TAtlasStepFilterOptions;
      const ARoutine: TAtlasStepRoutine): TAtlasStepVerdict; static;
  end;

  TAtlasStepFilterRun = record
  private
    FPhase: TAtlasStepFilterPhase;
    FStartDepth: Integer;
    FSkips: Integer;
  public
    /// <summary>F7 des Benutzers bei Stapeltiefe ADepth (Anzahl der Rahmen).</summary>
    procedure Start(ADepth: Integer);
    /// <summary>Bricht den Lauf ab: Ruhe, Zähler auf null.</summary>
    procedure Cancel;
    /// <summary>Halt nach einem Schritt in eine neue Routine (tiefer als beim Start)? Nur dann fragt die
    /// IDE-Schicht den Server.</summary>
    function Entered(ADepth: Integer): Boolean;
    /// <summary>Halt nach dem Schritt: AFiltered = Urteil für die neue Routine (nur nach Entered von Bedeutung).
    /// </summary>
    function AfterStep(ADepth: Integer; AFiltered: Boolean): TAtlasStepFilterAction;
    /// <summary>Halt nach „Bis zur Rückkehr“.</summary>
    function AfterReturn(ADepth: Integer): TAtlasStepFilterAction;
    /// <summary>Stand des Laufs.</summary>
    property Phase: TAtlasStepFilterPhase read FPhase;
    /// <summary>Bisher übersprungene Routinen im laufenden F7.</summary>
    property Skips: Integer read FSkips;
  end;

  /// <summary>Schrittfilter eines F7 als Objekt für das Hosting (IAtlasStepFilterRun).</summary>
  TAtlasStepFilterRunner = class(TInterfacedObject, IAtlasStepFilterRun)
  private
    FRun: TAtlasStepFilterRun;
  public
    /// <inheritdoc/>
    procedure Start(ADepth: Integer);
    /// <inheritdoc/>
    procedure Cancel;
    /// <inheritdoc/>
    function Entered(ADepth: Integer): Boolean;
    /// <inheritdoc/>
    function AfterStep(ADepth: Integer; AFiltered: Boolean): TAtlasStepFilterAction;
    /// <inheritdoc/>
    function AfterReturn(ADepth: Integer): TAtlasStepFilterAction;
    /// <inheritdoc/>
    function Phase: TAtlasStepFilterPhase;
  end;

  /// <inheritdoc/>
  TAtlasStepRoutineCache = class(TInterfacedObject, IAtlasStepRoutineCache)
  private
    FItems: TDictionary<string, TAtlasStepRoutine>;
    /// <summary>Schlüssel aus Datei (klein, Backslash) und Zeile.</summary>
    class function Key(const AFileName: string; ALine: Integer): string; static;
  public
    /// <summary>Leerer Speicher.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <inheritdoc/>
    function TryGet(const AFileName: string; ALine: Integer; out ARoutine: TAtlasStepRoutine): Boolean;
    /// <inheritdoc/>
    procedure Add(const AFileName: string; ALine: Integer; const ARoutine: TAtlasStepRoutine);
    /// <inheritdoc/>
    procedure Clear;
    /// <inheritdoc/>
    function Count: Integer;
  end;

implementation

uses
  Atlas.Text.Json,
  Atlas.Text.PathKeys,
  Atlas.Text.StepFilter;

{ TAtlasStepFilter }

class function TAtlasStepFilter.OptionsOf(AEnabled: Boolean; const AKinds, APatterns: string):
  TAtlasStepFilterOptions;
begin
  Result.Enabled := AEnabled;
  Result.Kinds := TStepFilterNames.ParseKinds(AKinds);
  Result.Patterns := TStepFilterNames.ParsePatterns(APatterns);
end;

class function TAtlasStepFilter.Arguments(const AUri: string; ALine: Integer): string;
begin
  Result := TJsonBuild.UriLine(AUri, ALine);
end;

class function TAtlasStepFilter.CountsArguments(const APatterns: TArray<string>): string;
var
  mItems, mPatterns: TJSONArray;
  mPattern: string;
begin
  mItems := TJSONArray.Create;
  try
    mPatterns := TJSONArray.Create;
    mItems.AddElement(mPatterns);
    for mPattern in APatterns do
    begin
      mPatterns.Add(mPattern);
    end;
    Result := mItems.ToJSON;
  finally
    mItems.Free;
  end;
end;

class function TAtlasStepFilter.ReadRoutine(AJson: TJSONValue; out ARoutine: TAtlasStepRoutine): Boolean;
var
  mRoot: TJSONObject;
  mKinds: TJSONArray;
  mIndex: Integer;
  mKind: TStepFilterKind;
begin
  ARoutine := Default(TAtlasStepRoutine);
  ARoutine.StartLine := -1;
  ARoutine.EndLine := -1;
  Result := False;
  if not (AJson is TJSONObject) then
  begin
    Exit;
  end;
  mRoot := TJSONObject(AJson);
  if mRoot.GetValue<Integer>('format', 0) <> 1 then
  begin
    Exit;
  end;
  Result := True;
  ARoutine.Found := mRoot.GetValue<Boolean>('found', False) and (mRoot.GetValue<string>('name', '') <> '');
  if not ARoutine.Found then
  begin
    Exit;
  end;
  ARoutine.Name := mRoot.GetValue<string>('name', '');
  ARoutine.Container := mRoot.GetValue<string>('container', '');
  ARoutine.Routine := mRoot.GetValue<string>('routine', '');
  ARoutine.StartLine := mRoot.GetValue<Integer>('startLine', -1);
  ARoutine.EndLine := mRoot.GetValue<Integer>('endLine', -1);
  if mRoot.TryGetValue<TJSONArray>('kinds', mKinds) then
  begin
    for mIndex := 0 to mKinds.Count - 1 do
    begin
      if TStepFilterNames.TryKind(mKinds.Items[mIndex].Value, mKind) then
      begin
        Include(ARoutine.Kinds, mKind);
      end;
    end;
  end;
end;

class function TAtlasStepFilter.ReadCounts(AJson: TJSONValue; APatternCount: Integer;
  out ACounts: TAtlasStepCounts): Boolean;
var
  mRoot, mKinds: TJSONObject;
  mPatterns: TJSONArray;
  mKind: TStepFilterKind;
  mIndex: Integer;
begin
  ACounts := Default(TAtlasStepCounts);
  SetLength(ACounts.Patterns, APatternCount);
  for mIndex := 0 to High(ACounts.Patterns) do
  begin
    ACounts.Patterns[mIndex] := 0;
  end;
  Result := False;
  if not (AJson is TJSONObject) then
  begin
    Exit;
  end;
  mRoot := TJSONObject(AJson);
  if mRoot.GetValue<Integer>('format', 0) <> 1 then
  begin
    Exit;
  end;
  ACounts.Files := mRoot.GetValue<Integer>('files', 0);
  ACounts.Routines := mRoot.GetValue<Integer>('routines', 0);
  ACounts.Truncated := mRoot.GetValue<Boolean>('truncated', False);
  if mRoot.TryGetValue<TJSONObject>('kinds', mKinds) then
  begin
    for mKind := Low(TStepFilterKind) to High(TStepFilterKind) do
    begin
      ACounts.Kinds[mKind] := mKinds.GetValue<Integer>(TStepFilterNames.cKindNames[mKind], 0);
    end;
  end;
  if mRoot.TryGetValue<TJSONArray>('patterns', mPatterns) then
  begin
    for mIndex := 0 to High(ACounts.Patterns) do
    begin
      if (mIndex < mPatterns.Count) and (mPatterns.Items[mIndex] is TJSONNumber) then
      begin
        ACounts.Patterns[mIndex] := TJSONNumber(mPatterns.Items[mIndex]).AsInt;
      end;
    end;
  end;
  Result := True;
end;

class function TAtlasStepFilter.Verdict(const AOptions: TAtlasStepFilterOptions;
  const ARoutine: TAtlasStepRoutine): TAtlasStepVerdict;
var
  mKind: TStepFilterKind;
  mIndex: Integer;
begin
  Result := Default(TAtlasStepVerdict);
  if not AOptions.Enabled or not ARoutine.Found then
  begin
    Exit;
  end;
  for mKind := Low(TStepFilterKind) to High(TStepFilterKind) do
  begin
    if (mKind in AOptions.Kinds) and (mKind in ARoutine.Kinds) then
    begin
      Result.Kind := TAtlasStepVerdictKind.Kind;
      Result.FilterKind := mKind;
      Exit;
    end;
  end;
  mIndex := TStepFilterNames.MatchingPattern(AOptions.Patterns, ARoutine.Name);
  if mIndex >= 0 then
  begin
    Result.Kind := TAtlasStepVerdictKind.Pattern;
    Result.Pattern := AOptions.Patterns[mIndex];
  end;
end;

{ TAtlasStepFilterRun }

procedure TAtlasStepFilterRun.Start(ADepth: Integer);
begin
  FPhase := TAtlasStepFilterPhase.Stepping;
  FStartDepth := ADepth;
  FSkips := 0;
end;

procedure TAtlasStepFilterRun.Cancel;
begin
  FPhase := TAtlasStepFilterPhase.Idle;
  FSkips := 0;
end;

function TAtlasStepFilterRun.Entered(ADepth: Integer): Boolean;
begin
  Result := (FPhase = TAtlasStepFilterPhase.Stepping) and (ADepth > FStartDepth);
end;

function TAtlasStepFilterRun.AfterStep(ADepth: Integer; AFiltered: Boolean): TAtlasStepFilterAction;
begin
  Result := TAtlasStepFilterAction.Keep;
  if not Entered(ADepth) or not AFiltered or (FSkips >= TAtlasStepFilter.cMaxSkips) then
  begin
    Cancel;
    Exit;
  end;
  Inc(FSkips);
  FPhase := TAtlasStepFilterPhase.Returning;
  Result := TAtlasStepFilterAction.Return;
end;

function TAtlasStepFilterRun.AfterReturn(ADepth: Integer): TAtlasStepFilterAction;
begin
  Result := TAtlasStepFilterAction.Keep;
  // Tiefer: Haltepunkt in der übersprungenen Routine; flacher: die Ausgangsroutine ist zu Ende.
  if (FPhase <> TAtlasStepFilterPhase.Returning) or (ADepth <> FStartDepth) then
  begin
    Cancel;
    Exit;
  end;
  FPhase := TAtlasStepFilterPhase.Stepping;
  Result := TAtlasStepFilterAction.StepInto;
end;

{ TAtlasStepRoutineCache }

{ TAtlasStepFilterRunner }

procedure TAtlasStepFilterRunner.Start(ADepth: Integer);
begin
  FRun.Start(ADepth);
end;

procedure TAtlasStepFilterRunner.Cancel;
begin
  FRun.Cancel;
end;

function TAtlasStepFilterRunner.Entered(ADepth: Integer): Boolean;
begin
  Result := FRun.Entered(ADepth);
end;

function TAtlasStepFilterRunner.AfterStep(ADepth: Integer; AFiltered: Boolean): TAtlasStepFilterAction;
begin
  Result := FRun.AfterStep(ADepth, AFiltered);
end;

function TAtlasStepFilterRunner.AfterReturn(ADepth: Integer): TAtlasStepFilterAction;
begin
  Result := FRun.AfterReturn(ADepth);
end;

function TAtlasStepFilterRunner.Phase: TAtlasStepFilterPhase;
begin
  Result := FRun.Phase;
end;

constructor TAtlasStepRoutineCache.Create;
begin
  inherited Create;
  FItems := TDictionary<string, TAtlasStepRoutine>.Create;
end;

destructor TAtlasStepRoutineCache.Destroy;
begin
  FItems.Free;
  inherited;
end;

class function TAtlasStepRoutineCache.Key(const AFileName: string; ALine: Integer): string;
begin
  Result := TPathKeys.KeyOf(AFileName) + '|' + IntToStr(ALine);
end;

function TAtlasStepRoutineCache.TryGet(const AFileName: string; ALine: Integer;
  out ARoutine: TAtlasStepRoutine): Boolean;
begin
  Result := FItems.TryGetValue(Key(AFileName, ALine), ARoutine);
end;

procedure TAtlasStepRoutineCache.Add(const AFileName: string; ALine: Integer; const ARoutine: TAtlasStepRoutine);
begin
  FItems.AddOrSetValue(Key(AFileName, ALine), ARoutine);
end;

procedure TAtlasStepRoutineCache.Clear;
begin
  FItems.Clear;
end;

function TAtlasStepRoutineCache.Count: Integer;
begin
  Result := FItems.Count;
end;

end.
