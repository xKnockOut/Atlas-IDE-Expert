unit Atlas.Common.Findings.MinimalCase.Site.Tests;

// Stelle einer Compilermeldung im Minimalfall (#3933): Verkleinern um sie herum, Eingriffe in sie, Umbenennen,
// Zeichenketten und Kommentare, Stellen außerhalb einer Routine.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Findings.MinimalCase.Site;

type
  [TestFixture]
  TMinimalCaseSiteTests = class
  private
    FSite: TMinimalCaseSite;
  public
    [TearDown]
    procedure TearDown;
    /// <summary>Andere Routinen und Kommentare dürfen fallen, die Zeile der Meldung wandert mit.</summary>
    [Test]
    procedure SiteFollowsReducedText;
    /// <summary>Fehlt eine Anweisung der Routine, gilt die Stelle nicht mehr.</summary>
    [Test]
    procedure ChangedRoutineLosesSite;
    /// <summary>Neutralisierte Namen und Zeichenketten ändern die Stelle nicht.</summary>
    [Test]
    procedure RenamedTextKeepsSite;
    /// <summary>Außerhalb einer Routine zählt die Zeile; eine gleich gebaute andere Zeile ersetzt sie nicht.</summary>
    [Test]
    procedure DeclarationIsNotReplacedByAnother;
    /// <summary>Eine leere Zeile ist keine Stelle.</summary>
    [Test]
    procedure EmptyLineIsNoSite;
  end;

implementation

uses
  System.SysUtils;

const
  cHead = 'unit U;'#13#10'interface'#13#10'var'#13#10'  Alpha: Integer;'#13#10'  Beta: Integer;'#13#10 +
    'implementation'#13#10;
  cOther = 'procedure Other;'#13#10'begin'#13#10'end;'#13#10;
  cRoutine = 'procedure Work;'#13#10'begin'#13#10'  Alpha := 1; // Hinweis'#13#10'  Beta := ''Text'';'#13#10 +
    'end;'#13#10;
  cEnd = 'end.';
  // Zeile von Beta := 'Text' in cHead + cOther + cRoutine + cEnd.
  cLine = 12;

{ TMinimalCaseSiteTests }

procedure TMinimalCaseSiteTests.TearDown;
begin
  FreeAndNil(FSite);
end;

procedure TMinimalCaseSiteTests.SiteFollowsReducedText;
var
  mReduced: string;
begin
  FSite := TMinimalCaseSite.Create(cHead + cOther + cRoutine + cEnd, cLine);
  Assert.AreEqual(cLine, FSite.Line);
  Assert.IsTrue(FSite.Holds(cHead + cOther + cRoutine + cEnd), 'Ausgangstext');
  mReduced := cHead + cRoutine.Replace(' // Hinweis', '') + cEnd;
  Assert.IsTrue(FSite.Holds(mReduced), 'verkleinert');
  Assert.AreEqual(cLine, FSite.Line, 'noch nicht übernommen');
  FSite.Accept(mReduced);
  Assert.AreEqual(cLine - 3, FSite.Line);
end;

procedure TMinimalCaseSiteTests.ChangedRoutineLosesSite;
begin
  FSite := TMinimalCaseSite.Create(cHead + cOther + cRoutine + cEnd, cLine);
  Assert.IsFalse(FSite.Holds(cHead + cOther + cRoutine.Replace('  Alpha := 1; // Hinweis'#13#10, '') + cEnd));
end;

procedure TMinimalCaseSiteTests.RenamedTextKeepsSite;
var
  mRenamed: string;
begin
  FSite := TMinimalCaseSite.Create(cHead + cOther + cRoutine + cEnd, cLine);
  mRenamed := (cHead + cOther + cRoutine + cEnd).Replace('Alpha', 'Value1').Replace('Beta', 'Value2').Replace('Text',
    'abc').Replace('Work', 'Routine1');
  Assert.IsTrue(FSite.Holds(mRenamed));
  FSite.Accept(mRenamed);
  Assert.IsTrue(FSite.Holds(mRenamed.Replace(cOther, '')), 'danach verkleinert');
  Assert.IsFalse(FSite.Holds(cHead + cRoutine + cEnd), 'andere Namen und andere Zahl der Token');
end;

procedure TMinimalCaseSiteTests.DeclarationIsNotReplacedByAnother;
const
  cBeta = 4;
begin
  FSite := TMinimalCaseSite.Create(cHead + cEnd, cBeta);
  Assert.IsTrue(FSite.Holds((cHead + cEnd).Replace('  Alpha: Integer;'#13#10, '')), 'Zeile davor entfernt');
  Assert.IsFalse(FSite.Holds((cHead + cEnd).Replace('  Beta: Integer;'#13#10, '')), 'Zeile selbst entfernt');
end;

procedure TMinimalCaseSiteTests.EmptyLineIsNoSite;
begin
  FSite := TMinimalCaseSite.Create('unit U;'#13#10#13#10'interface'#13#10'implementation'#13#10'end.', 1);
  Assert.IsFalse(FSite.Holds('unit U;'#13#10#13#10'interface'#13#10'implementation'#13#10'end.'));
end;

initialization
  TDUnitX.RegisterTestFixture(TMinimalCaseSiteTests);

end.
