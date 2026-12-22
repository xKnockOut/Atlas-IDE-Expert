unit Atlas.Common.History.ChangedLinesReport.Tests;

// Tests für die Antwort von atlas/changedLines (#2405): Basis-Namen, Auswahl der Quelltexte und die Form der JSON-
// Antwort samt Pfaden aus der Wurzel des Repositorys.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TChangedLinesReportTests = class
  public
    [Test]
    procedure BaseNamesRoundTrip;
    [Test]
    procedure UnknownBaseIsBranch;
    [Test]
    procedure OnlySourceFilesCount;
    [Test]
    procedure SourcesKeepOrderAndSpans;
    [Test]
    procedure JsonCarriesBaseAndFiles;
    [Test]
    procedure NewFileIsWhole;
    [Test]
    procedure DaysOnlyForDaysBase;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.History.ChangedFiles,
  Atlas.Common.History.ChangedLinesReport;

function Span(AFirst, ALast: Integer): TLineSpan;
begin
  Result.First := AFirst;
  Result.Last := ALast;
end;

function Changes(const APath: string; const ASpans: TArray<TLineSpan>): TChangedLines;
begin
  Result := Default(TChangedLines);
  Result.Path := APath;
  Result.Spans := ASpans;
end;

function Answer(ABase: TChangedBase; const AFiles: TArray<TChangedLines>): TChangedLinesAnswer;
begin
  Result := Default(TChangedLinesAnswer);
  Result.Vcs := 'Git';
  Result.Base := ABase;
  Result.Ref := 'main';
  Result.RepoRoot := 'C:\Repo';
  Result.Files := AFiles;
end;

{ TChangedLinesReportTests }

procedure TChangedLinesReportTests.BaseNamesRoundTrip;
var
  mBase: TChangedBase;
begin
  for mBase := Low(TChangedBase) to High(TChangedBase) do
  begin
    Assert.IsTrue(mBase = TChangedLinesReport.BaseOf(TChangedLinesReport.BaseName(mBase)));
  end;
  Assert.AreEqual('uncommitted', TChangedLinesReport.BaseName(TChangedBase.Uncommitted));
  Assert.AreEqual('branch', TChangedLinesReport.BaseName(TChangedBase.Branch));
  Assert.AreEqual('days', TChangedLinesReport.BaseName(TChangedBase.Days));
  Assert.IsTrue(TChangedBase.Days = TChangedLinesReport.BaseOf(' DAYS '));
end;

procedure TChangedLinesReportTests.UnknownBaseIsBranch;
begin
  // Wie die Vorgabe der Einstellung problems.newCode.base.
  Assert.IsTrue(TChangedBase.Branch = TChangedLinesReport.BaseOf(''));
  Assert.IsTrue(TChangedBase.Branch = TChangedLinesReport.BaseOf('gestern'));
end;

procedure TChangedLinesReportTests.OnlySourceFilesCount;
begin
  Assert.IsTrue(TChangedLinesReport.IsSource('Src/A.pas'));
  Assert.IsTrue(TChangedLinesReport.IsSource('Src/A.PAS'));
  Assert.IsTrue(TChangedLinesReport.IsSource('App.dpr'));
  Assert.IsTrue(TChangedLinesReport.IsSource('Pkg.dpk'));
  Assert.IsTrue(TChangedLinesReport.IsSource('Src/Gemeinsam.inc'));
  Assert.IsFalse(TChangedLinesReport.IsSource('README.md'));
  Assert.IsFalse(TChangedLinesReport.IsSource('Src/A.dfm'));
  Assert.IsFalse(TChangedLinesReport.IsSource('Pas'));
end;

procedure TChangedLinesReportTests.SourcesKeepOrderAndSpans;
var
  mFiles: TArray<TChangedLines>;
begin
  mFiles := TChangedLinesReport.Sources(TArray<TChangedLines>.Create(
    Changes('Doku/X.md', TArray<TLineSpan>.Create(Span(0, 4))),
    Changes('Src/B.pas', TArray<TLineSpan>.Create(Span(2, 3), Span(9, 9))),
    Changes('Src/A.pas', TArray<TLineSpan>.Create(Span(0, 0)))));
  Assert.AreEqual(2, Integer(Length(mFiles)));
  Assert.AreEqual('Src/B.pas', mFiles[0].Path);
  Assert.AreEqual(2, Integer(Length(mFiles[0].Spans)));
  Assert.AreEqual(9, mFiles[0].Spans[1].First);
  Assert.AreEqual('Src/A.pas', mFiles[1].Path);
end;

procedure TChangedLinesReportTests.JsonCarriesBaseAndFiles;
var
  mJson: TJSONObject;
  mFile: TJSONObject;
  mSpans: TJSONArray;
begin
  mJson := TChangedLinesReport.ToJson(Answer(TChangedBase.Branch,
    TArray<TChangedLines>.Create(Changes('Src/A.pas', TArray<TLineSpan>.Create(Span(3, 4), Span(11, 11))))));
  try
    Assert.AreEqual(1, mJson.GetValue<Integer>('format'));
    Assert.AreEqual('Git', mJson.GetValue<string>('vcs'));
    Assert.AreEqual('branch', mJson.GetValue<string>('base'));
    Assert.AreEqual('main', mJson.GetValue<string>('ref'));
    Assert.IsFalse(mJson.GetValue<Boolean>('substituted'));
    Assert.IsFalse(mJson.GetValue<Boolean>('atHead'));
    Assert.AreEqual(1, Integer((mJson.GetValue('files') as TJSONArray).Count));
    mFile := (mJson.GetValue('files') as TJSONArray).Items[0] as TJSONObject;
    Assert.IsTrue(mFile.GetValue<string>('uri').StartsWith('file:///'));
    Assert.IsTrue(mFile.GetValue<string>('uri').EndsWith('/Src/A.pas'));
    Assert.IsFalse(mFile.GetValue<Boolean>('whole'));
    mSpans := mFile.GetValue('spans') as TJSONArray;
    Assert.AreEqual(2, Integer(mSpans.Count));
    Assert.AreEqual(3, ((mSpans.Items[0] as TJSONArray).Items[0] as TJSONNumber).AsInt);
    Assert.AreEqual(4, ((mSpans.Items[0] as TJSONArray).Items[1] as TJSONNumber).AsInt);
    Assert.AreEqual(11, ((mSpans.Items[1] as TJSONArray).Items[0] as TJSONNumber).AsInt);
  finally
    mJson.Free;
  end;
end;

procedure TChangedLinesReportTests.NewFileIsWhole;
var
  mJson: TJSONObject;
  mFile: TJSONObject;
begin
  mJson := TChangedLinesReport.ToJson(Answer(TChangedBase.Uncommitted,
    TArray<TChangedLines>.Create(Changes('Neu.pas', TArray<TLineSpan>.Create(Span(0, MaxInt))))));
  try
    mFile := (mJson.GetValue('files') as TJSONArray).Items[0] as TJSONObject;
    Assert.IsTrue(mFile.GetValue<Boolean>('whole'));
    Assert.AreEqual(MaxInt, (((mFile.GetValue('spans') as TJSONArray).Items[0] as TJSONArray).Items[1] as
      TJSONNumber).AsInt);
  finally
    mJson.Free;
  end;
end;

procedure TChangedLinesReportTests.DaysOnlyForDaysBase;
var
  mAnswer: TChangedLinesAnswer;
  mJson: TJSONObject;
begin
  mAnswer := Answer(TChangedBase.Days, nil);
  mAnswer.Days := 14;
  mAnswer.Substituted := True;
  mAnswer.AtHead := True;
  mJson := TChangedLinesReport.ToJson(mAnswer);
  try
    Assert.AreEqual(14, mJson.GetValue<Integer>('days'));
    Assert.IsTrue(mJson.GetValue<Boolean>('substituted'));
    Assert.IsTrue(mJson.GetValue<Boolean>('atHead'));
  finally
    mJson.Free;
  end;
  mJson := TChangedLinesReport.ToJson(Answer(TChangedBase.Branch, nil));
  try
    Assert.IsNull(mJson.GetValue('days'));
  finally
    mJson.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TChangedLinesReportTests);

end.
