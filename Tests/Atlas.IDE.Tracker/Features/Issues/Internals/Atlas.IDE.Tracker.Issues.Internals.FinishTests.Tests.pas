/// <summary>Tests der betroffenen Tests in der Prüfung beim Beenden (#2053).</summary>
unit Atlas.IDE.Tracker.Issues.Internals.FinishTests.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Tests.TestCatalogFake,
  Atlas.IDE.Base.Foundation.Tests,
  Atlas.IDE.Tracker.Issues.Internals.FinishTests;

type
  /// <summary>Zählen und Ausführen mit gestellter Testliste.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasFinishAffectedTests = class
  private
    FCatalog: TTestCatalogFake;
    /// <summary>Hält FCatalog.</summary>
    FKeep: IAtlasTestCatalog;
    FTests: TAtlasFinishAffected;
    /// <summary>Quellen: die Testliste (ohne AWithCatalog keine) und feste Änderungszeiten.</summary>
    function Hooks(AWithCatalog: Boolean): TAtlasFinishTestsHooks;
    /// <summary>Neuer Vergleich mit der Antwort AJson des Servers; ohne AWithCatalog fehlt das Modul Tests.</summary>
    procedure Compare(const AJson: string; AWithCatalog: Boolean = True);
    /// <summary>Antwort mit einer betroffenen Fixture und den geänderten Dateien AFiles.</summary>
    class function Changed(const AFiles: array of string): string; static;
  public
    /// <summary>Zwei bestandene Tests mit dem Code nach der Änderung an Alt.pas, vor der an Neu.pas.</summary>
    [Setup]
    procedure SetUp;
    /// <summary>Gibt Vergleich und Testliste frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Antwort, ohne lesbare Antwort und ohne Modul Tests ist nichts geprüft.</summary>
    [Test]
    procedure UncheckedWithoutAnswerOrCatalog;
    /// <summary>Ein Ergebnis zählt nur, wenn sein Testprogramm die jüngste Änderung enthält, auch die eines Formulars.
    /// </summary>
    [Test]
    procedure OldResultsDoNotCountAsPassed;
    /// <summary>Rot bleibt rot, auch wenn der Code danach geändert wurde.</summary>
    [Test]
    procedure OldFailureStaysRed;
    /// <summary>Ohne bekannte Änderungszeiten (gelöschte Dateien) zählt jedes Ergebnis.</summary>
    [Test]
    procedure UnknownTimesDoNotOutdate;
    /// <summary>Quellen außerhalb der Projekte stehen dabei, außer wenn ohnehin alle Tests nötig sind.</summary>
    [Test]
    procedure SourcesOutsideTheProjectsAreCounted;
    /// <summary>Alle Tests nötig: Solange die Testliste ihre Units liest, läuft das Zählen noch, ohne zu warten.
    /// </summary>
    [Test]
    procedure AllTestsDoNotWaitForReading;
    /// <summary>Ausgeführt werden die Tests aus der Antwort, bei „alle nötig“ alle.</summary>
    [Test]
    procedure RunsTheCountedTests;
    /// <summary>Tests in mehreren Testprojekten: Zuerst läuft das mit fehlenden oder veralteten Ergebnissen, dann das
    /// mit roten.</summary>
    [Test]
    procedure NextRunFillsTheGaps;
    /// <summary>Lässt sich nichts ausführen, sagt der Grund warum; ohne Antwort, Testliste oder betroffene Tests ist er
    /// leer.</summary>
    [Test]
    procedure RefusedRunGivesTheReason;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Internals.FinishCheck;

const
  /// <summary>Stand des Codes im letzten Testlauf (UTC).</summary>
  cRun = 46000.5;
  /// <summary>Eine betroffene Fixture mit zwei Methoden.</summary>
  cFixtureJson = '{"run":["TLaden"],"tests":[{"name":"Laden.Tests.TLaden","uri":"file:///c%3A/p/Laden.Tests.pas"}]}';
  /// <summary>Alle Tests nötig, eine Quelle außerhalb der Projekte.</summary>
  cAllJson = '{"all":true,"reason":"Projektdatei","tests":[],' +
    '"skipped":[{"uri":"file:///c%3A/x/C.pas","outside":true}]}';

{ TAtlasFinishAffectedTests }

procedure TAtlasFinishAffectedTests.SetUp;
begin
  FCatalog := TTestCatalogFake.Create(cRun);
  FKeep := FCatalog;
end;

procedure TAtlasFinishAffectedTests.TearDown;
begin
  FreeAndNil(FTests);
  FCatalog := nil;
  FKeep := nil;
end;

function TAtlasFinishAffectedTests.Hooks(AWithCatalog: Boolean): TAtlasFinishTestsHooks;
begin
  Result := Default(TAtlasFinishTestsHooks);
  if AWithCatalog then
  begin
    Result.Catalog :=
      function: IAtlasTestCatalog
      begin
        Result := FKeep;
      end;
  end;
  Result.SavedUtc :=
    function(AFileName: string): TDateTime
    begin
      Result := 0;
      if ExtractFileName(AFileName.Replace('\', '/')) = 'Alt.pas' then
      begin
        Result := cRun - 1;
      end
      else if ExtractFileExt(AFileName) = '.dfm' then
      begin
        Result := cRun + 1;
      end;
    end;
end;

procedure TAtlasFinishAffectedTests.Compare(const AJson: string; AWithCatalog: Boolean);
begin
  FreeAndNil(FTests);
  FTests := TAtlasFinishAffected.Create(Hooks(AWithCatalog));
  FTests.Take(AJson);
end;

class function TAtlasFinishAffectedTests.Changed(const AFiles: array of string): string;
var
  mFileName, mUris: string;
begin
  mUris := '';
  for mFileName in AFiles do
  begin
    mUris := mUris + ',"file:///c%3A/p/' + mFileName + '"';
  end;
  Result := cFixtureJson.Replace('{"run"', '{"files":[' + mUris.Substring(1) + '],"run"');
end;

procedure TAtlasFinishAffectedTests.UncheckedWithoutAnswerOrCatalog;
begin
  FTests := TAtlasFinishAffected.Create(Hooks(True));
  Assert.IsFalse(FTests.Known);
  Assert.IsTrue(FTests.Count.Progress = TAtlasFinishProgress.Missed, 'keine Antwort');
  Compare('kaputt');
  Assert.IsFalse(FTests.Known);
  Assert.IsTrue(FTests.Count.Progress = TAtlasFinishProgress.Missed, 'nicht lesbar');
  Compare(cFixtureJson, False);
  Assert.IsTrue(FTests.Known);
  Assert.IsTrue(FTests.Count.Progress = TAtlasFinishProgress.Missed, 'ohne Modul Tests');
  Compare('{"tests":[]}', False);
  Assert.IsTrue(FTests.Count.Progress = TAtlasFinishProgress.Done, 'nichts betroffen');
end;

procedure TAtlasFinishAffectedTests.OldResultsDoNotCountAsPassed;
begin
  Compare(Changed(['Alt.pas']));
  Assert.AreEqual(Integer(2), FTests.Count.Passed);
  Assert.AreEqual(Integer(0), FTests.Count.Outdated);
  Compare(Changed(['Neu.dfm', 'Alt.pas']));
  Assert.AreEqual(Integer(0), FTests.Count.Passed);
  Assert.AreEqual(Integer(2), FTests.Count.Outdated);
  FCatalog.BuiltUtc := cRun + 2;
  Assert.AreEqual(Integer(2), FTests.Count.Passed, 'neuer Lauf');
end;

procedure TAtlasFinishAffectedTests.OldFailureStaysRed;
begin
  FCatalog.States := TArray<TAtlasNamedTestState>.Create(TAtlasNamedTestState.Failed, TAtlasNamedTestState.NotRun);
  Compare(Changed(['Neu.dfm']));
  Assert.AreEqual(Integer(1), FTests.Count.Failed);
  Assert.AreEqual(Integer(1), FTests.Count.NotRun);
  Assert.AreEqual(Integer(0), FTests.Count.Outdated);
end;

procedure TAtlasFinishAffectedTests.UnknownTimesDoNotOutdate;
begin
  Compare(Changed(['Geloescht.pas']));
  Assert.AreEqual(Integer(2), FTests.Count.Passed);
end;

procedure TAtlasFinishAffectedTests.SourcesOutsideTheProjectsAreCounted;
begin
  Compare('{"tests":[],"skipped":[{"uri":"file:///c%3A/x/C.pas","outside":true},{"uri":"file:///c%3A/x/L.md"}]}');
  Assert.AreEqual(Integer(1), FTests.Count.Outside);
  Assert.AreEqual(Integer(0), FTests.Count.Total);
  Compare(cAllJson);
  Assert.IsTrue(FTests.Count.All);
  Assert.AreEqual(Integer(2), FTests.Count.Passed);
  Assert.AreEqual(Integer(0), FTests.Count.Outside);
end;

procedure TAtlasFinishAffectedTests.AllTestsDoNotWaitForReading;
begin
  FCatalog.Reading := True;
  Compare(cAllJson);
  Assert.IsTrue(FTests.Count.Progress = TAtlasFinishProgress.Running, 'liest noch');
  FCatalog.Reading := False;
  Assert.AreEqual(Integer(2), FTests.Count.Passed);
  Assert.AreEqual(Integer(0), FCatalog.Waits, 'nie im Hauptthread gelesen');
end;

procedure TAtlasFinishAffectedTests.RunsTheCountedTests;
var
  mReason: string;
begin
  Compare(cFixtureJson);
  Assert.IsTrue(FTests.Run(mReason));
  Assert.Contains(FCatalog.Runs, 'Laden.Tests.pas: TLaden;');
  Compare(cAllJson);
  Assert.IsTrue(FTests.Run(mReason));
  Assert.IsTrue(FCatalog.Runs.EndsWith(';: ;'), FCatalog.Runs);
end;

procedure TAtlasFinishAffectedTests.NextRunFillsTheGaps;
const
  cTwoProjects = '{"run":["TA.M","TB.M"],"tests":[{"name":"A.Tests.TA.M","uri":"file:///c%3A/p/A.Tests.pas"},' +
    '{"name":"B.Tests.TB","uri":"file:///c%3A/p/B.Tests.pas"}]}';
var
  mReason: string;
begin
  Compare(cTwoProjects);
  FCatalog.States := TArray<TAtlasNamedTestState>.Create(TAtlasNamedTestState.Failed, TAtlasNamedTestState.NotRun);
  Assert.IsTrue(FTests.Run(mReason));
  Assert.Contains(FCatalog.Runs, 'B.Tests.pas: TA.M,TB.M;', 'dort fehlt ein Ergebnis');
  FCatalog.States := TArray<TAtlasNamedTestState>.Create(TAtlasNamedTestState.Failed, TAtlasNamedTestState.Passed);
  Assert.IsTrue(FTests.Run(mReason));
  Assert.IsTrue(FCatalog.Runs.EndsWith('A.Tests.pas: TA.M,TB.M;'), FCatalog.Runs);
end;

procedure TAtlasFinishAffectedTests.RefusedRunGivesTheReason;
var
  mReason: string;
begin
  FCatalog.Refusal := 'Läuft schon.';
  Compare(cFixtureJson);
  Assert.IsFalse(FTests.Run(mReason));
  Assert.AreEqual('Läuft schon.', mReason);
  Compare(cFixtureJson, False);
  Assert.IsFalse(FTests.Run(mReason));
  Assert.AreEqual('', mReason, 'ohne Modul Tests');
  Compare('kaputt');
  Assert.IsFalse(FTests.Run(mReason));
  Assert.AreEqual('', mReason, 'ohne Antwort');
  FCatalog.Refusal := '';
  Compare('{"tests":[]}');
  Assert.IsFalse(FTests.Run(mReason));
  Assert.AreEqual('', FCatalog.Runs, 'nichts betroffen');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasFinishAffectedTests);

end.
