unit Atlas.IDE.VersionControl.LineChanges.Hosting.Head.Tests;

// Stand der Datei in der Vergleichsbasis (#507, #898): Zeilen und Titel, neue Datei, einmalige Meldung bei fehlender
// Basis, verfallene Ergebnisse.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.VersionControl.LineChanges.Contract.Comparison,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Head;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLineHeadTests = class
  private
    FLanguage: TAtlasLanguage;
    FHead: TAtlasLineHead;
    FStand: TAtlasLineStand;
    FBase: string;
    FMissing: TArray<string>;
    FLoaded: Integer;
    /// <summary>Wartendes Ergebnis; Finish holt es nach.</summary>
    FPending: TProc;
    FStarts: Boolean;
    function Sources: TAtlasLineHeadSources;
    procedure Load;
    procedure Finish;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure StandGivesLinesAndTitle;
    [Test]
    procedure NewFileHasNoLines;
    [Test]
    procedure UnversionedFileIsNotOk;
    [Test]
    procedure BaseIsTheOneCompared;
    [Test]
    procedure MissingBaseIsReportedOnce;
    [Test]
    procedure ResultAfterResetExpires;
    [Test]
    procedure LoadsOnlyWhenWantedAndIdle;
    /// <summary>Ein Fetch oder ein Commit auf dem Server ändert die Marke der Arbeitskopie nicht.</summary>
    [Test]
    procedure MovingBaseAges;
    [Test]
    [TestCase('WorkingCopy', 'workingCopy')]
    [TestCase('Revision', 'revision:42')]
    procedure FixedBaseDoesNotAge(const ABase: string);
    [Test]
    procedure UnchangedStandIsNotReportedAgain;
  end;

implementation

uses
  System.Classes,
  Atlas.VersionControl.Repository.Contract.Comparison,
  Atlas.VersionControl.Repository.Null;

type
  /// <summary>Vergleichsbasis mit festem Stand.</summary>
  TFixedComparison = class(TInterfacedObject, IAtlasLineComparison)
  private
    FTests: TAtlasLineHeadTests;
  public
    constructor Create(ATests: TAtlasLineHeadTests);
    function Current: TAtlasVcsBase;
    procedure Choose(const ABase: TAtlasVcsBase);
    function MainBranch: string;
    function Read(const AVcs: IAtlasVersionControl; const AFileName: string; const ABase: TAtlasVcsBase;
      const AMainBranch: string): TAtlasLineStand;
  end;

{ TFixedComparison }

constructor TFixedComparison.Create(ATests: TAtlasLineHeadTests);
begin
  inherited Create;
  FTests := ATests;
end;

function TFixedComparison.Current: TAtlasVcsBase;
begin
  Result := TAtlasVcsBase.FromText(FTests.FBase);
end;

procedure TFixedComparison.Choose(const ABase: TAtlasVcsBase);
begin
  FTests.FBase := ABase.ToText;
end;

function TFixedComparison.MainBranch: string;
begin
  Result := 'main';
end;

function TFixedComparison.Read(const AVcs: IAtlasVersionControl; const AFileName: string; const ABase: TAtlasVcsBase;
  const AMainBranch: string): TAtlasLineStand;
begin
  Result := FTests.FStand;
end;

{ TAtlasLineHeadTests }

procedure TAtlasLineHeadTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FBase := 'branch:develop';
  FMissing := nil;
  FLoaded := 0;
  FPending := nil;
  FStarts := True;
  FStand := Default(TAtlasLineStand);
  FStand.Outcome := TAtlasVcsOutcome.Ok;
  FStand.Content := TEncoding.UTF8.GetBytes('eins'#10'zwei');
  FHead := TAtlasLineHead.Create(Sources);
end;

procedure TAtlasLineHeadTests.TearDown;
begin
  FreeAndNil(FHead);
  FPending := nil;
  FMissing := nil;
  FBase := '';
  FStand := Default(TAtlasLineStand);
  TAtlasStrings.Language := FLanguage;
end;

function TAtlasLineHeadTests.Sources: TAtlasLineHeadSources;
begin
  Result.Comparison := TFixedComparison.Create(Self);
  Result.Run :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := FStarts;
      if FStarts then
      begin
        AWork();
        FPending := ADone;
      end;
    end;
  Result.BaseMissing :=
    procedure(ABase: string)
    begin
      FMissing := FMissing + TArray<string>.Create(ABase);
    end;
end;

procedure TAtlasLineHeadTests.Load;
begin
  FHead.Want;
  FHead.Load(TAtlasNullVersionControl.Create(TAtlasVcsOutcome.NoWorkingCopy) as IAtlasVersionControl, 'Kasse.pas',
    procedure
    begin
      Inc(FLoaded);
    end);
end;

procedure TAtlasLineHeadTests.Finish;
var
  mPending: TProc;
begin
  mPending := FPending;
  FPending := nil;
  mPending();
end;

procedure TAtlasLineHeadTests.StandGivesLinesAndTitle;
begin
  Load;
  Assert.IsFalse(FHead.Ok, 'erst mit dem Ergebnis');
  Finish;
  Assert.IsTrue(FHead.Ok);
  Assert.AreEqual('eins|zwei', string.Join('|', FHead.Lines));
  Assert.AreEqual('Stand: Branch „develop“', FHead.Title);
  Assert.AreEqual(1, FLoaded);
end;

procedure TAtlasLineHeadTests.NewFileHasNoLines;
begin
  FStand.Content := nil;
  Load;
  Finish;
  Assert.IsTrue(FHead.Ok);
  Assert.AreEqual(0, Integer(Length(FHead.Lines)));
end;

procedure TAtlasLineHeadTests.UnversionedFileIsNotOk;
begin
  FStand := Default(TAtlasLineStand);
  FStand.Outcome := TAtlasVcsOutcome.NoWorkingCopy;
  Load;
  Finish;
  Assert.IsFalse(FHead.Ok);
  Assert.AreEqual(0, Integer(Length(FMissing)));
end;

procedure TAtlasLineHeadTests.BaseIsTheOneCompared;
begin
  Load;
  Finish;
  // Ein beiseitegelegter Block nennt die Basis, gegen die er sich unterschied.
  FBase := 'branch:main';
  Assert.AreEqual('branch:develop', FHead.Base);
  Load;
  Finish;
  Assert.AreEqual('branch:main', FHead.Base);
end;

procedure TAtlasLineHeadTests.MissingBaseIsReportedOnce;
begin
  FStand.Fallback := True;
  Load;
  Finish;
  FHead.Reset;
  Load;
  Finish;
  Assert.AreEqual('Branch „develop“', string.Join('|', FMissing), 'nicht bei jeder Datei');
  Assert.AreEqual('Stand im Repository', FHead.Title, 'verglichen wird mit der Arbeitskopie');
  FHead.ForgetMissingBase;
  Load;
  Finish;
  Assert.AreEqual(2, Integer(Length(FMissing)), 'neue Wahl');
end;

procedure TAtlasLineHeadTests.ResultAfterResetExpires;
begin
  Load;
  FHead.Reset;
  Finish;
  Assert.IsFalse(FHead.Ok);
  Assert.AreEqual(0, FLoaded);
end;

procedure TAtlasLineHeadTests.LoadsOnlyWhenWantedAndIdle;
begin
  Assert.IsFalse(FHead.Due, 'nichts vorgemerkt');
  FHead.Want;
  Assert.IsTrue(FHead.Due);
  Load;
  FHead.Want;
  Assert.IsFalse(FHead.Due, 'läuft noch');
  Finish;
  Assert.IsTrue(FHead.Due, 'inzwischen wieder vorgemerkt');
  FStarts := False;
  Load;
  FHead.Want;
  Assert.IsTrue(FHead.Due, 'nicht gestartet: beim nächsten Takt erneut');
end;

procedure TAtlasLineHeadTests.MovingBaseAges;
var
  mNow: UInt64;
begin
  mNow := TThread.GetTickCount64;
  Assert.IsFalse(FHead.Aged(TAtlasVcsKind.Git, mNow + TAtlasLineHead.cSvnRereadMs * 2), 'noch nie gelesen');
  Load;
  Finish;
  Assert.IsFalse(FHead.Aged(TAtlasVcsKind.Git, mNow));
  Assert.IsTrue(FHead.Aged(TAtlasVcsKind.Git, mNow + TAtlasLineHead.cGitRereadMs * 2));
  Assert.IsFalse(FHead.Aged(TAtlasVcsKind.Svn, mNow + TAtlasLineHead.cGitRereadMs * 2), 'SVN fragt den Server');
  Assert.IsTrue(FHead.Aged(TAtlasVcsKind.Svn, mNow + TAtlasLineHead.cSvnRereadMs * 2));
  FHead.Reset;
  Assert.IsFalse(FHead.Aged(TAtlasVcsKind.Svn, mNow + TAtlasLineHead.cSvnRereadMs * 2));
end;

procedure TAtlasLineHeadTests.FixedBaseDoesNotAge(const ABase: string);
begin
  FBase := ABase;
  Load;
  Finish;
  Assert.IsFalse(FHead.Aged(TAtlasVcsKind.Git, TThread.GetTickCount64 + TAtlasLineHead.cSvnRereadMs * 2));
end;

procedure TAtlasLineHeadTests.UnchangedStandIsNotReportedAgain;
begin
  Load;
  Finish;
  Load;
  Finish;
  Assert.AreEqual(1, FLoaded, 'sonst flackern die Marken bei jedem Nachlesen');
  FStand.Content := TEncoding.UTF8.GetBytes('eins'#10'drei');
  Load;
  Finish;
  Assert.AreEqual(2, FLoaded);
  FStand.Content := nil;
  Load;
  Finish;
  Assert.AreEqual(3, FLoaded, 'in der Basis gelöscht');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLineHeadTests);

end.
