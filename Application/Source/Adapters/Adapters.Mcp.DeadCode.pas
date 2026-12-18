/// <summary>Adapter zwischen Mcp und Rules: find_unused_code holt die Regeln für ungenutzten Code.</summary>
/// <remarks>
/// Host-Adapter zwischen Mcp und Rules: find_unused_code holt die Regeln für ungenutzten Code über IMcpDeadCode, Rules
/// bietet sie über IRuleDeadCode an. Erzeugt nur in Shell.Composition.*; kennt nur die beiden Contracts.</remarks>
unit Adapters.Mcp.DeadCode;

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Findings.Contract,
  Mcp.Contract.DeadCode,
  Rules.Contract.Api;

type
  TMcpDeadCodeAdapter = class(TInterfacedObject, IMcpDeadCode)
  private
    FDeadCode: IRuleDeadCode;
  public
    /// <summary>Adapter um die Regeln ADeadCode für ungenutzten Code.</summary>
    constructor Create(const ADeadCode: IRuleDeadCode);
    /// <inheritdoc/>
    function RuleIds: TArray<string>;
    /// <inheritdoc/>
    function Available: Boolean;
    /// <inheritdoc/>
    function Complete(out AReason: string): Boolean;
    /// <inheritdoc/>
    function ReadText(const AFileName: string; out AText: string): Boolean;
    /// <inheritdoc/>
    function Check(const AFileName, ARelativePath, AText: string; const ASettings: TServerSettings):
      TArray<TRuleFinding>;
  end;

implementation

{ TMcpDeadCodeAdapter }

constructor TMcpDeadCodeAdapter.Create(const ADeadCode: IRuleDeadCode);
begin
  inherited Create;
  FDeadCode := ADeadCode;
end;

function TMcpDeadCodeAdapter.RuleIds: TArray<string>;
begin
  Result := FDeadCode.RuleIds;
end;

function TMcpDeadCodeAdapter.Available: Boolean;
begin
  Result := FDeadCode.Available;
end;

function TMcpDeadCodeAdapter.Complete(out AReason: string): Boolean;
begin
  Result := FDeadCode.Complete(AReason);
end;

function TMcpDeadCodeAdapter.ReadText(const AFileName: string; out AText: string): Boolean;
begin
  Result := FDeadCode.ReadText(AFileName, AText);
end;

function TMcpDeadCodeAdapter.Check(const AFileName, ARelativePath, AText: string;
  const ASettings: TServerSettings): TArray<TRuleFinding>;
begin
  Result := FDeadCode.Check(AFileName, ARelativePath, AText, ASettings);
end;

end.
