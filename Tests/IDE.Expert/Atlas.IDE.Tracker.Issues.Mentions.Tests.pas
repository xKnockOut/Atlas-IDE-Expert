unit Atlas.IDE.Tracker.Issues.Mentions.Tests;

// Tests der Nennungen von Units und Symbolen in Issue-Texten (#2139) ohne
// Tracker, Netz und Editor: Unit-Namen als ganze Wörter, Datei und Zeile,
// Permalinks, TKlasse.Methode über einen Test-Index, Filter für Textbaustein-
// Units und Entwurfs-Codeblöcke, Zuordnung je Unit und Marken je Zeile,
// Benchmark.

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
    /// <summary>Codeblöcke unter einer Entwurfs-Überschrift zählen nicht, der Titel zählt.</summary>
    [Test]
    procedure MockupCodeBlocksAreIgnored;
    /// <summary>Abnahme: Für Atlas.Core.Tracker.Workflow nennen #2122, #2123, #2128 die Unit.</summary>
    [Test]
    procedure IssuesForUnit;
    [Test]
    procedure MarksByPrecision;
    /// <summary>Erkennung über 450 Issues mit je rund 3 KB Text.</summary>
    [Test]
    [Category('Benchmark')]
    procedure RecognitionOverManyIssuesIsFast;
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  Atlas.IDE.Tracker.Issues.Mentions;

const
  cWorkflow = 'Atlas.Core.Tracker.Workflow';
  cKindNames: array[TAtlasMentionKind] of string = ('unit', 'class', 'method', 'line', 'permalink');

/// <summary>Index mit drei Units, einer Klasse samt zwei Methoden und einer doppelten Methode.</summary>
function NewIndex: TAtlasMentionIndex;
begin
  Result := TAtlasMentionIndex.Create;
  Result.AddUnit(cWorkflow);
  Result.AddUnit('Atlas.UI.Tracker.Strings');
  Result.AddUnit('Kasse');
  Result.AddUnit('Atlas.Core.Dup.One');
  Result.AddUnit('Atlas.Core.Dup.Two');
  Result.AddSymbol(cWorkflow, 'TAtlasTrackerWorkflow', 40);
  Result.AddSymbol(cWorkflow, 'TAtlasTrackerWorkflow.StartChange', 118);
  Result.AddSymbol(cWorkflow, 'TAtlasTrackerWorkflow.EndChange', 123);
  Result.AddSymbol('Atlas.Core.Dup.One', 'TDup.Run', 10);
  Result.AddSymbol('Atlas.Core.Dup.Two', 'TDup.Run', 20);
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

function Mention(const AKey: string; AKind: TAtlasMentionKind; ALine: Integer): TAtlasIssueMention;
begin
  Result := Default(TAtlasIssueMention);
  Result.IssueKey := AKey;
  Result.Kind := AKind;
  Result.UnitName := cWorkflow;
  Result.Line := ALine;
  Result.LineTo := ALine;
end;

/// <summary>Marken als „Zeile:Kennung,Kennung|“.</summary>
function DescribeMarks(const AMarks: TArray<TAtlasMentionMark>): string;
var
  mMark: TAtlasMentionMark;
begin
  Result := '';
  for mMark in AMarks do
  begin
    Result := Result + IntToStr(mMark.Line) + ':' + string.Join(',', mMark.Keys) + '|';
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
  Assert.AreEqual('permalink:' + cWorkflow + '::118-120:abc123|',
    Found('https://github.com/o/r/blob/abc123/Packages/Src/Atlas.Core.Tracker.Workflow.pas#L118-L120'));
  Assert.AreEqual('unit:' + cWorkflow + '::0-0:|',
    Found('(https://github.com/o/r/blob/abc123/Atlas.Core.Tracker.Workflow.pas)'));
end;

procedure TAtlasIssueMentionsTests.MethodResolvedOverIndex;
begin
  Assert.AreEqual('method:' + cWorkflow + ':TAtlasTrackerWorkflow.StartChange:118-118:|',
    Found('`TAtlasTrackerWorkflow.StartChange` ändern'));
  Assert.AreEqual('method:' + cWorkflow + ':TAtlasTrackerWorkflow.EndChange:123-123:|',
    Found('tatlastrackerworkflow.endchange()'));
  Assert.AreEqual('class:' + cWorkflow + ':TAtlasTrackerWorkflow:40-40:|', Found('TAtlasTrackerWorkflow.Gibts'));
  Assert.AreEqual('', Found('TThread.Execute und TDup.Run'));
end;

procedure TAtlasIssueMentionsTests.ClassAloneResolvedOverIndex;
begin
  Assert.AreEqual('class:' + cWorkflow + ':TAtlasTrackerWorkflow:40-40:|', Found('Die Klasse TAtlasTrackerWorkflow.'));
  Assert.AreEqual('', Found('TStringList und TDup'));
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

procedure TAtlasIssueMentionsTests.MarksByPrecision;
var
  mMentions: TArray<TAtlasIssueMention>;
begin
  mMentions := [Mention('#2123', TAtlasMentionKind.Method, 123), Mention('#2122', TAtlasMentionKind.Method, 118),
    Mention('#2128', TAtlasMentionKind.FileLine, 118), Mention('#2130', TAtlasMentionKind.UnitName, 0),
    Mention('#2128', TAtlasMentionKind.Permalink, 118), Mention('#2131', TAtlasMentionKind.ClassName, 40)];
  Assert.AreEqual('40:#2131|118:#2122,#2128|123:#2123|', DescribeMarks(TAtlasIssueMentions.Marks(mMentions,
    cWorkflow, TAtlasMentionPrecision.Symbol)));
  Assert.AreEqual('118:#2128|', DescribeMarks(TAtlasIssueMentions.Marks(mMentions, cWorkflow,
    TAtlasMentionPrecision.Line)));
  Assert.AreEqual('', DescribeMarks(TAtlasIssueMentions.Marks(mMentions, 'Kasse', TAtlasMentionPrecision.UnitName)));
  Assert.AreEqual<TAtlasMentionPrecision>(TAtlasMentionPrecision.Line,
    TAtlasIssueMentions.PrecisionOf(TAtlasMentionKind.Permalink));
  Assert.AreEqual<TAtlasMentionPrecision>(TAtlasMentionPrecision.UnitName,
    TAtlasIssueMentions.PrecisionOf(TAtlasMentionKind.UnitName));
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
