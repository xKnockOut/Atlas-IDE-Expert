unit Atlas.Plugin.Problems.NewCode.Tests;

// Tests für „Nur neuer Code“ im Fenster „Atlas-Prüfung“ (#2374): Anfrage und Antwort von atlas/changedLines,
// geänderte Bereiche je Datei (Befund im, an der Grenze und außerhalb eines Bereichs, mehrzeilige Befunde, ganz neue
// Datei, Pfade mit "/" und anderer Schreibung) sowie Filter und Zähler „n neu · m gesamt“ der Ansicht.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.Plugin')]
  TAtlasNewCodeTests = class
  public
    [Test]
    procedure ParamsNameBaseDaysAndUncommitted;
    /// <summary>Offene Dateien nach ihrem Text im Editor.</summary>
    [Test]
    procedure EditorParamsAskForOpenDocuments;
    /// <summary>Abzweig von einem bestimmten Zweig (#2053).</summary>
    [Test]
    procedure BranchParamsNameTheRef;
    [Test]
    procedure AnswerIsRead;
    [Test]
    procedure BrokenAnswerIsRefused;
    [Test]
    procedure LineInsideAndAtTheEdgesIsNew;
    [Test]
    procedure LineOutsideIsOld;
    [Test]
    procedure MultiLineFindingIsNewWhenAnyLineChanged;
    [Test]
    procedure WholeNewFileIsNew;
    [Test]
    procedure UnknownFileIsOld;
    [Test]
    procedure PathsMatchWithSlashesAndCase;
    [Test]
    procedure FilterShowsOnlyNewFindings;
    [Test]
    procedure CountsNameNewAndAll;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Problems.Findings,
  Atlas.Plugin.Problems.FindingsView,
  Atlas.Plugin.Problems.NewCode;

function UriToPath(AUri: string): string;
begin
  Result := StringReplace(Copy(AUri, Length('file:///') + 1, MaxInt), '/', '\', [rfReplaceAll]);
end;

/// <summary>Geänderte Datei AFileName mit den Bereichen aus APairs (je zwei Zahlen: erste und letzte Zeile).
/// </summary>
function ChangedFile(const AFileName: string; const APairs: array of Integer): TAtlasChangedFile;
var
  mIndex: Integer;
  mSpan: TAtlasChangedSpan;
begin
  Result := Default(TAtlasChangedFile);
  Result.FileName := AFileName;
  mIndex := 0;
  while mIndex < High(APairs) do
  begin
    mSpan.First := APairs[mIndex];
    mSpan.Last := APairs[mIndex + 1];
    Result.Spans := Result.Spans + [mSpan];
    Inc(mIndex, 2);
  end;
end;

/// <summary>C:\P\A.pas mit den Zeilen 10 bis 12 und 20, dazu die ganz neue Datei C:\P\Neu.pas.</summary>
function SampleLines: IAtlasNewCodeLines;
var
  mAnswer: TAtlasChangedAnswer;
  mNew: TAtlasChangedFile;
begin
  mAnswer := Default(TAtlasChangedAnswer);
  mNew := ChangedFile('C:\P\Neu.pas', [0, MaxInt]);
  mNew.Whole := True;
  mAnswer.Files := [ChangedFile('C:\P\A.pas', [10, 12, 20, 20]), mNew];
  Result := TAtlasNewCodeLines.Create(mAnswer);
end;

/// <summary>Befund in AFileName von Zeile AFirst bis ALast (0-basiert) mit der Regel ACode.</summary>
function SpanFinding(const AFileName: string; AFirst, ALast: Integer; const ACode: string): TAtlasFinding;
var
  mProblem: TAtlasProblem;
begin
  mProblem := Default(TAtlasProblem);
  mProblem.StartLine := AFirst;
  mProblem.EndLine := ALast;
  mProblem.Code := ACode;
  mProblem.Message := ACode;
  mProblem.Source := 'Atlas';
  mProblem.Severity := TAtlasProblemSeverity.Warning;
  Result := TAtlasFindings.FromProblems(AFileName, [mProblem], nil)[0];
end;

{ TAtlasNewCodeTests }

procedure TAtlasNewCodeTests.ParamsNameBaseDaysAndUncommitted;
var
  mJson: string;
begin
  mJson := TAtlasChangedLines.Params('file:///C:/P/A.pas', 'days', 14, True);
  Assert.IsTrue(mJson.Contains('"uri":"file:///C:/P/A.pas"'));
  Assert.IsTrue(mJson.Contains('"base":"days"'));
  Assert.IsTrue(mJson.Contains('"days":14'));
  Assert.IsTrue(mJson.Contains('"includeUncommitted":true'));
end;

procedure TAtlasNewCodeTests.EditorParamsAskForOpenDocuments;
begin
  Assert.AreEqual('{"textDocument":{"uri":"file:///C:/P/A.pas"},"base":"days","days":14,"includeUncommitted":true,' +
    '"openDocuments":true,"onlyTexts":true}', TAtlasChangedLines.EditorParams('file:///C:/P/A.pas', 'days', 14, True));
  Assert.Contains(TAtlasChangedLines.EditorParams('file:///C:/P/A.pas', 'branch', 14, False), '"onlyTexts":false');
end;

procedure TAtlasNewCodeTests.BranchParamsNameTheRef;
begin
  Assert.AreEqual('{"textDocument":{"uri":"file:///C:/P/A.pas"},"base":"branch","ref":"develop",' +
    '"includeUncommitted":true}', TAtlasChangedLines.BranchParams('file:///C:/P/A.pas', 'develop'));
end;

procedure TAtlasNewCodeTests.AnswerIsRead;
var
  mAnswer: TAtlasChangedAnswer;
begin
  Assert.IsTrue(TAtlasChangedLines.FromJson(
    '{"format":1,"vcs":"Git","base":"days","ref":"abc123","substituted":true,"atHead":true,"days":14,"root":"C:\\R",' +
    '"files":[{"uri":"file:///C:/R/Src/A.pas","whole":false,"spans":[[3,4],[11,11]]},' +
    '{"uri":"file:///C:/R/Neu.pas","whole":true,"spans":[[0,2147483647]]}]}', UriToPath, mAnswer));
  Assert.AreEqual('Git', mAnswer.Vcs);
  Assert.AreEqual('days', mAnswer.Base);
  Assert.AreEqual('abc123', mAnswer.Ref);
  Assert.IsTrue(mAnswer.Substituted);
  Assert.IsTrue(mAnswer.AtHead);
  Assert.AreEqual(14, mAnswer.Days);
  Assert.AreEqual('C:\R', mAnswer.Root);
  Assert.AreEqual(2, Integer(Length(mAnswer.Files)));
  Assert.AreEqual('C:\R\Src\A.pas', mAnswer.Files[0].FileName);
  Assert.IsFalse(mAnswer.Files[0].Whole);
  Assert.AreEqual(2, Integer(Length(mAnswer.Files[0].Spans)));
  Assert.AreEqual(11, mAnswer.Files[0].Spans[1].First);
  Assert.IsTrue(mAnswer.Files[1].Whole);
  Assert.AreEqual(MaxInt, mAnswer.Files[1].Spans[0].Last);
end;

procedure TAtlasNewCodeTests.BrokenAnswerIsRefused;
var
  mAnswer: TAtlasChangedAnswer;
begin
  Assert.IsFalse(TAtlasChangedLines.FromJson('', UriToPath, mAnswer));
  Assert.IsFalse(TAtlasChangedLines.FromJson('[1,2]', UriToPath, mAnswer));
  Assert.AreEqual(0, Integer(Length(mAnswer.Files)));
end;

procedure TAtlasNewCodeTests.LineInsideAndAtTheEdgesIsNew;
var
  mLines: IAtlasNewCodeLines;
begin
  mLines := SampleLines;
  Assert.IsTrue(mLines.Touches('C:\P\A.pas', 10, 10), 'erste Zeile des Bereichs');
  Assert.IsTrue(mLines.Touches('C:\P\A.pas', 11, 11), 'mitten im Bereich');
  Assert.IsTrue(mLines.Touches('C:\P\A.pas', 12, 12), 'letzte Zeile des Bereichs');
  Assert.IsTrue(mLines.Touches('C:\P\A.pas', 20, 20), 'Bereich aus einer Zeile');
end;

procedure TAtlasNewCodeTests.LineOutsideIsOld;
var
  mLines: IAtlasNewCodeLines;
begin
  mLines := SampleLines;
  Assert.IsFalse(mLines.Touches('C:\P\A.pas', 9, 9), 'Zeile davor');
  Assert.IsFalse(mLines.Touches('C:\P\A.pas', 13, 13), 'Zeile danach');
  Assert.IsFalse(mLines.Touches('C:\P\A.pas', 0, 0));
end;

procedure TAtlasNewCodeTests.MultiLineFindingIsNewWhenAnyLineChanged;
var
  mLines: IAtlasNewCodeLines;
begin
  mLines := SampleLines;
  Assert.IsTrue(mLines.Touches('C:\P\A.pas', 5, 10), 'endet im Bereich');
  Assert.IsTrue(mLines.Touches('C:\P\A.pas', 12, 15), 'beginnt im Bereich');
  Assert.IsTrue(mLines.Touches('C:\P\A.pas', 14, 30), 'umschließt den Bereich 20');
  Assert.IsFalse(mLines.Touches('C:\P\A.pas', 13, 19), 'liegt zwischen den Bereichen');
  // Ein Ende vor dem Anfang (unbekanntes Ende) zählt als einzelne Zeile.
  Assert.IsTrue(mLines.Touches('C:\P\A.pas', 11, -1));
end;

procedure TAtlasNewCodeTests.WholeNewFileIsNew;
var
  mLines: IAtlasNewCodeLines;
begin
  mLines := SampleLines;
  Assert.IsTrue(mLines.Touches('C:\P\Neu.pas', 0, 0));
  Assert.IsTrue(mLines.Touches('C:\P\Neu.pas', 5000, 5003));
end;

procedure TAtlasNewCodeTests.UnknownFileIsOld;
var
  mLines: IAtlasNewCodeLines;
begin
  mLines := SampleLines;
  Assert.IsFalse(mLines.Touches('C:\P\B.pas', 10, 10));
  mLines := TAtlasNewCodeLines.Create(Default(TAtlasChangedAnswer));
  Assert.IsFalse(mLines.Touches('C:\P\A.pas', 10, 10));
end;

procedure TAtlasNewCodeTests.PathsMatchWithSlashesAndCase;
var
  mLines: IAtlasNewCodeLines;
begin
  mLines := SampleLines;
  Assert.IsTrue(mLines.Touches('C:/P/A.pas', 11, 11), 'Pfad mit /');
  Assert.IsTrue(mLines.Touches('c:\p\a.PAS', 11, 11), 'andere Schreibung');
end;

procedure TAtlasNewCodeTests.FilterShowsOnlyNewFindings;
var
  mView: TAtlasFindingsView;
  mFilter: TAtlasFindingFilter;
begin
  mView := TAtlasFindingsView.Create;
  try
    mView.SetFindings([SpanFinding('C:\P\A.pas', 3, 3, 'alt'), SpanFinding('C:\P\A.pas', 11, 11, 'neu'),
      SpanFinding('C:\P\B.pas', 11, 11, 'fremd'), SpanFinding('C:\P\Neu.pas', 2, 2, 'datei')]);
    Assert.AreEqual(4, Integer(Length(mView.Visible)), 'ohne Fokus alle');
    mFilter := mView.Filter;
    mFilter.NewCode := SampleLines;
    mView.Filter := mFilter;
    Assert.AreEqual(2, Integer(Length(mView.Visible)));
    Assert.AreEqual('neu', mView.Visible[0].Rule);
    Assert.AreEqual('datei', mView.Visible[1].Rule);
    mFilter.NewCode := nil;
    mView.Filter := mFilter;
    Assert.AreEqual(4, Integer(Length(mView.Visible)), 'Schalter aus');
  finally
    mView.Free;
  end;
end;

procedure TAtlasNewCodeTests.CountsNameNewAndAll;
var
  mView: TAtlasFindingsView;
  mFilter: TAtlasFindingFilter;
begin
  mView := TAtlasFindingsView.Create;
  try
    mView.SetFindings([SpanFinding('C:\P\A.pas', 3, 3, 'alt'), SpanFinding('C:\P\A.pas', 11, 11, 'neu'),
      SpanFinding('C:\P\A.pas', 40, 40, 'alt2')]);
    Assert.AreEqual(3, mView.Counts.AllAges, 'ohne Fokus: gesamt wie sichtbar');
    mFilter := mView.Filter;
    mFilter.NewCode := SampleLines;
    mView.Filter := mFilter;
    // „1 neu · 3 gesamt“; die Umschalter je Art zählen nur die angezeigten.
    Assert.AreEqual(1, mView.Counts.Total);
    Assert.AreEqual(1, mView.Counts.Warnings);
    Assert.AreEqual(3, mView.Counts.AllAges);
  finally
    mView.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasNewCodeTests);

end.
