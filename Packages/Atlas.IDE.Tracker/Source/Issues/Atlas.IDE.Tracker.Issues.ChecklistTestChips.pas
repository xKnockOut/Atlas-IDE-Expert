/// <summary>Marken hinter den Punkten einer Checkliste: verknüpfte Tests mit ihrem Stand (#2644), ohne VCL.</summary>
/// <remarks>
/// Marken der verknüpften Tests in der Beschreibung des Fensters „Atlas-Issue“ (#2644), ohne VCL und Open Tools API:
/// - Hinter jedem Punkt steht je Test „Fixture.Methode“ mit dem Stand ✓ (grün), ✖ (rot, fett) oder ○ (nicht gelaufen)
///   als Link. Hat mindestens ein Punkt einen Test, sagen die übrigen „kein Test“; ein Punkt ohne Text (leere
///   Vorlagenzeile) lässt sich nicht verknüpfen und bekommt keine Marke.
/// - Das Ziel „atlas-test:Punkt:Name“ nennt Punkt und vollen Namen; MarkOf liest es wieder.
/// - Die Punkte zählen wie die Kästchen (TAtlasTrackerMarkdown.TaskTarget), also wie TAtlasTrackerChecklist.Items.
/// </remarks>
unit Atlas.IDE.Tracker.Issues.ChecklistTestChips;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.ChecklistTestLinks,
  Atlas.IDE.Tracker.Issues.Contract.Markdown;

type
  /// <summary>Setzt die Marken in die gesetzte Beschreibung und erkennt ihre Ziele.</summary>
  TAtlasChecklistTestChips = class
  public const
    /// <summary>Anfang des Ziels einer Marke.</summary>
    cPrefix = 'atlas-test:';
  public
    /// <summary>ASegments (Kästchen anklickbar) mit den Marken aus AReport; ANoTest steht an Punkten ohne Test.
    /// Ohne jede Verknüpfung unverändert.</summary>
    class function WithMarks(const ASegments: TArray<TAtlasMarkdownSegment>;
      const AReport: TAtlasChecklistTestsReport; const ANoTest: string): TArray<TAtlasMarkdownSegment>; static;
    /// <summary>Ziel der Marke des Tests ATest ('' = „kein Test“) am Punkt AItem.</summary>
    class function TargetOf(AItem: Integer; const ATest: string): string; static;
    /// <summary>Marke zum Ziel ATarget; False bei anderen Zielen.</summary>
    class function MarkOf(const ATarget: string; out AMark: TAtlasChecklistTestMark): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Documentation.Contract,
  Atlas.IDE.Tracker.Issues.Markdown;

const
  /// <summary>Zeichen je Stand, auch ohne Farbe zu unterscheiden.</summary>
  cStateSign: array[TAtlasLinkedTestState] of string = ('○', '✓', '✖');

/// <summary>Beschriftung des Tests AName: „Fixture.Methode“ ohne die Unit davor.</summary>
function ShortName(const AName: string): string;
var
  mParts: TArray<string>;
begin
  Result := AName;
  mParts := AName.Split(['.']);
  if Length(mParts) > 2 then
  begin
    Result := mParts[High(mParts) - 1] + '.' + mParts[High(mParts)];
  end;
end;

/// <summary>Leerraum und Marke mit Text AText zum Ziel ATarget, fett nach ABold.</summary>
function MarkRuns(const AText, ATarget: string; ABold: Boolean): TAtlasDocRuns;
begin
  SetLength(Result, 2);
  Result[0] := TAtlasDocRun.Create(TAtlasDocRunKind.Text, ' ');
  Result[1] := TAtlasDocRun.Create(TAtlasDocRunKind.Link, AText, ATarget);
  Result[1].Bold := ABold;
end;

/// <summary>Marken des Punkts AItem; nichts außerhalb des Berichts und ohne Text.</summary>
function ItemRuns(const AReport: TAtlasChecklistTestsReport; AItem: Integer; const ANoTest: string): TAtlasDocRuns;
var
  mTest: TAtlasLinkedTest;
begin
  Result := nil;
  if (AItem < 0) or (AItem > High(AReport.Items)) or (Trim(AReport.Items[AItem].Item.Text) = '') then
  begin
    Exit;
  end;
  if Length(AReport.Items[AItem].Tests) = 0 then
  begin
    Result := MarkRuns(ANoTest, TAtlasChecklistTestChips.TargetOf(AItem, ''), False);
  end;
  for mTest in AReport.Items[AItem].Tests do
  begin
    Result := Result + MarkRuns(ShortName(mTest.Name) + ' ' + cStateSign[mTest.State],
      TAtlasChecklistTestChips.TargetOf(AItem, mTest.Name), mTest.State = TAtlasLinkedTestState.Failed);
  end;
end;

/// <summary>Läufe ARuns, die Marken je Punkt vor dem nächsten Absatz bzw. Listenpunkt.</summary>
function MarkedRuns(const ARuns: TAtlasDocRuns; const AReport: TAtlasChecklistTestsReport; const ANoTest: string):
  TAtlasDocRuns;
var
  mRun: TAtlasDocRun;
  mItem: Integer;
begin
  Result := nil;
  mItem := -1;
  for mRun in ARuns do
  begin
    if mRun.Kind in [TAtlasDocRunKind.Bullet, TAtlasDocRunKind.Paragraph] then
    begin
      Result := Result + ItemRuns(AReport, mItem, ANoTest);
      // Ohne Kästchen ist das Ziel leer und mItem danach -1.
      TAtlasTrackerMarkdown.TaskIndexOf(mRun.Target, mItem);
    end;
    Result := Result + [mRun];
  end;
  Result := Result + ItemRuns(AReport, mItem, ANoTest);
end;

{ TAtlasChecklistTestChips }

class function TAtlasChecklistTestChips.WithMarks(const ASegments: TArray<TAtlasMarkdownSegment>;
  const AReport: TAtlasChecklistTestsReport; const ANoTest: string): TArray<TAtlasMarkdownSegment>;
var
  mIndex, mSection: Integer;
begin
  Result := Copy(ASegments);
  if not AReport.AnyTest then
  begin
    Exit;
  end;
  for mIndex := 0 to High(Result) do
  begin
    // Eigene Kopie: Die Abschnitte des Aufrufers bleiben, wie sie sind.
    Result[mIndex].Doc.Sections := Copy(Result[mIndex].Doc.Sections);
    for mSection := 0 to High(Result[mIndex].Doc.Sections) do
    begin
      Result[mIndex].Doc.Sections[mSection].Runs := MarkedRuns(Result[mIndex].Doc.Sections[mSection].Runs, AReport,
        ANoTest);
    end;
  end;
end;

class function TAtlasChecklistTestChips.TargetOf(AItem: Integer; const ATest: string): string;
begin
  Result := cPrefix + IntToStr(AItem) + ':' + ATest;
end;

class function TAtlasChecklistTestChips.MarkOf(const ATarget: string; out AMark: TAtlasChecklistTestMark): Boolean;
var
  mRest: string;
  mColon, mItem: Integer;
begin
  AMark := Default(TAtlasChecklistTestMark);
  mRest := Copy(ATarget, Length(cPrefix) + 1, MaxInt);
  mColon := Pos(':', mRest);
  Result := ATarget.StartsWith(cPrefix) and (mColon > 0) and TryStrToInt(Copy(mRest, 1, mColon - 1), mItem) and
    (mItem >= 0);
  if Result then
  begin
    AMark.Item := mItem;
    AMark.Test := Copy(mRest, mColon + 1, MaxInt);
  end;
end;

end.
