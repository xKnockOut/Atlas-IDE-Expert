unit Atlas.IDE.VersionControl.FormCompare.Providers.Versions.Tests;

// Fassung eines Formulars aus der Versionsverwaltung (#2583): Inhalt oder der Grund, warum es sie nicht gibt.

interface

uses
  DUnitX.TestFramework,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.VersionControl.FormCompare.Contract;

type
  /// <summary>Tests für TAtlasFormVersions mit einer festen Versionsverwaltung.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasFormVersionsTests = class
  private
    /// <summary>Fassung, wenn die Basis mit AResolved und der Inhalt mit AContent endet; AFound: Datei
    /// vorhanden.</summary>
    function Read(AResolved, AContent: TAtlasVcsOutcome; AFound: Boolean): TAtlasFormVersion;
    /// <summary>Prüft Ergebnis und Grund von AVersion.</summary>
    procedure Check(AOutcome: TAtlasVcsOutcome; AGap: TAtlasFormVersionGap; const AVersion: TAtlasFormVersion);
  public
    /// <summary>Gefundene Datei mit Inhalt.</summary>
    [Test]
    procedure ReadsTheContent;
    /// <summary>Vertippte Revision, gelöschter Branch.</summary>
    [Test]
    procedure UnknownBaseIsNamed;
    /// <summary>Den Stand gibt es, das Formular darin nicht.</summary>
    [Test]
    procedure MissingFileIsNamed;
    /// <summary>Gescheiterter Aufruf und Abbruch sagen nichts über Stand und Datei.</summary>
    [Test]
    procedure FailedCallsAreUnread;
    /// <summary>Ohne Versionsverwaltung.</summary>
    [Test]
    procedure WithoutComparisonThereIsNoWorkingCopy;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract.Comparison,
  Atlas.VersionControl.Repository.Null,
  Atlas.IDE.VersionControl.FormCompare.Providers.Versions;

const
  cFile = 'C:\Kasse\Kunden.dfm';

type
  /// <summary>Versionsverwaltung mit festen Ergebnissen.</summary>
  TFixedVcs = class(TAtlasNullVersionControl, IAtlasVersionControl, IAtlasVcsComparison)
  private
    FResolved: TAtlasVcsOutcome;
    FContent: TAtlasVcsOutcome;
    FFound: Boolean;
  public
    /// <summary>Liefert FResolved und den Namen der Basis als Stand.</summary>
    function ResolveBase(const ABase: TAtlasVcsBase; const AMainBranch: string;
      out AStand: TAtlasVcsBaseStand): TAtlasVcsOutcome;
    /// <summary>Liefert FContent und, wenn FFound, Datei und Stand als Inhalt.</summary>
    function ContentAt(const AFileName: string; const AStand: TAtlasVcsBaseStand; out AContent: TBytes;
      out AFound: Boolean): TAtlasVcsOutcome;
  end;

{ TFixedVcs }

function TFixedVcs.ResolveBase(const ABase: TAtlasVcsBase; const AMainBranch: string;
  out AStand: TAtlasVcsBaseStand): TAtlasVcsOutcome;
begin
  AStand := TAtlasVcsBaseStand.Make(ABase.Name, '');
  Result := FResolved;
end;

function TFixedVcs.ContentAt(const AFileName: string; const AStand: TAtlasVcsBaseStand; out AContent: TBytes;
  out AFound: Boolean): TAtlasVcsOutcome;
begin
  AContent := nil;
  AFound := FFound;
  if FFound then
  begin
    AContent := TEncoding.UTF8.GetBytes(AFileName + '@' + AStand.Revision);
  end;
  Result := FContent;
end;

{ TAtlasFormVersionsTests }

function TAtlasFormVersionsTests.Read(AResolved, AContent: TAtlasVcsOutcome; AFound: Boolean): TAtlasFormVersion;
var
  mFixed: TFixedVcs;
  mVcs: IAtlasVersionControl;
begin
  mFixed := TFixedVcs.Create(TAtlasVcsOutcome.Ok);
  mVcs := mFixed;
  mFixed.FResolved := AResolved;
  mFixed.FContent := AContent;
  mFixed.FFound := AFound;
  Result := (TAtlasFormVersions.Create as IAtlasFormVersions).Read(mVcs, cFile,
    TAtlasVcsBase.Make(TAtlasVcsBaseKind.Revision, 'r42'));
end;

procedure TAtlasFormVersionsTests.Check(AOutcome: TAtlasVcsOutcome; AGap: TAtlasFormVersionGap;
  const AVersion: TAtlasFormVersion);
begin
  Assert.AreEqual(Integer(Ord(AOutcome)), Integer(Ord(AVersion.Outcome)), 'Ergebnis');
  Assert.AreEqual(Integer(Ord(AGap)), Integer(Ord(AVersion.Gap)), 'Grund');
end;

procedure TAtlasFormVersionsTests.ReadsTheContent;
var
  mVersion: TAtlasFormVersion;
begin
  mVersion := Read(TAtlasVcsOutcome.Ok, TAtlasVcsOutcome.Ok, True);
  Assert.IsTrue(mVersion.Outcome = TAtlasVcsOutcome.Ok);
  Assert.AreEqual(cFile + '@r42', TEncoding.UTF8.GetString(mVersion.Content));
end;

procedure TAtlasFormVersionsTests.UnknownBaseIsNamed;
begin
  Check(TAtlasVcsOutcome.Failed, TAtlasFormVersionGap.UnknownBase,
    Read(TAtlasVcsOutcome.Failed, TAtlasVcsOutcome.Ok, True));
end;

procedure TAtlasFormVersionsTests.MissingFileIsNamed;
begin
  Check(TAtlasVcsOutcome.Failed, TAtlasFormVersionGap.FileMissing,
    Read(TAtlasVcsOutcome.Ok, TAtlasVcsOutcome.Ok, False));
end;

procedure TAtlasFormVersionsTests.FailedCallsAreUnread;
begin
  Check(TAtlasVcsOutcome.Failed, TAtlasFormVersionGap.Unread,
    Read(TAtlasVcsOutcome.Ok, TAtlasVcsOutcome.Failed, False));
  Check(TAtlasVcsOutcome.Cancelled, TAtlasFormVersionGap.Unread,
    Read(TAtlasVcsOutcome.Cancelled, TAtlasVcsOutcome.Ok, True));
end;

procedure TAtlasFormVersionsTests.WithoutComparisonThereIsNoWorkingCopy;
begin
  Check(TAtlasVcsOutcome.NoWorkingCopy, TAtlasFormVersionGap.Unread,
    (TAtlasFormVersions.Create as IAtlasFormVersions).Read(nil, cFile, TAtlasVcsBase.FromText('')));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasFormVersionsTests);

end.
