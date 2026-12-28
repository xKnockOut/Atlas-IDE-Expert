/// <summary>Lesen vieler Dateien (TAtlasVcsContentReader): gebündelt oder Datei für Datei.</summary>
unit Atlas.VersionControl.Repository.Contents.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Wahl des Wegs und Lesen Datei für Datei mit aufgezeichneten Antworten.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasVcsContentReaderTests = class
  public
    /// <summary>Git bündelt, SVN nicht.</summary>
    [Test]
    procedure BatchSizeFollowsProvider;
    /// <summary>SVN: eine fehlende Datei hält das Lesen nicht auf, die Reihenfolge bleibt.</summary>
    [Test]
    procedure SvnReadsEachFile;
    /// <summary>Ein Zeitlimit beendet das Lesen, statt die Datei als neu zu melden.</summary>
    [Test]
    procedure TimeoutStopsReading;
    /// <summary>Über der Grenze fehlt der Inhalt.</summary>
    [Test]
    procedure LimitLeavesContentOut;
    /// <summary>SVN hat keinen Staging-Bereich.</summary>
    [Test]
    procedure IndexOfSvnIsNotFound;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.TestSupport,
  Atlas.VersionControl.Repository.Contents,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Contents,
  Atlas.VersionControl.Repository.Providers.Git,
  Atlas.VersionControl.Repository.Providers.Svn;

const
  cMaxBytes = 5;

/// <summary>Fragen nach den Dateien ANames in der Ausgangsrevision.</summary>
function AsksOf(const ANames: TArray<string>): TArray<TAtlasVcsContentAsk>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ANames));
  for mIndex := 0 to High(ANames) do
  begin
    Result[mIndex] := TAtlasVcsContentAsk.InRevision(Under(ANames[mIndex]), '');
  end;
end;

{ TAtlasVcsContentReaderTests }

procedure TAtlasVcsContentReaderTests.BatchSizeFollowsProvider;
var
  mRunner: IAtlasVcsRunner;
  mVcs: IAtlasVersionControl;
begin
  mRunner := TVcsPartRunner.Create;
  mVcs := TAtlasGitVersionControl.Create(Root, mRunner, 'git');
  Assert.AreEqual(TAtlasVcsContentReader.cBatch, TAtlasVcsContentReader.BatchSize(mVcs));
  mVcs := TAtlasSvnVersionControl.Create(Root, mRunner, 'svn');
  Assert.AreEqual(1, TAtlasVcsContentReader.BatchSize(mVcs));
end;

procedure TAtlasVcsContentReaderTests.SvnReadsEachFile;
var
  mRunner: TVcsPartRunner;
  mKeep: IAtlasVcsRunner;
  mVcs: IAtlasVersionControl;
  mContents: TArray<TAtlasVcsContent>;
begin
  mRunner := TVcsPartRunner.Create;
  mKeep := mRunner;
  mRunner.Answer('A.pas', 'a');
  mRunner.Fail('B.pas');
  mRunner.Answer('C.pas', 'c');
  mVcs := TAtlasSvnVersionControl.Create(Root, mKeep, 'svn');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, TAtlasVcsContentReader.Read(mVcs,
    AsksOf(['A.pas', 'B.pas', 'C.pas']), cMaxBytes, mContents));
  Assert.AreEqual(3, Integer(Length(mRunner.Calls)));
  Assert.AreEqual('a', TEncoding.UTF8.GetString(mContents[0].Bytes));
  Assert.IsFalse(mContents[1].Found);
  Assert.IsTrue(mContents[2].Found);
  Assert.AreEqual('c', TEncoding.UTF8.GetString(mContents[2].Bytes));
end;

procedure TAtlasVcsContentReaderTests.TimeoutStopsReading;
var
  mRunner: TFakeRunner;
  mKeep: IAtlasVcsRunner;
  mVcs: IAtlasVersionControl;
  mContents: TArray<TAtlasVcsContent>;
begin
  mRunner := TFakeRunner.Create;
  mKeep := mRunner;
  mRunner.Outcome := TAtlasVcsOutcome.TimedOut;
  mVcs := TAtlasSvnVersionControl.Create(Root, mKeep, 'svn');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.TimedOut, TAtlasVcsContentReader.Read(mVcs,
    AsksOf(['A.pas', 'B.pas']), cMaxBytes, mContents));
  Assert.AreEqual(1, Integer(Length(mRunner.Calls)));
end;

procedure TAtlasVcsContentReaderTests.LimitLeavesContentOut;
var
  mRunner: TVcsPartRunner;
  mKeep: IAtlasVcsRunner;
  mVcs: IAtlasVersionControl;
  mContents: TArray<TAtlasVcsContent>;
begin
  mRunner := TVcsPartRunner.Create;
  mKeep := mRunner;
  mRunner.Answer('A.pas', '123456');
  mRunner.Answer('B.pas', '12345');
  mVcs := TAtlasSvnVersionControl.Create(Root, mKeep, 'svn');
  TAtlasVcsContentReader.Read(mVcs, AsksOf(['A.pas', 'B.pas']), cMaxBytes, mContents);
  Assert.IsTrue(mContents[0].Found and mContents[0].TooLarge);
  Assert.AreEqual(0, Integer(Length(mContents[0].Bytes)));
  Assert.IsFalse(mContents[1].TooLarge);
  Assert.AreEqual(5, Integer(Length(mContents[1].Bytes)));
end;

procedure TAtlasVcsContentReaderTests.IndexOfSvnIsNotFound;
var
  mRunner: IAtlasVcsRunner;
  mVcs: IAtlasVersionControl;
  mContents: TArray<TAtlasVcsContent>;
begin
  mRunner := TVcsPartRunner.Create;
  mVcs := TAtlasSvnVersionControl.Create(Root, mRunner, 'svn');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, TAtlasVcsContentReader.Read(mVcs,
    [TAtlasVcsContentAsk.InIndex(Under('A.pas'))], cMaxBytes, mContents));
  Assert.IsFalse(mContents[0].Found);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasVcsContentReaderTests);

end.
