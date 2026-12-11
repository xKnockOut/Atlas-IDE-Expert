unit Rules.Builtin.Unicode.InvisibleChar;

// Regel invisible-char aus Rules.Builtin.Unicode (#3096); angemeldet wird sie dort.

interface

uses
  System.SysUtils,
  Rules.Contract;

type
  TInvisibleCharRule = class(TInterfacedObject, IRule)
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

{ TInvisibleCharRule }
function TInvisibleCharRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('invisible-char', TRuleSeverity.Warning,
    cTexts[TUnicodeText.InvisibleTitle].Text);
end;

procedure TInvisibleCharRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  CheckText(TCharRule.Invisible, AContext, AReport, cTexts[TUnicodeText.Invisible].Text);
end;

end.
