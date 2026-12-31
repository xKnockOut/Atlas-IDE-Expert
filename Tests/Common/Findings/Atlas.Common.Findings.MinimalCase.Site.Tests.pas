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
    /// <summary>Ein Unit-Name mit Punkten zählt als ein Name: Das Neutralisieren macht daraus U1.</summary>
    [Test]
    procedure RenamedDottedUnitKeepsSite;
    /// <summary>Unit-Namen mit Punkten in uses, auch mit einem Schlüsselwort als Teil, zählen ebenso.</summary>
    [Test]
    procedure RenamedDottedUsesKeepSite;
    /// <summary>Entfernte Bereiche und ersetzte Texte in Direktiven ändern die Stelle nicht.</summary>
    [Test]
    procedure NeutralDirectivesKeepSite;
    /// <summary>Neutrale Bedingungssymbole und Dateinamen in der Routine ändern die Stelle nicht.</summary>
    [Test]
    procedure RenamedDirectivesKeepSite;
    /// <summary>Eine andere Direktive in der Routine ändert die Stelle.</summary>
    [Test]
    procedure ChangedDirectiveLosesSite;
    /// <summary>Außerhalb einer Routine zählt die Zeile; eine gleich gebaute andere Zeile ersetzt sie nicht.</summary>
    [Test]
    procedure DeclarationIsNotReplacedByAnother;
    /// <summary>Eine leere Zeile ist keine Stelle.</summary>
    [Test]
    procedure EmptyLineIsNoSite;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Findings.Internals.MinimalCase.Directives,
  Atlas.Common.Findings.Internals.MinimalCase.Neutralizer;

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

procedure TMinimalCaseSiteTests.RenamedDottedUnitKeepsSite;
var
  mText: string;
begin
  mText := (cHead + cOther + cRoutine + cEnd).Replace('unit U;', 'unit Kunden.Verwaltung;');
  FSite := TMinimalCaseSite.Create(mText, cLine);
  mText := TMinimalCaseNeutralizer.RenameNames(mText, nil);
  Assert.IsTrue(mText.StartsWith('unit U1;'), mText);
  Assert.IsTrue(FSite.Holds(mText), mText);
  FSite.Accept(mText);
  Assert.AreEqual(cLine, FSite.Line);
end;

procedure TMinimalCaseSiteTests.RenamedDottedUsesKeepSite;
var
  mText: string;
begin
  mText := (cHead + cOther + cRoutine + cEnd).Replace('interface'#13#10,
    'interface'#13#10'uses Kunden.Type.Basis, Kunden.Helfer;'#13#10);
  FSite := TMinimalCaseSite.Create(mText, cLine + 1);
  mText := TMinimalCaseNeutralizer.RenameNames(mText, nil);
  Assert.IsTrue(mText.Contains('uses U2, U3;'), mText);
  Assert.IsTrue(FSite.Holds(mText), mText);
end;

procedure TMinimalCaseSiteTests.NeutralDirectivesKeepSite;
var
  mText: string;
begin
  mText := (cHead + cOther + cRoutine + cEnd).Replace('  Alpha := 1;', '  {$REGION ''Kunde Meier''}'#13#10 +
    '  Alpha := 1;'#13#10'  {$ENDREGION}'#13#10'  {$MESSAGE HINT ''Kunde Meier''}');
  FSite := TMinimalCaseSite.Create(mText, cLine + 3);
  mText := TMinimalCaseNeutralizer.StripComments(mText);
  Assert.IsFalse(mText.Contains('REGION'), mText);
  Assert.IsTrue(FSite.Holds(mText), 'ohne Bereiche: ' + mText);
  FSite.Accept(mText);
  Assert.AreEqual(cLine + 1, FSite.Line);
  mText := TMinimalCaseNeutralizer.ScrubStrings(mText, False);
  Assert.IsFalse(mText.Contains('Meier'), mText);
  Assert.IsTrue(FSite.Holds(mText), 'ohne Texte: ' + mText);
end;

procedure TMinimalCaseSiteTests.RenamedDirectivesKeepSite;
var
  mText: string;
begin
  mText := (cHead + cOther + cRoutine + cEnd).Replace('  Alpha := 1;', '  {$IFDEF KUNDE}'#13#10'  Alpha := 1;'#13#10 +
    '  {$ELSEIF Defined(MEIER)}'#13#10'  {$I Kunde.inc}'#13#10'  {$ENDIF KUNDE}');
  FSite := TMinimalCaseSite.Create(mText, cLine + 4);
  mText := TMinimalCaseDirectives.Rename(TMinimalCaseNeutralizer.ScrubStrings(mText, False));
  Assert.IsFalse(mText.ToUpper.Contains('KUNDE'), mText);
  Assert.IsTrue(FSite.Holds(mText), mText);
  Assert.IsFalse(FSite.Holds(mText.Replace('IFDEF SYMBOL1', 'IFNDEF SYMBOL1')), 'andere Bedingung');
end;

procedure TMinimalCaseSiteTests.ChangedDirectiveLosesSite;
var
  mText: string;
begin
  mText := (cHead + cOther + cRoutine + cEnd).Replace('  Alpha := 1;', '  {$RANGECHECKS ON}'#13#10'  Alpha := 1;');
  FSite := TMinimalCaseSite.Create(mText, cLine + 1);
  Assert.IsTrue(FSite.Holds(mText), 'Ausgangstext');
  Assert.IsFalse(FSite.Holds(mText.Replace('RANGECHECKS ON', 'RANGECHECKS OFF')));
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
