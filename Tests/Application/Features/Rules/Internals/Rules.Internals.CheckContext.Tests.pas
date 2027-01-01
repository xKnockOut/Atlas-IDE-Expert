unit Rules.Internals.CheckContext.Tests;

// Lauf der Prüfregeln über das Umfeld eines Dokuments (TRuleCheckContext): Felder kommen im Regelumfeld an,
// SharedFindings legt im Memo ab, CachedFindings rechnet nur ohne Memo selbst.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TRuleCheckContextTests = class
  public
    [Test]
    procedure WithoutRulesGivesNothing;
    /// <summary>Unit-Name aus dem relativen Pfad, Dateiname und Live erreichen die Regel.</summary>
    [Test]
    procedure PassesContextToRules;
    /// <summary>Inaktive Zweige erreichen die Regeln auch im Editor, nicht nur bei --check.</summary>
    [Test]
    procedure PassesInactiveBranchesToRules;
    /// <summary>Projekt und Dienste des Umfelds für eine Prüfung wie bei --check (#2585).</summary>
    [Test]
    procedure ProjectTakesTheContext;
    [Test]
    procedure SharedFindingsFillMemo;
    [Test]
    procedure SharedFindingsWithoutMemoRuns;
    [Test]
    procedure CachedFindingsWithoutMemoRuns;
    /// <summary>Mit Memo, aber ohne abgelegte Treffer und ohne laufenden Lauf: kein eigener Lauf.</summary>
    [Test]
    procedure CachedFindingsWithEmptyMemoGivesNothing;
    /// <summary>Umfeld vom Anbieter; ohne Anbieter oder bei False die Vorgaben.</summary>
    [Test]
    procedure LookupGivesProviderContext;
    /// <summary>Korrektur, die die .dproj mit ändert: Hat Delphi die .dproj seit dem Lauf umgeschrieben, rechnet
    /// SharedFindings neu, und CachedFindings gibt nichts (Handtest 09.12.2026: kaputte ProjC.dproj).</summary>
    [Test]
    procedure StaleOtherFileIsComputedAgain;
    /// <summary>Befund-Cache (#3957): SharedFindings fragt die Ablage; sie bekommt je Treffer nur die Befunde der
    /// Regeln, die neu rechnen.</summary>
    [Test]
    procedure StoreRunsOnlyRulesOfTheHit;
    [Test]
    procedure StoreGivesFindingsWithoutRun;
    /// <summary>Ein Teil der Regeln meldet keinen Zwischenstand: Die übrigen Befunde sähen sonst behoben aus.</summary>
    [Test]
    procedure PartOfRulesGivesNoInterim;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Findings.Contract.Memo,
  Atlas.Common.Findings.Providers.Memo,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Checks.Memory,
  Atlas.Common.Projects.Contract.Group,
  Rules.Contract,
  Rules.Contract.CheckContext,
  Rules.Internals.CheckContext,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Severity.Contract;

const
  cText = 'unit Haupt;' + #13#10 + 'interface' + #13#10 + 'implementation' + #13#10 + 'end.';

type
  /// <summary>Ein Treffer je Lauf; die Meldung nennt Unit-Name, Dateiname und Live.</summary>
  TEchoRule = class(TInterfacedObject, IRule)
  public
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

function TEchoRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('echo', TRuleSeverity.Warning, 'Echo');
end;

procedure TEchoRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  AReport.Add(TTextRange.Create(0, 0, 0, 4), AContext.UnitName + '|' + AContext.FileName + '|' +
    BoolToStr(AContext.Live, True));
end;

var
  /// <summary>Inhalt der .dproj „auf der Platte“ für TProjectRule.</summary>
  ProjectOnDisk: string;

type
  /// <summary>Ein Treffer mit Korrektur in P.dproj; BaseText und Meldung nennen den gelesenen Text.</summary>
  TProjectRule = class(TInterfacedObject, IRule)
  public
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

function TProjectRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('projekt', TRuleSeverity.Warning, 'Projekt');
end;

procedure TProjectRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mBytes: TBytes;
  mFix: TRuleFix;
  mOther: TRuleFileEdits;
begin
  Assert.IsTrue(AContext.ReadFile('C:\P\P.dproj', mBytes));
  mOther := Default(TRuleFileEdits);
  mOther.FileName := 'C:\P\P.dproj';
  mOther.Edits := [TTextEdit.Create(TTextRange.Create(0, 0, 0, 1), 'x')];
  mOther.BaseText := TEncoding.UTF8.GetString(mBytes);
  mFix := TRuleFix.Create('Korrektur', [TTextEdit.Create(TTextRange.Create(0, 0, 0, 1), 'u')]);
  mFix.OtherFiles := [mOther];
  AReport.Add(TTextRange.Create(0, 0, 0, 4), mOther.BaseText, [mFix]);
end;

function ProjectContext(const AMemo: IRuleFindingsMemo): TRuleCheckContext;
var
  mRule: IRule;
begin
  mRule := TProjectRule.Create;
  Result := Default(TRuleCheckContext);
  Result.Rules := [mRule];
  Result.Settings := TServerSettings.Default;
  Result.FileName := 'C:\P\P.dpr';
  Result.Memo := AMemo;
  Result.ReadFile :=
    function(const AFileName: string; out AData: TBytes): Boolean
    begin
      AData := TEncoding.UTF8.GetBytes(ProjectOnDisk);
      Result := True;
    end;
end;

function Context(const AMemo: IRuleFindingsMemo): TRuleCheckContext;
var
  mRule: IRule;
begin
  mRule := TEchoRule.Create;
  Result := Default(TRuleCheckContext);
  Result.Rules := [mRule];
  Result.Settings := TServerSettings.Default;
  Result.RelativePath := 'Quelle/Haupt.pas';
  Result.FileName := 'C:\P\Quelle\Haupt.pas';
  Result.Live := True;
  Result.Memo := AMemo;
end;

type
  /// <summary>Ein Treffer je Lauf unter der Kennung aus dem Konstruktor. Liest angeblich andere Dateien: Davor meldet
  /// die Engine den Zwischenstand.</summary>
  TNamedRule = class(TInterfacedObject, IRule, IRuleCrossFile)
  private
    FId: string;
  public
    constructor Create(const AId: string);
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    function ReadsOtherFiles(const AContext: TRuleContext): Boolean;
  end;

  /// <summary>Ablage, die einen Treffer AHit vorgibt und merkt, was der Lauf dazu liefert; bei Complete fragt sie die
  /// Regeln nicht.</summary>
  TFakeStore = class(TInterfacedObject, IFindingsStore)
  private
    FHit: TFindingsCacheHit;
  public
    constructor Create(AHit: TFindingsCacheHit);
    function Obtain(const AFileName, AText: string; const ARun: TFindingsRun): TArray<TRuleFinding>;
  end;

constructor TNamedRule.Create(const AId: string);
begin
  inherited Create;
  FId := AId;
end;

function TNamedRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(FId, TRuleSeverity.Warning, FId);
end;

procedure TNamedRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  AReport.Add(TTextRange.Create(0, 0, 0, 4), 'aus dem Lauf');
end;

function TNamedRule.ReadsOtherFiles(const AContext: TRuleContext): Boolean;
begin
  Result := True;
end;

constructor TFakeStore.Create(AHit: TFindingsCacheHit);
begin
  inherited Create;
  FHit := AHit;
end;

function TFakeStore.Obtain(const AFileName, AText: string; const ARun: TFindingsRun): TArray<TRuleFinding>;
var
  mFinding: TRuleFinding;
begin
  if FHit <> TFindingsCacheHit.Complete then
  begin
    Result := ARun(FHit);
    Exit;
  end;
  mFinding := Default(TRuleFinding);
  mFinding.RuleId := 'ablage';
  mFinding.Message := AFileName;
  Result := TArray<TRuleFinding>.Create(mFinding);
end;

/// <summary>Umfeld mit einer unit-lokalen und zwei projektweiten Regeln und der Ablage AStore.</summary>
function StoreContext(const AStore: IFindingsStore): TRuleCheckContext;
var
  mHull, mDeclarations, mBodies: IRule;
  mMemo: IRuleFindingsMemo;
begin
  mMemo := TRuleFindingsMemo.Create;
  mHull := TNamedRule.Create('empty-except');
  mDeclarations := TNamedRule.Create('deprecated-symbol');
  mBodies := TNamedRule.Create('unused-public-member');
  Result := Context(mMemo);
  Result.Rules := TArray<IRule>.Create(mHull, mDeclarations, mBodies);
  Result.Store := AStore;
end;

/// <summary>Kennungen der Treffer von SharedFindings mit einer Ablage, die AHit vorgibt, mit Komma.</summary>
function RulesAt(AHit: TFindingsCacheHit): string;
var
  mStore: IFindingsStore;
  mFinding: TRuleFinding;
  mTree: TSyntaxTree;
begin
  Result := '';
  mStore := TFakeStore.Create(AHit);
  mTree := TSyntaxTreeCache.Parse(cText);
  try
    for mFinding in StoreContext(mStore).SharedFindings(cText, mTree, nil) do
    begin
      Result := Result + mFinding.RuleId + ',';
    end;
  finally
    mTree.Free;
  end;
end;

{ TRuleCheckContextTests }

procedure TRuleCheckContextTests.StoreRunsOnlyRulesOfTheHit;
begin
  Assert.AreEqual('deprecated-symbol,empty-except,unused-public-member,', RulesAt(TFindingsCacheHit.None));
  Assert.AreEqual('deprecated-symbol,unused-public-member,', RulesAt(TFindingsCacheHit.UnitOnly));
  Assert.AreEqual('unused-public-member,', RulesAt(TFindingsCacheHit.BodiesOnly));
end;

procedure TRuleCheckContextTests.StoreGivesFindingsWithoutRun;
begin
  Assert.AreEqual('ablage,', RulesAt(TFindingsCacheHit.Complete));
end;

/// <summary>Zahl der Zwischenstände von SharedFindings mit einer Ablage, die AHit vorgibt.</summary>
function InterimsAt(AHit: TFindingsCacheHit): Integer;
var
  mStore: IFindingsStore;
  mContext: TRuleCheckContext;
  mTree: TSyntaxTree;
  mCount: Integer;
begin
  mCount := 0;
  mStore := TFakeStore.Create(AHit);
  mContext := StoreContext(mStore);
  mContext.Interim :=
    procedure(const AFindings: TArray<TRuleFinding>)
    begin
      Inc(mCount);
    end;
  mTree := TSyntaxTreeCache.Parse(cText);
  try
    mContext.SharedFindings(cText, mTree, nil);
  finally
    mTree.Free;
  end;
  Result := mCount;
end;

procedure TRuleCheckContextTests.PartOfRulesGivesNoInterim;
begin
  Assert.IsTrue(InterimsAt(TFindingsCacheHit.None) > 0, 'mit allen Regeln');
  Assert.AreEqual(0, InterimsAt(TFindingsCacheHit.BodiesOnly));
end;

procedure TRuleCheckContextTests.WithoutRulesGivesNothing;
var
  mContext: TRuleCheckContext;
  mTree: TSyntaxTree;
begin
  mContext := Context(nil);
  mContext.Rules := nil;
  mTree := TSyntaxTreeCache.Parse(cText);
  try
    Assert.AreEqual(0, Integer(Length(mContext.Findings(cText, mTree))));
  finally
    mTree.Free;
  end;
end;

procedure TRuleCheckContextTests.PassesInactiveBranchesToRules;
const
  cSource =
    'unit Haupt;'#13#10 +
    'interface'#13#10 +
    '{$IFDEF FPC}'#13#10 +
    'procedure Nur;'#13#10 +
    '{$ENDIF}'#13#10 +
    'implementation'#13#10 +
    'end.';
var
  mTree: TSyntaxTree;
  mRanges: TArray<TTextRange>;
begin
  mTree := TSyntaxTreeCache.ParseFile('', cSource, nil);
  try
    mRanges := Context(nil).RuleContext(cSource, mTree).InactiveRanges;
  finally
    mTree.Free;
  end;
  Assert.AreEqual(1, Integer(Length(mRanges)));
  Assert.IsTrue(mRanges[0].Contains(TTextPosition.Create(3, 0)), 'Zeile im FPC-Zweig');
end;

procedure TRuleCheckContextTests.PassesContextToRules;
var
  mFindings: TArray<TRuleFinding>;
  mTree: TSyntaxTree;
begin
  mTree := TSyntaxTreeCache.Parse(cText);
  try
    mFindings := Context(nil).Findings(cText, mTree);
  finally
    mTree.Free;
  end;
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('echo', mFindings[0].RuleId);
  Assert.AreEqual('Haupt|C:\P\Quelle\Haupt.pas|True', mFindings[0].Message);
end;

procedure TRuleCheckContextTests.ProjectTakesTheContext;
var
  mContext: TRuleCheckContext;
  mProject: TCheckProject;
begin
  mContext := Default(TRuleCheckContext);
  mContext.Application := TApplicationKind.Console;
  mContext.ProjectName := 'Dienst';
  mContext.AutoCreateForms := ['Form1'];
  mContext.ProjectMainSource := 'C:\P\Dienst.dpr';
  mContext.Services.Memory := TCheckRunMemory.Create;
  mProject := mContext.Project('C:\P\Haupt.pas');
  Assert.AreEqual('C:\P\Haupt.pas', mProject.FileName);
  Assert.AreEqual(Ord(TApplicationKind.Console), Ord(mProject.Application));
  Assert.AreEqual('Dienst', mProject.Name);
  Assert.AreEqual('Form1', mProject.AutoCreateForms[0]);
  Assert.AreEqual('C:\P\Dienst.dpr', mProject.ProjectMainSource);
  Assert.AreSame(mContext.Services.Memory, mProject.Services.Memory);
end;

procedure TRuleCheckContextTests.SharedFindingsFillMemo;
var
  mMemo: IRuleFindingsMemo;
  mFindings, mStored: TArray<TRuleFinding>;
  mTree: TSyntaxTree;
begin
  mMemo := TRuleFindingsMemo.Create;
  mTree := TSyntaxTreeCache.Parse(cText);
  try
    mFindings := Context(mMemo).SharedFindings(cText, mTree, nil);
  finally
    mTree.Free;
  end;
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.IsTrue(mMemo.TryGet('C:\P\Quelle\Haupt.pas', cText, mStored));
  Assert.AreEqual(1, Integer(Length(mStored)));
  Assert.AreEqual('echo', mStored[0].RuleId);
end;

procedure TRuleCheckContextTests.SharedFindingsWithoutMemoRuns;
var
  mFindings: TArray<TRuleFinding>;
  mTree: TSyntaxTree;
begin
  mTree := TSyntaxTreeCache.Parse(cText);
  try
    mFindings := Context(nil).SharedFindings(cText, mTree, nil);
  finally
    mTree.Free;
  end;
  Assert.AreEqual(1, Integer(Length(mFindings)));
end;

procedure TRuleCheckContextTests.CachedFindingsWithoutMemoRuns;
var
  mFindings: TArray<TRuleFinding>;
  mTree: TSyntaxTree;
  mFound: Boolean;
begin
  mTree := TSyntaxTreeCache.Parse(cText);
  try
    mFound := Context(nil).CachedFindings(cText, mTree, nil, mFindings);
  finally
    mTree.Free;
  end;
  Assert.IsTrue(mFound);
  Assert.AreEqual(1, Integer(Length(mFindings)));
end;

procedure TRuleCheckContextTests.CachedFindingsWithEmptyMemoGivesNothing;
var
  mMemo: IRuleFindingsMemo;
  mFindings: TArray<TRuleFinding>;
  mTree: TSyntaxTree;
  mFound: Boolean;
begin
  mMemo := TRuleFindingsMemo.Create;
  mTree := TSyntaxTreeCache.Parse(cText);
  try
    mFound := Context(mMemo).CachedFindings(cText, mTree, nil, mFindings);
  finally
    mTree.Free;
  end;
  Assert.IsFalse(mFound);
  Assert.AreEqual(0, Integer(Length(mFindings)));
end;

procedure TRuleCheckContextTests.LookupGivesProviderContext;
var
  mContext: TRuleCheckContext;
  mAnswer: Boolean;
  mProvider: TRuleContextProvider;
begin
  mAnswer := True;
  mProvider :=
    function(const AUri: string; out AResult: TRuleCheckContext): Boolean
    begin
      AResult := Default(TRuleCheckContext);
      AResult.RelativePath := AUri;
      Result := mAnswer;
    end;
  Assert.IsTrue(TRuleContexts.Lookup(mProvider, 'A.pas', mContext));
  Assert.AreEqual('A.pas', mContext.RelativePath);
  mAnswer := False;
  Assert.IsFalse(TRuleContexts.Lookup(mProvider, 'A.pas', mContext));
  Assert.AreEqual('', mContext.RelativePath);
  Assert.IsFalse(TRuleContexts.Lookup(nil, 'A.pas', mContext));
  Assert.AreEqual('', mContext.RelativePath);
end;

procedure TRuleCheckContextTests.StaleOtherFileIsComputedAgain;
var
  mMemo: IRuleFindingsMemo;
  mContext: TRuleCheckContext;
  mFindings: TArray<TRuleFinding>;
  mTree: TSyntaxTree;
  mFound: Boolean;
begin
  mMemo := TRuleFindingsMemo.Create;
  mContext := ProjectContext(mMemo);
  mTree := TSyntaxTreeCache.Parse(cText);
  try
    ProjectOnDisk := 'alt';
    mFindings := mContext.SharedFindings(cText, mTree, nil);
    Assert.AreEqual('alt', mFindings[0].Message);
    Assert.IsTrue(mContext.CachedFindings(cText, mTree, nil, mFindings));
    // Delphi schreibt die .dproj um: Die abgelegte Korrektur bezieht sich auf den alten Text.
    ProjectOnDisk := 'neu';
    mFound := mContext.CachedFindings(cText, mTree, nil, mFindings);
    Assert.IsFalse(mFound);
    Assert.AreEqual(0, Integer(Length(mFindings)));
    mFindings := mContext.SharedFindings(cText, mTree, nil);
    Assert.AreEqual('neu', mFindings[0].Message);
    Assert.AreEqual('neu', mFindings[0].Fixes[0].OtherFiles[0].BaseText);
    // Neu gerechnet liegt im Memo: Die Glühbirne bekommt die Korrektur wieder.
    Assert.IsTrue(mContext.CachedFindings(cText, mTree, nil, mFindings));
    Assert.AreEqual('neu', mFindings[0].Message);
  finally
    mTree.Free;
    ProjectOnDisk := '';
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TRuleCheckContextTests);

end.
