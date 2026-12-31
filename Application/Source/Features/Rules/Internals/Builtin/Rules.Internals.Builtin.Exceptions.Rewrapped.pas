/// <summary>Regel exception-rewrapped: neue Ausnahme verliert die gefangene.</summary>
/// <remarks>
/// Regel exception-rewrapped aus Rules.Internals.Builtin.Exceptions (#3919); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Exceptions.Rewrapped;

interface

uses
  Rules.Contract;

type
  TExceptionRewrappedRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Localization.Texts,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Exceptions.Shared;

{ TExceptionRewrappedRule }
function TExceptionRewrappedRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cExceptionRewrappedRuleId, TRuleSeverity.Hint,
    cTexts[TExceptionsText.RewrappedTitle].Text);
end;

procedure TExceptionRewrappedRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mTokens: TTokens;
  mHandlers: TArray<THandler>;
  mHandler: THandler;
  mIndex, mClass: Integer;
  mMessage: string;
  mHandlersRead: Boolean;
begin
  if (AContext.Tree = nil) or not ContainsText(AContext.Text, 'raise') then
  begin
    Exit;
  end;
  mTokens := AContext.Tree.Tokens;
  mHandlers := nil;
  mHandlersRead := False;
  for mIndex := 0 to High(mTokens) do
  begin
    if not mTokens[mIndex].IsKeyword('raise') then
    begin
      Continue;
    end;
    if not mHandlersRead then
    begin
      mHandlers := Handlers(mTokens);
      mHandlersRead := True;
      if mHandlers = nil then
      begin
        Exit;
      end;
    end;
    if not RewrappedRaise(mTokens, mHandlers, mIndex, mHandler, mClass) then
    begin
      Continue;
    end;
    mMessage := cTexts[TExceptionsText.Rewrapped].Fmt([mHandler.Name, mHandler.TypeName, mHandler.Name]);
    // generic-exception-raised tritt an dieser Stelle zurück; die Meldung nennt beides.
    if SameText(mTokens[mClass].Text, 'Exception') then
    begin
      mMessage := mMessage + cTexts[TExceptionsText.RewrappedGeneric].Text;
    end;
    AReport.Add(RangeOf(mTokens, mIndex, mClass), mMessage, TRuleConfidence.Medium);
  end;
end;

end.
