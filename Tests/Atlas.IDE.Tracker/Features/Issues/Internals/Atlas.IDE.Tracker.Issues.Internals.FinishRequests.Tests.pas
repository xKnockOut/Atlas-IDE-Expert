/// <summary>Tests der Anfragen der Prüfung beim Beenden (#2053): Parameter, betroffene Tests, Zählen und Befunde in
/// geänderten Zeilen.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.FinishRequests.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Parameter und Antworten der Anfragen, ohne Server.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasFinishRequestsTests = class
  public
    /// <summary>Die betroffenen Tests gelten der Arbeitskopie gegen den Abzweig, mit nicht Übertragenem.</summary>
    [Test]
    procedure AffectedParamsNameBaseAndFile;
    /// <summary>Tests, ihre Namen und Units; jede Unit einmal.</summary>
    [Test]
    procedure AffectedAnswerGivesNamesAndUnits;
    /// <summary>Ohne Antwort ist nichts gelesen.</summary>
    [Test]
    procedure MissingAnswersAreNotRead;
    /// <summary>Gezählt wird je Stand.</summary>
    [Test]
    procedure CountsStates;
    /// <summary>Nur Befunde, die eine geänderte Zeile berühren; ohne inaktiven Code und uses-Hinweise.</summary>
    [Test]
    procedure FindingsOnlyInChangedLines;
    /// <summary>Zwischenstand und Antwort ohne Ergebnis-Id sind nicht vollständig.</summary>
    [Test]
    procedure PartialAnswerIsNotComplete;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Problems.NewCode,
  Atlas.IDE.Base.Foundation.Tests,
  Atlas.IDE.Tracker.Issues.Internals.FinishCheck,
  Atlas.IDE.Tracker.Issues.Internals.FinishRequests,
  Atlas.IDE.Tracker.Issues.Contract.FinishCheck;

const
  /// <summary>Datei der Beispiele.</summary>
  cFile = 'C:\Src\Laden.pas';

/// <summary>Geänderte Zeilen 5 bis 7 (0-basiert) der Beispieldatei.</summary>
function ChangedLines: IAtlasNewCodeLines;
var
  mAnswer: TAtlasChangedAnswer;
begin
  mAnswer := Default(TAtlasChangedAnswer);
  SetLength(mAnswer.Files, 1);
  mAnswer.Files[0].FileName := cFile;
  SetLength(mAnswer.Files[0].Spans, 1);
  mAnswer.Files[0].Spans[0].First := 5;
  mAnswer.Files[0].Spans[0].Last := 7;
  Result := TAtlasNewCodeLines.Create(mAnswer);
end;

/// <summary>Ein Befund als JSON: Regel ACode in den Zeilen AFirst bis ALast, AMore weitere Felder.</summary>
function ItemJson(const ACode: string; AFirst, ALast: Integer; const AMore: string): string;
begin
  Result := Format('{"range":{"start":{"line":%d,"character":0},"end":{"line":%d,"character":4}},"severity":2,' +
    '"code":"%s","source":"atlas","message":"Meldung %s"%s}', [AFirst, ALast, ACode, ACode, AMore]);
end;

{ TAtlasFinishRequestsTests }

procedure TAtlasFinishRequestsTests.AffectedParamsNameBaseAndFile;
var
  mJson: string;
begin
  mJson := TAtlasFinishRequests.AffectedParams(cFile, 'develop');
  Assert.IsTrue(mJson.Contains('"base":"develop"'), mJson);
  Assert.IsTrue(mJson.Contains('"includeUncommitted":true'), mJson);
  Assert.IsTrue(mJson.Contains('Laden.pas"'), mJson);
  mJson := TAtlasFinishRequests.DiagnosticParams(cFile);
  Assert.IsTrue(mJson.StartsWith('{"textDocument":{"uri":"file:'), mJson);
end;

procedure TAtlasFinishRequestsTests.AffectedAnswerGivesNamesAndUnits;
var
  mTests: TAtlasAffectedTests;
begin
  Assert.IsTrue(TAtlasFinishRequests.ReadAffected('{"base":"main","all":false,"tests":[' +
    '{"name":"Laden.Tests.TLaden.Ohne"},{"name":"Laden.Tests.TLaden.Mit"},{"name":"Speichern.Tests.TAblage.Neu"}]}',
    mTests));
  Assert.AreEqual('Laden.Tests.TLaden.Ohne|Laden.Tests.TLaden.Mit|Speichern.Tests.TAblage.Neu',
    string.Join('|', TAtlasFinishRequests.NamesOf(mTests)));
  Assert.AreEqual('Laden.Tests|Speichern.Tests', string.Join('|', TAtlasFinishRequests.UnitsOf(mTests)));
  Assert.IsFalse(mTests.All);
  mTests.Tests[0].FileName := 'C:\Src\Tests\Laden.Tests.pas';
  mTests.Tests[1].FileName := '/src/tests/Laden.Tests.pas';
  Assert.AreEqual('Laden.Tests|Speichern.Tests', string.Join('|', TAtlasFinishRequests.UnitsOf(mTests)),
    'nach der Datei');
end;

procedure TAtlasFinishRequestsTests.MissingAnswersAreNotRead;
var
  mTests: TAtlasAffectedTests;
  mFound: TArray<TAtlasFinishFinding>;
begin
  Assert.IsFalse(TAtlasFinishRequests.ReadAffected('', mTests), 'keine Antwort');
  Assert.IsFalse(TAtlasFinishRequests.ReadAffected('null', mTests), 'leere Antwort');
  Assert.IsFalse(TAtlasFinishRequests.ReadFindings('', cFile, ChangedLines, mFound));
  Assert.AreEqual(Integer(0), Integer(Length(mFound)));
end;

procedure TAtlasFinishRequestsTests.CountsStates;
var
  mTests: TAtlasFinishTests;
begin
  mTests := TAtlasFinishRequests.Count(TArray<TAtlasNamedTestState>.Create(TAtlasNamedTestState.Passed,
    TAtlasNamedTestState.NotRun, TAtlasNamedTestState.Failed, TAtlasNamedTestState.Passed),
    TArray<Boolean>.Create(True, False, False, False), TArray<string>.Create('Laden.Tests'));
  Assert.AreEqual(Integer(1), mTests.Passed);
  Assert.AreEqual(Integer(1), mTests.Outdated, 'bestanden, bevor der Code geändert wurde');
  Assert.AreEqual(Integer(1), mTests.Failed);
  Assert.AreEqual(Integer(1), mTests.NotRun);
  Assert.AreEqual('Laden.Tests', string.Join('|', mTests.Units));
  Assert.AreEqual(Integer(Ord(TAtlasFinishProgress.Done)), Integer(Ord(mTests.Progress)));
end;

procedure TAtlasFinishRequestsTests.FindingsOnlyInChangedLines;
var
  mFound: TArray<TAtlasFinishFinding>;
begin
  Assert.IsTrue(TAtlasFinishRequests.ReadFindings('{"kind":"full","resultId":"7","items":[' + string.Join(',',
    TArray<string>.Create(ItemJson('vorher', 2, 3, ''), ItemJson('drin', 6, 6, ''), ItemJson('beruehrt', 4, 5, ''),
    ItemJson('inaktiv', 6, 6, ',"tags":[1]'), ItemJson('danach', 8, 8, ''))) + ']}', cFile, ChangedLines, mFound));
  Assert.AreEqual(Integer(2), Integer(Length(mFound)));
  Assert.AreEqual('drin Meldung drin (Laden.pas:7)', mFound[0].Text);
  Assert.AreEqual('beruehrt', mFound[1].RuleId);
  Assert.AreEqual(Integer(5), mFound[1].Line, 'Zeile ab 1');
end;

procedure TAtlasFinishRequestsTests.PartialAnswerIsNotComplete;
const
  cAnswer = '{"kind":"full",%s"items":[%s]}';
var
  mFound: TArray<TAtlasFinishFinding>;
begin
  Assert.IsFalse(TAtlasFinishRequests.ReadFindings(Format(cAnswer, ['"resultId":"7:partial",', ItemJson('drin', 6, 6,
    '')]), cFile, ChangedLines, mFound), 'Zwischenstand');
  Assert.AreEqual(Integer(1), Integer(Length(mFound)), 'bisher Gefundenes');
  Assert.IsFalse(TAtlasFinishRequests.ReadFindings(Format(cAnswer, ['', '']), cFile, ChangedLines, mFound),
    'nicht lesbar');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasFinishRequestsTests);

end.
