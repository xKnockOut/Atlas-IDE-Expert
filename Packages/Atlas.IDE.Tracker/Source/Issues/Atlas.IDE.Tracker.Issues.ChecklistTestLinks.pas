/// <summary>Punkte der Checkliste mit Tests verknüpfen ohne VCL: Verknüpfung, Wiedererkennen, Zustand und
/// Entscheidung.</summary>
/// <remarks>
/// Akzeptanzkriterien (Punkte der Checkliste, #1273) mit Tests verknüpfen (#2644),
/// ohne VCL und Open Tools API.
/// - Link/Unlink: Verknüpfung je Wortlaut eines Punkts; Wortlaut und Testnamen
///   ohne Rücksicht auf Groß-/Kleinschreibung, Leerraum im Wortlaut zählt
///   einfach. Ein Punkt ohne Tests fällt weg.
/// - Wiedererkennen: zuerst gleicher Wortlaut, dann für die übrigen
///   Verknüpfungen der ähnlichste noch freie Punkt (Wortmengen, Dice-Koeffizient
///   mindestens cMinSimilarity), aber nur, wenn er eindeutig vorn liegt. Sonst
///   ist die Verknüpfung „verwaist“ (Orphans) und bleibt gespeichert.
/// - Rebind: übernimmt den neuen Wortlaut wiedererkannter Punkte.
/// - Evaluate: Zustand je Test (unbekannte Tests gelten als nicht gelaufen), je
///   Punkt der Gesamtzustand und die Entscheidung: offener Punkt, alle Tests
///   grün → Abhaken anbieten (mit autoCheck: abhaken); abgehakter Punkt mit
///   rotem Test → Marke, abgehakt bleibt er. Abgehakt wird nur über den
///   sicheren Weg von #1273 (TAtlasTrackerChecklist.Toggle).
/// - EndNotice: Punkte ohne Test und mit rotem Test für den Beenden-Dialog.
/// - ToJson/FromJson: Speicherform der Verknüpfungen eines Issues.
/// Testzustände liefert das Modul Tests, gespeichert wird beim Aufrufer.</remarks>
unit Atlas.IDE.Tracker.Issues.ChecklistTestLinks;

interface

uses
  System.JSON,
  Atlas.IDE.Tracker.Issues.Contract.Checklist,
  Atlas.IDE.Tracker.Issues.Contract.ChecklistTestLinks;

type
  TAtlasChecklistTestLinks = class
  public const
    /// <summary>Kleinste Ähnlichkeit (0..1) der Wortmengen, ab der ein geänderter Punkt wiedererkannt wird.</summary>
    cMinSimilarity = 0.6;
  private const
    cLinksKey = 'links';
    cItemKey = 'item';
    cTestsKey = 'tests';
  private
    /// <summary>Vergleichsschlüssel eines Wortlauts: klein, Leerraum zu je einem Leerzeichen.</summary>
    class function KeyOf(const AText: string): string; static;
    /// <summary>Verschiedene Wörter (Buchstaben und Ziffern, klein) von AText.</summary>
    class function WordsOf(const AText: string): TArray<string>; static;
    /// <summary>Ähnlichkeit der Wortmengen von A und B (Dice, 0..1).</summary>
    class function Similarity(const A, B: string): Double; static;
    /// <summary>Index von AText in AList ohne Rücksicht auf Groß-/Kleinschreibung; -1 ohne.</summary>
    class function IndexOfText(const AList: TArray<string>; const AText: string): Integer; static;
    /// <summary>Index der Verknüpfung des Punkts AItemText; -1 ohne.</summary>
    class function IndexOfLink(const ALinks: TArray<TAtlasChecklistTestLink>; const AItemText: string): Integer;
      static;
    /// <summary>Erster freier Punkt mit dem Wortlaut AText; -1 ohne.</summary>
    class function ExactItem(const AItems: TArray<TAtlasChecklistItem>; const AClaimed: TArray<Boolean>;
      const AText: string): Integer; static;
    /// <summary>Eindeutig ähnlichster freier Punkt zu AText; -1 ohne.</summary>
    class function SimilarItem(const AItems: TArray<TAtlasChecklistItem>; const AClaimed: TArray<Boolean>;
      const AText: string): Integer; static;
    /// <summary>Je Verknüpfung der Index des wiedererkannten Punkts; -1 = verwaist.</summary>
    class function Bind(const AItems: TArray<TAtlasChecklistItem>;
      const ALinks: TArray<TAtlasChecklistTestLink>): TArray<Integer>; static;
    /// <summary>Letzter Zustand des Tests AName; NotRun, wenn unbekannt.</summary>
    class function StateOf(const AStates: TArray<TAtlasLinkedTest>; const AName: string): TAtlasLinkedTestState;
      static;
    /// <summary>Gesamtzustand der Tests ATests.</summary>
    class function CoverageOf(const ATests: TArray<TAtlasLinkedTest>): TAtlasChecklistCoverage; static;
    /// <summary>Entscheidung für einen Punkt (AChecked) mit dem Zustand ACoverage.</summary>
    class function ActionOf(AChecked: Boolean; ACoverage: TAtlasChecklistCoverage;
      AAutoCheck: Boolean): TAtlasChecklistTestAction; static;
    /// <summary>Tests der Verknüpfung ALink mit ihrem Zustand an AItem anhängen.</summary>
    class procedure AddTests(var AItem: TAtlasChecklistItemTests; const ALink: TAtlasChecklistTestLink;
      const AStates: TArray<TAtlasLinkedTest>); static;
  public
    /// <summary>Test ATest mit dem Punkt AItemText verknüpfen; ohne Punkt- oder Testnamen unverändert.</summary>
    class function Link(const ALinks: TArray<TAtlasChecklistTestLink>; const AItemText,
      ATest: string): TArray<TAtlasChecklistTestLink>; static;
    /// <summary>Tests des Punkts AItemText durch ATests ersetzen; ohne Tests fällt er weg.</summary>
    class function Assign(const ALinks: TArray<TAtlasChecklistTestLink>; const AItemText: string;
      const ATests: TArray<string>): TArray<TAtlasChecklistTestLink>; static;
    /// <summary>Verknüpfung von ATest mit dem Punkt AItemText lösen, ohne ATest alle; ein Punkt ohne Tests fällt weg.
    /// </summary>
    class function Unlink(const ALinks: TArray<TAtlasChecklistTestLink>; const AItemText,
      ATest: string): TArray<TAtlasChecklistTestLink>; static;
    /// <summary>ALinks mit dem aktuellen Wortlaut der wiedererkannten Punkte AItems; verwaiste bleiben, wie sie
    /// sind.</summary>
    class function Rebind(const AItems: TArray<TAtlasChecklistItem>;
      const ALinks: TArray<TAtlasChecklistTestLink>): TArray<TAtlasChecklistTestLink>; static;
    /// <summary>Punkte AItems mit ihren Tests (Zustände AStates), Gesamtzustand und Entscheidung; AAutoCheck:
    /// abhaken ohne Rückfrage (issues.checklistTests.autoCheck).</summary>
    class function Evaluate(const AItems: TArray<TAtlasChecklistItem>;
      const ALinks: TArray<TAtlasChecklistTestLink>; const AStates: TArray<TAtlasLinkedTest>;
      AAutoCheck: Boolean): TAtlasChecklistTestsReport; static;
    /// <summary>Tests des Punkts AItemText; leer ohne Verknüpfung.</summary>
    class function TestsOf(const ALinks: TArray<TAtlasChecklistTestLink>; const AItemText: string): TArray<string>;
      static;
    /// <summary>Alle verknüpften Tests, jeder einmal.</summary>
    class function NamesOf(const ALinks: TArray<TAtlasChecklistTestLink>): TArray<string>; static;
    /// <summary>Offene Punkte aus AReport, deren Tests alle grün sind: Sie lassen sich abhaken.</summary>
    class function Covered(const AReport: TAtlasChecklistTestsReport): TArray<TAtlasChecklistItem>; static;
    /// <summary>Hinweis für den Beenden-Dialog aus AReport.</summary>
    class function EndNotice(const AReport: TAtlasChecklistTestsReport): TAtlasChecklistEndNotice; static;
    /// <summary>Schreibt ALinks in AEntry: "links":[{"item":…,"tests":[…]}].</summary>
    class procedure WriteJson(AEntry: TJSONObject; const ALinks: TArray<TAtlasChecklistTestLink>); static;
    /// <summary>Verknüpfungen aus AEntry (nil erlaubt); Ungültiges, leere Punkte und Punkte ohne Tests entfallen.
    /// </summary>
    class function ReadJson(AEntry: TJSONObject): TArray<TAtlasChecklistTestLink>; static;
  end;

implementation

uses
  System.SysUtils,
  System.Character,
  Atlas.Text.Json;

{ TAtlasChecklistTestLinks }

class function TAtlasChecklistTestLinks.KeyOf(const AText: string): string;
begin
  Result := string.Join(' ', LowerCase(Trim(AText)).Split([' ', #9, #10, #13], TStringSplitOptions.ExcludeEmpty));
end;

class function TAtlasChecklistTestLinks.WordsOf(const AText: string): TArray<string>;
var
  mText, mWord: string;
  mIndex, mStart: Integer;
begin
  Result := nil;
  mText := LowerCase(AText) + ' ';
  mStart := 1;
  for mIndex := 1 to Length(mText) do
  begin
    if mText[mIndex].IsLetterOrDigit then
    begin
      Continue;
    end;
    mWord := Copy(mText, mStart, mIndex - mStart);
    mStart := mIndex + 1;
    if (mWord <> '') and (IndexOfText(Result, mWord) < 0) then
    begin
      Result := Result + [mWord];
    end;
  end;
end;

class function TAtlasChecklistTestLinks.Similarity(const A, B: string): Double;
var
  mA, mB: TArray<string>;
  mWord: string;
  mCommon: Integer;
begin
  mA := WordsOf(A);
  mB := WordsOf(B);
  if (Length(mA) = 0) or (Length(mB) = 0) then
  begin
    Exit(0);
  end;
  mCommon := 0;
  for mWord in mA do
  begin
    if IndexOfText(mB, mWord) >= 0 then
    begin
      Inc(mCommon);
    end;
  end;
  Result := 2 * mCommon / (Length(mA) + Length(mB));
end;

class function TAtlasChecklistTestLinks.IndexOfText(const AList: TArray<string>; const AText: string): Integer;
begin
  for Result := 0 to High(AList) do
  begin
    if SameText(AList[Result], AText) then
    begin
      Exit;
    end;
  end;
  Result := -1;
end;

class function TAtlasChecklistTestLinks.IndexOfLink(const ALinks: TArray<TAtlasChecklistTestLink>;
  const AItemText: string): Integer;
begin
  for Result := 0 to High(ALinks) do
  begin
    if KeyOf(ALinks[Result].ItemText) = KeyOf(AItemText) then
    begin
      Exit;
    end;
  end;
  Result := -1;
end;

class function TAtlasChecklistTestLinks.ExactItem(const AItems: TArray<TAtlasChecklistItem>;
  const AClaimed: TArray<Boolean>; const AText: string): Integer;
begin
  for Result := 0 to High(AItems) do
  begin
    if not AClaimed[Result] and (KeyOf(AItems[Result].Text) = KeyOf(AText)) then
    begin
      Exit;
    end;
  end;
  Result := -1;
end;

class function TAtlasChecklistTestLinks.SimilarItem(const AItems: TArray<TAtlasChecklistItem>;
  const AClaimed: TArray<Boolean>; const AText: string): Integer;
var
  mIndex: Integer;
  mScore, mBest, mSecond: Double;
begin
  Result := -1;
  mBest := 0;
  mSecond := 0;
  for mIndex := 0 to High(AItems) do
  begin
    if AClaimed[mIndex] then
    begin
      Continue;
    end;
    mScore := Similarity(AItems[mIndex].Text, AText);
    if mScore > mBest then
    begin
      mSecond := mBest;
      mBest := mScore;
      Result := mIndex;
    end
    else if mScore > mSecond then
    begin
      mSecond := mScore;
    end;
  end;
  if (mBest < cMinSimilarity) or (mSecond >= mBest) then
  begin
    Result := -1;
  end;
end;

class function TAtlasChecklistTestLinks.Bind(const AItems: TArray<TAtlasChecklistItem>;
  const ALinks: TArray<TAtlasChecklistTestLink>): TArray<Integer>;
var
  mClaimed: TArray<Boolean>;
  mIndex: Integer;
begin
  SetLength(mClaimed, Length(AItems));
  SetLength(Result, Length(ALinks));
  for mIndex := 0 to High(ALinks) do
  begin
    Result[mIndex] := ExactItem(AItems, mClaimed, ALinks[mIndex].ItemText);
    if Result[mIndex] >= 0 then
    begin
      mClaimed[Result[mIndex]] := True;
    end;
  end;
  for mIndex := 0 to High(ALinks) do
  begin
    if Result[mIndex] < 0 then
    begin
      Result[mIndex] := SimilarItem(AItems, mClaimed, ALinks[mIndex].ItemText);
      if Result[mIndex] >= 0 then
      begin
        mClaimed[Result[mIndex]] := True;
      end;
    end;
  end;
end;

class function TAtlasChecklistTestLinks.StateOf(const AStates: TArray<TAtlasLinkedTest>;
  const AName: string): TAtlasLinkedTestState;
var
  mState: TAtlasLinkedTest;
begin
  for mState in AStates do
  begin
    if SameText(mState.Name, AName) then
    begin
      Exit(mState.State);
    end;
  end;
  Result := TAtlasLinkedTestState.NotRun;
end;

class function TAtlasChecklistTestLinks.CoverageOf(const ATests: TArray<TAtlasLinkedTest>): TAtlasChecklistCoverage;
var
  mTest: TAtlasLinkedTest;
begin
  if Length(ATests) = 0 then
  begin
    Exit(TAtlasChecklistCoverage.NoTest);
  end;
  Result := TAtlasChecklistCoverage.Passed;
  for mTest in ATests do
  begin
    if mTest.State = TAtlasLinkedTestState.Failed then
    begin
      Exit(TAtlasChecklistCoverage.Failed);
    end;
    if mTest.State = TAtlasLinkedTestState.NotRun then
    begin
      Result := TAtlasChecklistCoverage.NotRun;
    end;
  end;
end;

class function TAtlasChecklistTestLinks.ActionOf(AChecked: Boolean; ACoverage: TAtlasChecklistCoverage;
  AAutoCheck: Boolean): TAtlasChecklistTestAction;
begin
  Result := TAtlasChecklistTestAction.None;
  if AChecked and (ACoverage = TAtlasChecklistCoverage.Failed) then
  begin
    Result := TAtlasChecklistTestAction.MarkFailed;
  end
  else if not AChecked and (ACoverage = TAtlasChecklistCoverage.Passed) then
  begin
    if AAutoCheck then
    begin
      Result := TAtlasChecklistTestAction.Check;
    end
    else
    begin
      Result := TAtlasChecklistTestAction.OfferCheck;
    end;
  end;
end;

class procedure TAtlasChecklistTestLinks.AddTests(var AItem: TAtlasChecklistItemTests;
  const ALink: TAtlasChecklistTestLink; const AStates: TArray<TAtlasLinkedTest>);
var
  mName: string;
  mTest: TAtlasLinkedTest;
begin
  for mName in ALink.Tests do
  begin
    mTest.Name := mName;
    mTest.State := StateOf(AStates, mName);
    AItem.Tests := AItem.Tests + [mTest];
  end;
end;

class function TAtlasChecklistTestLinks.Link(const ALinks: TArray<TAtlasChecklistTestLink>; const AItemText,
  ATest: string): TArray<TAtlasChecklistTestLink>;
var
  mIndex: Integer;
  mLink: TAtlasChecklistTestLink;
begin
  Result := Copy(ALinks);
  if (KeyOf(AItemText) = '') or (Trim(ATest) = '') then
  begin
    Exit;
  end;
  mIndex := IndexOfLink(Result, AItemText);
  if mIndex < 0 then
  begin
    mLink.ItemText := Trim(AItemText);
    mLink.Tests := nil;
    Result := Result + [mLink];
    mIndex := High(Result);
  end;
  if IndexOfText(Result[mIndex].Tests, Trim(ATest)) < 0 then
  begin
    Result[mIndex].Tests := Result[mIndex].Tests + [Trim(ATest)];
  end;
end;

class function TAtlasChecklistTestLinks.Assign(const ALinks: TArray<TAtlasChecklistTestLink>; const AItemText: string;
  const ATests: TArray<string>): TArray<TAtlasChecklistTestLink>;
var
  mTest: string;
begin
  Result := Unlink(ALinks, AItemText, '');
  for mTest in ATests do
  begin
    Result := Link(Result, AItemText, mTest);
  end;
end;

class function TAtlasChecklistTestLinks.TestsOf(const ALinks: TArray<TAtlasChecklistTestLink>;
  const AItemText: string): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  mIndex := IndexOfLink(ALinks, AItemText);
  if mIndex >= 0 then
  begin
    Result := ALinks[mIndex].Tests;
  end;
end;

class function TAtlasChecklistTestLinks.NamesOf(const ALinks: TArray<TAtlasChecklistTestLink>): TArray<string>;
var
  mLink: TAtlasChecklistTestLink;
  mTest: string;
begin
  Result := nil;
  for mLink in ALinks do
  begin
    for mTest in mLink.Tests do
    begin
      if IndexOfText(Result, mTest) < 0 then
      begin
        Result := Result + [mTest];
      end;
    end;
  end;
end;

class function TAtlasChecklistTestLinks.Covered(const AReport: TAtlasChecklistTestsReport): TArray<TAtlasChecklistItem>;
var
  mItem: TAtlasChecklistItemTests;
begin
  Result := nil;
  for mItem in AReport.Items do
  begin
    if mItem.Action in [TAtlasChecklistTestAction.OfferCheck, TAtlasChecklistTestAction.Check] then
    begin
      Result := Result + [mItem.Item];
    end;
  end;
end;

class function TAtlasChecklistTestLinks.Unlink(const ALinks: TArray<TAtlasChecklistTestLink>; const AItemText,
  ATest: string): TArray<TAtlasChecklistTestLink>;
var
  mIndex, mTest: Integer;
begin
  Result := Copy(ALinks);
  mIndex := IndexOfLink(Result, AItemText);
  if mIndex < 0 then
  begin
    Exit;
  end;
  mTest := IndexOfText(Result[mIndex].Tests, Trim(ATest));
  if mTest >= 0 then
  begin
    Result[mIndex].Tests := Copy(Result[mIndex].Tests);
    Delete(Result[mIndex].Tests, mTest, 1);
  end;
  if (Trim(ATest) = '') or (Length(Result[mIndex].Tests) = 0) then
  begin
    Delete(Result, mIndex, 1);
  end;
end;

class function TAtlasChecklistTestLinks.Rebind(const AItems: TArray<TAtlasChecklistItem>;
  const ALinks: TArray<TAtlasChecklistTestLink>): TArray<TAtlasChecklistTestLink>;
var
  mBound: TArray<Integer>;
  mIndex: Integer;
begin
  Result := Copy(ALinks);
  mBound := Bind(AItems, ALinks);
  for mIndex := 0 to High(Result) do
  begin
    if mBound[mIndex] >= 0 then
    begin
      Result[mIndex].ItemText := AItems[mBound[mIndex]].Text;
    end;
  end;
end;

class function TAtlasChecklistTestLinks.Evaluate(const AItems: TArray<TAtlasChecklistItem>;
  const ALinks: TArray<TAtlasChecklistTestLink>; const AStates: TArray<TAtlasLinkedTest>;
  AAutoCheck: Boolean): TAtlasChecklistTestsReport;
var
  mBound: TArray<Integer>;
  mIndex: Integer;
begin
  Result := Default(TAtlasChecklistTestsReport);
  SetLength(Result.Items, Length(AItems));
  for mIndex := 0 to High(AItems) do
  begin
    Result.Items[mIndex].Item := AItems[mIndex];
  end;
  mBound := Bind(AItems, ALinks);
  for mIndex := 0 to High(ALinks) do
  begin
    if mBound[mIndex] < 0 then
    begin
      Result.Orphans := Result.Orphans + [ALinks[mIndex]];
    end
    else
    begin
      AddTests(Result.Items[mBound[mIndex]], ALinks[mIndex], AStates);
    end;
  end;
  for mIndex := 0 to High(Result.Items) do
  begin
    Result.Items[mIndex].Coverage := CoverageOf(Result.Items[mIndex].Tests);
    Result.Items[mIndex].Action := ActionOf(AItems[mIndex].Checked, Result.Items[mIndex].Coverage, AAutoCheck);
  end;
end;

class function TAtlasChecklistTestLinks.EndNotice(const AReport: TAtlasChecklistTestsReport): TAtlasChecklistEndNotice;
var
  mItem: TAtlasChecklistItemTests;
begin
  Result := Default(TAtlasChecklistEndNotice);
  for mItem in AReport.Items do
  begin
    if mItem.Coverage = TAtlasChecklistCoverage.NoTest then
    begin
      Result.WithoutTest := Result.WithoutTest + [mItem.Item.Text];
    end
    else if mItem.Coverage = TAtlasChecklistCoverage.Failed then
    begin
      Result.WithFailedTest := Result.WithFailedTest + [mItem.Item.Text];
    end;
  end;
end;

class procedure TAtlasChecklistTestLinks.WriteJson(AEntry: TJSONObject;
  const ALinks: TArray<TAtlasChecklistTestLink>);
var
  mItem: TJSONObject;
  mList: TJSONArray;
  mLink: TAtlasChecklistTestLink;
begin
  mList := TJSONArray.Create;
  AEntry.AddPair(cLinksKey, mList);
  for mLink in ALinks do
  begin
    mItem := TJSONObject.Create;
    mList.AddElement(mItem);
    TJsonBuild.AddText(mItem, cItemKey, mLink.ItemText);
    mItem.AddPair(cTestsKey, TJsonBuild.Strings(mLink.Tests));
  end;
end;

class function TAtlasChecklistTestLinks.ReadJson(AEntry: TJSONObject): TArray<TAtlasChecklistTestLink>;
var
  mItem: TJSONObject;
  mLink: TAtlasChecklistTestLink;
begin
  Result := nil;
  if AEntry = nil then
  begin
    Exit;
  end;
  for mItem in TJsonRead.Objects(AEntry, cLinksKey) do
  begin
    mLink.ItemText := TJsonRead.TrimmedText(mItem, cItemKey);
    mLink.Tests := TJsonRead.TrimmedStrings(mItem, cTestsKey);
    if (mLink.ItemText <> '') and (Length(mLink.Tests) > 0) then
    begin
      Result := Result + [mLink];
    end;
  end;
end;

end.
