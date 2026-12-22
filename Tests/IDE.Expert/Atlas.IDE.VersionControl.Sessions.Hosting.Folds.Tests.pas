unit Atlas.IDE.VersionControl.Sessions.Hosting.Folds.Tests;

// Gefaltete Bereiche aus den sichtbaren Zeilen des Editors (#513): Sprung in den Zeilennummern, wieder aufgeklappt,
// außerhalb des sichtbaren Bereichs und nach einer Änderung der Zeilenzahl.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.VersionControl.Sessions.Hosting.Folds;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasBranchSessionFoldsTests = class
  private
    FFolds: TAtlasBranchSessionFolds;
    /// <summary>Bekannte Faltungen der Datei bei ALineCount Zeilen, durch Komma getrennt.</summary>
    function Known(const AFileName: string; ALineCount: Integer): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ein Sprung in den Zeilen ist ein gefalteter Bereich; seine erste Zeile zählt.</summary>
    [Test]
    procedure JumpIsAFold;
    /// <summary>Lückenlose Zeilen: nichts gefaltet.</summary>
    [Test]
    procedure ConsecutiveRowsHaveNoFold;
    /// <summary>Steht die Folgezeile wieder darunter, ist der Bereich aufgeklappt.</summary>
    [Test]
    procedure OpenedFoldIsForgotten;
    /// <summary>Was gerade nicht zu sehen ist, bleibt gemerkt; die Liste steigt auf.</summary>
    [Test]
    procedure FoldsOutsideTheViewStay;
    /// <summary>Die letzte sichtbare Zeile sagt nichts über den Bereich darunter.</summary>
    [Test]
    procedure LastRowKeepsItsFold;
    /// <summary>Ein Bereich, der in einem größeren verschwunden ist, bleibt gemerkt.</summary>
    [Test]
    procedure FoldInsideAFoldStays;
    /// <summary>Andere Zeilenzahl: Es gilt nur, was jetzt zu sehen ist.</summary>
    [Test]
    procedure AnotherLineCountStartsAgain;
    /// <summary>Jede Datei hat ihre Faltungen, ohne Groß-/Kleinschreibung im Namen.</summary>
    [Test]
    procedure FilesAreSeparate;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasBranchSessionFoldsTests }

procedure TAtlasBranchSessionFoldsTests.Setup;
begin
  FFolds := TAtlasBranchSessionFolds.Create;
end;

procedure TAtlasBranchSessionFoldsTests.TearDown;
begin
  FFolds.Free;
end;

function TAtlasBranchSessionFoldsTests.Known(const AFileName: string; ALineCount: Integer): string;
var
  mLine: Integer;
  mTexts: TArray<string>;
begin
  mTexts := nil;
  for mLine in FFolds.FoldsOf(AFileName, ALineCount) do
  begin
    mTexts := mTexts + [IntToStr(mLine)];
  end;
  Result := string.Join(',', mTexts);
end;

procedure TAtlasBranchSessionFoldsTests.JumpIsAFold;
begin
  FFolds.Seen('A.pas', 100, [1, 2, 3, 10, 11, 30]);
  Assert.AreEqual('3,11', Known('A.pas', 100));
end;

procedure TAtlasBranchSessionFoldsTests.ConsecutiveRowsHaveNoFold;
begin
  FFolds.Seen('A.pas', 100, [5, 6, 7, 8]);
  Assert.AreEqual('', Known('A.pas', 100));
  Assert.AreEqual('', Known('B.pas', 100), 'nie gesehen');
end;

procedure TAtlasBranchSessionFoldsTests.OpenedFoldIsForgotten;
begin
  FFolds.Seen('A.pas', 100, [1, 2, 3, 10, 11, 30]);
  FFolds.Seen('A.pas', 100, [1, 2, 3, 4, 5, 6]);
  Assert.AreEqual('11', Known('A.pas', 100));
end;

procedure TAtlasBranchSessionFoldsTests.FoldsOutsideTheViewStay;
begin
  FFolds.Seen('A.pas', 200, [100, 101, 120]);
  FFolds.Seen('A.pas', 200, [1, 2, 20, 21]);
  Assert.AreEqual('2,101', Known('A.pas', 200));
end;

procedure TAtlasBranchSessionFoldsTests.LastRowKeepsItsFold;
begin
  FFolds.Seen('A.pas', 200, [10, 11, 30]);
  FFolds.Seen('A.pas', 200, [9, 10, 11]);
  Assert.AreEqual('11', Known('A.pas', 200));
end;

procedure TAtlasBranchSessionFoldsTests.FoldInsideAFoldStays;
begin
  FFolds.Seen('A.pas', 200, [10, 11, 20, 21]);
  FFolds.Seen('A.pas', 200, [5, 6, 50, 51]);
  Assert.AreEqual('6,11', Known('A.pas', 200));
end;

procedure TAtlasBranchSessionFoldsTests.AnotherLineCountStartsAgain;
begin
  FFolds.Seen('A.pas', 200, [100, 101, 120]);
  Assert.AreEqual('', Known('A.pas', 201));
  FFolds.Seen('A.pas', 201, [1, 2, 20]);
  Assert.AreEqual('2', Known('A.pas', 201));
end;

procedure TAtlasBranchSessionFoldsTests.FilesAreSeparate;
begin
  FFolds.Seen('C:\App\A.pas', 100, [1, 10]);
  FFolds.Seen('C:\App\B.pas', 100, [2, 10]);
  Assert.AreEqual('1', Known('c:\app\a.PAS', 100));
  Assert.AreEqual('2', Known('C:\App\B.pas', 100));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBranchSessionFoldsTests);

end.
