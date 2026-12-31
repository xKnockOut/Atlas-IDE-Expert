/// <summary>Adapter zwischen Mcp und Rules: Textprüfungen der Prüfregeln für die MCP-Werkzeuge.</summary>
/// <remarks>
/// Host-Adapter zwischen Mcp und Rules: Die MCP-Werkzeuge prüfen Texte über IMcpTextChecks, Rules bietet die
/// Prüfung über IRuleTextChecks an. Für einen Lauf über das ganze Projekt kommt der Befund-Cache aus
/// Adapters.Checks.ProjectFindings dazu (#3957), derselbe Ablauf wie in der Projektprüfung des Servers.
/// Erzeugt nur in Shell.Composition.*.</remarks>
unit Adapters.Mcp.TextChecks;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.CodeActions.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Index.Contract,
  Mcp.Contract.TextChecks,
  Rules.Contract.Api,
  Adapters.Checks.ProjectFindings;

type
  /// <summary>IMcpTextChecks über IRuleTextChecks (Rules).</summary>
  TMcpTextChecksAdapter = class(TInterfacedObject, IMcpTextChecks)
  private
    FChecks: IRuleTextChecks;
    FFindings: IProjectFindingsCache;
    /// <summary>Nummer des letzten Laufs über das Projekt.</summary>
    FRuns: Integer;
  public
    /// <summary>Adapter um die Textprüfungen AChecks der Prüfregeln. AFindings: der Befund-Cache, über den AChecks in
    /// CheckStored prüft; nil = keiner.</summary>
    constructor Create(const AChecks: IRuleTextChecks; const AFindings: IProjectFindingsCache);
    /// <inheritdoc/>
    function Check(const AFileName, ARelativePath, AText: string; const ASettings: TServerSettings):
      TArray<TRuleFinding>;
    /// <inheritdoc/>
    function BeginProject: Integer;
    /// <inheritdoc/>
    function CheckInProject(const AFileName, ARelativePath, AText: string; const ASettings: TServerSettings):
      TArray<TRuleFinding>;
    /// <inheritdoc/>
    procedure EndProject(ARun: Integer);
    /// <inheritdoc/>
    function CheckOver(const AIndex: ISymbolIndex; const ARules: TArray<string>; const AFileName, ARelativePath,
      AText: string; const ASettings: TServerSettings): TArray<TRuleFinding>;
    /// <inheritdoc/>
    function Actions(const AFileName, ARelativePath, AText: string; const ASettings: TServerSettings;
      const ARange: TTextRange): TArray<TCodeAction>;
  end;

implementation

uses
  System.SyncObjs;

{ TMcpTextChecksAdapter }

constructor TMcpTextChecksAdapter.Create(const AChecks: IRuleTextChecks; const AFindings: IProjectFindingsCache);
begin
  inherited Create;
  FChecks := AChecks;
  FFindings := AFindings;
end;

function TMcpTextChecksAdapter.Check(const AFileName, ARelativePath, AText: string;
  const ASettings: TServerSettings): TArray<TRuleFinding>;
begin
  Result := FChecks.Check(AFileName, ARelativePath, AText, ASettings);
end;

function TMcpTextChecksAdapter.BeginProject: Integer;
begin
  Result := TInterlocked.Increment(FRuns);
  if FFindings <> nil then
  begin
    FFindings.BeginRun(Result);
  end;
end;

function TMcpTextChecksAdapter.CheckInProject(const AFileName, ARelativePath, AText: string;
  const ASettings: TServerSettings): TArray<TRuleFinding>;
begin
  if FFindings <> nil then
  begin
    FFindings.Prepare;
  end;
  Result := FChecks.CheckStored(AFileName, ARelativePath, AText, ASettings);
end;

procedure TMcpTextChecksAdapter.EndProject(ARun: Integer);
begin
  if FFindings <> nil then
  begin
    FFindings.EndRun(ARun);
  end;
end;

function TMcpTextChecksAdapter.CheckOver(const AIndex: ISymbolIndex; const ARules: TArray<string>;
  const AFileName, ARelativePath, AText: string; const ASettings: TServerSettings): TArray<TRuleFinding>;
begin
  Result := FChecks.CheckOver(AIndex, ARules, AFileName, ARelativePath, AText, ASettings);
end;

function TMcpTextChecksAdapter.Actions(const AFileName, ARelativePath, AText: string;
  const ASettings: TServerSettings; const ARange: TTextRange): TArray<TCodeAction>;
begin
  Result := FChecks.Actions(AFileName, ARelativePath, AText, ASettings, ARange);
end;

end.
