/// <summary>Punkte der Checkliste mit Tests verknüpfen ohne VCL: Verknüpfung, Wiedererkennen, Zustand und
/// Entscheidung.</summary>
/// <remarks>
/// Akzeptanzkriterien (Punkte der Checkliste, #1273) mit Tests verknüpfen (#2644),
/// ohne VCL und Open Tools API.
/// - Link/Unlink: Verknüpfung je Punkt (TAtlasChecklistItemRef: Wortlaut und
///   Nummer unter gleichen Punkten); Wortlaut und Testnamen ohne Rücksicht auf
///   Groß-/Kleinschreibung, Leerraum im Wortlaut zählt einfach. Ein Punkt ohne
///   Tests fällt weg.
/// - Wiedererkennen: zuerst gleicher Wortlaut. Gibt es davon mehr oder weniger
///   Punkte als beim letzten Mal, ist die Nummer nicht mehr sicher. Gibt es
///   keinen, gilt der ähnlichste noch freie Punkt (Wortmengen, Dice-Koeffizient
///   mindestens cMinSimilarity), aber nur, wenn er eindeutig vorn liegt und
///   nicht schon neben dem verknüpften stand (Similar). Sonst ist die
///   Verknüpfung „verwaist“ (Orphans) und bleibt gespeichert.
/// - Rebind: übernimmt für wiedererkannte Punkte den neuen Wortlaut, ihre Nummer
///   und ihre ähnlichen Nachbarn.
/// - Evaluate: Zustand je Test (unbekannte Tests gelten als nicht gelaufen), je
///   Punkt der Gesamtzustand und die Entscheidung: offener Punkt, alle Tests
///   grün → Abhaken anbieten (mit autoCheck: abhaken, wenn einer der Tests im
///   letzten Lauf dabei war); abgehakter Punkt mit rotem Test → Marke, abgehakt bleibt er. Abgehakt wird nur über den
///   sicheren Weg von #1273 (TAtlasTrackerChecklist.Toggle).
/// - EndNotice: Punkte ohne Test und mit rotem Test für den Beenden-Dialog;
///   Punkte ohne Text (leere Vorlagenzeilen) lassen sich nicht verknüpfen und
///   zählen nicht.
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
    cNumberKey = 'number';
    cSameKey = 'same';
    cSimilarKey = 'similar';
  private
    /// <summary>Vergleichsschlüssel eines Wortlauts: klein, Leerraum zu je einem Leerzeichen.</summary>
    class function KeyOf(const AText: string): string; static;
    /// <summary>Vergleichsschlüssel der Wortlaute ATexts.</summary>
    class function KeysOf(const ATexts: TArray<string>): TArray<string>; static;
    /// <summary>Verschiedene Wörter (Buchstaben und Ziffern, klein) von AText.</summary>
    class function WordsOf(const AText: string): TArray<string>; static;
    /// <summary>Ähnlichkeit der Wortmengen von A und B (Dice, 0..1).</summary>
    class function Similarity(const A, B: string): Double; static;
    /// <summary>Index von AText in AList ohne Rücksicht auf Groß-/Kleinschreibung; -1 ohne.</summary>
    class function IndexOfText(const AList: TArray<string>; const AText: string): Integer; static;
    /// <summary>Index der Verknüpfung des Punkts AItem; -1 ohne.</summary>
    class function IndexOfLink(const ALinks: TArray<TAtlasChecklistTestLink>; const AItem: TAtlasChecklistItemRef):
      Integer; static;
    /// <summary>Indizes der Punkte mit dem Wortlaut AText in ihrer Reihenfolge.</summary>
    class function SameItems(const AItems: TArray<TAtlasChecklistItem>; const AText: string): TArray<Integer>; static;
    /// <summary>Nummer des Punkts AIndex unter denen gleichen Wortlauts.</summary>
    class function NumberOf(const AItems: TArray<TAtlasChecklistItem>; AIndex: Integer): Integer; static;
    /// <summary>Wortlaut der Punkte, die dem Punkt AIndex ähneln, ohne die gleichen.</summary>
    class function SimilarTo(const AItems: TArray<TAtlasChecklistItem>; AIndex: Integer): TArray<string>; static;
    /// <summary>Freier Punkt gleichen Wortlauts mit der Nummer aus ALink, wenn sie noch sicher ist; -1 ohne.</summary>
    class function ExactItem(const AItems: TArray<TAtlasChecklistItem>; const AClaimed: TArray<Boolean>;
      const ALink: TAtlasChecklistTestLink): Integer; static;
    /// <summary>Eindeutig ähnlichster freier Punkt zu ALink, der nicht schon daneben stand; -1 ohne.</summary>
    class function SimilarItem(const AItems: TArray<TAtlasChecklistItem>; const AClaimed: TArray<Boolean>;
      const ALink: TAtlasChecklistTestLink): Integer; static;
    /// <summary>Bindet ALinks an Punkte gleichen Wortlauts (ABound, -1 ohne) und belegt sie in AClaimed. Punkte, deren
    /// Nummer nicht mehr sicher ist, sind auch für andere Verknüpfungen belegt.</summary>
    class procedure BindExact(const AItems: TArray<TAtlasChecklistItem>;
      const ALinks: TArray<TAtlasChecklistTestLink>; var ABound: TArray<Integer>; var AClaimed: TArray<Boolean>);
      static;
    /// <summary>Je Verknüpfung der Index des wiedererkannten Punkts; -1 = verwaist.</summary>
    class function Bind(const AItems: TArray<TAtlasChecklistItem>;
      const ALinks: TArray<TAtlasChecklistTestLink>): TArray<Integer>; static;
    /// <summary>Test AName mit seinem Stand aus AStates; NotRun, wenn unbekannt.</summary>
    class function StateOf(const AStates: TArray<TAtlasLinkedTest>; const AName: string): TAtlasLinkedTest; static;
    /// <summary>Gesamtzustand der Tests ATests.</summary>
    class function CoverageOf(const ATests: TArray<TAtlasLinkedTest>): TAtlasChecklistCoverage; static;
    /// <summary>War einer der Tests ATests im letzten Lauf dabei?</summary>
    class function AnyRan(const ATests: TArray<TAtlasLinkedTest>): Boolean; static;
    /// <summary>Entscheidung für AItem mit seinen Tests und ihrem Gesamtzustand.</summary>
    class function ActionOf(const AItem: TAtlasChecklistItemTests; AAutoCheck: Boolean): TAtlasChecklistTestAction;
      static;
    /// <summary>Punkte aus AReport mit einer der Entscheidungen AActions.</summary>
    class function ItemsWith(const AReport: TAtlasChecklistTestsReport; AActions: TAtlasChecklistTestActions):
      TArray<TAtlasChecklistItem>; static;
    /// <summary>Tests der Verknüpfung ALink mit ihrem Zustand an AItem anhängen.</summary>
    class procedure AddTests(var AItem: TAtlasChecklistItemTests; const ALink: TAtlasChecklistTestLink;
      const AStates: TArray<TAtlasLinkedTest>); static;
  public
    /// <summary>Test ATest mit dem Punkt AItem verknüpfen; ohne Punkt- oder Testnamen unverändert.</summary>
    class function Link(const ALinks: TArray<TAtlasChecklistTestLink>; const AItem: TAtlasChecklistItemRef;
      const ATest: string): TArray<TAtlasChecklistTestLink>; static;
    /// <summary>Tests des Punkts AItem durch ATests ersetzen; ohne Tests fällt er weg.</summary>
    class function Assign(const ALinks: TArray<TAtlasChecklistTestLink>; const AItem: TAtlasChecklistItemRef;
      const ATests: TArray<string>): TArray<TAtlasChecklistTestLink>; static;
    /// <summary>Verknüpfung von ATest mit dem Punkt AItem lösen, ohne ATest alle; ein Punkt ohne Tests fällt weg.
    /// </summary>
    class function Unlink(const ALinks: TArray<TAtlasChecklistTestLink>; const AItem: TAtlasChecklistItemRef;
      const ATest: string): TArray<TAtlasChecklistTestLink>; static;
    /// <summary>ALinks mit dem, woran die wiedererkannten Punkte AItems jetzt zu erkennen sind (Wortlaut, Nummer,
    /// ähnliche Nachbarn); verwaiste bleiben, wie sie sind.</summary>
    class function Rebind(const AItems: TArray<TAtlasChecklistItem>;
      const ALinks: TArray<TAtlasChecklistTestLink>): TArray<TAtlasChecklistTestLink>; static;
    /// <summary>Punkte AItems mit ihren Tests (Zustände AStates), Gesamtzustand und Entscheidung; AAutoCheck:
    /// abhaken ohne Rückfrage (issues.checklistTests.autoCheck).</summary>
    class function Evaluate(const AItems: TArray<TAtlasChecklistItem>;
      const ALinks: TArray<TAtlasChecklistTestLink>; const AStates: TArray<TAtlasLinkedTest>;
      AAutoCheck: Boolean): TAtlasChecklistTestsReport; static;
    /// <summary>Tests des Punkts AItem; leer ohne Verknüpfung.</summary>
    class function TestsOf(const ALinks: TArray<TAtlasChecklistTestLink>; const AItem: TAtlasChecklistItemRef):
      TArray<string>; static;
    /// <summary>Alle verknüpften Tests, jeder einmal.</summary>
    class function NamesOf(const ALinks: TArray<TAtlasChecklistTestLink>): TArray<string>; static;
    /// <summary>Offene Punkte aus AReport, deren Tests alle grün sind: Sie lassen sich abhaken.</summary>
    class function Covered(const AReport: TAtlasChecklistTestsReport): TArray<TAtlasChecklistItem>; static;
    /// <summary>Punkte aus AReport, die ohne Rückfrage abzuhaken sind (autoCheck, Tests im letzten Lauf).</summary>
    class function ToCheck(const AReport: TAtlasChecklistTestsReport): TArray<TAtlasChecklistItem>; static;
    /// <summary>Hinweis für den Beenden-Dialog aus AReport.</summary>
    class function EndNotice(const AReport: TAtlasChecklistTestsReport): TAtlasChecklistEndNotice; static;
    /// <summary>Schreibt ALinks in AEntry: "links":[{"item":…,"number":…,"same":…,"similar":[…],"tests":[…]}]; was
    /// 0 bzw. leer ist, entfällt.</summary>
    class procedure WriteJson(AEntry: TJSONObject; const ALinks: TArray<TAtlasChecklistTestLink>); static;
    /// <summary>Verknüpfungen aus AEntry (nil erlaubt); Ungültiges, leere Punkte und Punkte ohne Tests entfallen.
    /// </summary>
    class function ReadJson(AEntry: TJSONObject): TArray<TAtlasChecklistTestLink>; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.Character,
  Atlas.Text.Json;

/// <summary>Zahl AValue als AName in AObject; 0 entfällt.</summary>
procedure AddCount(AObject: TJSONObject; const AName: string; AValue: Integer);
begin
  if AValue > 0 then
  begin
    TJsonBuild.AddNumber(AObject, AName, AValue);
  end;
end;

{ TAtlasChecklistTestLinks }

class function TAtlasChecklistTestLinks.KeyOf(const AText: string): string;
begin
  // Mit Umlauten: LowerCase und SameText kennen nur A bis Z.
  Result := string.Join(' ', AnsiLowerCase(Trim(AText)).Split([' ', #9, #10, #13], TStringSplitOptions.ExcludeEmpty));
end;

class function TAtlasChecklistTestLinks.KeysOf(const ATexts: TArray<string>): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ATexts));
  for mIndex := 0 to High(ATexts) do
  begin
    Result[mIndex] := KeyOf(ATexts[mIndex]);
  end;
end;

class function TAtlasChecklistTestLinks.WordsOf(const AText: string): TArray<string>;
var
  mText, mWord: string;
  mIndex, mStart: Integer;
begin
  Result := nil;
  mText := AnsiLowerCase(AText) + ' ';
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
var
  mText: string;
begin
  mText := AnsiLowerCase(AText);
  for Result := 0 to High(AList) do
  begin
    if AnsiLowerCase(AList[Result]) = mText then
    begin
      Exit;
    end;
  end;
  Result := -1;
end;

class function TAtlasChecklistTestLinks.IndexOfLink(const ALinks: TArray<TAtlasChecklistTestLink>;
  const AItem: TAtlasChecklistItemRef): Integer;
begin
  for Result := 0 to High(ALinks) do
  begin
    if (ALinks[Result].Number = AItem.Number) and (KeyOf(ALinks[Result].ItemText) = KeyOf(AItem.Text)) then
    begin
      Exit;
    end;
  end;
  Result := -1;
end;

class function TAtlasChecklistTestLinks.SameItems(const AItems: TArray<TAtlasChecklistItem>;
  const AText: string): TArray<Integer>;
var
  mKey: string;
  mIndex: Integer;
begin
  Result := nil;
  mKey := KeyOf(AText);
  for mIndex := 0 to High(AItems) do
  begin
    if KeyOf(AItems[mIndex].Text) = mKey then
    begin
      Result := Result + [mIndex];
    end;
  end;
end;

class function TAtlasChecklistTestLinks.NumberOf(const AItems: TArray<TAtlasChecklistItem>; AIndex: Integer): Integer;
var
  mItem: Integer;
begin
  Result := -1;
  for mItem in SameItems(AItems, AItems[AIndex].Text) do
  begin
    if mItem <= AIndex then
    begin
      Inc(Result);
    end;
  end;
end;

class function TAtlasChecklistTestLinks.SimilarTo(const AItems: TArray<TAtlasChecklistItem>;
  AIndex: Integer): TArray<string>;
var
  mItem: TAtlasChecklistItem;
begin
  Result := nil;
  for mItem in AItems do
  begin
    if (KeyOf(mItem.Text) <> KeyOf(AItems[AIndex].Text)) and
      (Similarity(mItem.Text, AItems[AIndex].Text) >= cMinSimilarity) then
    begin
      Result := Result + [mItem.Text];
    end;
  end;
end;

class function TAtlasChecklistTestLinks.ExactItem(const AItems: TArray<TAtlasChecklistItem>;
  const AClaimed: TArray<Boolean>; const ALink: TAtlasChecklistTestLink): Integer;
var
  mSame: TArray<Integer>;
begin
  Result := -1;
  mSame := SameItems(AItems, ALink.ItemText);
  // Einer mehr oder weniger: Welcher der verknüpfte ist, lässt sich nicht mehr sagen.
  if (ALink.Number < Length(mSame)) and ((ALink.Same = 0) or (ALink.Same = Length(mSame))) and
    not AClaimed[mSame[ALink.Number]] then
  begin
    Result := mSame[ALink.Number];
  end;
end;

class function TAtlasChecklistTestLinks.SimilarItem(const AItems: TArray<TAtlasChecklistItem>;
  const AClaimed: TArray<Boolean>; const ALink: TAtlasChecklistTestLink): Integer;
var
  mKnown: TArray<string>;
  mIndex: Integer;
  mScore, mBest, mSecond: Double;
begin
  Result := -1;
  mBest := 0;
  mSecond := 0;
  mKnown := KeysOf(ALink.Similar);
  for mIndex := 0 to High(AItems) do
  begin
    if AClaimed[mIndex] or (IndexOfText(mKnown, KeyOf(AItems[mIndex].Text)) >= 0) then
    begin
      Continue;
    end;
    mScore := Similarity(AItems[mIndex].Text, ALink.ItemText);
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

class procedure TAtlasChecklistTestLinks.BindExact(const AItems: TArray<TAtlasChecklistItem>;
  const ALinks: TArray<TAtlasChecklistTestLink>; var ABound: TArray<Integer>; var AClaimed: TArray<Boolean>);
var
  mIndex, mItem: Integer;
begin
  for mIndex := 0 to High(ALinks) do
  begin
    ABound[mIndex] := ExactItem(AItems, AClaimed, ALinks[mIndex]);
    if ABound[mIndex] >= 0 then
    begin
      AClaimed[ABound[mIndex]] := True;
    end;
  end;
  for mIndex := 0 to High(ALinks) do
  begin
    if ABound[mIndex] < 0 then
    begin
      for mItem in SameItems(AItems, ALinks[mIndex].ItemText) do
      begin
        AClaimed[mItem] := True;
      end;
    end;
  end;
end;

class function TAtlasChecklistTestLinks.Bind(const AItems: TArray<TAtlasChecklistItem>;
  const ALinks: TArray<TAtlasChecklistTestLink>): TArray<Integer>;
var
  mClaimed: TArray<Boolean>;
  mIndex: Integer;
begin
  mClaimed := nil;
  SetLength(mClaimed, Length(AItems));
  Result := nil;
  SetLength(Result, Length(ALinks));
  BindExact(AItems, ALinks, Result, mClaimed);
  for mIndex := 0 to High(ALinks) do
  begin
    if (Result[mIndex] < 0) and (Length(SameItems(AItems, ALinks[mIndex].ItemText)) = 0) then
    begin
      Result[mIndex] := SimilarItem(AItems, mClaimed, ALinks[mIndex]);
      if Result[mIndex] >= 0 then
      begin
        mClaimed[Result[mIndex]] := True;
      end;
    end;
  end;
end;

class function TAtlasChecklistTestLinks.StateOf(const AStates: TArray<TAtlasLinkedTest>;
  const AName: string): TAtlasLinkedTest;
var
  mState: TAtlasLinkedTest;
  mName: string;
begin
  Result := Default(TAtlasLinkedTest);
  mName := AnsiLowerCase(AName);
  for mState in AStates do
  begin
    if AnsiLowerCase(mState.Name) = mName then
    begin
      Result := mState;
      Break;
    end;
  end;
  Result.Name := AName;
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

class function TAtlasChecklistTestLinks.AnyRan(const ATests: TArray<TAtlasLinkedTest>): Boolean;
var
  mTest: TAtlasLinkedTest;
begin
  Result := False;
  for mTest in ATests do
  begin
    Result := Result or mTest.Ran;
  end;
end;

class function TAtlasChecklistTestLinks.ActionOf(const AItem: TAtlasChecklistItemTests;
  AAutoCheck: Boolean): TAtlasChecklistTestAction;
begin
  Result := TAtlasChecklistTestAction.None;
  if AItem.Item.Checked and (AItem.Coverage = TAtlasChecklistCoverage.Failed) then
  begin
    Result := TAtlasChecklistTestAction.MarkFailed;
  end
  else if not AItem.Item.Checked and (AItem.Coverage = TAtlasChecklistCoverage.Passed) then
  begin
    Result := TAtlasChecklistTestAction.OfferCheck;
    // Ein fremder Lauf hakt nichts ab: Das Häkchen kann der Benutzer entfernt haben.
    if AAutoCheck and AnyRan(AItem.Tests) then
    begin
      Result := TAtlasChecklistTestAction.Check;
    end;
  end;
end;

class procedure TAtlasChecklistTestLinks.AddTests(var AItem: TAtlasChecklistItemTests;
  const ALink: TAtlasChecklistTestLink; const AStates: TArray<TAtlasLinkedTest>);
var
  mName: string;
begin
  for mName in ALink.Tests do
  begin
    AItem.Tests := AItem.Tests + [StateOf(AStates, mName)];
  end;
end;

class function TAtlasChecklistTestLinks.Link(const ALinks: TArray<TAtlasChecklistTestLink>;
  const AItem: TAtlasChecklistItemRef; const ATest: string): TArray<TAtlasChecklistTestLink>;
var
  mIndex: Integer;
  mLink: TAtlasChecklistTestLink;
begin
  Result := Copy(ALinks);
  if (KeyOf(AItem.Text) = '') or (Trim(ATest) = '') then
  begin
    Exit;
  end;
  mIndex := IndexOfLink(Result, AItem);
  if mIndex < 0 then
  begin
    mLink := Default(TAtlasChecklistTestLink);
    mLink.ItemText := Trim(AItem.Text);
    mLink.Number := AItem.Number;
    Result := Result + [mLink];
    mIndex := High(Result);
  end;
  // Der Benutzer hat genau diesen Punkt gewählt: Auch eine verwaiste Verknüpfung gilt wieder für ihn.
  Result[mIndex].Same := 0;
  if IndexOfText(Result[mIndex].Tests, Trim(ATest)) < 0 then
  begin
    Result[mIndex].Tests := Result[mIndex].Tests + [Trim(ATest)];
  end;
end;

class function TAtlasChecklistTestLinks.Assign(const ALinks: TArray<TAtlasChecklistTestLink>;
  const AItem: TAtlasChecklistItemRef; const ATests: TArray<string>): TArray<TAtlasChecklistTestLink>;
var
  mTest: string;
begin
  Result := Unlink(ALinks, AItem, '');
  for mTest in ATests do
  begin
    Result := Link(Result, AItem, mTest);
  end;
end;

class function TAtlasChecklistTestLinks.TestsOf(const ALinks: TArray<TAtlasChecklistTestLink>;
  const AItem: TAtlasChecklistItemRef): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  mIndex := IndexOfLink(ALinks, AItem);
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

class function TAtlasChecklistTestLinks.ItemsWith(const AReport: TAtlasChecklistTestsReport;
  AActions: TAtlasChecklistTestActions): TArray<TAtlasChecklistItem>;
var
  mItem: TAtlasChecklistItemTests;
begin
  Result := nil;
  for mItem in AReport.Items do
  begin
    if mItem.Action in AActions then
    begin
      Result := Result + [mItem.Item];
    end;
  end;
end;

class function TAtlasChecklistTestLinks.Covered(const AReport: TAtlasChecklistTestsReport): TArray<TAtlasChecklistItem>;
begin
  Result := ItemsWith(AReport, [TAtlasChecklistTestAction.OfferCheck, TAtlasChecklistTestAction.Check]);
end;

class function TAtlasChecklistTestLinks.ToCheck(const AReport: TAtlasChecklistTestsReport): TArray<TAtlasChecklistItem>;
begin
  Result := ItemsWith(AReport, [TAtlasChecklistTestAction.Check]);
end;

class function TAtlasChecklistTestLinks.Unlink(const ALinks: TArray<TAtlasChecklistTestLink>;
  const AItem: TAtlasChecklistItemRef; const ATest: string): TArray<TAtlasChecklistTestLink>;
var
  mIndex, mTest: Integer;
begin
  Result := Copy(ALinks);
  mIndex := IndexOfLink(Result, AItem);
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
      Result[mIndex].Number := NumberOf(AItems, mBound[mIndex]);
      Result[mIndex].Same := Length(SameItems(AItems, Result[mIndex].ItemText));
      Result[mIndex].Similar := SimilarTo(AItems, mBound[mIndex]);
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
    Result.Items[mIndex].Number := NumberOf(AItems, mIndex);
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
    Result.Items[mIndex].Action := ActionOf(Result.Items[mIndex], AAutoCheck);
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
      if Trim(mItem.Item.Text) <> '' then
      begin
        Result.WithoutTest := Result.WithoutTest + [mItem.Item.Text];
      end;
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
    AddCount(mItem, cNumberKey, mLink.Number);
    AddCount(mItem, cSameKey, mLink.Same);
    if Length(mLink.Similar) > 0 then
    begin
      mItem.AddPair(cSimilarKey, TJsonBuild.Strings(mLink.Similar));
    end;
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
    mLink.Number := Max(0, TJsonRead.IntOr(mItem, cNumberKey, 0));
    mLink.Same := Max(0, TJsonRead.IntOr(mItem, cSameKey, 0));
    mLink.Similar := TJsonRead.TrimmedStrings(mItem, cSimilarKey);
    mLink.Tests := TJsonRead.TrimmedStrings(mItem, cTestsKey);
    if (mLink.ItemText <> '') and (Length(mLink.Tests) > 0) then
    begin
      Result := Result + [mLink];
    end;
  end;
end;

end.
