/// <summary>Regel bidi-control: bidirektionale Steuerzeichen im Quelltext.</summary>
/// <remarks>
/// Regel bidi-control aus Rules.Internals.Builtin.Unicode (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Unicode.BidiControl;

interface

uses
  System.SysUtils,
  Rules.Contract;

type
  TBidiControlRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  Atlas.Common.Severity.Contract,
  Rules.Internals.Registry,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Index.Contract,
  Atlas.Common.Localization.Texts,
  Rules.Internals.Builtin.Unicode.Runs;

{ TBidiControlRule }
function TBidiControlRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('bidi-control', TRuleSeverity.Error,
    cTexts[TUnicodeText.BidiTitle].Text);
end;

procedure TBidiControlRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  CheckText(TCharRule.Bidi, AContext, AReport,
    cTexts[TUnicodeText.Bidi].Text);
end;

end.
