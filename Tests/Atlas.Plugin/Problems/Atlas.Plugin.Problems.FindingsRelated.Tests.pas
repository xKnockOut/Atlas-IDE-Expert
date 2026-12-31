unit Atlas.Plugin.Problems.FindingsRelated.Tests;

// Weitere Stellen eines Befunds als aufklappbare Unterzeilen im Fenster „Atlas-Prüfung“ (#2569): Pfeil nur bei
// Befunden mit weiteren Stellen, Unterzeilen als eigene Zeilenart (zählen, filtern, sortieren und gruppieren nicht),
// Aufklappzustand über Aktualisierungen, Auswahl, Sprungziel in eine andere Unit, Kopieren.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasFindingsRelatedTests = class
  public
    [Test]
    procedure ArrowOnlyWithFurtherPlaces;
    [Test]
    procedure ToggleAddsOneSubRowPerPlace;
    [Test]
    procedure SubRowsAreNotFindings;
    [Test]
    procedure OpenStateSurvivesUpdateAndShiftedLine;
    [Test]
    procedure SubRowsFollowTheirFindingWithoutGrouping;
    [Test]
    procedure CollapsedGroupHidesSubRows;
    [Test]
    procedure SelectionOnSubRowSurvivesUpdate;
    [Test]
    procedure CollapsingFromSubRowSelectsTheFinding;
    [Test]
    procedure PlaceHoldsFileLineAndLabel;
    [Test]
    procedure PlaceInOtherUnitKeepsItsFile;
    [Test]
    procedure PlaceWithoutFileCannotJump;
    [Test]
    procedure CopyTakesTheFindingOnce;
    [Test]
    procedure ToggleOnFindingWithoutPlacesDoesNothing;
    /// <summary>Von einer Unterzeile aus geht der Schritt zum Nachbarn ihres Befunds (#4577).</summary>
    [Test]
    procedure StepFromSubRowStartsAtItsFinding;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Problems.Findings,
  Atlas.Plugin.Problems.FindingsView;

function Place(const AUri: string; ALine: Integer; const ALabel: string): TAtlasProblemRelated;
begin
  Result := Default(TAtlasProblemRelated);
  Result.Uri := AUri;
  Result.Line := ALine;
  Result.Character := 4;
  Result.Message := ALabel;
end;

function Problem(ALine: Integer; const ACode: string; const ARelated: TArray<TAtlasProblemRelated>): TAtlasProblem;
begin
  Result := Default(TAtlasProblem);
  Result.StartLine := ALine;
  Result.StartCharacter := 2;
  Result.EndLine := ALine;
  Result.EndCharacter := 5;
  Result.Code := ACode;
  Result.Message := 'Meldung ' + ACode;
  Result.Source := 'Atlas';
  Result.Severity := TAtlasProblemSeverity.Warning;
  Result.Category := 'bug';
  Result.Related := ARelated;
end;

/// <summary>Zwei Befunde in A.pas: use-after-free mit zwei Freigaben (eine davon in Frei.pas), dazu ein Befund ohne
/// weitere Stellen.</summary>
function Sample(ALine: Integer): TArray<TAtlasFinding>;
begin
  Result := TAtlasFindings.FromProblems('C:\P\A.pas',
    [Problem(ALine, 'use-after-free', [Place('file:///c%3A/P/A.pas', 3, 'freigegeben in Run'),
    Place('file:///c%3A/P/Frei.pas', 9, 'freigegeben in Stop')]),
    Problem(ALine + 20, 'empty-except', nil)], nil);
end;

function NewView: TAtlasFindingsView;
begin
  Result := TAtlasFindingsView.Create;
  Result.SetFindings(Sample(10));
end;

/// <summary>Zeilen als Text: G = Gruppe, F = Befund (mit + bzw. - bei weiteren Stellen), r = Unterzeile.</summary>
function RowsText(AView: TAtlasFindingsView): string;
var
  mRow: TAtlasFindingRow;
begin
  Result := '';
  for mRow in AView.Rows do
  begin
    if mRow.IsGroup then
    begin
      Result := Result + 'G';
    end
    else if mRow.IsRelated then
    begin
      Result := Result + 'r' + IntToStr(mRow.RelatedIndex);
    end
    else if mRow.RelatedCount > 0 then
    begin
      if mRow.RelatedOpen then
      begin
        Result := Result + 'F-';
      end
      else
      begin
        Result := Result + 'F+';
      end;
    end
    else
    begin
      Result := Result + 'F';
    end;
    Result := Result + ' ';
  end;
  Result := Result.Trim;
end;

{ TAtlasFindingsRelatedTests }

procedure TAtlasFindingsRelatedTests.ArrowOnlyWithFurtherPlaces;
var
  mView: TAtlasFindingsView;
begin
  mView := NewView;
  try
    // Zugeklappt: Befund mit zwei weiteren Stellen trägt den Pfeil (+), der andere nicht.
    Assert.AreEqual('G F+ F', RowsText(mView));
    Assert.AreEqual(2, mView.Rows[1].RelatedCount);
    Assert.AreEqual(0, mView.Rows[2].RelatedCount);
  finally
    mView.Free;
  end;
end;

procedure TAtlasFindingsRelatedTests.ToggleAddsOneSubRowPerPlace;
var
  mView: TAtlasFindingsView;
begin
  mView := NewView;
  try
    mView.ToggleRelated(1);
    Assert.AreEqual('G F- r0 r1 F', RowsText(mView));
    Assert.AreEqual(mView.Rows[1].Finding, mView.Rows[2].Finding);
    mView.ToggleRelated(1);
    Assert.AreEqual('G F+ F', RowsText(mView));
  finally
    mView.Free;
  end;
end;

procedure TAtlasFindingsRelatedTests.SubRowsAreNotFindings;
var
  mView: TAtlasFindingsView;
  mFinding: TAtlasFinding;
begin
  mView := NewView;
  try
    mView.ToggleRelated(1);
    // Zähler, sichtbare Befunde und Schritt kennen nur die zwei Befunde.
    Assert.AreEqual(2, mView.Counts.Total);
    Assert.AreEqual(2, Integer(Length(mView.Visible)));
    Assert.IsTrue(mView.Step(True, mFinding));
    Assert.AreEqual('use-after-free', mFinding.Rule);
    Assert.IsTrue(mView.Step(True, mFinding));
    Assert.AreEqual('empty-except', mFinding.Rule);
    Assert.IsTrue(mView.Step(True, mFinding));
    Assert.AreEqual('use-after-free', mFinding.Rule);
    // Ein Filter wirkt auf den Befund, die Unterzeilen folgen ihm.
    mView.SetRelatedExpanded(mView.Finding(0).Key, True);
    Assert.AreEqual('G F- r0 r1 F', RowsText(mView));
  finally
    mView.Free;
  end;
end;

procedure TAtlasFindingsRelatedTests.OpenStateSurvivesUpdateAndShiftedLine;
var
  mView: TAtlasFindingsView;
begin
  mView := NewView;
  try
    mView.ToggleRelated(1);
    // Neuer Stand, Befund wanderte um fünf Zeilen: derselbe Schlüssel, die Unterzeilen bleiben aufgeklappt.
    mView.SetFindings(Sample(15));
    Assert.AreEqual('G F- r0 r1 F', RowsText(mView));
    // Eine Weile ohne Befunde: Der Zustand bleibt gemerkt.
    mView.SetFindings(nil);
    mView.SetFindings(Sample(15));
    Assert.AreEqual('G F- r0 r1 F', RowsText(mView));
  finally
    mView.Free;
  end;
end;

procedure TAtlasFindingsRelatedTests.SubRowsFollowTheirFindingWithoutGrouping;
var
  mView: TAtlasFindingsView;
begin
  mView := NewView;
  try
    mView.Grouping := TAtlasFindingGrouping.None;
    Assert.AreEqual('F+ F', RowsText(mView));
    mView.ToggleRelated(0);
    Assert.AreEqual('F- r0 r1 F', RowsText(mView));
    // Sortierung wirkt auf Befunde: Die Unterzeilen wandern mit ihrem Befund.
    mView.SortBy(TAtlasFindingColumn.Rule);
    Assert.AreEqual('F F- r0 r1', RowsText(mView));
  finally
    mView.Free;
  end;
end;

procedure TAtlasFindingsRelatedTests.CollapsedGroupHidesSubRows;
var
  mView: TAtlasFindingsView;
begin
  mView := NewView;
  try
    mView.ToggleRelated(1);
    mView.Toggle(0);
    Assert.AreEqual('G', RowsText(mView));
    mView.Toggle(0);
    Assert.AreEqual('G F- r0 r1 F', RowsText(mView));
  finally
    mView.Free;
  end;
end;

procedure TAtlasFindingsRelatedTests.SelectionOnSubRowSurvivesUpdate;
var
  mView: TAtlasFindingsView;
  mFinding: TAtlasFinding;
begin
  mView := NewView;
  try
    mView.ToggleRelated(1);
    mView.Select(3);
    Assert.AreEqual(3, mView.SelectedRow);
    // Die gewählte Unterzeile bleibt gewählt, auch wenn der Befund wandert.
    mView.SetFindings(Sample(15));
    Assert.AreEqual(3, mView.SelectedRow);
    // Gewählte Unterzeile steht für ihren Befund.
    Assert.IsTrue(mView.SelectedFinding(mFinding));
    Assert.AreEqual('use-after-free', mFinding.Rule);
  finally
    mView.Free;
  end;
end;

procedure TAtlasFindingsRelatedTests.CollapsingFromSubRowSelectsTheFinding;
var
  mView: TAtlasFindingsView;
begin
  mView := NewView;
  try
    mView.ToggleRelated(1);
    mView.Select(2);
    mView.ToggleRelated(2);
    Assert.AreEqual('G F+ F', RowsText(mView));
    Assert.AreEqual(1, mView.SelectedRow);
  finally
    mView.Free;
  end;
end;

procedure TAtlasFindingsRelatedTests.PlaceHoldsFileLineAndLabel;
var
  mView: TAtlasFindingsView;
  mPlace: TAtlasFinding;
begin
  mView := NewView;
  try
    mView.ToggleRelated(1);
    Assert.IsTrue(mView.RelatedPlace(2, mPlace));
    Assert.AreEqual('c:\P\A.pas', mPlace.FileName);
    Assert.AreEqual(3, mPlace.Problem.StartLine);
    Assert.AreEqual(4, mPlace.Problem.StartCharacter);
    Assert.AreEqual('freigegeben in Run', mPlace.Problem.Message);
    // Der Schlüssel bleibt der des Befunds; Befundzeilen und Gruppen haben kein Sprungziel dieser Art.
    Assert.AreEqual(mView.Finding(0).Key, mPlace.Key);
    Assert.IsFalse(mView.RelatedPlace(1, mPlace));
    Assert.IsFalse(mView.RelatedPlace(0, mPlace));
    Assert.IsFalse(mView.RelatedPlace(-1, mPlace));
  finally
    mView.Free;
  end;
end;

procedure TAtlasFindingsRelatedTests.PlaceInOtherUnitKeepsItsFile;
var
  mView: TAtlasFindingsView;
  mPlace: TAtlasFinding;
begin
  mView := NewView;
  try
    mView.ToggleRelated(1);
    Assert.IsTrue(mView.RelatedPlace(3, mPlace));
    Assert.AreEqual('c:\P\Frei.pas', mPlace.FileName);
    Assert.AreEqual(9, mPlace.Problem.StartLine);
    Assert.AreEqual('Frei.pas:10:5', mPlace.Location);
  finally
    mView.Free;
  end;
end;

procedure TAtlasFindingsRelatedTests.PlaceWithoutFileCannotJump;
var
  mView: TAtlasFindingsView;
  mPlace: TAtlasFinding;
begin
  mView := TAtlasFindingsView.Create;
  try
    mView.SetFindings(TAtlasFindings.FromProblems('C:\P\A.pas',
      [Problem(1, 'use-after-free', [Place('untitled:Unit1', 3, 'freigegeben in Run')])], nil));
    mView.ToggleRelated(1);
    Assert.AreEqual('G F- r0', RowsText(mView));
    Assert.IsFalse(mView.RelatedPlace(2, mPlace));
  finally
    mView.Free;
  end;
end;

procedure TAtlasFindingsRelatedTests.CopyTakesTheFindingOnce;
var
  mView: TAtlasFindingsView;
  mCopied: TArray<TAtlasFinding>;
begin
  mView := NewView;
  try
    mView.ToggleRelated(1);
    // Befundzeile und beide Unterzeilen markiert: ein Befund, nicht drei Zeilen.
    mCopied := mView.FindingsOfRows([1, 2, 3]);
    Assert.AreEqual(1, Integer(Length(mCopied)));
    Assert.AreEqual('use-after-free', mCopied[0].Rule);
    // Nur eine Unterzeile markiert: ihr Befund.
    mCopied := mView.FindingsOfRows([3]);
    Assert.AreEqual(1, Integer(Length(mCopied)));
    Assert.AreEqual('use-after-free', mCopied[0].Rule);
  finally
    mView.Free;
  end;
end;

procedure TAtlasFindingsRelatedTests.ToggleOnFindingWithoutPlacesDoesNothing;
var
  mView: TAtlasFindingsView;
begin
  mView := NewView;
  try
    mView.ToggleRelated(2);
    mView.ToggleRelated(0);
    mView.ToggleRelated(99);
    Assert.AreEqual('G F+ F', RowsText(mView));
  finally
    mView.Free;
  end;
end;

procedure TAtlasFindingsRelatedTests.StepFromSubRowStartsAtItsFinding;
var
  mView: TAtlasFindingsView;
  mFinding: TAtlasFinding;
begin
  mView := NewView;
  try
    mView.ToggleRelated(1);
    mView.Select(3);
    Assert.IsTrue(mView.Step(True, mFinding));
    Assert.AreEqual('empty-except', mFinding.Rule);
  finally
    mView.Free;
  end;
end;

end.
