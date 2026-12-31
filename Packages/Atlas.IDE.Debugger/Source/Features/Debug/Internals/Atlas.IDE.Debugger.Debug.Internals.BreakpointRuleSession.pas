/// <summary>Regeln der Haltepunkte mit ihrer Ablage und dem Zustand der laufenden Debug-Sitzung, ohne IDE.</summary>
/// <remarks>
/// Haltepunkt-Regeln (#864), Bestand und Sitzung:
/// - Ablage: breakpoint-rules.json im übergebenen Ordner (atomar geschrieben).
/// - Sitzung: je Regel Treffer und Scharfschaltung (TAtlasRuleState); eine Regel ohne Eintrag hat den Anfangszustand.
///   Halte, die eine Aufrufer-Bedingung übergeht (#2548), zählen über alle Regeln.
/// Die Entscheidung je Halt trifft TAtlasBreakpointRules. Haltepunkte schalten, Stapel lesen und melden macht
/// Atlas.IDE.Debugger.Debug.Hosting.BreakpointRules. Nicht threadsicher: nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.BreakpointRuleSession;

interface

uses
  System.Generics.Collections,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointRules,
  Atlas.IDE.Debugger.Debug.Internals.BreakpointRules;

type
  /// <summary>Setzt IAtlasBreakpointRuleSession um.</summary>
  TAtlasBreakpointRuleSession = class(TInterfacedObject, IAtlasBreakpointRuleSession)
  public const
    cFileName = 'breakpoint-rules.json';
  private
    FFolder: string;
    FRules: TAtlasBreakpointRuleList;
    /// <summary>Zustand je Datei und Zeile (TAtlasBreakpointRules.Key).</summary>
    FStates: TDictionary<string, TAtlasRuleState>;
    /// <summary>Halte der Sitzung, die eine Aufrufer-Bedingung übergangen hat.</summary>
    FCallerSkips: Integer;
    /// <summary>Datei der Regeln.</summary>
    function StateFile: string;
    /// <summary>Zustand der Regel ARule in dieser Sitzung; ohne Eintrag der Anfangszustand.</summary>
    function StateOf(const ARule: TAtlasBreakpointRule): TAtlasRuleState;
    /// <summary>Merkt den Zustand AState der Regel ARule.</summary>
    procedure SetState(const ARule: TAtlasBreakpointRule; const AState: TAtlasRuleState);
  public
    /// <summary>Ohne Regeln; die Ablage liegt in AFolder.</summary>
    constructor Create(const AFolder: string);
    /// <summary>Gibt die Zustände frei.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Load;
    /// <inheritdoc/>
    function Save(out AError: string): Boolean;
    /// <inheritdoc/>
    function Rules: TAtlasBreakpointRuleList;
    /// <inheritdoc/>
    function IsEmpty: Boolean;
    /// <inheritdoc/>
    function RuleAt(const AFileName: string; ALine: Integer; out ARule: TAtlasBreakpointRule): Boolean;
    /// <inheritdoc/>
    function HasCallers(const AFileName: string): Boolean;
    /// <inheritdoc/>
    procedure Put(const ARule: TAtlasBreakpointRule);
    /// <inheritdoc/>
    procedure Move(const AFileName: string; AFromLine, AToLine: Integer);
    /// <inheritdoc/>
    procedure BeginSession;
    /// <inheritdoc/>
    procedure EndSession;
    /// <inheritdoc/>
    procedure StartRule(const ARule: TAtlasBreakpointRule; ATriggerMissing: Boolean);
    /// <inheritdoc/>
    function Switches(const ARule: TAtlasBreakpointRule; out AEnabled: Boolean): Boolean;
    /// <inheritdoc/>
    function Releases(const AOld, ANew: TAtlasBreakpointRule): Boolean;
    /// <inheritdoc/>
    function TriggeredBy(const AFileName: string; ALine: Integer): TAtlasBreakpointRuleList;
    /// <inheritdoc/>
    function Arm(const ARule: TAtlasBreakpointRule): Boolean;
    /// <inheritdoc/>
    function Decide(const ARule: TAtlasBreakpointRule; const AThread: TAtlasStopThread;
      out ASkipWarn: Boolean): TAtlasRuleDecision;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Plugin.Files.DataFile,
  Atlas.Text.PathKeys;

{ TAtlasBreakpointRuleSession }

constructor TAtlasBreakpointRuleSession.Create(const AFolder: string);
begin
  inherited Create;
  FFolder := AFolder;
  FStates := TDictionary<string, TAtlasRuleState>.Create;
end;

destructor TAtlasBreakpointRuleSession.Destroy;
begin
  FreeAndNil(FStates);
  inherited Destroy;
end;

function TAtlasBreakpointRuleSession.StateFile: string;
begin
  Result := TPath.Combine(FFolder, cFileName);
end;

procedure TAtlasBreakpointRuleSession.Load;
var
  mText: string;
begin
  if not (TAtlasDataFile.TryRead(StateFile, mText) and TAtlasBreakpointRules.Parse(mText, FRules)) then
  begin
    FRules := nil;
  end;
end;

function TAtlasBreakpointRuleSession.Save(out AError: string): Boolean;
begin
  AError := '';
  Result := False;
  try
    TAtlasDataFile.Write(StateFile, TAtlasBreakpointRules.ToJson(FRules));
    Result := True;
  except
    // Ohne Datei gelten die Regeln nur bis zum Neustart.
    on E: Exception do
      AError := E.Message;
  end;
end;

function TAtlasBreakpointRuleSession.Rules: TAtlasBreakpointRuleList;
begin
  Result := Copy(FRules);
end;

function TAtlasBreakpointRuleSession.IsEmpty: Boolean;
begin
  Result := Length(FRules) = 0;
end;

function TAtlasBreakpointRuleSession.RuleAt(const AFileName: string; ALine: Integer;
  out ARule: TAtlasBreakpointRule): Boolean;
var
  mIndex: Integer;
begin
  ARule := Default(TAtlasBreakpointRule);
  mIndex := TAtlasBreakpointRules.IndexOf(FRules, AFileName, ALine);
  Result := mIndex >= 0;
  if Result then
  begin
    ARule := FRules[mIndex];
  end;
end;

function TAtlasBreakpointRuleSession.HasCallers(const AFileName: string): Boolean;
var
  mRule: TAtlasBreakpointRule;
begin
  for mRule in FRules do
  begin
    if mRule.HasCaller and TPathKeys.Same(mRule.FileName, AFileName) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

procedure TAtlasBreakpointRuleSession.Put(const ARule: TAtlasBreakpointRule);
begin
  TAtlasBreakpointRules.Put(FRules, ARule);
end;

procedure TAtlasBreakpointRuleSession.Move(const AFileName: string; AFromLine, AToLine: Integer);
var
  mFrom, mTo: string;
  mState: TAtlasRuleState;
  mOccupied: Boolean;
begin
  mOccupied := TAtlasBreakpointRules.IndexOf(FRules, AFileName, AToLine) >= 0;
  TAtlasBreakpointRules.Moved(FRules, AFileName, AFromLine, AToLine);
  // Treffer und Scharfschaltung hängen an der Zeile; eine Regel am Ziel behält ihren Zustand.
  mFrom := TAtlasBreakpointRules.Key(AFileName, AFromLine);
  mTo := TAtlasBreakpointRules.Key(AFileName, AToLine);
  if (mFrom <> mTo) and FStates.TryGetValue(mFrom, mState) then
  begin
    FStates.Remove(mFrom);
    if not mOccupied then
    begin
      FStates.AddOrSetValue(mTo, mState);
    end;
  end;
end;

function TAtlasBreakpointRuleSession.StateOf(const ARule: TAtlasBreakpointRule): TAtlasRuleState;
begin
  if not FStates.TryGetValue(TAtlasBreakpointRules.Key(ARule.FileName, ARule.Line), Result) then
  begin
    Result := TAtlasRuleState.Start(ARule);
  end;
end;

procedure TAtlasBreakpointRuleSession.SetState(const ARule: TAtlasBreakpointRule; const AState: TAtlasRuleState);
begin
  FStates.AddOrSetValue(TAtlasBreakpointRules.Key(ARule.FileName, ARule.Line), AState);
end;

procedure TAtlasBreakpointRuleSession.BeginSession;
begin
  FStates.Clear;
  FCallerSkips := 0;
end;

procedure TAtlasBreakpointRuleSession.EndSession;
begin
  FStates.Clear;
end;

procedure TAtlasBreakpointRuleSession.StartRule(const ARule: TAtlasBreakpointRule; ATriggerMissing: Boolean);
var
  mState: TAtlasRuleState;
begin
  mState := TAtlasRuleState.Start(ARule);
  mState.Armed := mState.Armed or ATriggerMissing;
  SetState(ARule, mState);
end;

function TAtlasBreakpointRuleSession.Switches(const ARule: TAtlasBreakpointRule; out AEnabled: Boolean): Boolean;
begin
  AEnabled := TAtlasBreakpointRules.ShouldBeEnabled(ARule, StateOf(ARule));
  Result := ARule.HasTrigger;
end;

function TAtlasBreakpointRuleSession.Releases(const AOld, ANew: TAtlasBreakpointRule): Boolean;
begin
  Result := AOld.HasTrigger and not ANew.HasTrigger and
    FStates.ContainsKey(TAtlasBreakpointRules.Key(AOld.FileName, AOld.Line));
end;

function TAtlasBreakpointRuleSession.TriggeredBy(const AFileName: string; ALine: Integer): TAtlasBreakpointRuleList;
var
  mRule: TAtlasBreakpointRule;
begin
  Result := nil;
  for mRule in FRules do
  begin
    if TAtlasBreakpointRules.TriggeredBy(mRule, AFileName, ALine) then
    begin
      Result := Result + [mRule];
    end;
  end;
end;

function TAtlasBreakpointRuleSession.Arm(const ARule: TAtlasBreakpointRule): Boolean;
var
  mState: TAtlasRuleState;
begin
  mState := StateOf(ARule);
  Result := TAtlasBreakpointRules.Arm(ARule, mState);
  SetState(ARule, mState);
end;

function TAtlasBreakpointRuleSession.Decide(const ARule: TAtlasBreakpointRule; const AThread: TAtlasStopThread;
  out ASkipWarn: Boolean): TAtlasRuleDecision;
var
  mState: TAtlasRuleState;
begin
  ASkipWarn := False;
  mState := StateOf(ARule);
  Result := TAtlasBreakpointRules.Decide(ARule, mState, AThread);
  SetState(ARule, mState);
  if ARule.HasCaller and (Result = TAtlasRuleDecision.Continue) then
  begin
    Inc(FCallerSkips);
    ASkipWarn := FCallerSkips = cAtlasCallerSkipWarn;
  end;
end;

end.
