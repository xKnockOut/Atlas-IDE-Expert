/// <summary>Tests der Testberichte aus ZIP-Artefakten (#1435).</summary>
unit Atlas.IDE.Tracker.Issues.Internals.CiTestArchive.Tests;

// Testberichte aus dem ZIP-Artefakt eines CI-Laufs (#1435): mehrere Berichte, andere Dateien, defekte und zu große
// Archive. Die Archive entstehen im Test.

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests von TAtlasCiTestArchive.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasCiTestArchiveTests = class
  public
    /// <summary>Alle Berichte des Archivs zählen zusammen.</summary>
    [Test]
    procedure AddsAllReports;
    /// <summary>Andere Dateien zählen nicht.</summary>
    [Test]
    procedure IgnoresOtherFiles;
    /// <summary>Ohne Bericht bleiben die Tests unbekannt.</summary>
    [Test]
    procedure KeepsBuildWithoutReports;
    /// <summary>Ein defektes Archiv lässt die Tests unbekannt.</summary>
    [Test]
    procedure RejectsBrokenArchive;
    /// <summary>Ein Archiv je Plattform: alle zählen, und nur, wenn sich jedes lesen lässt.</summary>
    [Test]
    procedure AddsAllArchivesOrNone;
    /// <summary>Entpackt über der Grenze: nichts gelesen (ZIP-Bombe).</summary>
    [Test]
    procedure RejectsTooLargeReports;
    /// <summary>Die Grenze gilt für alle Archive zusammen; ein zu großes verwirft auch die kleinen.</summary>
    [Test]
    procedure LimitCountsOverAllArchives;
    /// <summary>Das Verzeichnis nennt eine zu kleine Größe: Entpackt wird nicht mehr als angegeben.</summary>
    [Test]
    procedure ReadsNoMoreThanDeclared;
    /// <summary>Der NUnit-Bericht von DUnitX nennt nur „Methode“: Die Fixture kommt dazu, sonst hieße jede gleich.
    /// </summary>
    [Test]
    procedure NamesFailuresWithFixture;
    /// <summary>Ungültiges UTF-8 hinter einer BOM (Umlaut in ANSI): keine Ausnahme, der Build gilt weiter.</summary>
    [Test]
    procedure InvalidUtf8DoesNotRaise;
    /// <summary>Ist die Zeit um, liest Atlas keinen weiteren Bericht; die Tests bleiben unbekannt (#4307).</summary>
    [Test]
    procedure StopsBetweenReports;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Tests.CiArchive,
  Atlas.IDE.Tracker.Issues.Internals.CiTestArchive;

const
  cOnePassed = '<testsuites><testsuite name="B"><testcase classname="B.Tests.TB" name="Ok"/></testsuite></testsuites>';

{ TAtlasCiTestArchiveTests }

procedure TAtlasCiTestArchiveTests.AddsAllReports;
var
  mBuild: TAtlasCiBuild;
begin
  mBuild := TAtlasCiBuild.Empty;
  mBuild.Number := 7;
  Assert.IsTrue(TAtlasCiTestArchive.Read([TTestCiArchive.Zip(['win32/junit.xml', 'win64/junit.xml'],
    [TTestCiArchive.cJUnit, cOnePassed])], mBuild));
  Assert.IsTrue(mBuild.TestsKnown);
  Assert.AreEqual(2, mBuild.Passed);
  Assert.AreEqual(2, mBuild.Failed, 'failure und error');
  Assert.AreEqual(1, mBuild.Skipped);
  Assert.AreEqual(2, Integer(Length(mBuild.Failures)));
  Assert.AreEqual('Kasse.Tests.TRechner.Summe', mBuild.Failures[0].Test);
  Assert.AreEqual('Erwartet 3, erhalten 2', mBuild.Failures[0].Message);
  Assert.AreEqual(7, mBuild.Number, 'der Build bleibt');
end;

procedure TAtlasCiTestArchiveTests.IgnoresOtherFiles;
var
  mBuild: TAtlasCiBuild;
begin
  mBuild := TAtlasCiBuild.Empty;
  Assert.IsTrue(TAtlasCiTestArchive.Read([TTestCiArchive.Zip(['log.txt', 'coverage.xml', 'junit.XML'],
    ['kein Bericht', '<coverage/>', TTestCiArchive.cJUnit])], mBuild));
  Assert.AreEqual(1, mBuild.Passed);
end;

procedure TAtlasCiTestArchiveTests.KeepsBuildWithoutReports;
var
  mBuild: TAtlasCiBuild;
begin
  mBuild := TAtlasCiBuild.Empty;
  Assert.IsFalse(TAtlasCiTestArchive.Read([TTestCiArchive.Zip(['log.txt'], ['x'])], mBuild));
  Assert.IsFalse(TAtlasCiTestArchive.Read([TTestCiArchive.Zip(['junit.xml'], ['<testsuites/>'])], mBuild),
    'ohne Tests');
  Assert.IsFalse(mBuild.TestsKnown);
end;

procedure TAtlasCiTestArchiveTests.RejectsBrokenArchive;
var
  mBuild: TAtlasCiBuild;
begin
  mBuild := TAtlasCiBuild.Empty;
  Assert.IsFalse(TAtlasCiTestArchive.Read([TEncoding.UTF8.GetBytes('{"message": "Not Found"}')], mBuild));
  Assert.IsFalse(TAtlasCiTestArchive.Read(TArray<TBytes>.Create(nil), mBuild), 'leer');
  Assert.IsFalse(TAtlasCiTestArchive.Read(nil, mBuild), 'keins');
  Assert.IsFalse(mBuild.TestsKnown);
end;

procedure TAtlasCiTestArchiveTests.AddsAllArchivesOrNone;
var
  mBuild: TAtlasCiBuild;
  mFirst, mSecond: TBytes;
begin
  mFirst := TTestCiArchive.Zip(['junit.xml'], [TTestCiArchive.cJUnit]);
  mSecond := TTestCiArchive.Zip(['junit.xml'], [cOnePassed]);
  mBuild := TAtlasCiBuild.Empty;
  Assert.IsFalse(TAtlasCiTestArchive.Read([mFirst, TEncoding.UTF8.GetBytes('defekt')], mBuild));
  Assert.IsFalse(mBuild.TestsKnown, 'keine halben Zahlen');
  Assert.IsTrue(TAtlasCiTestArchive.Read([mFirst, mSecond], mBuild));
  Assert.AreEqual(2, mBuild.Passed);
  Assert.AreEqual(2, mBuild.Failed);
end;

procedure TAtlasCiTestArchiveTests.RejectsTooLargeReports;
var
  mBuild: TAtlasCiBuild;
  mLarge: string;
begin
  mBuild := TAtlasCiBuild.Empty;
  // Ein Kommentar über der Grenze: im Archiv klein, entpackt groß.
  mLarge := '<!--' + StringOfChar(' ', TAtlasCiTestArchive.cMaxReportBytes) + '-->' + TTestCiArchive.cJUnit;
  Assert.IsFalse(TAtlasCiTestArchive.Read([TTestCiArchive.Zip(['junit.xml'], [mLarge])], mBuild));
  Assert.IsFalse(mBuild.TestsKnown);
end;

procedure TAtlasCiTestArchiveTests.LimitCountsOverAllArchives;
var
  mBuild: TAtlasCiBuild;
  mHalf, mSmall: TBytes;
begin
  mBuild := TAtlasCiBuild.Empty;
  mSmall := TTestCiArchive.Zip(['junit.xml'], [TTestCiArchive.cJUnit]);
  mHalf := TTestCiArchive.Zip(['junit.xml'],
    [TTestCiArchive.cJUnit + StringOfChar(' ', TAtlasCiTestArchive.cMaxReportBytes div 2)]);
  Assert.IsTrue(TAtlasCiTestArchive.Read([mSmall, mHalf], mBuild), 'zusammen unter der Grenze');
  Assert.AreEqual(2, mBuild.Passed);
  mBuild := TAtlasCiBuild.Empty;
  Assert.IsFalse(TAtlasCiTestArchive.Read([mSmall, mHalf, mHalf], mBuild), 'zusammen darüber');
  Assert.IsFalse(mBuild.TestsKnown);
end;

/// <summary>AZip mit der entpackten Größe ASize im Eintrag des zentralen Verzeichnisses.</summary>
function WithDeclaredSize(const AZip: TBytes; ASize: Cardinal): TBytes;
const
  // Kennung "PK#1#2" des Eintrags im Verzeichnis und Lage der entpackten Größe darin.
  cSignature: array[0..3] of Byte = ($50, $4B, $01, $02);
  cSizeOffset = 24;
var
  mIndex: Integer;
begin
  Result := Copy(AZip, 0, Length(AZip));
  mIndex := Length(Result) - cSizeOffset - SizeOf(ASize);
  while (mIndex > 0) and not CompareMem(@Result[mIndex], @cSignature, SizeOf(cSignature)) do
  begin
    Dec(mIndex);
  end;
  Move(ASize, Result[mIndex + cSizeOffset], SizeOf(ASize));
end;

procedure TAtlasCiTestArchiveTests.ReadsNoMoreThanDeclared;
var
  mBuild: TAtlasCiBuild;
  mZip: TBytes;
begin
  mZip := TTestCiArchive.Zip(['junit.xml'], [TTestCiArchive.cJUnit]);
  mBuild := TAtlasCiBuild.Empty;
  Assert.IsTrue(TAtlasCiTestArchive.Read([WithDeclaredSize(mZip, Length(TTestCiArchive.cJUnit))], mBuild),
    'richtige Größe');
  mBuild := TAtlasCiBuild.Empty;
  Assert.IsFalse(TAtlasCiTestArchive.Read([WithDeclaredSize(mZip, 40)], mBuild), 'abgeschnitten ist kein Bericht');
  Assert.IsFalse(mBuild.TestsKnown);
end;

procedure TAtlasCiTestArchiveTests.NamesFailuresWithFixture;
const
  cCase = '<test-case name="%s" result="%s"><failure><message>x</message></failure></test-case>';
  cFixture = '<test-suite type="Fixture" name="%s"><results>%s</results></test-suite>';
var
  mBuild: TAtlasCiBuild;
  mReport: string;
begin
  mReport := '<test-results><test-suite type="Namespace" name="Kasse"><results>' +
    Format(cFixture, ['TKundeTests', Format(cCase, ['Speichern', 'Failure'])]) +
    Format(cFixture, ['TArtikelTests', Format(cCase, ['Speichern', 'Error']) +
    Format(cCase, ['Mal(1.5, 2)', 'Failure'])]) +
    Format(cFixture, ['TVoll', Format(cCase, ['Kasse.Tests.TVoll.Laden', 'Failure'])]) +
    '</results></test-suite></test-results>';
  mBuild := TAtlasCiBuild.Empty;
  Assert.IsTrue(TAtlasCiTestArchive.Read([TTestCiArchive.Zip(['dunitx-results.xml'], [mReport])], mBuild));
  Assert.AreEqual(4, Integer(Length(mBuild.Failures)));
  Assert.AreEqual('TKundeTests.Speichern', mBuild.Failures[0].Test);
  Assert.AreEqual('TArtikelTests.Speichern', mBuild.Failures[1].Test);
  Assert.AreEqual('TArtikelTests.Mal(1.5, 2)', mBuild.Failures[2].Test);
  Assert.AreEqual('Kasse.Tests.TVoll.Laden', mBuild.Failures[3].Test, 'voller Name bleibt');
end;

procedure TAtlasCiTestArchiveTests.StopsBetweenReports;
var
  mBuild: TAtlasCiBuild;
  mZip: TBytes;
  mAsked, mLimit: Integer;
  mContinue: TFunc<Boolean>;
begin
  mBuild := TAtlasCiBuild.Empty;
  mZip := TTestCiArchive.Zip(['a.xml', 'b.xml'], [cOnePassed, cOnePassed]);
  mAsked := 0;
  mLimit := 3;
  mContinue :=
    function: Boolean
    begin
      Inc(mAsked);
      Result := mAsked <= mLimit;
    end;
  Assert.IsFalse(TAtlasCiTestArchive.Read([mZip, mZip], mBuild, mContinue));
  Assert.AreEqual(4, mAsked, 'vor jedem Bericht gefragt');
  Assert.IsFalse(mBuild.TestsKnown, 'keine halben Zahlen');
  mAsked := 0;
  mLimit := 4;
  Assert.IsTrue(TAtlasCiTestArchive.Read([mZip, mZip], mBuild, mContinue));
  Assert.AreEqual(4, mBuild.Passed);
end;

procedure TAtlasCiTestArchiveTests.InvalidUtf8DoesNotRaise;
var
  mBuild: TAtlasCiBuild;
  mReport: TBytes;
  mRead: Boolean;
begin
  // BOM, gültiger Anfang, dann ein ü in ANSI ($FC): Delphi wirft beim Dekodieren, FPC ersetzt das Zeichen.
  mReport := TBytes.Create($EF, $BB, $BF) + TEncoding.UTF8.GetBytes(TTestCiArchive.cJUnit + '<!--') +
    TBytes.Create($FC) + TEncoding.UTF8.GetBytes('-->');
  mBuild := TAtlasCiBuild.Empty;
  mBuild.Number := 7;
  mRead := TAtlasCiTestArchive.Read([TTestCiArchive.ZipBytes(['junit.xml'], [mReport])], mBuild);
  Assert.AreEqual(mRead, mBuild.TestsKnown);
  Assert.AreEqual(7, mBuild.Number);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCiTestArchiveTests);

end.
