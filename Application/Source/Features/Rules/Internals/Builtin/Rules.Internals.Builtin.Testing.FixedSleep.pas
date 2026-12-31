/// <summary>Regel dunitx-fixed-sleep: feste Wartezeit im Test.</summary>
/// <remarks>
/// Regel aus Rules.Internals.Builtin.Testing (#2408); angemeldet wird sie dort:
///   dunitx-fixed-sleep  Sleep/SleepEx/TThread.Sleep als Anweisung einer Testmethode ([Test], [TestCase], [Setup],
///                       [TearDown] …) außerhalb einer Schleife und einer anonymen Methode: Eine feste Wartezeit
///                       („bis der Hintergrund fertig ist“) ist auf einem belasteten Rechner zu kurz und auf einem
///                       schnellen verschenkt. Auf eine Bedingung warten (TWait.ForCondition aus Atlas.Testing.Wait,
///                       Setup/
///                       Vorlagen). Still: Sleep in einer Schleife mit Abbruchbedingung, in einer anonymen Methode
///                       (Arbeit eines Hilfsthreads) und in Hilfsroutinen, die keine Testmethode sind. Bewusstes
///                       Warten (Zeitgeber, Fristen) mit // lsp-ignore: dunitx-fixed-sleep und Begründung. Keine
///                       Korrektur: Welche Bedingung gilt, kennt nur der Test.
/// </remarks>
unit Rules.Internals.Builtin.Testing.FixedSleep;

interface

uses
  Rules.Contract;

const
  cDUnitXFixedSleepRuleId = 'dunitx-fixed-sleep';

type
  TDUnitXFixedSleepRule = class(TInterfacedObject, IRule)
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
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Testing.Classes,
  Atlas.Common.Localization.Texts,
  Rules.Internals.Trees;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TFixedSleepText = (Title, Duration, NoDuration);

const
  cTexts: array[TFixedSleepText] of TAtlasText = (
    (De: 'Feste Wartezeit im Test'; En: 'Fixed wait in a test'),
    (De: 'Feste Wartezeit im Test (%s ms): auf einem belasteten Rechner zu kurz, auf einem schnellen verschenkt. ' +
      'Auf eine Bedingung warten: TWait.ForCondition(...).';
     En: 'Fixed wait in a test (%s ms): too short on a loaded machine, wasted on a fast one. Wait for a condition: ' +
      'TWait.ForCondition(...).'),
    (De: 'Feste Wartezeit im Test: auf einem belasteten Rechner zu kurz, auf einem schnellen verschenkt. Auf eine ' +
      'Bedingung warten: TWait.ForCondition(...).';
     En: 'Fixed wait in a test: too short on a loaded machine, wasted on a fast one. Wait for a condition: ' +
      'TWait.ForCondition(...).'));

{$SCOPEDENUMS OFF}

const
  // Attribute, die eine Methode zum Teil des Testablaufs machen.
  cTestAttributes: array[0..7] of string = ('Test', 'TestCase', 'NamedTestCase', 'RepeatTest', 'Setup', 'TearDown',
    'SetupFixture', 'TearDownFixture');
  // Knoten, in denen Sleep nicht als feste Wartezeit gilt: Schleifen und anonyme Methoden.
  cSilentKinds = [TSyntaxKind.WhileStatement, TSyntaxKind.RepeatStatement, TSyntaxKind.ForStatement,
    TSyntaxKind.ForInStatement, TSyntaxKind.AnonymousMethod];

type
  /// <summary>Eine Prüfung einer Datei.</summary>
  TFixedSleepCheck = class
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    /// <summary>Klasse.Methode (klein) der Testmethoden.</summary>
    FTestMethods: TDictionary<string, Boolean>;
    procedure CollectTestMethods;
    function IsSleep(ACall: TSyntaxNode): Boolean;
    function IsTestMethodCall(ACall: TSyntaxNode): Boolean;
    function DurationOf(ACall: TSyntaxNode): string;
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    destructor Destroy; override;
    procedure Run;
  end;

{ TFixedSleepCheck }

constructor TFixedSleepCheck.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
  FTestMethods := TDictionary<string, Boolean>.Create;
end;

destructor TFixedSleepCheck.Destroy;
begin
  FTestMethods.Free;
  inherited Destroy;
end;

procedure TFixedSleepCheck.CollectTestMethods;
var
  mClass: TDUnitXClass;
  mMember: TDUnitXMember;
  mName: string;
begin
  for mClass in TDUnitXClasses.Collect(FContext.Tree.Root) do
  begin
    for mMember in mClass.Members do
    begin
      if mMember.Node.Kind <> TSyntaxKind.RoutineHeader then
      begin
        Continue;
      end;
      for mName in cTestAttributes do
      begin
        if TDUnitXClasses.HasItem(mMember.Attributes, mName) then
        begin
          FTestMethods.AddOrSetValue(LowerCase(mClass.Name + '.' + mMember.Node.Name), True);
          Break;
        end;
      end;
    end;
  end;
end;

function TFixedSleepCheck.IsSleep(ACall: TSyntaxNode): Boolean;
var
  mCallee: TSyntaxNode;
begin
  Result := False;
  if ACall.ChildCount < 2 then
  begin
    Exit;
  end;
  mCallee := ACall[0];
  if mCallee.Kind = TSyntaxKind.Identifier then
  begin
    Result := SameText(mCallee.Name, 'Sleep') or SameText(mCallee.Name, 'SleepEx');
  end
  else if (mCallee.Kind = TSyntaxKind.MemberAccess) and (mCallee.ChildCount > 0) then
  begin
    Result := SameText(mCallee.Name, 'Sleep') and (mCallee[0].Kind = TSyntaxKind.Identifier) and
      SameText(mCallee[0].Name, 'TThread');
  end;
end;

function TFixedSleepCheck.IsTestMethodCall(ACall: TSyntaxNode): Boolean;
var
  mNode: TSyntaxNode;
begin
  Result := False;
  mNode := ACall.Parent;
  while mNode <> nil do
  begin
    if mNode.Kind in cSilentKinds then
    begin
      Exit;
    end;
    if mNode.Kind = TSyntaxKind.RoutineDecl then
    begin
      Result := FTestMethods.ContainsKey(LowerCase(mNode.Name));
      Exit;
    end;
    mNode := mNode.Parent;
  end;
end;

function TFixedSleepCheck.DurationOf(ACall: TSyntaxNode): string;
var
  mArgument: TSyntaxNode;
begin
  Result := '';
  mArgument := ACall[1];
  if mArgument.Kind = TSyntaxKind.Literal then
  begin
    Result := Copy(FContext.Text, mArgument.StartOffset + 1, mArgument.EndOffset - mArgument.StartOffset);
  end;
end;

procedure TFixedSleepCheck.Run;
var
  mCall: TSyntaxNode;
  mDuration: string;
  mMessage: string;
begin
  CollectTestMethods;
  if FTestMethods.Count = 0 then
  begin
    Exit;
  end;
  for mCall in TSyntaxNodes.OfKind(FContext.Tree.Root, TSyntaxKind.Call) do
  begin
    if not IsSleep(mCall) or not IsTestMethodCall(mCall) then
    begin
      Continue;
    end;
    mDuration := DurationOf(mCall);
    if mDuration = '' then
    begin
      mMessage := cTexts[TFixedSleepText.NoDuration].Text;
    end
    else
    begin
      mMessage := cTexts[TFixedSleepText.Duration].Fmt([mDuration]);
    end;
    FReport.Add(TTextRange.Create(mCall.StartPos, mCall.EndPos), mMessage, TRuleConfidence.High);
  end;
end;

{ TDUnitXFixedSleepRule }

function TDUnitXFixedSleepRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cDUnitXFixedSleepRuleId, TRuleSeverity.Hint, cTexts[TFixedSleepText.Title].Text);
end;

procedure TDUnitXFixedSleepRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mCheck: TFixedSleepCheck;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) or not ContainsText(AContext.Text, 'Sleep') or
    not TPascalUses.IsTestUnit(AContext.Tree.Tokens) then
  begin
    Exit;
  end;
  mCheck := TFixedSleepCheck.Create(AContext, AReport);
  try
    mCheck.Run;
  finally
    mCheck.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Testing.FixedSleep', cTexts);

end.
