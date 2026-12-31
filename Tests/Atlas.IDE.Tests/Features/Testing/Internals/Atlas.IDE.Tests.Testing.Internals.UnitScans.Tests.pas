unit Atlas.IDE.Tests.Testing.Internals.UnitScans.Tests;

// Tests der gelesenen Units der Testprojekte mit gestellter Änderungszeit: unverändert heißt nicht neu
// gelesen, geändert oder gespeichert heißt neu gelesen, keine Testunit heißt kein Text behalten.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tests.Testing.Internals.UnitScans;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasTestUnitScansTests = class
  private
    FScans: IAtlasTestUnitScans;
    FAge: TDateTime;
    FReads: Integer;
    FText: TArray<string>;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure UnchangedIsNotReadAgain;
    [Test]
    procedure ChangedAgeIsReadAgain;
    [Test]
    procedure ForgottenIsReadAgain;
    [Test]
    procedure OtherUnitKeepsNoText;
    /// <summary>Ungespeicherter Text steht nur im Editor: jedes Mal neu lesen und danach nicht behalten.</summary>
    [Test]
    procedure UnsavedIsReadEveryTime;
    [Test]
    procedure WithoutAgeFunctionUsesDisk;
    /// <summary>Gerade geprüfte Units nennt Latest ohne zweiten Blick auf die Platte.</summary>
    [Test]
    procedure LatestDoesNotAskTheDisk;
    /// <summary>Im Hintergrund Gelesenes gilt wie selbst gelesen, nur nicht für ungespeicherten Text.</summary>
    [Test]
    procedure AdoptedCountsAsRead;
    /// <summary>Speichern und „Neu einlesen“ machen laufendes Lesen wertlos, ungespeicherter Text nicht.</summary>
    [Test]
    procedure RevisionCountsForgetAndClear;
  end;

implementation

const
  cTestUnit: array[0..9] of string = ('unit T;', 'interface', 'uses', '  DUnitX.TestFramework;', 'type',
    '  [TestFixture]', '  TFoo = class', '  public', '    [Test] procedure A;', '  end;');

procedure TAtlasTestUnitScansTests.Setup;
var
  mIndex: Integer;
begin
  FAge := 1;
  FReads := 0;
  SetLength(FText, Length(cTestUnit));
  for mIndex := 0 to High(cTestUnit) do
  begin
    FText[mIndex] := cTestUnit[mIndex];
  end;
  FScans := TAtlasTestUnitScans.Create(
    function(const AFileName: string; out ALines: TArray<string>): Boolean
    begin
      Inc(FReads);
      ALines := Copy(FText);
      Result := True;
    end,
    function(const AFileName: string): TDateTime
    begin
      Result := FAge;
    end);
end;

procedure TAtlasTestUnitScansTests.TearDown;
begin
  FScans := nil;
  FText := nil;
end;

procedure TAtlasTestUnitScansTests.UnchangedIsNotReadAgain;
var
  mScan: TAtlasTestUnitScan;
begin
  mScan := FScans.Scan('C:\P\T.pas');
  Assert.IsTrue(mScan.IsTest);
  Assert.AreEqual(Integer(Length(cTestUnit)), Integer(Length(mScan.Lines)));
  mScan := FScans.Scan('c:\p\t.pas');
  Assert.AreEqual(1, FReads, 'gleiche Änderungszeit, Schreibweise egal');
  Assert.IsTrue(mScan.IsTest);
end;

procedure TAtlasTestUnitScansTests.ChangedAgeIsReadAgain;
begin
  FScans.Scan('C:\P\T.pas');
  FAge := 2;
  FScans.Scan('C:\P\T.pas');
  Assert.AreEqual(2, FReads);
end;

procedure TAtlasTestUnitScansTests.ForgottenIsReadAgain;
begin
  Assert.IsFalse(FScans.Forget('C:\P\T.pas'), 'noch nicht gelesen');
  FScans.Scan('C:\P\T.pas');
  Assert.IsTrue(FScans.Forget('C:\P\T.pas'));
  FScans.Scan('C:\P\T.pas');
  Assert.AreEqual(2, FReads, 'gespeichert');
  FScans.Clear;
  FScans.Scan('C:\P\T.pas');
  Assert.AreEqual(3, FReads, 'neu einlesen');
end;

procedure TAtlasTestUnitScansTests.OtherUnitKeepsNoText;
var
  mScan: TAtlasTestUnitScan;
begin
  FText := TArray<string>.Create('unit U;', 'interface', 'implementation', 'end.');
  mScan := FScans.Scan('C:\P\U.pas');
  Assert.IsFalse(mScan.IsTest);
  Assert.AreEqual(0, Integer(Length(mScan.Lines)));
  Assert.AreEqual(1.0, Double(mScan.Age), 0);
end;

procedure TAtlasTestUnitScansTests.UnsavedIsReadEveryTime;
var
  mTyped, mSaved: TArray<string>;
begin
  mSaved := Copy(FText);
  FScans.Scan('C:\P\T.pas');
  mTyped := Copy(FText);
  mTyped[8] := '    [Test] procedure A; [Test] procedure Neu;';
  FText := mTyped;
  FScans.NoteUnsaved(TArray<string>.Create('c:\p\t.pas'));
  Assert.AreEqual(2, FScans.Scan('C:\P\T.pas').Found.TestCount, 'neue Methode im Editor');
  FScans.Scan('C:\P\T.pas');
  Assert.AreEqual(3, FReads, 'ungespeichert: jedes Mal');
  // Ohne Speichern geschlossen: Es gilt wieder die Datei, ihre Änderungszeit blieb gleich.
  FText := mSaved;
  FScans.NoteUnsaved(nil);
  Assert.AreEqual(1, FScans.Scan('C:\P\T.pas').Found.TestCount, 'verworfen');
  FScans.Scan('C:\P\T.pas');
  Assert.AreEqual(4, FReads, 'gespeichert: gemerkt');
end;

procedure TAtlasTestUnitScansTests.WithoutAgeFunctionUsesDisk;
var
  mScans: IAtlasTestUnitScans;
begin
  mScans := TAtlasTestUnitScans.Create(
    function(const AFileName: string; out ALines: TArray<string>): Boolean
    begin
      ALines := nil;
      Result := True;
    end, nil);
  // Datei gibt es nicht: Änderungszeit 0.
  Assert.AreEqual(0.0, Double(mScans.Scan('Z:\Fehlt\Gibt.Es.Nicht.pas').Age), 0);
end;

procedure TAtlasTestUnitScansTests.LatestDoesNotAskTheDisk;
begin
  Assert.IsTrue(FScans.Latest('C:\P\T.pas').IsTest, 'noch nicht gelesen: jetzt');
  FAge := 2;
  Assert.IsTrue(FScans.Latest('c:\p\t.pas').IsTest);
  Assert.AreEqual(1, FReads, 'gemerkt');
end;

procedure TAtlasTestUnitScansTests.AdoptedCountsAsRead;
var
  mScan: TAtlasTestUnitScan;
begin
  Assert.IsFalse(FScans.TryKnown('C:\P\T.pas', mScan));
  FScans.Adopt('C:\P\T.pas', TAtlasTestUnitScan.Make(1, FText));
  Assert.IsTrue(FScans.TryKnown('c:\p\t.pas', mScan));
  Assert.AreEqual(1, FScans.Scan('C:\P\T.pas').Found.TestCount);
  Assert.AreEqual(0, FReads);
  FScans.NoteUnsaved(TArray<string>.Create('C:\P\T.pas'));
  Assert.IsTrue(FScans.IsUnsaved('c:\p\t.pas'));
  FScans.Adopt('C:\P\T.pas', TAtlasTestUnitScan.Make(1, FText));
  Assert.IsFalse(FScans.TryKnown('C:\P\T.pas', mScan), 'der Editor hat anderen Text');
end;

procedure TAtlasTestUnitScansTests.RevisionCountsForgetAndClear;
var
  mBefore: Integer;
begin
  mBefore := FScans.Revision;
  FScans.Scan('C:\P\T.pas');
  FScans.NoteUnsaved(TArray<string>.Create('C:\P\T.pas'));
  Assert.AreEqual(mBefore, FScans.Revision);
  FScans.Forget('C:\P\Noch nicht gelesen.pas');
  Assert.AreEqual(mBefore + 1, FScans.Revision, 'gespeichert, während sie gelesen wird');
  FScans.Clear;
  Assert.AreEqual(mBefore + 2, FScans.Revision, 'neu einlesen');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTestUnitScansTests);

end.
