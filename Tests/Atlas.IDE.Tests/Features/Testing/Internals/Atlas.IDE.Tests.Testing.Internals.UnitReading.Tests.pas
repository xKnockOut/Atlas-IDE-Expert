unit Atlas.IDE.Tests.Testing.Internals.UnitReading.Tests;

// Tests des Lesens im Hintergrund mit gestelltem Auftrag, gestellter Platte und Uhr: in Portionen, nur auf Nachfrage,
// nie über ungespeicherten Text, und was währenddessen gespeichert wurde, wird noch einmal gelesen.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.Tests.Testing.Internals.UnitScans,
  Atlas.IDE.Tests.Testing.Internals.UnitReading;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasTestUnitReadingTests = class
  private
    FScans: IAtlasTestUnitScans;
    FReading: TAtlasTestUnitReading;
    FFiles: TArray<string>;
    /// <summary>Gestarteter Auftrag; nil ohne.</summary>
    FWork: TProc;
    FDone: TProc;
    /// <summary>Lässt sich im Hintergrund etwas starten?</summary>
    FCanStart: Boolean;
    FNow: UInt64;
    /// <summary>So lange dauert das Lesen einer Datei, Millisekunden.</summary>
    FReadMs: Integer;
    FAge: TDateTime;
    FCancelled: Boolean;
    /// <summary>Diese Datei lässt sich nicht lesen: das Lesen wirft.</summary>
    FBroken: string;
    /// <summary>Von der Platte gelesene Dateien in der Reihenfolge.</summary>
    FDisk: string;
    /// <summary>Im Hauptthread gelesene Dateien.</summary>
    FMain: Integer;
    /// <summary>Haken über die Felder.</summary>
    function Hooks: TAtlasTestReadingHooks;
    /// <summary>Hintergrundteil des gestarteten Auftrags; Ausnahmen verwirft er wie die Aufträge der IDE.</summary>
    procedure Work;
    /// <summary>Der gestartete Auftrag endet: Hintergrundteil, dann Hauptthread.</summary>
    procedure Finish;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Die Frage selbst liest nichts; nach dem Auftrag ist alles gemerkt.</summary>
    [Test]
    procedure ReadsInTheBackground;
    /// <summary>Eine Portion endet nach ihrer Zeit; die nächste Frage liest dort weiter.</summary>
    [Test]
    procedure LargeProjectsComeInPortions;
    /// <summary>Fragt niemand mehr, startet nichts.</summary>
    [Test]
    procedure NobodyAsksNothingReads;
    /// <summary>Beim Entladen endet die Portion vor der nächsten Datei.</summary>
    [Test]
    procedure CancelledStopsBeforeTheNextFile;
    [Test]
    procedure UnsavedIsLeftToTheEditor;
    /// <summary>Während des Lesens gespeichert: Der alte Text zählt nicht.</summary>
    [Test]
    procedure SavedMeanwhileIsReadAgain;
    /// <summary>Ein neuer Durchgang liest nur, was sich geändert hat.</summary>
    [Test]
    procedure NextPassReadsOnlyChanges;
    [Test]
    procedure BrokenFileDoesNotStopTheRest;
    /// <summary>Ohne Hintergrund liest der Aufrufer selbst, statt ewig zu warten.</summary>
    [Test]
    procedure WithoutBackgroundTheCallerReads;
    [Test]
    procedure WithoutFilesNothingIsRead;
  end;

implementation

const
  cAge = 1;

/// <summary>Zeilen einer Testunit.</summary>
function UnitLines: TArray<string>;
begin
  Result := TArray<string>.Create('unit T;', 'interface', 'uses', '  DUnitX.TestFramework;', 'type', '  [TestFixture]',
    '  TFoo = class', '  public', '    [Test] procedure A;', '  end;');
end;

procedure TAtlasTestUnitReadingTests.Setup;
begin
  FCanStart := True;
  FNow := 100000;
  FReadMs := 1;
  FAge := cAge;
  FCancelled := False;
  FBroken := '';
  FDisk := '';
  FMain := 0;
  FFiles := TArray<string>.Create('A.pas', 'B.pas', 'C.pas');
  FScans := TAtlasTestUnitScans.Create(
    function(const AFileName: string; out ALines: TArray<string>): Boolean
    begin
      Inc(FMain);
      ALines := UnitLines;
      Result := True;
    end,
    function(const AFileName: string): TDateTime
    begin
      Result := FAge;
    end);
  FReading := TAtlasTestUnitReading.Create(FScans, Hooks);
end;

procedure TAtlasTestUnitReadingTests.TearDown;
begin
  FWork := nil;
  FDone := nil;
  FreeAndNil(FReading);
  FScans := nil;
  FFiles := nil;
  FBroken := '';
  FDisk := '';
end;

function TAtlasTestUnitReadingTests.Hooks: TAtlasTestReadingHooks;
begin
  Result.Background :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := FCanStart;
      if Result then
      begin
        FWork := AWork;
        FDone := ADone;
      end;
    end;
  Result.DiskLines :=
    function(const AFileName: string; out ALines: TArray<string>): Boolean
    begin
      Inc(FNow, FReadMs);
      if AFileName = FBroken then
      begin
        raise EInvalidOpException.Create('kaputt');
      end;
      FDisk := FDisk + ChangeFileExt(AFileName, '');
      ALines := UnitLines;
      Result := True;
    end;
  Result.AgeOf :=
    function(const AFileName: string): TDateTime
    begin
      Result := FAge;
    end;
  Result.Cancelled :=
    function: Boolean
    begin
      Result := FCancelled;
    end;
  Result.Ticks :=
    function: UInt64
    begin
      Result := FNow;
    end;
end;

procedure TAtlasTestUnitReadingTests.Work;
begin
  try
    FWork();
  except
    on E: EInvalidOpException do
    begin
      FNow := FNow + 1;
    end;
  end;
  FWork := nil;
end;

procedure TAtlasTestUnitReadingTests.Finish;
var
  mDone: TProc;
begin
  Work;
  mDone := FDone;
  FDone := nil;
  mDone();
end;

procedure TAtlasTestUnitReadingTests.ReadsInTheBackground;
begin
  Assert.IsFalse(FReading.Ready(FFiles));
  Assert.IsTrue(FReading.Running);
  Assert.AreEqual('', FDisk, 'die Frage liest nichts');
  Assert.IsFalse(FReading.Ready(FFiles), 'läuft noch');
  Finish;
  Assert.IsFalse(FReading.Running);
  Assert.IsTrue(FReading.Ready(FFiles));
  Assert.AreEqual('ABC', FDisk);
  Assert.IsTrue(FScans.Latest('b.pas').IsTest);
  Assert.AreEqual(0, FMain, 'im Hauptthread nichts gelesen');
end;

procedure TAtlasTestUnitReadingTests.LargeProjectsComeInPortions;
begin
  FReadMs := TAtlasTestUnitReading.cPortionMs div 2;
  FReading.Ready(FFiles);
  Finish;
  Assert.AreEqual('AB', FDisk, 'Zeit um');
  Assert.IsFalse(FReading.Ready(FFiles));
  Finish;
  Assert.AreEqual('ABC', FDisk, 'weiter, nicht von vorn');
  Assert.IsTrue(FReading.Ready(FFiles));
end;

procedure TAtlasTestUnitReadingTests.NobodyAsksNothingReads;
begin
  FReadMs := TAtlasTestUnitReading.cPortionMs;
  FReading.Ready(FFiles);
  Finish;
  Assert.AreEqual('A', FDisk);
  Assert.IsFalse(Assigned(FWork), 'erst die nächste Frage liest weiter');
  Assert.IsFalse(FReading.Running);
end;

procedure TAtlasTestUnitReadingTests.CancelledStopsBeforeTheNextFile;
begin
  FReading.Ready(FFiles);
  FCancelled := True;
  Finish;
  Assert.AreEqual('', FDisk);
end;

procedure TAtlasTestUnitReadingTests.UnsavedIsLeftToTheEditor;
begin
  FScans.NoteUnsaved(TArray<string>.Create('b.pas'));
  FReading.Ready(FFiles);
  // C wird ungespeichert, während der Auftrag sie von der Platte liest.
  Work;
  FScans.NoteUnsaved(TArray<string>.Create('B.pas', 'C.pas'));
  FWork := procedure begin end;
  Finish;
  Assert.AreEqual('AC', FDisk);
  Assert.IsTrue(FReading.Ready(FFiles));
  Assert.IsTrue(FScans.Latest('C.pas').IsTest);
  Assert.AreEqual(1, FMain, 'der Text aus dem Editor');
end;

procedure TAtlasTestUnitReadingTests.SavedMeanwhileIsReadAgain;
begin
  FReading.Ready(FFiles);
  Work;
  FScans.Forget('A.pas');
  FWork := procedure begin end;
  Finish;
  Assert.IsFalse(FReading.Ready(FFiles));
  Finish;
  Assert.AreEqual('ABCABC', FDisk);
  Assert.IsTrue(FReading.Ready(FFiles));
  FScans.Forget('B.pas');
  Assert.IsFalse(FReading.Ready(FFiles), 'nach dem Durchgang gespeichert');
  Finish;
  Assert.AreEqual('ABCABCB', FDisk, 'nur diese Datei');
end;

procedure TAtlasTestUnitReadingTests.NextPassReadsOnlyChanges;
begin
  FReading.Ready(FFiles);
  Finish;
  Assert.IsTrue(FReading.Ready(FFiles));
  FNow := FNow + TAtlasTestUnitReading.cFreshMs + 1;
  Assert.IsFalse(FReading.Ready(FFiles), 'Änderungszeiten wieder prüfen');
  Finish;
  Assert.IsTrue(FReading.Ready(FFiles));
  Assert.AreEqual('ABC', FDisk, 'unverändert');
  FAge := 2;
  FNow := FNow + TAtlasTestUnitReading.cFreshMs + 1;
  FReading.Ready(FFiles);
  Finish;
  Assert.AreEqual('ABCABC', FDisk, 'geändert');
end;

procedure TAtlasTestUnitReadingTests.BrokenFileDoesNotStopTheRest;
begin
  FBroken := 'B.pas';
  FReading.Ready(FFiles);
  Finish;
  Assert.IsFalse(FReading.Ready(FFiles));
  Finish;
  Assert.IsTrue(FReading.Ready(FFiles));
  Assert.AreEqual('AC', FDisk);
  Assert.IsFalse(FScans.Latest('B.pas').IsTest);
end;

procedure TAtlasTestUnitReadingTests.WithoutBackgroundTheCallerReads;
begin
  FCanStart := False;
  Assert.IsTrue(FReading.Ready(FFiles));
  Assert.IsFalse(FReading.Running);
  Assert.IsTrue(FScans.Latest('A.pas').IsTest);
  Assert.AreEqual(1, FMain);
end;

procedure TAtlasTestUnitReadingTests.WithoutFilesNothingIsRead;
begin
  Assert.IsTrue(FReading.Ready(nil));
  Assert.IsFalse(Assigned(FWork));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTestUnitReadingTests);

end.
