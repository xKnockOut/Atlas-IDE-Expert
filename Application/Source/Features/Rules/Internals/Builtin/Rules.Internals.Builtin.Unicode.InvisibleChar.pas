/// <summary>Regel invisible-char: unsichtbare Zeichen im Quelltext.</summary>
/// <remarks>
/// Regel invisible-char aus Rules.Internals.Builtin.Unicode (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Unicode.InvisibleChar;

interface

uses
  System.SysUtils,
  Rules.Contract;

type
  TInvisibleCharRule = class(TInterfacedObject, IRule)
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
