unit Rules.Builtin.Unicode.BidiControl;

// Regel bidi-control aus Rules.Builtin.Unicode (#3096); angemeldet wird sie dort.

interface

uses
  System.SysUtils,
  Rules.Contract;

type
  TBidiControlRule = class(TInterfacedObject, IRule)
  public
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  Atlas.Common.Configuration.Contract,
  Rules.Registry,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Dfm.Contract,
  Atlas.Common.Dfm.FormModel,
  Rules.Derived,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Rules.Builtin.Unicode.Runs;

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
