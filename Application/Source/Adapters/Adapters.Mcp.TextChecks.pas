/// <summary>Adapter zwischen Mcp und Rules: Textprüfungen der Prüfregeln für die MCP-Werkzeuge.</summary>
/// <remarks>
/// Host-Adapter zwischen Mcp und Rules: Die MCP-Werkzeuge prüfen Texte über IMcpTextChecks, Rules bietet die
/// Prüfung über IRuleTextChecks an. Erzeugt nur in Shell.Composition.*; kennt nur die beiden Contracts.</remarks>
unit Adapters.Mcp.TextChecks;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.CodeActions.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Index.Contract,
  Mcp.Contract.TextChecks,
  Rules.Contract.Api;

type
  /// <summary>IMcpTextChecks über IRuleTextChecks (Rules).</summary>
  TMcpTextChecksAdapter = class(TInterfacedObject, IMcpTextChecks)
  private
    FChecks: IRuleTextChecks;
  public
    /// <summary>Adapter um die Textprüfungen AChecks der Prüfregeln.</summary>
    constructor Create(const AChecks: IRuleTextChecks);
    /// <inheritdoc/>
    function Check(const AFileName, ARelativePath, AText: string; const ASettings: TServerSettings):
      TArray<TRuleFinding>;
    /// <inheritdoc/>
    function CheckOver(const AIndex: ISymbolIndex; const ARules: TArray<string>; const AFileName, ARelativePath,
      AText: string; const ASettings: TServerSettings): TArray<TRuleFinding>;
    /// <inheritdoc/>
    function Actions(const AFileName, ARelativePath, AText: string; const ASettings: TServerSettings;
      const ARange: TTextRange): TArray<TCodeAction>;
  end;

implementation

{ TMcpTextChecksAdapter }

constructor TMcpTextChecksAdapter.Create(const AChecks: IRuleTextChecks);
begin
  inherited Create;
  FChecks := AChecks;
end;

function TMcpTextChecksAdapter.Check(const AFileName, ARelativePath, AText: string;
  const ASettings: TServerSettings): TArray<TRuleFinding>;
begin
  Result := FChecks.Check(AFileName, ARelativePath, AText, ASettings);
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
