/// <summary>Exception-Regeln beim Debuggen in der IDE: Dialoge und Zugang zu den geltenden Regeln.</summary>
/// <remarks>
/// Exception-Regeln beim Debuggen in der IDE (#2549 nach Meldung, #838 nach
/// Klasse und Ort). Welche Regel gilt, rechnet IAtlasExceptionRuleBook; hier stehen
/// - der Dialog „Regel nach Meldungstext“ und das Fenster „Exception-Regeln“,
/// - was die Regeln von der IDE brauchen (IAtlasExceptionRuleHost): Projektdatei
///   .atlas (TAtlasDebugHost.Team, .TeamTargetFile), Einstellungen, Server, Texte.
/// Die persönlichen Regeln (debug-ignore.json) liest und speichert
/// TAtlasIdeDebugExceptions; es meldet dafür beim Start seinen Speicher an
/// (Bind), damit diese Unit es nicht einbinden muss.
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ExceptionRules;

interface

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Contract.Exceptions,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  /// <summary>Speichert die persönlichen Regeln und meldet ASaid ('' = still).</summary>
  TAtlasExceptionRuleSave = reference to procedure(const ARules: TAtlasExceptionRuleList; const ASaid: string);

  /// <summary>Ablage der persönlichen Regeln (debug-ignore.json); ohne Bind leer.</summary>
  TAtlasExceptionRuleStore = record
    Read: TFunc<TAtlasExceptionRuleList>;
    Save: TAtlasExceptionRuleSave;
  end;

  TAtlasIdeExceptionRules = class
  private
    FDebug: TAtlasDebugContext;
    FStore: TAtlasExceptionRuleStore;
    /// <summary>Geltende Regeln; nil vor dem ersten Zugriff.</summary>
    FBook: IAtlasExceptionRuleBook;
    /// <summary>Geltende Regeln, beim ersten Zugriff angelegt.</summary>
    function Book: IAtlasExceptionRuleBook;
    /// <summary>Persönliche Regeln; leer ohne Ablage.</summary>
    function Personal: TAtlasExceptionRuleList;
    /// <summary>Speichert die persönlichen Regeln ARules; ASaid ist die Meldung dazu.</summary>
    procedure SavePersonal(const ARules: TAtlasExceptionRuleList; const ASaid: string);
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    /// <summary>Ablage der persönlichen Regeln anmelden; Default(TAtlasExceptionRuleStore) meldet sie ab.</summary>
    procedure Bind(const AStore: TAtlasExceptionRuleStore);
    /// <summary>Erste passende Regel aus APersonal und denen des Projekts nach den Schaltern; zählt ihren Treffer.
    /// </summary>
    function Decide(const APersonal: TAtlasExceptionRuleList; const AFacts: TAtlasExceptionFacts;
      out AAction: TAtlasExceptionAction): Boolean;
    /// <summary>Neue Debug-Sitzung: Treffer zurück auf 0.</summary>
    procedure SessionStarted;
    /// <summary>Persönliche Regeln mit Meldung für AClass entfernen (#2549).</summary>
    procedure RemoveMessageRules(const AClass: string);
    /// <summary>„Nur an dieser Stelle ignorieren“ als Regel (#838): Klasse in der ersten eigenen Methode nur
    /// vermerken. False ohne debug.exceptionRules oder ohne eigene Methode (dann gilt der gemerkte Ort).</summary>
    function IgnoreHere(const AClass: string; const AFrames: TAtlasDebugFrames): Boolean;
    /// <summary>Dialog „Regel nach Meldungstext“ (#2549) für AException; AIgnore schlägt „ignorieren“ vor, sonst
    /// „nur bei dieser Meldung anhalten“. True, wenn die neue Regel AException selbst fortsetzt.</summary>
    function AskMessageRule(const AException: TAtlasDebugException; AIgnore: Boolean): Boolean;
    /// <summary>Fenster „Exception-Regeln“ zeigen.</summary>
    procedure ShowWindow;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Debugger.Debug.Hosting.ExceptionMessageRule,
  Atlas.IDE.Debugger.Debug.Hosting.ExceptionRuleList,
  Atlas.IDE.Debugger.Debug.Hosting.ExceptionsTexts;

const
  /// <summary>Text je Meldung der geltenden Regeln.</summary>
  cSaid: array[TAtlasExceptionRuleSaid] of TAtlasExceptionsTextId = (
    TAtlasExceptionsTextId.DebugMessageRuleSaid, TAtlasExceptionsTextId.DebugRulePlaceSaid,
    TAtlasExceptionsTextId.DebugMessageRulesRemovedSaid, TAtlasExceptionsTextId.DebugRulesProjectOff,
    TAtlasExceptionsTextId.DebugRulesProjectFailed, TAtlasExceptionsTextId.DebugRulesProjectSaved);

type
  /// <summary>Fragen nach Klassen an die Sitzung ASession.</summary>
  TClassQuery = class(TInterfacedObject, IAtlasExceptionClassQuery)
  private
    FSession: TLspSession;
  public
    /// <summary>Fragt ASession; sie bleibt beim Aufrufer.</summary>
    constructor Create(ASession: TLspSession);
    /// <inheritdoc/>
    function Symbols(const AClass: string; ATimeoutMs: Cardinal): TArray<TAtlasSymbol>;
    /// <inheritdoc/>
    function Entries(const ASymbol: TAtlasSymbol): TArray<TAtlasHierarchyItem>;
    /// <inheritdoc/>
    function Supertypes(const AItem: TAtlasHierarchyItem): TArray<TAtlasHierarchyItem>;
  end;

  /// <summary>Die IDE für die geltenden Regeln.</summary>
  TRuleHost = class(TInterfacedObject, IAtlasExceptionRuleHost)
  private
    FOwner: TAtlasIdeExceptionRules;
  public
    /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
    constructor Create(AOwner: TAtlasIdeExceptionRules);
    /// <inheritdoc/>
    function Personal: TAtlasExceptionRuleList;
    /// <inheritdoc/>
    procedure SavePersonal(const ARules: TAtlasExceptionRuleList; const ASaid: string);
    /// <inheritdoc/>
    function ProjectText: string;
    /// <inheritdoc/>
    function ProjectFile: string;
    /// <inheritdoc/>
    procedure RefreshProject;
    /// <inheritdoc/>
    function MessageRulesOn: Boolean;
    /// <inheritdoc/>
    function PlaceRulesOn: Boolean;
    /// <inheritdoc/>
    function ClassQuery: IAtlasExceptionClassQuery;
    /// <inheritdoc/>
    function Said(ASaid: TAtlasExceptionRuleSaid; const AArgs: array of const): string;
  end;

{ TClassQuery }

constructor TClassQuery.Create(ASession: TLspSession);
begin
  inherited Create;
  FSession := ASession;
end;

function TClassQuery.Symbols(const AClass: string; ATimeoutMs: Cardinal): TArray<TAtlasSymbol>;
begin
  Result := FSession.WorkspaceSymbols(AClass, ATimeoutMs);
end;

function TClassQuery.Entries(const ASymbol: TAtlasSymbol): TArray<TAtlasHierarchyItem>;
begin
  Result := FSession.PrepareHierarchy(TAtlasHierarchyDirection.Supertypes, ASymbol.FileName, ASymbol.Line,
    ASymbol.Character);
end;

function TClassQuery.Supertypes(const AItem: TAtlasHierarchyItem): TArray<TAtlasHierarchyItem>;
begin
  Result := FSession.HierarchyChildren(TAtlasHierarchyDirection.Supertypes, AItem);
end;

{ TRuleHost }

constructor TRuleHost.Create(AOwner: TAtlasIdeExceptionRules);
begin
  inherited Create;
  FOwner := AOwner;
end;

function TRuleHost.Personal: TAtlasExceptionRuleList;
begin
  Result := FOwner.Personal;
end;

procedure TRuleHost.SavePersonal(const ARules: TAtlasExceptionRuleList; const ASaid: string);
begin
  FOwner.SavePersonal(ARules, ASaid);
end;

function TRuleHost.ProjectText: string;
begin
  Result := FOwner.FDebug.Host.Team().ExceptionRules;
end;

function TRuleHost.ProjectFile: string;
begin
  Result := FOwner.FDebug.Host.TeamTargetFile();
  if not (TAtlasSettings.Current.Enabled and TAtlasSettings.Current.TeamFile) then
  begin
    Result := '';
  end;
end;

procedure TRuleHost.RefreshProject;
begin
  FOwner.FDebug.Host.RefreshTeam();
end;

function TRuleHost.MessageRulesOn: Boolean;
begin
  Result := TAtlasDebuggerSettings.Current.DebugExceptionMessageRules;
end;

function TRuleHost.PlaceRulesOn: Boolean;
begin
  Result := TAtlasDebuggerSettings.Current.DebugExceptionRules;
end;

function TRuleHost.ClassQuery: IAtlasExceptionClassQuery;
var
  mSession: TLspSession;
begin
  Result := nil;
  mSession := FOwner.FDebug.Host.RunningSession();
  if mSession <> nil then
  begin
    Result := TClassQuery.Create(mSession);
  end;
end;

function TRuleHost.Said(ASaid: TAtlasExceptionRuleSaid; const AArgs: array of const): string;
begin
  if Length(AArgs) = 0 then
  begin
    Exit(TAtlasExceptionsStrings.Text(cSaid[ASaid]));
  end;
  Result := TAtlasExceptionsStrings.Fmt(cSaid[ASaid], AArgs);
end;

{ TAtlasIdeExceptionRules }

constructor TAtlasIdeExceptionRules.Create(ADebug: TAtlasDebugContext);
begin
  inherited Create;
  FDebug := ADebug;
end;

function TAtlasIdeExceptionRules.Book: IAtlasExceptionRuleBook;
var
  mHost: IAtlasExceptionRuleHost;
begin
  if FBook = nil then
  begin
    mHost := TRuleHost.Create(Self);
    FBook := FDebug.StopLogic.ExceptionRules.NewRuleBook(mHost);
  end;
  Result := FBook;
end;

procedure TAtlasIdeExceptionRules.Bind(const AStore: TAtlasExceptionRuleStore);
begin
  FStore := AStore;
end;

function TAtlasIdeExceptionRules.Personal: TAtlasExceptionRuleList;
begin
  Result := nil;
  if Assigned(FStore.Read) then
  begin
    Result := FStore.Read();
  end;
end;

procedure TAtlasIdeExceptionRules.SavePersonal(const ARules: TAtlasExceptionRuleList; const ASaid: string);
begin
  if Assigned(FStore.Save) then
  begin
    FStore.Save(ARules, ASaid);
  end;
end;

function TAtlasIdeExceptionRules.Decide(const APersonal: TAtlasExceptionRuleList;
  const AFacts: TAtlasExceptionFacts; out AAction: TAtlasExceptionAction): Boolean;
begin
  Result := Book.Decide(APersonal, AFacts, AAction);
end;

procedure TAtlasIdeExceptionRules.SessionStarted;
begin
  Book.SessionStarted;
end;

procedure TAtlasIdeExceptionRules.RemoveMessageRules(const AClass: string);
begin
  Book.RemoveMessageRules(AClass);
end;

function TAtlasIdeExceptionRules.IgnoreHere(const AClass: string; const AFrames: TAtlasDebugFrames): Boolean;
begin
  Result := Book.IgnoreHere(AClass, AFrames);
end;

function TAtlasIdeExceptionRules.AskMessageRule(const AException: TAtlasDebugException;
  AIgnore: Boolean): Boolean;
var
  mMode: TAtlasMessageRuleMode;
  mRule: TAtlasExceptionRule;
begin
  mMode := TAtlasMessageRuleMode.StopOnly;
  if AIgnore then
  begin
    mMode := TAtlasMessageRuleMode.Ignore;
  end;
  Result := TAtlasExceptionMessageRuleDialog.Execute(FDebug, TAtlasMessageRuleInput.Create(AException.ExceptionClass,
    AException.Message, FDebug.StopLogic.ExceptionRules.OwnUnit(AException.Frames), mMode), mRule)
    and Book.AddRule(mRule) and FDebug.StopLogic.ExceptionRules.RuleMatches(mRule,
    TAtlasExceptionFacts.Create(AException.ExceptionClass, AException.Message,
    FDebug.StopLogic.ExceptionRules.OwnRoutine(AException.Frames)));
end;

procedure TAtlasIdeExceptionRules.ShowWindow;
var
  mPersonal, mProject, mOld: TAtlasExceptionRuleList;
begin
  mOld := Book.ProjectRules;
  if TAtlasExceptionRuleListDialog.Execute(FDebug, Book.All, Book.Hits,
    procedure
    begin
      FDebug.Host.OpenTeamFile();
    end, mPersonal, mProject) then
  begin
    // Zuerst die persönlichen Regeln: SaveProject meldet über denselben Weg und liest sie neu.
    SavePersonal(mPersonal, TAtlasExceptionsStrings.Fmt(TAtlasExceptionsTextId.DebugRulesSaid,
      [Length(mPersonal)]));
    if not FDebug.StopLogic.ExceptionRules.SameRules(mOld, mProject) then
    begin
      Book.SaveProject(mProject);
    end;
  end;
end;

end.
