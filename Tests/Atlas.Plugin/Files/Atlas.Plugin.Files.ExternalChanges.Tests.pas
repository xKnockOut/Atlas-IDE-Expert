unit Atlas.Plugin.Files.ExternalChanges.Tests;

// Tests für extern geänderte Dateien (#536).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasExternalChangesTests = class
  public
    [Test]
    procedure FirstLookOnlyRemembers;
    [Test]
    procedure BundlesChangesUntilQuiet;
    [Test]
    procedure DecidesPerFile;
    [Test]
    procedure FirstSaveOfNewFileIsNoChange;
    [Test]
    procedure ChangeBackBeforeQuietCancels;
    [Test]
    procedure ReportSkipsOwnLog;
    [Test]
    procedure DiffShowsChangedLinesOnly;
    [Test]
    procedure TextDiffReportsTrailingNewline;
    [Test]
    [TestCase('Small', '1000')]
    [TestCase('Large', '5000')]
    procedure BlocksShowEveryChangeWithItsSurroundings(ACount: Integer);
    [Test]
    procedure BlocksJoinNeighboursAndReachTheEnds;
    /// <summary>Eine gelöschte Datei, die wiederkommt (Branchwechsel), wird neu geladen (#4580).</summary>
    [Test]
    procedure ReturningFileIsReloaded;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Files.ExternalChanges,
  Atlas.Plugin.Files.TextDiff;

function F(const AName: string; AStamp: Int64; AModified: Boolean; AExists: Boolean): TAtlasObservedFile; overload;
begin
  Result := TAtlasObservedFile.Create(AName, AExists, AStamp, AModified);
end;

function F(const AName: string; AStamp: Int64): TAtlasObservedFile; overload;
begin
  Result := F(AName, AStamp, False, True);
end;

function F(const AName: string; AStamp: Int64; AModified: Boolean): TAtlasObservedFile; overload;
begin
  Result := F(AName, AStamp, AModified, True);
end;

function Text(const ADecisions: TArray<TAtlasReloadDecision>): string;
const
  cNames: array[TAtlasReloadAction] of string = ('neu', 'behalten', 'gelöscht');
var
  mDecision: TAtlasReloadDecision;
begin
  Result := '';
  for mDecision in ADecisions do
  begin
    Result := Result + ExtractFileName(mDecision.FileName) + '=' + cNames[mDecision.Action] + ' ';
  end;
end;

{ TAtlasExternalChangesTests }

procedure TAtlasExternalChangesTests.FirstLookOnlyRemembers;
var
  mChanges: TAtlasExternalChanges;
begin
  mChanges := TAtlasExternalChanges.Create;
  try
    mChanges.Observe([F('C:\P\A.pas', 1), F('C:\P\B.pas', 1)], 0);
    Assert.IsFalse(mChanges.Due(10000));
  finally
    mChanges.Free;
  end;
end;

procedure TAtlasExternalChangesTests.BundlesChangesUntilQuiet;
var
  mChanges: TAtlasExternalChanges;
begin
  mChanges := TAtlasExternalChanges.Create;
  try
    mChanges.Observe([F('C:\P\A.pas', 1), F('C:\P\B.pas', 1)], 0);
    mChanges.Observe([F('C:\P\A.pas', 2), F('C:\P\B.pas', 1)], 1000);
    Assert.IsFalse(mChanges.Due(1300));
    // Zweite Datei 300 ms später: Der Vorgang verlängert sich.
    mChanges.Observe([F('C:\P\A.pas', 2), F('C:\P\B.pas', 2)], 1300);
    Assert.IsFalse(mChanges.Due(1700));
    Assert.IsTrue(mChanges.Due(1800));
    Assert.AreEqual('A.pas=neu B.pas=neu ', Text(mChanges.TakeBatch));
    mChanges.Observe([F('C:\P\A.pas', 2), F('C:\P\B.pas', 2)], 2000);
    Assert.IsFalse(mChanges.Due(9000));
  finally
    mChanges.Free;
  end;
end;

procedure TAtlasExternalChangesTests.DecidesPerFile;
var
  mChanges: TAtlasExternalChanges;
begin
  mChanges := TAtlasExternalChanges.Create;
  try
    mChanges.Observe([F('C:\P\A.pas', 1), F('C:\P\B.pas', 1, True), F('C:\P\C.pas', 1)], 0);
    mChanges.Observe([F('C:\P\A.pas', 2), F('C:\P\B.pas', 2, True), F('C:\P\C.pas', 0, False, False)], 100);
    Assert.IsTrue(mChanges.Due(600));
    Assert.AreEqual('A.pas=neu B.pas=behalten C.pas=gelöscht ', Text(mChanges.TakeBatch));
  finally
    mChanges.Free;
  end;
end;

procedure TAtlasExternalChangesTests.FirstSaveOfNewFileIsNoChange;
var
  mChanges: TAtlasExternalChanges;
begin
  mChanges := TAtlasExternalChanges.Create;
  try
    mChanges.Observe([F('C:\P\Unit2.pas', 0, True, False)], 0);
    mChanges.Observe([F('C:\P\Unit2.pas', 5)], 100);
    Assert.IsFalse(mChanges.Due(5000));
  finally
    mChanges.Free;
  end;
end;

procedure TAtlasExternalChangesTests.ChangeBackBeforeQuietCancels;
var
  mChanges: TAtlasExternalChanges;
begin
  mChanges := TAtlasExternalChanges.Create;
  try
    mChanges.Observe([F('C:\P\A.pas', 1)], 0);
    mChanges.Observe([F('C:\P\A.pas', 2)], 100);
    mChanges.Observe([F('C:\P\A.pas', 1)], 200);
    Assert.IsFalse(mChanges.Due(5000));
    // Geschlossene Dateien werden vergessen; erneut geöffnet zählt wieder als erster Blick.
    mChanges.Observe([], 300);
    mChanges.Observe([F('C:\P\A.pas', 9)], 400);
    Assert.IsFalse(mChanges.Due(5000));
  finally
    mChanges.Free;
  end;
end;

procedure TAtlasExternalChangesTests.ReportSkipsOwnLog;
var
  mDecisions: TArray<TAtlasReloadDecision>;
  mReported: TArray<TAtlasReloadDecision>;
begin
  // Das offene Diagnoseprotokoll ändert sich durch die eigene Zeile: keine Zeile dafür, sonst eine Schleife.
  SetLength(mDecisions, 2);
  mDecisions[0].FileName := 'C:\P\A.pas';
  mDecisions[0].Action := TAtlasReloadAction.Reload;
  mDecisions[1].FileName := 'C:\Atlas\Atlas.IDE.Expert370.log';
  mDecisions[1].Action := TAtlasReloadAction.Reload;
  mReported := TAtlasExternalChanges.Reportable(mDecisions, 'c:\atlas\ATLAS.IDE.EXPERT370.LOG');
  Assert.AreEqual(1, Integer(Length(mReported)));
  Assert.AreEqual('C:\P\A.pas', mReported[0].FileName);
  Assert.AreEqual(2, Integer(Length(TAtlasExternalChanges.Reportable(mDecisions, ''))));
  mDecisions := nil;
  mReported := nil;
end;

procedure TAtlasExternalChangesTests.DiffShowsChangedLinesOnly;
var
  mLines: TArray<string>;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasTextDiff.Lines('a'#13#10'b', 'a'#10'b'))), 'gleich trotz Zeilenenden');
  mLines := TAtlasTextDiff.Lines('a'#10'b'#10'c', 'a'#10'B'#10'c');
  Assert.AreEqual('Zeile 2:|- b|+ B', string.Join('|', mLines));
  mLines := TAtlasTextDiff.Lines('a'#10'c', 'a'#10'b'#10'c');
  Assert.AreEqual('ab Zeile 2:|+ b', string.Join('|', mLines));
end;

procedure TAtlasExternalChangesTests.TextDiffReportsTrailingNewline;
var
  mLines: TArray<string>;
begin
  // Eine zusätzliche letzte Zeilenschaltung ist ein Unterschied (früher von Split verschluckt).
  mLines := TAtlasTextDiff.Lines('a'#10'b', 'a'#10'b'#10);
  Assert.AreEqual('ab Zeile 3:|+ ', string.Join('|', mLines));
  // Alleinstehendes CR trennt Zeilen wie LF.
  Assert.AreEqual(0, Integer(Length(TAtlasTextDiff.Lines('a'#13'b', 'a'#10'b'))), 'CR wie LF');
end;

procedure TAtlasExternalChangesTests.BlocksShowEveryChangeWithItsSurroundings(ACount: Integer);
var
  mOld: TArray<string>;
  mNew: string;
  mIndex: Integer;
begin
  // Eine Änderung vorn, eine hinten, dazu eine Zeile mehr: Dazwischen darf nichts als geändert gelten.
  mOld := nil;
  SetLength(mOld, ACount);
  for mIndex := 0 to High(mOld) do
  begin
    mOld[mIndex] := IntToStr(mIndex + 1);
  end;
  mNew := string.Join(#10, mOld).Replace(#10'10'#10, #10'zehn'#10).Replace(Format(#10'%d'#10,
    [ACount - 100]), Format(#10'%d'#10'neu'#10, [ACount - 100]));
  Assert.AreEqual('ab Zeile 7:|  7|  8|  9|- 10|+ zehn|  11|  12|  13|' +
    Format('ab Zeile %0:d:|  %0:d|  %1:d|  %2:d|+ neu|  %3:d|  %4:d|  %5:d', [ACount - 102, ACount - 101,
    ACount - 100, ACount - 99, ACount - 98, ACount - 97]),
    string.Join('|', TAtlasTextDiff.Blocks(string.Join(#10, mOld), mNew)));
end;

procedure TAtlasExternalChangesTests.BlocksJoinNeighboursAndReachTheEnds;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasTextDiff.Blocks('a'#13#10'b', 'a'#10'b'))), 'gleich trotz Zeilenenden');
  Assert.AreEqual('ab Zeile 1:|- a|+ A|  b|  c|  d|  e|- f|+ F',
    string.Join('|', TAtlasTextDiff.Blocks('a'#10'b'#10'c'#10'd'#10'e'#10'f', 'A'#10'b'#10'c'#10'd'#10'e'#10'F')));
end;

procedure TAtlasExternalChangesTests.ReturningFileIsReloaded;
var
  mChanges: TAtlasExternalChanges;
begin
  mChanges := TAtlasExternalChanges.Create;
  try
    mChanges.Observe([F('C:\P\A.pas', 1)], 0);
    mChanges.Observe([F('C:\P\A.pas', 0, False, False)], 100);
    Assert.AreEqual('A.pas=gelöscht ', Text(mChanges.TakeBatch));
    mChanges.Observe([F('C:\P\A.pas', 7)], 5000);
    Assert.IsTrue(mChanges.Due(5500));
    Assert.AreEqual('A.pas=neu ', Text(mChanges.TakeBatch));
    mChanges.Observe([F('C:\P\A.pas', 7)], 6000);
    Assert.IsFalse(mChanges.Due(9000));
  finally
    mChanges.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasExternalChangesTests);

end.