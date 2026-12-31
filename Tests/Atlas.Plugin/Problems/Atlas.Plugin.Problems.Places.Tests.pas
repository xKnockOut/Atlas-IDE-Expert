unit Atlas.Plugin.Problems.Places.Tests;

// Weg eines Datenflussbefunds im Plugin (#2574): data.atlasPath lesen, die Schritte als Unterzeilen im Fenster
// „Atlas-Prüfung“ (statt der weiteren Stellen), Nummernmarken, Schalter problems.findingPath.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasPlacesTests = class
  public
    /// <summary>data.atlasPath: Art, Beschriftung und Bereich je Schritt in der Reihenfolge; Einträge ohne Bereich
    /// fallen weg, ohne Feld bleibt der Weg leer.</summary>
    [Test]
    procedure PathIsReadFromTheDiagnosticData;
    [Test]
    procedure WithoutAtlasPathTheWayIsEmpty;
    [Test]
    procedure StepMarksAreCircledDigitsUpToTwenty;
    /// <summary>Ein Befund mit Weg zeigt dessen Schritte als Unterzeilen, nummeriert, in der Datei der Unit.</summary>
    [Test]
    procedure PathStepsReplaceTheRelatedPlaces;
    [Test]
    procedure WithoutThePathSettingTheRelatedPlacesStay;
    [Test]
    procedure ShortWayShowsNothingNew;
    /// <summary>Der Schalter wirkt auf die Ansicht: Zeilen, Sprungziel, Beschriftung.</summary>
    [Test]
    procedure ViewShowsStepsAsSubRowsAndJumpsToThem;
    [Test]
    procedure ViewSwitchesBackToRelatedPlaces;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Lsp.ProblemJson,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Problems.Findings,
  Atlas.Plugin.Problems.FindingsView,
  Atlas.Plugin.Problems.Places;

const
  cDiagnostic = '{"range":{"start":{"line":14,"character":4},"end":{"line":14,"character":12}},"severity":2,' +
    '"code":"use-after-free","source":"Atlas","message":"L wurde in Zeile 12 freigegeben","data":{"atlasPath":[' +
    '{"kind":"condition","message":"Bedingung wahr","range":{"start":{"line":10,"character":2},"end":{"line":10,' +
    '"character":20}}},{"kind":"freeing","message":"L freigegeben","range":{"start":{"line":11,"character":4},' +
    '"end":{"line":11,"character":12}}},{"kind":"loop","message":"Schleife 0× durchlaufen","range":{"start":' +
    '{"line":12,"character":2},"end":{"line":12,"character":10}}},{"kind":"access","message":"Zugriff",' +
    '"uri":"file:///c%3A/P/Fremd.pas","range":{"start":{"line":14,"character":4},"end":{"line":14,"character":12}}},' +
    '{"kind":"access","message":"ohne Bereich"}]},"relatedInformation":[{"location":{"uri":"file:///c%3A/P/A.pas",' +
    '"range":{"start":{"line":11,"character":4},"end":{"line":11,"character":12}}},"message":"freigegeben in Run"}]}';

function ProblemFromJson(const AText: string): TAtlasProblem;
var
  mJson: TJSONObject;
begin
  mJson := TJSONObject.ParseJSONValue(AText) as TJSONObject;
  try
    Result := TAtlasProblemJson.Problem(mJson);
  finally
    mJson.Free;
  end;
end;

function FindingWithPath: TAtlasFinding;
begin
  Result := TAtlasFindings.FromProblems('C:\P\A.pas', [ProblemFromJson(cDiagnostic)], nil)[0];
end;

{ TAtlasPlacesTests }

procedure TAtlasPlacesTests.PathIsReadFromTheDiagnosticData;
var
  mProblem: TAtlasProblem;
begin
  mProblem := ProblemFromJson(cDiagnostic);
  Assert.AreEqual(4, Integer(Length(mProblem.Path)), 'der Eintrag ohne Bereich fällt weg');
  Assert.AreEqual(Ord(TAtlasProblemStepKind.Condition), Ord(mProblem.Path[0].Kind));
  Assert.AreEqual('Bedingung wahr', mProblem.Path[0].Message);
  Assert.AreEqual(10, mProblem.Path[0].Line);
  Assert.AreEqual(2, mProblem.Path[0].Character);
  Assert.AreEqual(20, mProblem.Path[0].EndCharacter);
  Assert.AreEqual(Ord(TAtlasProblemStepKind.Freeing), Ord(mProblem.Path[1].Kind));
  Assert.AreEqual(Ord(TAtlasProblemStepKind.Loop), Ord(mProblem.Path[2].Kind));
  Assert.AreEqual('', mProblem.Path[2].Uri);
  Assert.AreEqual(Ord(TAtlasProblemStepKind.Access), Ord(mProblem.Path[3].Kind));
  Assert.AreEqual('file:///c%3A/P/Fremd.pas', mProblem.Path[3].Uri);
  mProblem.Path := nil;
  mProblem.Related := nil;
end;

procedure TAtlasPlacesTests.WithoutAtlasPathTheWayIsEmpty;
var
  mProblem: TAtlasProblem;
begin
  mProblem := ProblemFromJson('{"range":{"start":{"line":1,"character":0},"end":{"line":1,"character":3}},' +
    '"severity":2,"code":"x","source":"Atlas","message":"m","data":{}}');
  Assert.AreEqual(0, Integer(Length(mProblem.Path)));
end;

procedure TAtlasPlacesTests.StepMarksAreCircledDigitsUpToTwenty;
begin
  Assert.AreEqual(#$2460, TAtlasFindingPlaces.StepMark(1));
  Assert.AreEqual(#$2463, TAtlasFindingPlaces.StepMark(4));
  Assert.AreEqual(#$2473, TAtlasFindingPlaces.StepMark(20));
  Assert.AreEqual('21.', TAtlasFindingPlaces.StepMark(21));
end;

procedure TAtlasPlacesTests.PathStepsReplaceTheRelatedPlaces;
var
  mPlaces: TArray<TAtlasProblemRelated>;
  mFinding: TAtlasFinding;
begin
  mFinding := FindingWithPath;
  mPlaces := TAtlasFindingPlaces.ForFinding(mFinding, True);
  Assert.AreEqual(4, Integer(Length(mPlaces)));
  Assert.AreEqual(#$2460' Bedingung wahr', mPlaces[0].Message);
  Assert.AreEqual(#$2461' L freigegeben', mPlaces[1].Message);
  Assert.AreEqual(10, mPlaces[0].Line);
  Assert.IsTrue(Pos('A.pas', mPlaces[0].Uri) > 0, 'ohne Datei: die geprüfte Unit: ' + mPlaces[0].Uri);
  Assert.AreEqual('file:///c%3A/P/Fremd.pas', mPlaces[3].Uri);
  mFinding.Problem.Path := nil;
  mFinding.Problem.Related := nil;
end;

procedure TAtlasPlacesTests.WithoutThePathSettingTheRelatedPlacesStay;
var
  mPlaces: TArray<TAtlasProblemRelated>;
  mFinding: TAtlasFinding;
begin
  mFinding := FindingWithPath;
  mPlaces := TAtlasFindingPlaces.ForFinding(mFinding, False);
  Assert.AreEqual(1, Integer(Length(mPlaces)));
  Assert.AreEqual('freigegeben in Run', mPlaces[0].Message);
  mFinding.Problem.Path := nil;
  mFinding.Problem.Related := nil;
end;

procedure TAtlasPlacesTests.ShortWayShowsNothingNew;
var
  mFinding: TAtlasFinding;
begin
  mFinding := FindingWithPath;
  mFinding.Problem.Path := [mFinding.Problem.Path[0]];
  Assert.IsFalse(TAtlasFindingPlaces.HasPath(mFinding, True));
  Assert.AreEqual(1, Integer(Length(TAtlasFindingPlaces.ForFinding(mFinding, True))), 'die weitere Stelle bleibt');
  mFinding.Problem.Path := nil;
  mFinding.Problem.Related := nil;
end;

procedure TAtlasPlacesTests.ViewShowsStepsAsSubRowsAndJumpsToThem;
var
  mView: TAtlasFindingsView;
  mRow: TAtlasFindingRow;
  mFinding, mPlace: TAtlasFinding;
  mSub: Integer;
begin
  mView := TAtlasFindingsView.Create;
  try
    mView.SetFindings([FindingWithPath]);
    mFinding := mView.Finding(0);
    mView.SetRelatedExpanded(mFinding.Key, True);
    mSub := 0;
    for mRow in mView.Rows do
    begin
      if mRow.IsRelated then
      begin
        Inc(mSub);
      end
      else if not mRow.IsGroup then
      begin
        Assert.AreEqual(4, mRow.RelatedCount, 'vier Schritte statt einer weiteren Stelle');
      end;
    end;
    Assert.AreEqual(4, mSub);
    Assert.IsTrue(mView.RelatedPlaceOf(mView.Rows[3], mPlace), 'Sprungziel des zweiten Schritts');
    Assert.AreEqual(11, mPlace.Problem.StartLine);
    Assert.AreEqual(#$2461' L freigegeben', mPlace.Problem.Message);
    mFinding.Problem.Path := nil;
    mFinding.Problem.Related := nil;
  finally
    mView.Free;
  end;
end;

procedure TAtlasPlacesTests.ViewSwitchesBackToRelatedPlaces;
var
  mView: TAtlasFindingsView;
  mRow: TAtlasFindingRow;
  mSub: Integer;
begin
  mView := TAtlasFindingsView.Create;
  try
    mView.SetFindings([FindingWithPath]);
    mView.SetRelatedExpanded(mView.Finding(0).Key, True);
    mView.ShowPath := False;
    mSub := 0;
    for mRow in mView.Rows do
    begin
      if mRow.IsRelated then
      begin
        Inc(mSub);
      end;
    end;
    Assert.AreEqual(1, mSub, 'ohne problems.findingPath die weitere Stelle');
  finally
    mView.Free;
  end;
end;

end.
