unit Atlas.IDE.VersionControl.LineChanges.Internals.Comparison.Tests;

// Vergleichsbasis der Änderungsmarken (#898): Wahl je Projektgruppe (merken, vergessen, unbrauchbare Ablage) und Stand
// einer Datei je Basis samt Ausweichen auf die Arbeitskopie; dazu der Anbieter für das Hosting.

interface

uses
  DUnitX.TestFramework,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Comparison,
  Atlas.IDE.VersionControl.LineChanges.Contract.Comparison,
  Atlas.IDE.VersionControl.LineChanges.Internals.Comparison;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasBaseChoicesTests = class
  private
    FChoices: TAtlasBaseChoices;
    FGroup: string;
    /// <summary>Ablage der Wahl im Testordner; entsteht erst beim Schreiben.</summary>
    FFileName: string;
    /// <summary>Anbieter mit der Ablage FFileName und der Gruppe FGroup.</summary>
    function NewProvider: IAtlasLineComparison;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure WithoutChoiceTheSettingApplies;
    [Test]
    procedure ChoiceAppliesToItsGroupOnly;
    [Test]
    procedure ChoosingTheSettingForgetsTheChoice;
    [Test]
    procedure TextRoundTrip;
    [Test]
    procedure BrokenTextLeavesNothing;
    [Test]
    procedure ProviderStoresTheChoice;
    [Test]
    procedure ProviderWithoutProjectKeepsTheChoiceForTheSession;
    [Test]
    procedure SecondIdeKeepsTheChoiceOfTheFirst;
    [Test]
    procedure BrokenFileIsReplaced;
  end;

  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLineStandsTests = class
  private
    FVcs: TObject;
    FHold: IAtlasVersionControl;
    /// <summary>Stand der Testdatei in der Basis ABase.</summary>
    function Read(const ABase: string): TAtlasLineStand;
    procedure CheckText(const AExpected: string; const AStand: TAtlasLineStand);
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure WorkingCopyReadsTheLastCommit;
    [Test]
    procedure BranchPointReadsTheOtherStand;
    [Test]
    procedure MissingBaseFallsBackToTheWorkingCopy;
    [Test]
    procedure FileMissingInBaseIsNew;
    [Test]
    [TestCase('TimedOut', 'TimedOut')]
    [TestCase('Refused', 'Failed')]
    [TestCase('LoginNeeded', 'LoginNeeded')]
    procedure SilentServerFallsBackToTheWorkingCopy(const AOutcome: string);
    [Test]
    procedure UnversionedFileHasNoStand;
    [Test]
    procedure WithoutComparisonFallsBack;
    [Test]
    [TestCase('GitCommit', 'revision:0123456789abcdef,Git,0123456')]
    [TestCase('GitWorkingCopy', 'workingCopy,Git,fedcba9')]
    [TestCase('SvnRevision', 'revision:42,Svn,r42')]
    [TestCase('SvnWorkingCopy', 'workingCopy,Svn,rfedcba9876')]
    [TestCase('SvnNewest', 'revision:HEAD,Svn,')]
    [TestCase('SvnTrunk', 'branchPoint,Svn,rfedcba9876')]
    procedure RevisionNamesTheStand(const ABase, AKind, AExpected: string);
    [Test]
    procedure RevisionOfAMissingBaseIsUnknown;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.TypInfo,
  Atlas.VersionControl.Repository.Null,
  Atlas.IDE.VersionControl.LineChanges.Providers.Comparison;

const
  cGroup = 'C:\Projekte\Kasse\Kasse.groupproj';
  cOther = 'C:\Projekte\Lager\Lager.groupproj';
  cFile = 'C:\Projekte\Kasse\Kasse.pas';
  cMain = 'develop';

type
  /// <summary>Versionsverwaltung mit festem letztem Stand und festem Stand der Basis.</summary>
  TFixedVcs = class(TAtlasNullVersionControl, IAtlasVersionControl, IAtlasVcsComparison)
  private
    FHeadOutcome: TAtlasVcsOutcome;
    FResolved: TAtlasVcsOutcome;
    FContent: TAtlasVcsOutcome;
    FMissing: Boolean;
    FMainBranch: string;
    FKind: TAtlasVcsKind;
  public
    function Kind: TAtlasVcsKind;
    function Head(out AHead: TAtlasVcsHead): TAtlasVcsOutcome;
    function FileAt(const AFileName, ARevision: string; out AContent: TBytes): TAtlasVcsOutcome;
    function ResolveBase(const ABase: TAtlasVcsBase; const AMainBranch: string;
      out AStand: TAtlasVcsBaseStand): TAtlasVcsOutcome;
    function ContentAt(const AFileName: string; const AStand: TAtlasVcsBaseStand; out AContent: TBytes;
      out AFound: Boolean): TAtlasVcsOutcome;
  end;

  /// <summary>Versionsverwaltung ohne wählbare Basis.</summary>
  TPlainVcs = class(TInterfacedObject, IAtlasVersionControl)
  public
    function Kind: TAtlasVcsKind;
    function WorkingCopy: TAtlasVcsWorkingCopy;
    function Head(out AHead: TAtlasVcsHead): TAtlasVcsOutcome;
    function Changes(out AChanges: TArray<TAtlasVcsChange>): TAtlasVcsOutcome;
    function FileAt(const AFileName, ARevision: string; out AContent: TBytes): TAtlasVcsOutcome;
    function Blame(const AFileName: string; out ALines: TArray<TAtlasVcsBlameLine>): TAtlasVcsOutcome;
    function ChangeMarker: string;
  end;

{ TFixedVcs }

function TFixedVcs.Kind: TAtlasVcsKind;
begin
  Result := FKind;
end;

function TFixedVcs.Head(out AHead: TAtlasVcsHead): TAtlasVcsOutcome;
begin
  AHead := TAtlasVcsHead.Empty;
  AHead.Revision := 'fedcba9876';
  Result := FHeadOutcome;
end;

function TFixedVcs.FileAt(const AFileName, ARevision: string; out AContent: TBytes): TAtlasVcsOutcome;
begin
  AContent := nil;
  if FHeadOutcome = TAtlasVcsOutcome.Ok then
  begin
    AContent := TEncoding.UTF8.GetBytes('letzter Stand');
  end;
  Result := FHeadOutcome;
end;

function TFixedVcs.ResolveBase(const ABase: TAtlasVcsBase; const AMainBranch: string;
  out AStand: TAtlasVcsBaseStand): TAtlasVcsOutcome;
begin
  FMainBranch := AMainBranch;
  AStand := TAtlasVcsBaseStand.Make(ABase.ToText.Replace('revision:', ''), '');
  if (FKind = TAtlasVcsKind.Svn) and (ABase.Kind = TAtlasVcsBaseKind.BranchPoint) then
  begin
    // Auf dem Hauptbranch gibt es keinen Abzweigpunkt.
    AStand.Revision := '';
  end;
  Result := FResolved;
end;

function TFixedVcs.ContentAt(const AFileName: string; const AStand: TAtlasVcsBaseStand; out AContent: TBytes;
  out AFound: Boolean): TAtlasVcsOutcome;
begin
  AContent := nil;
  AFound := (FContent = TAtlasVcsOutcome.Ok) and not FMissing;
  if AFound then
  begin
    AContent := TEncoding.UTF8.GetBytes('Stand ' + AStand.Revision);
  end;
  Result := FContent;
end;

{ TPlainVcs }

function TPlainVcs.Kind: TAtlasVcsKind;
begin
  Result := TAtlasVcsKind.Git;
end;

function TPlainVcs.WorkingCopy: TAtlasVcsWorkingCopy;
begin
  Result := TAtlasVcsWorkingCopy.Empty;
end;

function TPlainVcs.Head(out AHead: TAtlasVcsHead): TAtlasVcsOutcome;
begin
  AHead := TAtlasVcsHead.Empty;
  Result := TAtlasVcsOutcome.Failed;
end;

function TPlainVcs.Changes(out AChanges: TArray<TAtlasVcsChange>): TAtlasVcsOutcome;
begin
  AChanges := nil;
  Result := TAtlasVcsOutcome.Failed;
end;

function TPlainVcs.FileAt(const AFileName, ARevision: string; out AContent: TBytes): TAtlasVcsOutcome;
begin
  AContent := TEncoding.UTF8.GetBytes('letzter Stand');
  Result := TAtlasVcsOutcome.Ok;
end;

function TPlainVcs.Blame(const AFileName: string; out ALines: TArray<TAtlasVcsBlameLine>): TAtlasVcsOutcome;
begin
  ALines := nil;
  Result := TAtlasVcsOutcome.Failed;
end;

function TPlainVcs.ChangeMarker: string;
begin
  Result := '';
end;

{ TAtlasBaseChoicesTests }

procedure TAtlasBaseChoicesTests.SetUp;
begin
  FChoices := TAtlasBaseChoices.Create;
  FGroup := cGroup;
  FFileName := TPath.Combine(TPath.GetTempPath, 'AtlasCompareBase-' + TGUID.NewGuid.ToString.Substring(1, 8) + '.json');
end;

procedure TAtlasBaseChoicesTests.TearDown;
begin
  FreeAndNil(FChoices);
  FGroup := '';
  DeleteFile(FFileName);
  DeleteFile(FFileName + '.defekt');
  FFileName := '';
end;

function TAtlasBaseChoicesTests.NewProvider: IAtlasLineComparison;
var
  mSources: TAtlasLineComparisonSources;
begin
  mSources := Default(TAtlasLineComparisonSources);
  mSources.GroupKey :=
    function: string
    begin
      Result := FGroup;
    end;
  mSources.DefaultBase :=
    function: string
    begin
      Result := 'upstream';
    end;
  mSources.MainBranch :=
    function: string
    begin
      Result := cMain;
    end;
  mSources.FileName := FFileName;
  Result := TAtlasLineComparisonProvider.Create(mSources);
end;

procedure TAtlasBaseChoicesTests.WithoutChoiceTheSettingApplies;
begin
  Assert.AreEqual('branchPoint', FChoices.BaseOf(cGroup, 'branchPoint').ToText);
  Assert.AreEqual('workingCopy', FChoices.BaseOf(cGroup, 'unbekannt').ToText);
end;

procedure TAtlasBaseChoicesTests.ChoiceAppliesToItsGroupOnly;
begin
  FChoices.Choose(cGroup, 'workingCopy', TAtlasVcsBase.FromText('branch:Kunde/Mueller'));
  Assert.AreEqual('branch:Kunde/Mueller', FChoices.BaseOf(UpperCase(cGroup), 'workingCopy').ToText);
  Assert.AreEqual('workingCopy', FChoices.BaseOf(cOther, 'workingCopy').ToText);
end;

procedure TAtlasBaseChoicesTests.ChoosingTheSettingForgetsTheChoice;
begin
  FChoices.Choose(cGroup, 'workingCopy', TAtlasVcsBase.FromText('upstream'));
  FChoices.Choose(cGroup, 'workingCopy', TAtlasVcsBase.FromText('workingCopy'));
  Assert.AreEqual('branchPoint', FChoices.BaseOf(cGroup, 'branchPoint').ToText, 'folgt wieder der Einstellung');
end;

procedure TAtlasBaseChoicesTests.TextRoundTrip;
var
  mLoaded: TAtlasBaseChoices;
begin
  FChoices.Choose(cGroup, 'workingCopy', TAtlasVcsBase.FromText('branch:develop'));
  FChoices.Choose(cOther, 'workingCopy', TAtlasVcsBase.FromText('branchPoint'));
  mLoaded := TAtlasBaseChoices.Create;
  try
    Assert.IsTrue(mLoaded.Load(FChoices.ToText));
    Assert.AreEqual('branch:develop', mLoaded.BaseOf(cGroup, '').ToText);
    Assert.AreEqual('branchPoint', mLoaded.BaseOf(cOther, '').ToText);
    Assert.AreEqual(FChoices.ToText, mLoaded.ToText);
  finally
    mLoaded.Free;
  end;
end;

procedure TAtlasBaseChoicesTests.BrokenTextLeavesNothing;
begin
  FChoices.Choose(cGroup, 'workingCopy', TAtlasVcsBase.FromText('upstream'));
  Assert.IsFalse(FChoices.Load('{"halb'));
  Assert.AreEqual('workingCopy', FChoices.BaseOf(cGroup, 'workingCopy').ToText);
end;

procedure TAtlasBaseChoicesTests.ProviderStoresTheChoice;
begin
  NewProvider.Choose(TAtlasVcsBase.FromText('branchPoint'));
  Assert.AreEqual('branchPoint', NewProvider.Current.ToText, 'nach einem Neustart');
  FGroup := cOther;
  Assert.AreEqual('upstream', NewProvider.Current.ToText, 'andere Gruppe: Einstellung');
  Assert.AreEqual(cMain, NewProvider.MainBranch);
end;

procedure TAtlasBaseChoicesTests.ProviderWithoutProjectKeepsTheChoiceForTheSession;
var
  mProvider: IAtlasLineComparison;
begin
  FGroup := '';
  mProvider := NewProvider;
  mProvider.Choose(TAtlasVcsBase.FromText('branchPoint'));
  Assert.AreEqual('branchPoint', mProvider.Current.ToText);
  Assert.IsFalse(FileExists(FFileName), 'ohne Projekt nicht auf die Platte');
end;

procedure TAtlasBaseChoicesTests.SecondIdeKeepsTheChoiceOfTheFirst;
var
  mFirst: IAtlasLineComparison;
  mSecond: IAtlasLineComparison;
begin
  mFirst := NewProvider;
  mSecond := NewProvider;
  Assert.AreEqual('upstream', mFirst.Current.ToText);
  Assert.AreEqual('upstream', mSecond.Current.ToText, 'beide haben die leere Ablage gelesen');
  mFirst.Choose(TAtlasVcsBase.FromText('branchPoint'));
  FGroup := cOther;
  mSecond.Choose(TAtlasVcsBase.FromText('branch:develop'));
  Assert.AreEqual('branch:develop', NewProvider.Current.ToText);
  FGroup := cGroup;
  Assert.AreEqual('branchPoint', NewProvider.Current.ToText, 'nicht überschrieben');
end;

procedure TAtlasBaseChoicesTests.BrokenFileIsReplaced;
begin
  TFile.WriteAllText(FFileName, '{"halb', TEncoding.UTF8);
  NewProvider.Choose(TAtlasVcsBase.FromText('branchPoint'));
  Assert.AreEqual('branchPoint', NewProvider.Current.ToText);
end;

{ TAtlasLineStandsTests }

procedure TAtlasLineStandsTests.SetUp;
var
  mVcs: TFixedVcs;
begin
  mVcs := TFixedVcs.Create(TAtlasVcsOutcome.NoWorkingCopy);
  mVcs.FHeadOutcome := TAtlasVcsOutcome.Ok;
  mVcs.FResolved := TAtlasVcsOutcome.Ok;
  mVcs.FContent := TAtlasVcsOutcome.Ok;
  mVcs.FKind := TAtlasVcsKind.Git;
  FVcs := mVcs;
  FHold := mVcs;
end;

procedure TAtlasLineStandsTests.TearDown;
begin
  FVcs := nil;
  FHold := nil;
end;

function TAtlasLineStandsTests.Read(const ABase: string): TAtlasLineStand;
begin
  Result := TAtlasLineStands.Read(FHold, cFile, TAtlasVcsBase.FromText(ABase), cMain);
end;

procedure TAtlasLineStandsTests.CheckText(const AExpected: string; const AStand: TAtlasLineStand);
begin
  Assert.IsTrue(AStand.Outcome = TAtlasVcsOutcome.Ok);
  Assert.AreEqual(AExpected, TEncoding.UTF8.GetString(AStand.Content));
end;

procedure TAtlasLineStandsTests.WorkingCopyReadsTheLastCommit;
var
  mStand: TAtlasLineStand;
begin
  mStand := Read('workingCopy');
  CheckText('letzter Stand', mStand);
  Assert.IsFalse(mStand.Fallback);
end;

procedure TAtlasLineStandsTests.BranchPointReadsTheOtherStand;
var
  mStand: TAtlasLineStand;
begin
  mStand := Read('branchPoint');
  CheckText('Stand branchPoint', mStand);
  Assert.IsFalse(mStand.Fallback);
  Assert.AreEqual(cMain, TFixedVcs(FVcs).FMainBranch);
end;

procedure TAtlasLineStandsTests.MissingBaseFallsBackToTheWorkingCopy;
var
  mStand: TAtlasLineStand;
begin
  TFixedVcs(FVcs).FResolved := TAtlasVcsOutcome.Failed;
  mStand := Read('branch:weg');
  CheckText('letzter Stand', mStand);
  Assert.IsTrue(mStand.Fallback);
end;

procedure TAtlasLineStandsTests.FileMissingInBaseIsNew;
var
  mStand: TAtlasLineStand;
begin
  TFixedVcs(FVcs).FMissing := True;
  mStand := Read('branchPoint');
  CheckText('', mStand);
  Assert.IsFalse(mStand.Fallback);
end;

procedure TAtlasLineStandsTests.SilentServerFallsBackToTheWorkingCopy(const AOutcome: string);
var
  mStand: TAtlasLineStand;
begin
  TFixedVcs(FVcs).FContent := TAtlasVcsOutcome(GetEnumValue(TypeInfo(TAtlasVcsOutcome), AOutcome));
  mStand := Read('upstream');
  CheckText('letzter Stand', mStand);
  Assert.IsTrue(mStand.Fallback);
end;

procedure TAtlasLineStandsTests.UnversionedFileHasNoStand;
var
  mStand: TAtlasLineStand;
begin
  TFixedVcs(FVcs).FHeadOutcome := TAtlasVcsOutcome.Failed;
  mStand := Read('branchPoint');
  Assert.IsTrue(mStand.Outcome = TAtlasVcsOutcome.Failed);
  Assert.AreEqual(0, Integer(Length(mStand.Content)));
end;

procedure TAtlasLineStandsTests.WithoutComparisonFallsBack;
var
  mPlain: IAtlasVersionControl;
  mStand: TAtlasLineStand;
begin
  mPlain := TPlainVcs.Create;
  mStand := TAtlasLineStands.Read(mPlain, cFile, TAtlasVcsBase.FromText('upstream'), '');
  CheckText('letzter Stand', mStand);
  Assert.IsTrue(mStand.Fallback);
end;

procedure TAtlasLineStandsTests.RevisionNamesTheStand(const ABase, AKind, AExpected: string);
begin
  if AKind = 'Svn' then
  begin
    TFixedVcs(FVcs).FKind := TAtlasVcsKind.Svn;
  end;
  Assert.AreEqual(AExpected, TAtlasLineStands.RevisionOf(FHold, TAtlasVcsBase.FromText(ABase), cMain));
end;

procedure TAtlasLineStandsTests.RevisionOfAMissingBaseIsUnknown;
var
  mPlain: IAtlasVersionControl;
begin
  TFixedVcs(FVcs).FResolved := TAtlasVcsOutcome.Failed;
  Assert.AreEqual('', TAtlasLineStands.RevisionOf(FHold, TAtlasVcsBase.FromText('branch:weg'), cMain));
  mPlain := TPlainVcs.Create;
  Assert.AreEqual('', TAtlasLineStands.RevisionOf(mPlain, TAtlasVcsBase.FromText('upstream'), cMain));
  Assert.AreEqual('', TAtlasLineStands.RevisionOf(mPlain, TAtlasVcsBase.FromText('workingCopy'), cMain));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBaseChoicesTests);
  TDUnitX.RegisterTestFixture(TAtlasLineStandsTests);

end.
