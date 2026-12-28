unit Atlas.IDE.Build.RuleGaps.View.Tests;

// Kern des Dialogs „Atlas-Regellücken“ (#3933): Argumente an den Server, Antworten lesen, Markierung in der Quellzeile
// und Issue-Entwurf mit Fall.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasRuleGapViewTests = class
  public
    /// <summary>Ohne Nummer oder Datei lässt sich eine Meldung nicht vergleichen.</summary>
    [Test]
    procedure ComparableNeedsCodeAndFile;
    [Test]
    procedure CollectSendsMessagesVersionAndPosition;
    [Test]
    procedure FirstSectionSendsNoDate;
    [Test]
    procedure ReadsStep;
    [Test]
    procedure EmptyOrBrokenAnswersAreRejected;
    [Test]
    procedure ReadsGroupsWithSites;
    [Test]
    procedure EmptyStoreIsAValidList;
    [Test]
    procedure ErrorIsNoList;
    [Test]
    procedure RemoveNamesSiteOrWholeCode;
    /// <summary>Der Minimalfall zählt Zeilen ab 0, die Lücken ab 1.</summary>
    [Test]
    procedure CaseArgumentsCountLinesFromZero;
    [Test]
    procedure ReadsCase;
    /// <summary>Was der Server nicht ersetzen konnte, kommt an; andere Stufen und eine fehlende Angabe zählen nicht.
    /// </summary>
    [Test]
    procedure ReadsKeptPartsOfCase;
    [Test]
    [TestCase('Hochkomma', 'Value assigned to ''mValue'' never used|Self.mValue := 1;|5|6', '|')]
    [TestCase('Groß/klein', 'Value assigned to ''MVALUE'' never used|Self.mValue := 1;|5|6', '|')]
    [TestCase('Zweiter Name', 'Methode ''Run'' verdeckt ''Close''|Self.Close;|5|5', '|')]
    [TestCase('Kein Name', 'Rechte Seite fehlt|mValue := 1;|0|0', '|')]
    [TestCase('Nicht in der Zeile', 'Undeklarierter Bezeichner: ''Foo''|Bar;|0|0', '|')]
    procedure MarksTheNamedIdentifier(const AMessage, ASnippet: string; AStart, ALength: Integer);
    /// <summary>Kein Testfall oben: Die Testliste unter Linux trägt nur ASCII.</summary>
    [Test]
    procedure MarksNameInTypographicQuotes;
    [Test]
    procedure DraftGetsCaseAsCodeBlock;
    /// <summary>Drei Rückstriche im Fall beenden den Codeblock nicht.</summary>
    [Test]
    procedure FenceIsLongerThanBackticksInCase;
    [Test]
    procedure LogicIsComplete;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.RuleGaps.Contract,
  Atlas.IDE.Build.RuleGaps.View;

const
  cList =
    '{"count":3,"builds":2,"groups":[' +
    '{"code":"W1036","count":2,"last":"2026-12-20T10:15:00Z","delphi":"37.0","example":"Variable ''X''",' +
    '"draft":"## W1036","caseDraft":"## Fall","sites":[' +
    '{"file":"C:\\P\\A.pas","line":12,"message":"Variable ''X''","snippet":"  X := Y;","delphi":"37.0"},' +
    '{"file":"C:\\P\\B.pas","message":"Variable ''Z''"}]},' +
    '{"code":"H2077","count":1,"sites":[]}]}';

function Message(const ACode, AFileName: string): TAtlasCompilerMessage;
begin
  Result := Default(TAtlasCompilerMessage);
  Result.Code := ACode;
  Result.FileName := AFileName;
  Result.Text := 'Text';
  Result.Line := 12;
  Result.Column := 3;
end;

function Site(const AFileName: string; ALine: Integer): TAtlasRuleGapSite;
begin
  Result := Default(TAtlasRuleGapSite);
  Result.FileName := AFileName;
  Result.Line := ALine;
  Result.Message := 'M';
end;

{ TAtlasRuleGapViewTests }

procedure TAtlasRuleGapViewTests.ComparableNeedsCodeAndFile;
var
  mResult: TArray<TAtlasCompilerMessage>;
begin
  mResult := TAtlasRuleGapView.Comparable([Message('W1036', 'A.pas'), Message('', 'A.pas'), Message('H2077', ''),
    Message('H2077', 'B.pas')]);
  Assert.AreEqual(2, Integer(Length(mResult)));
  Assert.AreEqual('W1036', mResult[0].Code);
  Assert.AreEqual('B.pas', mResult[1].FileName);
  Assert.AreEqual(0, Integer(Length(TAtlasRuleGapView.Comparable(nil))));
end;

procedure TAtlasRuleGapViewTests.CollectSendsMessagesVersionAndPosition;
begin
  Assert.AreEqual('[{"action":"collect","messages":[{"code":"W1036","message":"Text","file":"A.pas","line":12,' +
    '"column":3}],"delphiVersion":"37.0","from":4,"date":"2026-12-20T10:15:00"}]',
    TAtlasRuleGapView.CollectArguments([Message('W1036', 'A.pas')], '37.0', 4, '2026-12-20T10:15:00'));
end;

procedure TAtlasRuleGapViewTests.FirstSectionSendsNoDate;
var
  mText: string;
begin
  mText := TAtlasRuleGapView.CollectArguments([Message('W1036', 'A.pas')], '', 0, '');
  Assert.IsFalse(mText.Contains('"date"'), 'ohne Zeitpunkt nimmt der Server die Uhrzeit');
  Assert.IsFalse(mText.Contains('"delphiVersion"'), 'unbekannte Version fehlt');
end;

procedure TAtlasRuleGapViewTests.ReadsStep;
var
  mStep: TAtlasRuleGapStep;
begin
  Assert.IsTrue(TAtlasRuleGapView.ReadStep('{"new":2,"compared":1,"unchecked":3,"next":4,"files":9,"date":"D"}',
    mStep));
  Assert.AreEqual(2, mStep.Found);
  Assert.AreEqual(1, mStep.Compared);
  Assert.AreEqual(3, mStep.Unchecked);
  Assert.AreEqual(4, mStep.NextFile);
  Assert.AreEqual(9, mStep.Files);
  Assert.AreEqual('D', mStep.Date);
end;

procedure TAtlasRuleGapViewTests.EmptyOrBrokenAnswersAreRejected;
var
  mStep: TAtlasRuleGapStep;
  mList: TAtlasRuleGapList;
  mCase: TAtlasRuleGapCase;
  mText: string;
begin
  for mText in TArray<string>.Create('', 'null', '{"a":', '[]') do
  begin
    Assert.IsFalse(TAtlasRuleGapView.ReadStep(mText, mStep), 'Abschnitt: ' + mText);
    Assert.IsFalse(TAtlasRuleGapView.ReadList(mText, mList), 'Liste: ' + mText);
    Assert.IsFalse(TAtlasRuleGapView.ReadCase(mText, mCase), 'Fall: ' + mText);
  end;
  Assert.IsFalse(TAtlasRuleGapView.ReadList('{"count":1}', mList), 'ohne Gruppen');
  Assert.IsFalse(TAtlasRuleGapView.ReadCase('{"lines":1}', mCase), 'ohne Text');
end;

procedure TAtlasRuleGapViewTests.ReadsGroupsWithSites;
var
  mList: TAtlasRuleGapList;
begin
  Assert.IsTrue(TAtlasRuleGapView.ReadList(cList, mList));
  Assert.AreEqual(3, mList.Count);
  Assert.AreEqual(2, mList.Builds);
  Assert.AreEqual(2, Integer(Length(mList.Groups)));
  Assert.AreEqual('W1036', mList.Groups[0].Code);
  Assert.AreEqual(2, mList.Groups[0].Count);
  // Der Server meldet UTC, gezeigt wird die Ortszeit.
  Assert.AreEqual(FormatDateTime('yyyy-mm-dd hh:nn', ISO8601ToDate('2026-12-20T10:15:00Z', False)),
    FormatDateTime('yyyy-mm-dd hh:nn', mList.Groups[0].Last));
  Assert.AreEqual('37.0', mList.Groups[0].Delphi);
  Assert.AreEqual('Variable ''X''', mList.Groups[0].Example);
  Assert.AreEqual('## W1036', mList.Groups[0].Draft);
  Assert.AreEqual('## Fall', mList.Groups[0].CaseDraft);
  Assert.AreEqual(2, Integer(Length(mList.Groups[0].Sites)));
  Assert.AreEqual('C:\P\A.pas', mList.Groups[0].Sites[0].FileName);
  Assert.AreEqual(12, mList.Groups[0].Sites[0].Line);
  Assert.AreEqual('  X := Y;', mList.Groups[0].Sites[0].Snippet);
  Assert.AreEqual(0, mList.Groups[0].Sites[1].Line, 'fehlende Zeile');
  Assert.AreEqual(0, Integer(Length(mList.Groups[1].Sites)));
end;

procedure TAtlasRuleGapViewTests.EmptyStoreIsAValidList;
var
  mList: TAtlasRuleGapList;
begin
  Assert.IsTrue(TAtlasRuleGapView.ReadList('{"groups":[]}', mList));
  Assert.AreEqual(0, mList.Count);
  Assert.AreEqual(0, Integer(Length(mList.Groups)));
end;

procedure TAtlasRuleGapViewTests.ErrorIsNoList;
var
  mList: TAtlasRuleGapList;
begin
  Assert.IsFalse(TAtlasRuleGapView.ReadList('{"error":"schreibgesch\u00FCtzt"}', mList));
  Assert.AreEqual('schreibgeschützt', mList.Error);
end;

procedure TAtlasRuleGapViewTests.RemoveNamesSiteOrWholeCode;
begin
  Assert.AreEqual('[{"action":"remove","code":"W1036","file":"A.pas","line":7,"message":"M"}]',
    TAtlasRuleGapView.RemoveArguments('W1036', Site('A.pas', 7)));
  Assert.AreEqual('[{"action":"remove","code":"W1036"}]',
    TAtlasRuleGapView.RemoveArguments('W1036', Default(TAtlasRuleGapSite)));
  Assert.AreEqual('[{"action":"list"}]', TAtlasRuleGapView.ListArguments);
  Assert.AreEqual('[{"action":"clear"}]', TAtlasRuleGapView.ClearArguments);
end;

procedure TAtlasRuleGapViewTests.CaseArgumentsCountLinesFromZero;
var
  mSite: TAtlasRuleGapSite;
begin
  mSite := Site('A.pas', 7);
  Assert.AreEqual('[{"file":"A.pas","code":"W1036","line":6}]', TAtlasRuleGapView.CaseArguments('W1036', mSite));
  mSite.Snippet := 'X := Y;';
  Assert.AreEqual('[{"file":"A.pas","code":"W1036","line":6,"snippet":"X := Y;"}]',
    TAtlasRuleGapView.CaseArguments('W1036', mSite), 'findet eine verschobene Zeile wieder');
end;

procedure TAtlasRuleGapViewTests.ReadsCase;
var
  mCase: TAtlasRuleGapCase;
begin
  Assert.IsTrue(TAtlasRuleGapView.ReadCase('{"text":"unit U;","firesStill":true,"lines":9,"originalLines":120}',
    mCase));
  Assert.AreEqual('unit U;', mCase.Text);
  Assert.IsTrue(mCase.Holds);
  Assert.AreEqual(9, mCase.Lines);
  Assert.AreEqual(120, mCase.OriginalLines);
end;

procedure TAtlasRuleGapViewTests.ReadsKeptPartsOfCase;
var
  mCase: TAtlasRuleGapCase;
begin
  Assert.IsTrue(TAtlasRuleGapView.ReadCase('{"text":"unit U;","firesStill":true,"kept":["names","reduce","strings"]}',
    mCase));
  Assert.IsTrue(mCase.Kept = [TAtlasRuleGapCasePart.Strings, TAtlasRuleGapCasePart.Names]);
  Assert.IsTrue(TAtlasRuleGapView.ReadCase('{"text":"unit U;","firesStill":true,"kept":["comments"]}', mCase));
  Assert.IsTrue(mCase.Kept = [TAtlasRuleGapCasePart.Comments]);
  Assert.IsTrue(TAtlasRuleGapView.ReadCase('{"text":"unit U;","firesStill":true}', mCase));
  Assert.IsTrue(mCase.Kept = []);
end;

procedure TAtlasRuleGapViewTests.MarksTheNamedIdentifier(const AMessage, ASnippet: string; AStart, ALength: Integer);
var
  mSite: TAtlasRuleGapSite;
  mStart, mLength: Integer;
begin
  mSite := Default(TAtlasRuleGapSite);
  mSite.Message := AMessage;
  mSite.Snippet := ASnippet;
  TAtlasRuleGapView.Mark(mSite, mStart, mLength);
  Assert.AreEqual(AStart, mStart, 'Anfang');
  Assert.AreEqual(ALength, mLength, 'Länge');
end;

procedure TAtlasRuleGapViewTests.MarksNameInTypographicQuotes;
begin
  MarksTheNamedIdentifier('Wert ‘mValue’ wird nie benutzt', 'Self.mValue := 1;', 5, 6);
end;

procedure TAtlasRuleGapViewTests.DraftGetsCaseAsCodeBlock;
begin
  Assert.AreEqual('## W1036' + sLineBreak + sLineBreak + '### Fall' + sLineBreak + sLineBreak + 'ungeprüft' +
    sLineBreak + sLineBreak + '```pascal' + sLineBreak + 'unit U;' + sLineBreak + '```' + sLineBreak,
    TAtlasRuleGapView.DraftWithCase('## W1036' + sLineBreak, 'unit U;' + sLineBreak, 'Fall', 'ungeprüft'));
end;

procedure TAtlasRuleGapViewTests.FenceIsLongerThanBackticksInCase;
var
  mDraft: string;
begin
  mDraft := TAtlasRuleGapView.DraftWithCase('D', '// ```', 'Fall', 'n');
  Assert.IsTrue(mDraft.Contains(sLineBreak + '````pascal' + sLineBreak), 'öffnender Zaun');
  Assert.IsTrue(mDraft.EndsWith(sLineBreak + '````' + sLineBreak), 'schließender Zaun');
end;

procedure TAtlasRuleGapViewTests.LogicIsComplete;
var
  mLogic: TAtlasRuleGapLogic;
begin
  mLogic := TAtlasRuleGapView.Logic;
  Assert.AreEqual('atlas.server.ruleGaps', mLogic.Command);
  Assert.AreEqual('atlas.server.minimalCase', mLogic.CaseCommand);
  Assert.IsTrue(Assigned(mLogic.ReadList) and Assigned(mLogic.ReadCase) and Assigned(mLogic.ListArguments) and
    Assigned(mLogic.ClearArguments) and Assigned(mLogic.RemoveArguments) and Assigned(mLogic.CaseArguments) and
    Assigned(mLogic.Mark) and Assigned(mLogic.DraftWithCase), 'jede Funktion gesetzt');
end;

end.
