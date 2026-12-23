unit Core.FindingsCache.Stamps.Tests;

// Tests der Dateistände nach Inhalt (#3957): gleicher Inhalt mit neuem Zeitstempel, anderer Inhalt gleicher Länge, der
// Speicher auf der Platte und wann er einen Hash nicht merkt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TCoreContentStampsTests = class
  private
    FFolder: string;
    function Path(const AName: string): string;
    /// <summary>Schreibt AText nach AName mit dem Zeitstempel ATime.</summary>
    procedure Put(const AName, AText: string; const ATime: TDateTime);
    /// <summary>Stand der Datei AName aus einem Speicher, der die Datei stamps gelesen hat und sie danach schreibt.
    /// </summary>
    function StampWithStore(const AName: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure FollowsContentNotTime;
    [Test]
    procedure MissingFileIsEmpty;
    /// <summary>Ein gemerkter Hash gilt, solange Größe und Zeitstempel gleich sind: Die Datei liest niemand neu.
    /// </summary>
    [Test]
    procedure KnownHashIsReused;
    /// <summary>Gleich nach einer Änderung merkt der Speicher nichts: Eine weitere mit gleicher Länge hätte denselben
    /// Zeitstempel.</summary>
    [Test]
    procedure FreshFileIsReadAgain;
    /// <summary>Zeitstempel in der Zukunft (Uhr eines anderen Rechners) zählen wie eben geändert.</summary>
    [Test]
    procedure FutureFileIsReadAgain;
    [Test]
    procedure DamagedStoreIsEmpty;
    /// <summary>Gelöschte Dateien verlassen den Speicher, übrige bleiben, auch wenn dieser Lauf nicht nach ihnen fragt.
    /// </summary>
    [Test]
    procedure MissingFilesLeaveTheStore;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Tests.TempFolder,
  Core.FindingsCache.Stamps;

const
  cStore = 'stamps.atlasidx';

function TCoreContentStampsTests.Path(const AName: string): string;
begin
  Result := TPath.Combine(FFolder, AName);
end;

procedure TCoreContentStampsTests.Put(const AName, AText: string; const ATime: TDateTime);
begin
  TFile.WriteAllText(Path(AName), AText);
  TFile.SetLastWriteTime(Path(AName), ATime);
end;

function TCoreContentStampsTests.StampWithStore(const AName: string): string;
var
  mStamps: ICoreContentStamps;
begin
  mStamps := TCoreContentStamps.Create(Path(cStore));
  Result := mStamps.StampOf(Path(AName));
  Assert.IsTrue(mStamps.Save(Path(cStore)));
end;

procedure TCoreContentStampsTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-Stamps-' + TGUID.NewGuid.ToString.Substring(1, 8));
  ForceDirectories(FFolder);
end;

procedure TCoreContentStampsTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
end;

procedure TCoreContentStampsTests.FollowsContentNotTime;
var
  mBefore: string;
begin
  Put('a.txt', 'eins', Now - 2);
  mBefore := StampWithStore('a.txt');
  Put('a.txt', 'eins', Now - 1);
  Assert.AreEqual(mBefore, StampWithStore('a.txt'), 'neuer Zeitstempel');
  Put('a.txt', 'zwei', Now - 1 / 2);
  Assert.AreNotEqual(mBefore, StampWithStore('a.txt'), 'anderer Inhalt gleicher Länge');
end;

procedure TCoreContentStampsTests.MissingFileIsEmpty;
begin
  Assert.AreEqual('', StampWithStore('fehlt.txt'));
  Assert.IsFalse(TFile.Exists(Path(cStore)), 'nichts zu merken');
end;

procedure TCoreContentStampsTests.KnownHashIsReused;
var
  mBefore: string;
  mTime: TDateTime;
begin
  mTime := Now - 1;
  Put('a.txt', 'eins', mTime);
  mBefore := StampWithStore('a.txt');
  Assert.Contains(TFile.ReadAllText(Path(cStore)), mBefore);
  // Nur so ist zu sehen, dass niemand die Datei liest: gleiche Größe, gleicher Zeitstempel, anderer Inhalt.
  Put('a.txt', 'zwei', mTime);
  Assert.AreEqual(mBefore, StampWithStore('a.txt'));
end;

procedure TCoreContentStampsTests.FreshFileIsReadAgain;
var
  mBefore: string;
  mTime: TDateTime;
begin
  mTime := Now;
  Put('a.txt', 'eins', mTime);
  mBefore := StampWithStore('a.txt');
  Put('a.txt', 'zwei', mTime);
  Assert.AreNotEqual(mBefore, StampWithStore('a.txt'));
end;

procedure TCoreContentStampsTests.FutureFileIsReadAgain;
var
  mBefore: string;
  mTime: TDateTime;
begin
  mTime := Now + 1;
  Put('a.txt', 'eins', mTime);
  mBefore := StampWithStore('a.txt');
  Put('a.txt', 'zwei', mTime);
  Assert.AreNotEqual(mBefore, StampWithStore('a.txt'));
end;

procedure TCoreContentStampsTests.DamagedStoreIsEmpty;
var
  mTime: TDateTime;
  mGood, mText: string;
begin
  mTime := Now - 1;
  Put('a.txt', 'eins', mTime);
  mGood := StampWithStore('a.txt');
  mText := TFile.ReadAllText(Path(cStore));
  Put('a.txt', 'zwei', mTime);
  TFile.WriteAllText(Path(cStore), mText.Replace('atlas-stamps', 'fremd'));
  Assert.AreNotEqual(mGood, StampWithStore('a.txt'), 'fremde Datei');
  TFile.WriteAllText(Path(cStore), mText.Replace(mGood, mGood.Substring(1)));
  Assert.AreNotEqual(mGood.Substring(1), StampWithStore('a.txt'), 'gekürzter Hash');
end;

procedure TCoreContentStampsTests.MissingFilesLeaveTheStore;
var
  mGone, mKept: string;
begin
  Put('weg.txt', 'eins', Now - 1);
  Put('bleibt.txt', 'zwei', Now - 1);
  mGone := StampWithStore('weg.txt');
  mKept := StampWithStore('bleibt.txt');
  TFile.Delete(Path('weg.txt'));
  Put('neu.txt', 'drei', Now - 1);
  StampWithStore('neu.txt');
  Assert.DoesNotContain(TFile.ReadAllText(Path(cStore)), mGone);
  Assert.Contains(TFile.ReadAllText(Path(cStore)), mKept);
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreContentStampsTests);

end.
