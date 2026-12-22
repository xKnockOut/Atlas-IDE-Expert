/// <summary>Adapter zwischen Rules und Lsp: atlas.server.minimalCase lässt den Fall von den Prüfregeln bauen.</summary>
/// <remarks>
/// Host-Adapter zwischen Rules und Lsp: atlas.server.minimalCase fragt ILspMinimalCase; den Fall bauen die
/// Prüfregeln über IRuleMinimalCase. Erzeugt nur in Shell.Composition.*; kennt nur die beiden Contracts.</remarks>
unit Adapters.Lsp.MinimalCase;

interface

uses
  Lsp.Contract,
  Rules.Contract.Api;

type
  /// <summary>ILspMinimalCase über die API der Prüfregeln.</summary>
  TLspMinimalCaseAdapter = class(TInterfacedObject, ILspMinimalCase)
  private
    FCases: IRuleMinimalCase;
  public
    /// <summary>Adapter um den Bau minimaler Fälle ACases der Prüfregeln.</summary>
    constructor Create(const ACases: IRuleMinimalCase);
    /// <inheritdoc/>
    function Build(const ARequest: TLspMinimalCaseRequest; out AAnswer: TLspMinimalCaseAnswer;
      out AError: string): Boolean;
    /// <summary>Adapter über ACases; nil ohne.</summary>
    class function Wrap(const ACases: IRuleMinimalCase): ILspMinimalCase; static;
  end;

implementation

constructor TLspMinimalCaseAdapter.Create(const ACases: IRuleMinimalCase);
begin
  inherited Create;
  FCases := ACases;
end;

function TLspMinimalCaseAdapter.Build(const ARequest: TLspMinimalCaseRequest; out AAnswer: TLspMinimalCaseAnswer;
  out AError: string): Boolean;
var
  mRequest: TRuleMinimalCaseRequest;
  mAnswer: TRuleMinimalCaseAnswer;
begin
  mRequest := Default(TRuleMinimalCaseRequest);
  mRequest.FileName := ARequest.FileName;
  mRequest.RuleId := ARequest.RuleId;
  mRequest.Code := ARequest.Code;
  mRequest.Snippet := ARequest.Snippet;
  mRequest.Line := ARequest.Line;
  mRequest.Character := ARequest.Character;
  mRequest.Neutralize := ARequest.Neutralize;
  AAnswer := Default(TLspMinimalCaseAnswer);
  Result := FCases.Build(mRequest, mAnswer, AError);
  if not Result then
  begin
    Exit;
  end;
  AAnswer.Text := mAnswer.Text;
  AAnswer.FiresStill := mAnswer.FiresStill;
  AAnswer.Reduced := mAnswer.Reduced;
  AAnswer.Applied := Copy(mAnswer.Applied);
  AAnswer.Kept := Copy(mAnswer.Kept);
  AAnswer.Checks := mAnswer.Checks;
  AAnswer.OriginalLines := mAnswer.OriginalLines;
  AAnswer.Lines := mAnswer.Lines;
  AAnswer.FindingLine := mAnswer.FindingLine;
  AAnswer.FindingMessage := mAnswer.FindingMessage;
  AAnswer.Routine := mAnswer.Routine;
end;

class function TLspMinimalCaseAdapter.Wrap(const ACases: IRuleMinimalCase): ILspMinimalCase;
begin
  Result := nil;
  if ACases <> nil then
  begin
    Result := TLspMinimalCaseAdapter.Create(ACases);
  end;
end;

end.
