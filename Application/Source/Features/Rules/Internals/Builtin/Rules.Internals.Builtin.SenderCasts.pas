/// <summary>Regel sender-cast-mismatch: Umwandlung von Sender passt nicht zu allen gebundenen Komponenten.</summary>
/// <remarks>
/// Regel sender-cast-mismatch (#3401, Gruppe Formulare):
///   Ein Ereignis-Handler hängt laut Formulardatei (auch geerbter Formulare) oder Zuweisung im Code an mehreren
///   Komponenten, etwa ein Button und ein Menüpunkt teilen sich OnClick. Wandelt er Sender in einen Typ um, den eine
///   gebundene Komponente nicht hat, löst Sender as T dort EInvalidCast aus, T(Sender) greift auf ein fremdes Objekt zu
///   (Fehler). Auch ein Handler an TAction.OnExecute bekommt die Aktion als Sender. Gemeldet wird nur nach bekannten
///   Bindungen und bekannten Klassen (VCL-Tabelle, Unit, Index); eine Umwandlung nach einer Bedingung, die Sender
///   nennt (if Sender is T), und ein gemeinsamer Vorfahr (TControl, TComponent, TObject) bleiben still.
///   Korrektur (nicht sicher): die Anweisung in if Sender is T then einschließen. Nur VCL: FMX hat andere Klassen
///   gleichen Namens.
/// </remarks>
unit Rules.Internals.Builtin.SenderCasts;

interface

uses
  Rules.Contract,
  Rules.Internals.Registry;

const
  cSenderCastMismatchRuleId = 'sender-cast-mismatch';

type
  TSenderCastMismatchRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>Meldet sender-cast-mismatch in ARegistry an.</summary>
procedure RegisterSenderCastRules(const ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.UnitFrameworks,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.RoutineBody,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Semantics.Ancestry,
  Atlas.Text.Lines,
  Rules.Internals.Builtin.SenderCasts.Bindings,
  Rules.Internals.Builtin.SenderCasts.Casts,
  Rules.Internals.Builtin.VclClasses,
  Rules.Internals.Derived,
  Rules.Internals.Trees,
  Atlas.Common.Severity.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen.</summary>
  TSenderCastText = (Title, AsCast, HardCast, WrapInIs);

const
  cTexts: array[TSenderCastText] of TAtlasText = (
    (De: 'Umwandlung von Sender in einen Typ, den nicht alle gebundenen Komponenten haben';
     En: 'Cast of Sender to a type that not all bound components have'),
    (De: '%s ist an %s (%s) gebunden: Sender ist dort kein %s, Sender as %s löst EInvalidCast aus.';
     En: '%s is bound to %s (%s): Sender is not a %s there, Sender as %s raises EInvalidCast.'),
    (De: '%s ist an %s (%s) gebunden: Sender ist dort kein %s, %s(Sender) greift auf ein fremdes Objekt zu.';
     En: '%s is bound to %s (%s): Sender is not a %s there, %s(Sender) accesses a foreign object.'),
    (De: 'In "if %s is %s then" einschließen';
     En: 'Wrap in "if %s is %s then"'));

{$SCOPEDENUMS OFF}

type
  /// <summary>Prüft die Handler einer Unit: Umwandlungen von Sender gegen die Bindungen der Komponenten.</summary>
  TSenderCastScan = class
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FAncestry: TAncestry;
    FUnit: TUnitIndex;
    FCasts: TSenderCasts;
    FBindings: TArray<TSenderBinding>;
    FBindingsKnown: Boolean;
    function Bindings: TArray<TSenderBinding>;
    function IsMismatch(const ABinding: TSenderBinding; const ACast: TSenderCast): Boolean;
    function FindMismatch(const ACast: TSenderCast; const AClass, AHandler: string;
      out ABinding: TSenderBinding): Boolean;
    function FixesFor(const ACast: TSenderCast; const AParam: string): TArray<TRuleFix>;
    procedure Report(const ACast: TSenderCast; const ABinding: TSenderBinding; const AParam: string);
    procedure ScanRoutine(ARoutine: TSyntaxNode);
  public
    constructor Create(const AContext: TRuleContext; AAncestry: TAncestry; const AUnit: TUnitIndex);
    destructor Destroy; override;
    procedure Run(const AReport: IRuleReport; const ARoutines: TArray<TSyntaxNode>);
  end;

constructor TSenderCastScan.Create(const AContext: TRuleContext; AAncestry: TAncestry; const AUnit: TUnitIndex);
begin
  inherited Create;
  FContext := AContext;
  FAncestry := AAncestry;
  FUnit := AUnit;
  FCasts := TSenderCasts.Create(AContext.Text, AAncestry);
end;

destructor TSenderCastScan.Destroy;
begin
  FCasts.Free;
  inherited Destroy;
end;

function TSenderCastScan.Bindings: TArray<TSenderBinding>;
begin
  if not FBindingsKnown then
  begin
    FBindings := TSenderBindings.Collect(FContext, FAncestry, FUnit);
    FBindingsKnown := True;
  end;
  Result := FBindings;
end;

// Ist die Komponente der Bindung sicher kein ACast.TypeName? Eine Komponente aus der Formulardatei hat genau ihre
// Klasse; beim Feldtyp kann sie eine Ableitung des Typs sein, die dann ein T sein könnte.
function TSenderCastScan.IsMismatch(const ABinding: TSenderBinding; const ACast: TSenderCast): Boolean;
var
  mChain: TArray<string>;
begin
  mChain := TVclClasses.ChainOf(FAncestry, ABinding.ComponentClass);
  Result := (Length(mChain) > 0) and (ACast.Chain[0] <> 'tobject') and not TVclClasses.Has(mChain, ACast.Chain[0]) and
    (ABinding.Exact or not TVclClasses.Has(ACast.Chain, mChain[0]));
end;

function TSenderCastScan.FindMismatch(const ACast: TSenderCast; const AClass, AHandler: string;
  out ABinding: TSenderBinding): Boolean;
var
  mBinding: TSenderBinding;
begin
  for mBinding in Bindings do
  begin
    if SameText(mBinding.Handler, AHandler) and
      SameText(TVclClasses.BareName(mBinding.HandlerClass), TVclClasses.BareName(AClass)) and
      IsMismatch(mBinding, ACast) then
    begin
      ABinding := mBinding;
      Exit(True);
    end;
  end;
  ABinding := Default(TSenderBinding);
  Result := False;
end;

// Korrektur: die einzeilige Anweisung in einer Anweisungsliste in if Sender is T then einschließen.
function TSenderCastScan.FixesFor(const ACast: TSenderCast; const AParam: string): TArray<TRuleFix>;
var
  mStatement: TSyntaxNode;
  mPosition: TTextPosition;
  mText: string;
begin
  Result := nil;
  mStatement := ACast.Statement;
  if (mStatement = nil) or not TRoutineBody.InList(mStatement) or
    (mStatement.StartPos.Line <> mStatement.EndPos.Line) then
  begin
    Exit;
  end;
  mPosition := mStatement.StartPos;
  mText := 'if ' + AParam + ' is ' + ACast.TypeName + ' then' + TTextLines.LineBreakOf(FContext.Text) +
    TTextLines.IndentOf(FContext.Text, mPosition.Line) + '  ';
  Result := [TRuleFix.Create(cTexts[TSenderCastText.WrapInIs].Fmt([AParam, ACast.TypeName]),
    [TTextEdit.Create(TTextRange.Create(mPosition, mPosition), mText)], False)];
end;

procedure TSenderCastScan.Report(const ACast: TSenderCast; const ABinding: TSenderBinding; const AParam: string);
var
  mText: TAtlasText;
  mSeverity: TRuleSeverity;
begin
  mText := cTexts[TSenderCastText.AsCast];
  mSeverity := TRuleSeverity.Default;
  if ACast.Hard then
  begin
    mText := cTexts[TSenderCastText.HardCast];
    mSeverity := TRuleSeverity.Error;
  end;
  FReport.AddWithSeverity(TTextRange.Create(ACast.Node.StartPos, ACast.Node.EndPos),
    mText.Fmt([ABinding.Handler, ABinding.Component, ABinding.ComponentClass, ACast.TypeName, ACast.TypeName]),
    mSeverity, FixesFor(ACast, AParam));
end;

procedure TSenderCastScan.ScanRoutine(ARoutine: TSyntaxNode);
var
  mParam, mClass, mHandler: string;
  mDot: Integer;
  mCast: TSenderCast;
  mBinding: TSenderBinding;
begin
  mDot := LastDelimiter('.', ARoutine.Name);
  mParam := TSenderCasts.SenderParam(ARoutine);
  if (mDot < 2) or (mParam = '') then
  begin
    Exit;
  end;
  mClass := Copy(ARoutine.Name, 1, mDot - 1);
  mHandler := Copy(ARoutine.Name, mDot + 1, MaxInt);
  for mCast in FCasts.Unguarded(ARoutine, mParam) do
  begin
    if FindMismatch(mCast, mClass, mHandler, mBinding) then
    begin
      Report(mCast, mBinding, mParam);
    end;
  end;
end;

procedure TSenderCastScan.Run(const AReport: IRuleReport; const ARoutines: TArray<TSyntaxNode>);
var
  mRoutine: TSyntaxNode;
begin
  FReport := AReport;
  for mRoutine in ARoutines do
  begin
    ScanRoutine(mRoutine);
  end;
end;

{ TSenderCastMismatchRule }

function TSenderCastMismatchRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cSenderCastMismatchRuleId, TRuleSeverity.Warning,
    cTexts[TSenderCastText.Title].Text);
end;

procedure TSenderCastMismatchRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mCache: IRuleDerivedCache;
  mAncestry: TAncestry;
  mScan: TSenderCastScan;
  mUnit: TUnitIndex;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) or
    (TUnitFrameworks.OfUses(TPascalUses.UsedUnits(AContext.Tree.Tokens)) <> TUnitFramework.Vcl) then
  begin
    Exit;
  end;
  mCache := TRuleDerived.Open(AContext);
  mUnit := TRuleDerived.UnitIndex(mCache, AContext);
  mAncestry := TAncestry.Create(AContext.Index, mUnit);
  try
    mScan := TSenderCastScan.Create(AContext, mAncestry, mUnit);
    try
      mScan.Run(AReport, TRuleDerived.Routines(mCache, AContext));
    finally
      mScan.Free;
    end;
  finally
    mAncestry.Free;
  end;
end;

procedure RegisterSenderCastRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TSenderCastMismatchRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.SenderCasts', cTexts);

end.
