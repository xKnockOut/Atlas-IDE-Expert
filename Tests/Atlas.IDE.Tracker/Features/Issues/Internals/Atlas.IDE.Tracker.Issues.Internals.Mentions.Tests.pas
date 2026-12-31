unit Atlas.IDE.Tracker.Issues.Internals.Mentions.Tests;

// Tests der Nennungen von Units und Symbolen in Issue-Texten (#2139) ohne
// Tracker, Netz und Editor: Unit-Namen als ganze Wörter, Datei und Zeile,
// Permalinks, TKlasse.Methode über einen Test-Index, Filter für Textbaustein-
// Units und Entwurfs-Codeblöcke, Zuordnung je Unit, Benchmark.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueMentionsTests = class
  public
    /// <summary>Unit-Namen nur als ganze Wörter, mit und ohne „.pas“, je Issue einmal.</summary>
    [Test]
    procedure UnitNameAsWholeWord;
    /// <summary>Kurze Namen ohne Punkt („Kasse“) zählen nur mit „.pas“.</summary>
    [Test]
    procedure UndottedUnitNeedsPasSuffix;
    /// <summary>Textbaustein-Units (*.Strings) erscheinen nicht.</summary>
    [Test]
    procedure StringsUnitsAreIgnored;
    [Test]
    procedure FileWithLineAndRange;
    [Test]
    procedure PermalinkKeepsCommit;
    /// <summary>TKlasse.Methode nur eindeutig über den Index; RTL und Doppelte nicht.</summary>
    [Test]
    procedure MethodResolvedOverIndex;
    [Test]
    procedure ClassAloneResolvedOverIndex;
    /// <summary>Klasse und Methode mit ihrer Unit davor zählen wie ohne; eine andere Unit davor meint etwas anderes.
    /// </summary>
    [Test]
    procedure UnitInFrontOfMethod;
    /// <summary>Codeblöcke unter einer Entwurfs-Überschrift zählen nicht, der Titel zählt.</summary>
    [Test]
    procedure MockupCodeBlocksAreIgnored;
    /// <summary>Kommentare zählen wie die Beschreibung; ein Entwurf in der Beschreibung verdeckt sie nicht.</summary>
    [Test]
    procedure CommentsAreScanned;
    /// <summary>Der Auszug eines Issues liefert dieselben Nennungen, enthält aber keinen Fließtext.</summary>
    [Test]
    procedure ExtractKeepsMentions;
    /// <summary>Namen für den Index: Units, Klassen und „TKlasse.Methode“, keine Wörter.</summary>
    [Test]
    procedure CandidatesAreNamesOnly;
    /// <summary>Namen aus mehr als zwei Teilen: alle Anfänge ab der Klasse, auch hinter einer Unit.</summary>
    [Test]
    procedure CandidatesOfLongNames;
    /// <summary>Abnahme: Für Atlas.Core.Tracker.Workflow nennen #2122, #2123, #2128 die Unit.</summary>
    [Test]
    procedure IssuesForUnit;
    /// <summary>Erkennung über 450 Issues mit je rund 3 KB Text.</summary>
    [Test]
    [Category('Benchmark')]
    procedure RecognitionOverManyIssuesIsFast;
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  Atlas.IDE.Tracker.Issues.Contract.Mentions,
  Atlas.IDE.Tracker.Issues.Internals.Mentions;

const
  cWorkflow = 'Atlas.Core.Tracker.Workflow';
  cKindNames: array[TAtlasMentionKind] of string = ('unit', 'class', 'method', 'line', 'permalink');

/// <summary>Index mit drei Units, einer Klasse samt zwei Methoden und einer doppelten Methode.</summary>
function NewIndex: TAtlasMentionIndex;
begin
  Result := TAtlasMentionIndex.Create;
  Result.AddUnit(cWorkflow, '');
  Result.AddUnit('Atlas.UI.Tracker.Strings', '');
  Result.AddUnit('Kasse', '');
  Result.AddUnit('Atlas.Core.Dup.One', '');
  Result.AddUnit('Atlas.Core.Dup.Two', '');
  Result.AddSymbol(cWorkflow, 'TAtlasTrackerWorkflow', TAtlasMentionKind.ClassName);
  Result.AddSymbol(cWorkflow, 'TAtlasTrackerWorkflow.StartChange', TAtlasMentionKind.Method);
  Result.AddSymbol(cWorkflow, 'TAtlasTrackerWorkflow.EndChange', TAtlasMentionKind.Method);
  Result.AddSymbol('Atlas.Core.Dup.One', 'TDup.Run', TAtlasMentionKind.Method);
  Result.AddSymbol('Atlas.Core.Dup.Two', 'TDup.Run', TAtlasMentionKind.Method);
end;

/// <summary>Nennungen als „Art:Unit:Symbol:Zeile-Bis:Commit|“.</summary>
function Describe(const AMentions: TArray<TAtlasIssueMention>): string;
var
  mMention: TAtlasIssueMention;
begin
  Result := '';
  for mMention in AMentions do
  begin
    Result := Result + Format('%s:%s:%s:%d-%d:%s|', [cKindNames[mMention.Kind], mMention.UnitName,
      mMention.Symbol, mMention.Line, mMention.LineTo, mMention.Commit]);
  end;
end;

/// <summary>Nennungen eines Issues mit dem Text ABody (Titel leer).</summary>
function Found(const ABody: string): string;
var
  mIndex: TAtlasMentionIndex;
begin
  mIndex := NewIndex;
  try
    Result := Describe(TAtlasIssueMentions.Find(mIndex, TAtlasIssueText.Create('#1', '', ABody)));
  finally
    mIndex.Free;
  end;
end;

{ TAtlasIssueMentionsTests }

procedure TAtlasIssueMentionsTests.UnitNameAsWholeWord;
begin
  Assert.AreEqual('unit:' + cWorkflow + '::0-0:|',
    Found('Betroffen: `Atlas.Core.Tracker.Workflow` und atlas.core.tracker.workflow.pas.'));
  Assert.AreEqual('', Found('Atlas.Core.Tracker.WorkflowX, MyAtlas.Core.Tracker.Workflow'));
  Assert.AreEqual('', Found('Atlas.Core.Tracker.Workflow.Extra und X.Atlas.Core.Tracker.Workflow'));
  Assert.AreEqual('', Found('Atlas.Core.Tracker'));
end;

procedure TAtlasIssueMentionsTests.UndottedUnitNeedsPasSuffix;
begin
  Assert.AreEqual('', Found('Die Kasse ist offen.'));
  Assert.AreEqual('unit:Kasse::0-0:|', Found('Siehe Kasse.pas'));
end;

procedure TAtlasIssueMentionsTests.StringsUnitsAreIgnored;
begin
  Assert.AreEqual('', Found('Texte in `Atlas.UI.Tracker.Strings` deutsch und englisch.'));
end;

procedure TAtlasIssueMentionsTests.FileWithLineAndRange;
begin
  Assert.AreEqual('line:' + cWorkflow + '::118-118:|', Found('In Atlas.Core.Tracker.Workflow.pas:118 fehlt'));
  Assert.AreEqual('line:' + cWorkflow + '::10-20:|', Found('Source/Atlas.Core.Tracker.Workflow.pas#L10-L20'));
  Assert.AreEqual('line:Kasse::7-7:|', Found('Kasse.pas#L7'));
  Assert.AreEqual('', Found('uKunde.pas:123 und Kunden.Daten.pas:88'));
end;

procedure TAtlasIssueMentionsTests.PermalinkKeepsCommit;
begin
  Assert.AreEqual('permalink:' + cWorkflow + '::118-120:abc1234|',
    Found('https://github.com/o/r/blob/abc1234/Packages/Src/Atlas.Core.Tracker.Workflow.pas#L118-L120'));
  Assert.AreEqual('unit:' + cWorkflow + '::0-0:|',
    Found('(https://github.com/o/r/blob/abc1234/Atlas.Core.Tracker.Workflow.pas)'));
  // Ein Branch wandert: Seine Zeile zählt wie eine ohne Stand.
  Assert.AreEqual('line:' + cWorkflow + '::118-118:|',
    Found('https://github.com/o/r/blob/main/Atlas.Core.Tracker.Workflow.pas#L118'));
  Assert.AreEqual('line:' + cWorkflow + '::118-118:|',
    Found('https://github.com/o/r/blob/v2.6.0/Atlas.Core.Tracker.Workflow.pas#L118'));
end;

procedure TAtlasIssueMentionsTests.MethodResolvedOverIndex;
begin
  Assert.AreEqual('method:' + cWorkflow + ':TAtlasTrackerWorkflow.StartChange:0-0:|',
    Found('`TAtlasTrackerWorkflow.StartChange` ändern'));
  Assert.AreEqual('method:' + cWorkflow + ':TAtlasTrackerWorkflow.EndChange:0-0:|',
    Found('tatlastrackerworkflow.endchange()'));
  Assert.AreEqual('class:' + cWorkflow + ':TAtlasTrackerWorkflow:0-0:|', Found('TAtlasTrackerWorkflow.Gibts'));
  Assert.AreEqual('', Found('TThread.Execute und TDup.Run'));
end;

procedure TAtlasIssueMentionsTests.ClassAloneResolvedOverIndex;
begin
  Assert.AreEqual('class:' + cWorkflow + ':TAtlasTrackerWorkflow:0-0:|', Found('Die Klasse TAtlasTrackerWorkflow.'));
  Assert.AreEqual('', Found('TStringList und TDup'));
end;

procedure TAtlasIssueMentionsTests.UnitInFrontOfMethod;
begin
  Assert.AreEqual('method:' + cWorkflow + ':TAtlasTrackerWorkflow.StartChange:0-0:|',
    Found('Zugriffsverletzung in ' + cWorkflow + '.TAtlasTrackerWorkflow.StartChange'));
  Assert.AreEqual('class:' + cWorkflow + ':TAtlasTrackerWorkflow:0-0:|',
    Found(cWorkflow + '.TAtlasTrackerWorkflow.Gibts und ' + cWorkflow + '.TAtlasTrackerWorkflow'));
  Assert.AreEqual('', Found('Atlas.Core.Dup.One.TAtlasTrackerWorkflow.StartChange'));
end;

procedure TAtlasIssueMentionsTests.MockupCodeBlocksAreIgnored;
var
  mIndex: TAtlasMentionIndex;
  mText: string;
begin
  mText := '## Mockup' + #13#10 + '```text' + #13#10 + 'Kasse.pas' + #13#10 + '```' + #13#10 +
    '## Weiter' + #10 + '```' + #10 + 'Atlas.Core.Tracker.Workflow.pas:5' + #10 + '```';
  Assert.AreEqual('line:' + cWorkflow + '::5-5:|', Found(mText));
  mIndex := NewIndex;
  try
    Assert.AreEqual('unit:Kasse::0-0:|',
      Describe(TAtlasIssueMentions.Find(mIndex, TAtlasIssueText.Create('#1', 'Kasse.pas langsam', mText)))
      .Replace('line:' + cWorkflow + '::5-5:|', ''));
  finally
    mIndex.Free;
  end;
end;

procedure TAtlasIssueMentionsTests.CommentsAreScanned;
var
  mIndex: TAtlasMentionIndex;
  mIssue: TAtlasIssueText;
begin
  mIssue := TAtlasIssueText.Create('#1', '', '## Mockup'#10'```'#10'offen');
  mIssue.Comments := TArray<string>.Create('```'#10'Kasse.pas:5'#10'```', 'Kasse.pas');
  mIndex := NewIndex;
  try
    Assert.AreEqual('line:Kasse::5-5:|unit:Kasse::0-0:|', Describe(TAtlasIssueMentions.Find(mIndex, mIssue)));
  finally
    mIndex.Free;
  end;
end;

procedure TAtlasIssueMentionsTests.ExtractKeepsMentions;
var
  mIndex: TAtlasMentionIndex;
  mIssue, mExtract: TAtlasIssueText;
begin
  mIssue := TAtlasIssueText.Create('#1', 'Kasse.pas:7 umbauen',
    'Geheimer Text zu TAtlasTrackerWorkflow.StartChange.Rest und TAtlasTrackerWorkflow.'#10 +
    'https://github.com/a/b/blob/0abc123/Src/Kasse.pas#L10-L20, Kasse.pas#L3-5, Kasse.pas und TDup.Run'#10 +
    '## Mockup'#10'```'#10'Kasse.pas:99'#10'```');
  mIssue.Comments := TArray<string>.Create('Siehe Atlas.Core.Tracker.Workflow');
  mExtract := TAtlasIssueMentions.Extract(mIssue);
  Assert.AreEqual('#1 Kasse.pas:7 umbauen', mExtract.Key + ' ' + mExtract.Title);
  Assert.IsFalse(mExtract.Body.Contains('Geheimer') or mExtract.Body.Contains('99'), mExtract.Body);
  mIndex := NewIndex;
  try
    Assert.AreEqual(Describe(TAtlasIssueMentions.Find(mIndex, mIssue)),
      Describe(TAtlasIssueMentions.Find(mIndex, mExtract)));
    Assert.AreEqual('line:Kasse::7-7:|method:' + cWorkflow + ':TAtlasTrackerWorkflow.StartChange:0-0:|class:' +
      cWorkflow + ':TAtlasTrackerWorkflow:0-0:|permalink:Kasse::10-20:0abc123|line:Kasse::3-5:|unit:Kasse::0-0:|' +
      'unit:' + cWorkflow + '::0-0:|', Describe(TAtlasIssueMentions.Find(mIndex, mExtract)));
  finally
    mIndex.Free;
  end;
end;

procedure TAtlasIssueMentionsTests.CandidatesAreNamesOnly;
begin
  Assert.AreEqual('Kasse,TFoo.Bar.Baz,TFoo.Bar,TFoo,IStore,A.B',
    string.Join(',', TAtlasIssueMentions.Candidates([
    TAtlasIssueText.Create('#1', 'Titel Kasse.pas', 'Ein Text, TFoo.Bar.Baz und IStore'),
    TAtlasIssueText.Create('#2', 'Issue', 'kasse.pas, A.B, TFoo')])));
end;

procedure TAtlasIssueMentionsTests.CandidatesOfLongNames;
begin
  Assert.AreEqual('Shop.Kasse.TKasse.Buchen,TKasse.Buchen,TKasse,' +
    'TOuter.TInner.Run,TOuter.TInner,TOuter,TInner.Run,TInner',
    string.Join(',', TAtlasIssueMentions.Candidates([
    TAtlasIssueText.Create('#1', '', 'Shop.Kasse.TKasse.Buchen, TOuter.TInner.Run')])));
  Assert.AreEqual('ERP.Lager.TLager,ERP.Lager,ERP,TLager', string.Join(',', TAtlasIssueMentions.Candidates([
    TAtlasIssueText.Create('#1', '', 'ERP.Lager.TLager')])), 'Unit, die wie ein Typ beginnt');
end;

procedure TAtlasIssueMentionsTests.IssuesForUnit;
var
  mIndex: TAtlasMentionIndex;
  mAll: TArray<TAtlasIssueMention>;
begin
  mIndex := NewIndex;
  try
    mAll := TAtlasIssueMentions.FindAll(mIndex, [
      TAtlasIssueText.Create('#2122', 'Übergänge', 'In Atlas.Core.Tracker.Workflow und Kasse.pas'),
      TAtlasIssueText.Create('#2123', 'Beenden-Dialog', 'TAtlasTrackerWorkflow.EndChange'),
      TAtlasIssueText.Create('#2127', 'Anderes', 'Kasse.pas'),
      TAtlasIssueText.Create('#2128', 'sprintOnStart', 'Atlas.Core.Tracker.Workflow.pas:118')]);
  finally
    mIndex.Free;
  end;
  Assert.AreEqual(5, Integer(Length(mAll)));
  Assert.AreEqual('#2122,#2123,#2128',
    string.Join(',', TAtlasIssueMentions.IssueKeys(TAtlasIssueMentions.ForUnit(mAll, 'atlas.core.tracker.workflow'))));
  Assert.AreEqual('#2122,#2127', string.Join(',', TAtlasIssueMentions.IssueKeys(TAtlasIssueMentions.ForUnit(mAll,
    'Kasse'))));
  Assert.AreEqual(0, Integer(Length(TAtlasIssueMentions.ForUnit(mAll, 'Atlas.Core.Dup.One'))));
end;

procedure TAtlasIssueMentionsTests.RecognitionOverManyIssuesIsFast;
var
  mIndex: TAtlasMentionIndex;
  mIssues: TArray<TAtlasIssueText>;
  mBuilder: TStringBuilder;
  mWatch: TStopwatch;
  mIssue, mLine: Integer;
  mAll: TArray<TAtlasIssueMention>;
begin
  mIndex := NewIndex;
  mBuilder := TStringBuilder.Create;
  try
    for mLine := 1 to 30 do
    begin
      mBuilder.Append('Ein Satz mit TStringList, Atlas.Core.Tracker und `TAtlasTrackerWorkflow.StartChange`.');
      mBuilder.Append(#10);
    end;
    SetLength(mIssues, 450);
    for mIssue := 0 to High(mIssues) do
    begin
      mIssues[mIssue] := TAtlasIssueText.Create('#' + IntToStr(mIssue), 'Titel', mBuilder.ToString);
    end;
    mWatch := TStopwatch.StartNew;
    mAll := TAtlasIssueMentions.FindAll(mIndex, mIssues);
    mWatch.Stop;
  finally
    mBuilder.Free;
    mIndex.Free;
  end;
  Assert.AreEqual(450, Integer(Length(mAll)));
  Assert.IsTrue(mWatch.ElapsedMilliseconds < 1000, 'Dauer ' + IntToStr(mWatch.ElapsedMilliseconds) + ' ms');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueMentionsTests);

end.
