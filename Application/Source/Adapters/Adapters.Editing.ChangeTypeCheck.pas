/// <summary>Prüfung nach „Typ ändern“ (#2153) mit den Regeln „Compiler vorab“.</summary>
/// <remarks>Host-Rolle Adapters: setzt IChangeTypeCheck aus Editing.Contract.ChangeType mit den Prüfungen von Rules
/// um.</remarks>
unit Adapters.Editing.ChangeTypeCheck;

interface

uses
  Atlas.Common.Findings.Contract,
  Editing.Contract.ChangeType,
  Rules.Contract.CheckContext,
  Rules.Contract.Checks;

type
  /// <summary>Treffer der Regeln „Compiler vorab“, die der neue Text hat und der alte nicht.</summary>
  TChangeTypeCheckAdapter = class(TInterfacedObject, IChangeTypeCheck)
  private
    FContextFor: TRuleContextProvider;
    FSelection: IRuleSelection;
    FChecks: IRuleChecks;
    /// <summary>Treffer der Regeln aus AContext für AText.</summary>
    function FindingsOf(const AContext: TRuleCheckContext; const AText: string): TArray<TRuleFinding>;
    /// <summary>AContext nur mit den Regeln „Compiler vorab“ im Profil strict (auch narrowing-assignment);
    /// Einstellungen je Regel gelten weiter. False ohne solche Regeln.</summary>
    function NarrowToCompiler(var AContext: TRuleCheckContext): Boolean;
    /// <summary>Treffer für ANewText, die es für AOldText nicht gab (je Regel und Meldung gezählt).</summary>
    function AddedFindings(const AContext: TRuleCheckContext;
      const AOldText, ANewText: string): TArray<TChangeTypeFinding>;
  public
    /// <summary>Prüfung mit AChecks; Regelumfeld über AContextFor (nil = keine Prüfung), Regeln aus
    /// ASelection.</summary>
    constructor Create(const AContextFor: TRuleContextProvider; const ASelection: IRuleSelection;
      const AChecks: IRuleChecks);
    /// <inheritdoc/>
    function NewFindings(const AFileName, AOldText, ANewText: string): TArray<TChangeTypeFinding>;
  end;

implementation

uses
  System.Generics.Collections,
  System.SysUtils,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache;

/// <summary>Schlüssel eines Treffers ohne Zeile: Verschobene Zeilen gelten als derselbe Treffer.</summary>
function FindingKey(const AFinding: TRuleFinding): string;
begin
  Result := LowerCase(AFinding.RuleId) + #0 + AFinding.Message;
end;

{ TChangeTypeCheckAdapter }

constructor TChangeTypeCheckAdapter.Create(const AContextFor: TRuleContextProvider;
  const ASelection: IRuleSelection; const AChecks: IRuleChecks);
begin
  inherited Create;
  FContextFor := AContextFor;
  FSelection := ASelection;
  FChecks := AChecks;
end;

function TChangeTypeCheckAdapter.FindingsOf(const AContext: TRuleCheckContext; const AText: string): TArray<TRuleFinding>;
var
  mTree: TSyntaxTree;
begin
  mTree := TSyntaxTreeCache.Parse(AText);
  try
    Result := FChecks.Findings(AContext, AText, TSyntaxTree.HandleOf(mTree));
  finally
    mTree.Free;
  end;
end;

function TChangeTypeCheckAdapter.NarrowToCompiler(var AContext: TRuleCheckContext): Boolean;
begin
  AContext.Rules := FSelection.CompilerRules(AContext.Rules);
  AContext.Memo := nil;
  AContext.Settings.Profile := 'strict';
  if AContext.Settings.TestProfile <> '' then
  begin
    AContext.Settings.TestProfile := 'strict';
  end;
  Result := AContext.Rules <> nil;
end;

function TChangeTypeCheckAdapter.AddedFindings(const AContext: TRuleCheckContext;
  const AOldText, ANewText: string): TArray<TChangeTypeFinding>;
var
  mOld: TDictionary<string, Integer>;
  mFinding: TRuleFinding;
  mCount: Integer;
  mItem: TChangeTypeFinding;
begin
  Result := nil;
  mOld := TDictionary<string, Integer>.Create;
  try
    for mFinding in FindingsOf(AContext, AOldText) do
    begin
      if not mOld.TryGetValue(FindingKey(mFinding), mCount) then
      begin
        mCount := 0;
      end;
      mOld.AddOrSetValue(FindingKey(mFinding), mCount + 1);
    end;
    for mFinding in FindingsOf(AContext, ANewText) do
    begin
      if mOld.TryGetValue(FindingKey(mFinding), mCount) and (mCount > 0) then
      begin
        mOld[FindingKey(mFinding)] := mCount - 1;
        Continue;
      end;
      mItem := Default(TChangeTypeFinding);
      mItem.Line := mFinding.Range.StartPos.Line;
      mItem.Rule := mFinding.RuleId;
      mItem.Message := mFinding.Message;
      Result := Result + [mItem];
    end;
  finally
    mOld.Free;
  end;
end;

function TChangeTypeCheckAdapter.NewFindings(const AFileName, AOldText,
  ANewText: string): TArray<TChangeTypeFinding>;
var
  mContext: TRuleCheckContext;
begin
  Result := nil;
  if Assigned(FContextFor) and FContextFor(TDocumentUris.FromPath(AFileName), mContext) and
    NarrowToCompiler(mContext) then
  begin
    Result := AddedFindings(mContext, AOldText, ANewText);
  end;
end;

end.
