unit Atlas.IDE.Tracker.Issues.Internals.FlowReport.Tests;

// Tests der Ablauf-Karte als Text und JSON (#2125): Zustände in der Reihenfolge der Karte, Übergänge nach
// Häufigkeit mit Rückwegen, Liste „Liegt lange“ mit maskierten Zellen, leere und unvollständige Karte, Sprache.
// Grundlage ist eine von Hand gebaute Karte; „jetzt“ spielt keine Rolle.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasFlowReportTests = class
  public
    /// <summary>Kopfzeilen und Zustände Hauptweg vor Abzweig, mit Verweildauer und Zahlen.</summary>
    [Test]
    procedure MarkdownListsStatesInMapOrder;
    /// <summary>Häufigste Übergänge zuerst, Rückwege gekennzeichnet.</summary>
    [Test]
    procedure MarkdownSortsTransitionsByCount;
    /// <summary>Senkrechte Striche und Zeilenumbrüche zerlegen die Tabelle nicht.</summary>
    [Test]
    procedure MarkdownEscapesStuckCells;
    /// <summary>Typparameter, Bilder und Auszeichnungen im Titel bleiben Text.</summary>
    [Test]
    [TestCase('Typ', 'TList<TKunde>;TList\<TKunde>', ';')]
    [TestCase('Backslash', 'a\|b;a\\\|b', ';')]
    [TestCase('Bild', '![x](https://example.org/a.png);!\[x\](https://example.org/a.png)', ';')]
    [TestCase('Schrift', '*A* _b_ `c`;\*A\* \_b\_ \`c\`', ';')]
    [TestCase('Entität', 'A &lt B;A \&lt B', ';')]
    procedure MarkdownKeepsTitlesAsText(const ATitle, AExpected: string);
    /// <summary>Ohne Zustände nur der Hinweis, ohne liegen gebliebene Issues „nichts“.</summary>
    [Test]
    procedure MarkdownWithoutStates;
    /// <summary>Unvollständiger Abruf steht in der Kopfzeile.</summary>
    [Test]
    procedure MarkdownMarksTruncated;
    /// <summary>Englische Texte und Punkt als Dezimaltrenner.</summary>
    [Test]
    procedure MarkdownFollowsLanguage;
    /// <summary>JSON enthält Kopf, Zustände, Übergänge und die Liste mit Namen statt Indizes.</summary>
    [Test]
    procedure JsonCarriesMap;
    /// <summary>Text liefert je Form das Markdown bzw. das JSON derselben Karte.</summary>
    [Test]
    procedure TextFollowsFormat;
    /// <summary>JSON zum Kopieren enthält Umlaute lesbar statt als Escape-Folge.</summary>
    [Test]
    procedure JsonKeepsUmlauts;
    /// <summary>Text und JSON nennen den Abruf der Daten, damit eine alte Karte erkennbar bleibt.</summary>
    [Test]
    procedure ReportNamesTimeOfData;
    /// <summary>Die Meldung nach dem Kopieren steht hinter „Stand vom …“; ohne Stand allein.</summary>
    [Test]
    procedure CopyStatusKeepsStaleNotice;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Contract.Flow,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Internals.FlowReport;

function State(const AName: string; ARow, AColumn, AStays: Integer; AStayDays: Double;
  AOpen: Integer): TAtlasFlowState;
begin
  Result := Default(TAtlasFlowState);
  Result.Name := AName;
  Result.Row := ARow;
  Result.Column := AColumn;
  Result.Stays := AStays;
  Result.StayDays := AStayDays;
  Result.OpenCount := AOpen;
end;

function Transition(AFrom, ATo, ACount: Integer; ABack: Boolean): TAtlasFlowTransition;
begin
  Result.FromIndex := AFrom;
  Result.ToIndex := ATo;
  Result.Count := ACount;
  Result.Back := ABack;
end;

function Stuck(const AKey, ATitle, AState, AAssignee: string; ADays: Integer; ABefore: Boolean): TAtlasFlowStuck;
begin
  Result := Default(TAtlasFlowStuck);
  Result.Key := AKey;
  Result.Title := ATitle;
  Result.State := AState;
  Result.Assignee := AAssignee;
  Result.Days := ADays;
  Result.Before := ABefore;
  Result.Since := EncodeDateTime(2026, 3, 15, 9, 0, 0, 0);
end;

/// <summary>Karte mit Abzweig vorne im Array: Zurückgestellt (0), Offen (1), In Bearbeitung (2), Behoben (3).
/// </summary>
function SampleMap: TAtlasFlowMap;
begin
  Result := Default(TAtlasFlowMap);
  Result.States := [State('Zurückgestellt', 1, 0, 0, 0, 1), State('Offen', 0, 0, 2, 5, 1),
    State('In Bearbeitung', 0, 1, 3, 5, 1), State('Behoben', 0, 2, 0, 0, 0)];
  Result.States[0].StuckCount := 1;
  Result.States[2].MineCount := 1;
  Result.States[3].Resolved := True;
  Result.Transitions := [Transition(2, 3, 1, False), Transition(1, 2, 3, False), Transition(2, 1, 2, True),
    Transition(2, 0, 1, False)];
  Result.Stuck := [Stuck('ATL-4', 'Alt | mit' + #13#10 + 'Umbruch', 'Zurückgestellt', '', 90, True),
    Stuck('ATL-2', 'Hover', 'In Bearbeitung', 'Marco B.', 16, False)];
  Result.IssueCount := 5;
  Result.ChangeCount := 8;
  Result.Days := 90;
end;

/// <summary>Markdown von AMap in der Sprache ALanguage, Zeilenenden als #10, vorn und hinten ein #10.</summary>
function MarkdownIn(ALanguage: TAtlasLanguage; const AMap: TAtlasFlowMap): string;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := ALanguage;
    Result := #10 + TAtlasFlowReport.Markdown(AMap, 'ATL', 5).Replace(#13#10, #10) + #10;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

function GermanMarkdown(const AMap: TAtlasFlowMap): string;
begin
  Result := MarkdownIn(TAtlasLanguage.German, AMap);
end;

/// <summary>ALines stehen in AText als ganze Zeilen direkt untereinander.</summary>
function HasLines(const AText: string; const ALines: array of string): Boolean;
begin
  Result := Pos(#10 + string.Join(#10, ALines) + #10, AText) > 0;
end;

procedure AssertLines(const AText: string; const ALines: array of string);
begin
  Assert.IsTrue(HasLines(AText, ALines), 'Zeilen fehlen: ' + string.Join(' / ', ALines) + sLineBreak + AText);
end;

{ TAtlasFlowReportTests }

procedure TAtlasFlowReportTests.MarkdownListsStatesInMapOrder;
var
  mText: string;
begin
  mText := GermanMarkdown(SampleMap);
  Assert.StartsWith(#10'## Atlas-Ablauf · ATL'#10, mText);
  AssertLines(mText, ['ATL · 90 Tage · 5 Issues · 8 Wechsel']);
  // Hauptweg der Reihe nach, erledigt gekennzeichnet, Abzweig danach.
  AssertLines(mText, ['| Zustand | ⌀ Tage | offen | ich | lange |', '| --- | ---: | ---: | ---: | ---: |',
    '| Offen | 2,5 | 1 | 0 | 0 |', '| In Bearbeitung | 1,7 | 1 | 1 | 0 |', '| Behoben (Ende) | – | 0 | 0 | 0 |',
    '| Zurückgestellt | – | 1 | 0 | 1 |']);
end;

procedure TAtlasFlowReportTests.MarkdownSortsTransitionsByCount;
begin
  // Gleich häufige behalten die Reihenfolge der Karte.
  AssertLines(GermanMarkdown(SampleMap), ['| von | nach | Anzahl | Rückweg |', '| --- | --- | ---: | --- |',
    '| Offen | In Bearbeitung | 3 |  |', '| In Bearbeitung | Offen | 2 | ja |',
    '| In Bearbeitung | Behoben | 1 |  |', '| In Bearbeitung | Zurückgestellt | 1 |  |']);
end;

procedure TAtlasFlowReportTests.MarkdownEscapesStuckCells;
var
  mText: string;
begin
  mText := GermanMarkdown(SampleMap);
  AssertLines(mText, ['### Liegt lange (ab 5 Tagen)', '']);
  AssertLines(mText, ['| Kennung | Titel | Zustand | seit | Zuständig |', '| --- | --- | --- | ---: | --- |',
    '| ATL-4 | Alt \| mit Umbruch | Zurückgestellt | über 90 Tagen | – |',
    '| ATL-2 | Hover | In Bearbeitung | 16 Tagen | Marco B. |']);
end;

procedure TAtlasFlowReportTests.MarkdownKeepsTitlesAsText(const ATitle, AExpected: string);
var
  mMap: TAtlasFlowMap;
begin
  mMap := SampleMap;
  mMap.Stuck[1].Title := ATitle;
  AssertLines(GermanMarkdown(mMap), ['| ATL-2 | ' + AExpected + ' | In Bearbeitung | 16 Tagen | Marco B. |']);
end;

procedure TAtlasFlowReportTests.MarkdownWithoutStates;
var
  mMap: TAtlasFlowMap;
  mText: string;
begin
  mMap := Default(TAtlasFlowMap);
  mMap.Days := 30;
  mText := GermanMarkdown(mMap);
  AssertLines(mText, ['Keine Zustände im Zeitraum.']);
  Assert.IsFalse(HasLines(mText, ['| Zustand | ⌀ Tage | offen | ich | lange |']));
  Assert.IsFalse(HasLines(mText, ['| von | nach | Anzahl | Rückweg |']));
  AssertLines(mText, ['nichts']);
end;

procedure TAtlasFlowReportTests.MarkdownMarksTruncated;
var
  mMap: TAtlasFlowMap;
begin
  mMap := SampleMap;
  mMap.Truncated := True;
  AssertLines(GermanMarkdown(mMap), ['ATL · 90 Tage · 5 Issues · 8 Wechsel · unvollständig (Grenze erreicht)']);
end;

procedure TAtlasFlowReportTests.MarkdownFollowsLanguage;
var
  mText: string;
begin
  mText := MarkdownIn(TAtlasLanguage.English, SampleMap);
  Assert.StartsWith(#10'## Atlas Flow · ATL'#10, mText);
  AssertLines(mText, ['ATL · 90 days · 5 issues · 8 changes']);
  AssertLines(mText, ['| Offen | 2.5 | 1 | 0 | 0 |']);
  AssertLines(mText, ['| In Bearbeitung | Offen | 2 | yes |']);
  AssertLines(mText, ['### Stuck (5 days or more)']);
end;

procedure TAtlasFlowReportTests.JsonCarriesMap;
var
  mRoot: TJSONObject;
  mStates, mTransitions, mStuck: TArray<TJSONObject>;
begin
  mRoot := TJsonRead.ParseObject(TAtlasFlowReport.Json(SampleMap, 'ATL', 5));
  try
    Assert.IsNotNull(mRoot);
    Assert.AreEqual('ATL', TJsonRead.Text(mRoot, 'project'));
    Assert.AreEqual(90, TJsonRead.Int(mRoot, 'days'));
    Assert.AreEqual(5, TJsonRead.Int(mRoot, 'stuckDays'));
    Assert.AreEqual(5, TJsonRead.Int(mRoot, 'issues'));
    Assert.AreEqual(8, TJsonRead.Int(mRoot, 'changes'));
    Assert.IsFalse(TJsonRead.Flag(mRoot, 'truncated'));
    mStates := TJsonRead.Objects(mRoot, 'states');
    Assert.AreEqual(Integer(4), Integer(Length(mStates)));
    Assert.AreEqual('Offen', TJsonRead.Text(mStates[0], 'name'));
    Assert.AreEqual(2.5, TJsonRead.Float(mStates[0], 'averageDays'), 0.001);
    Assert.AreEqual('Zurückgestellt', TJsonRead.Text(mStates[3], 'name'));
    Assert.AreEqual(1, TJsonRead.Int(mStates[3], 'row'));
    Assert.IsNull(TJsonRead.Value(mStates[3], 'averageDays'), 'ohne Aufenthalt keine Dauer');
    Assert.IsTrue(TJsonRead.Flag(mStates[2], 'resolved'));
    mTransitions := TJsonRead.Objects(mRoot, 'transitions');
    Assert.AreEqual(Integer(4), Integer(Length(mTransitions)));
    Assert.AreEqual('Offen', TJsonRead.Text(mTransitions[0], 'from'));
    Assert.AreEqual('In Bearbeitung', TJsonRead.Text(mTransitions[0], 'to'));
    Assert.AreEqual(3, TJsonRead.Int(mTransitions[0], 'count'));
    Assert.IsTrue(TJsonRead.Flag(mTransitions[1], 'back'));
    mStuck := TJsonRead.Objects(mRoot, 'stuck');
    Assert.AreEqual(Integer(2), Integer(Length(mStuck)));
    Assert.AreEqual('ATL-4', TJsonRead.Text(mStuck[0], 'key'));
    Assert.IsTrue(TJsonRead.Flag(mStuck[0], 'before'));
    Assert.AreEqual(90, TJsonRead.Int(mStuck[0], 'days'));
    Assert.AreEqual('2026-03-15T09:00:00.000Z', TJsonRead.Text(mStuck[1], 'since'));
    Assert.AreEqual('Marco B.', TJsonRead.Text(mStuck[1], 'assignee'));
  finally
    mRoot.Free;
  end;
end;

procedure TAtlasFlowReportTests.TextFollowsFormat;
begin
  Assert.AreEqual(TAtlasFlowReport.Markdown(SampleMap, 'ATL', 5),
    TAtlasFlowReport.Text(TAtlasFlowFormat.Markdown, SampleMap, 'ATL', 5));
  Assert.AreEqual(TAtlasFlowReport.Json(SampleMap, 'ATL', 5),
    TAtlasFlowReport.Text(TAtlasFlowFormat.Json, SampleMap, 'ATL', 5));
end;

procedure TAtlasFlowReportTests.JsonKeepsUmlauts;
begin
  Assert.IsTrue(TAtlasFlowReport.Json(SampleMap, 'ATL', 5).Contains('Zurückgestellt'));
end;

procedure TAtlasFlowReportTests.ReportNamesTimeOfData;
var
  mMap: TAtlasFlowMap;
  mLocal: string;
begin
  mMap := SampleMap;
  Assert.IsFalse(TAtlasFlowReport.Json(mMap, 'ATL', 5).Contains('fetched'), 'unbekannter Abruf bleibt weg');
  mMap.Fetched := EncodeDateTime(2026, 3, 30, 8, 15, 0, 0);
  mLocal := FormatDateTime('dd.mm.yyyy hh:nn', TTimeZone.Local.ToLocalTime(mMap.Fetched), FormatSettings);
  AssertLines(GermanMarkdown(mMap), ['ATL · 90 Tage · 5 Issues · 8 Wechsel · Stand vom ' + mLocal]);
  Assert.IsTrue(TAtlasFlowReport.Json(mMap, 'ATL', 5).Contains('"fetched":"2026-03-30T08:15:00.000Z"'));
end;

procedure TAtlasFlowReportTests.CopyStatusKeepsStaleNotice;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    Assert.AreEqual('In die Zwischenablage kopiert.', TAtlasFlowMessages.CopyStatus('', True));
    Assert.AreEqual('Stand vom 30.03. · In die Zwischenablage kopiert.',
      TAtlasFlowMessages.CopyStatus('Stand vom 30.03.', True));
    Assert.AreEqual('Nicht kopiert: Die Zwischenablage ist gerade belegt.', TAtlasFlowMessages.CopyStatus('', False));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

end.
