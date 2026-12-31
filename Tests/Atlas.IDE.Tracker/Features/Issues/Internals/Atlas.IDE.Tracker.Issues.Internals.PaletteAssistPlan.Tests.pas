/// <summary>Tests der Vorschläge und Fehler in der Issue-Suche der Befehlspalette (#2438), ohne IDE.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.PaletteAssistPlan.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Commands.Palette,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist;

type
  /// <summary>Prüft, wann gefragt wird und was aus einer Antwort in der Gruppe steht.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasPaletteAssistPlanTests = class
  private
    /// <summary>Vorschlag AOption für das Wort ab AStart mit ALength Zeichen.</summary>
    function Suggestion(const AOption: string; AStart, ALength: Integer): TAtlasQuerySuggestion;
    /// <summary>Zerlegt die Eingabe APattern in „Präfix/Abfrage“; '-' ohne Frage.</summary>
    function Parts(const AProvider, APattern: string): string;
  public
    /// <summary>Gefragt wird nur bei einer Textsuche mit Doppelpunkt; Leerzeichen am Ende bleiben.</summary>
    [Test]
    procedure AsksOnlyForQueries;
    /// <summary>Ein Vorschlag wird zum Eintrag mit dem ergänzten Suchtext.</summary>
    [Test]
    procedure RowShowsTheCompletedText;
    /// <summary>Was schon dasteht, ist kein Vorschlag; höchstens fünf stehen in der Gruppe.</summary>
    [Test]
    procedure RowsSkipTheTypedTextAndEndAtFive;
    /// <summary>Hinter einem fertigen Wort bleibt Enter beim ersten Treffer: keine Vorschläge davor.</summary>
    [Test]
    procedure NoRowsBehindAFinishedWord;
    /// <summary>Eine Fehlerstelle am Wort, das gerade getippt wird, zählt erst ohne Vorschläge.</summary>
    [Test]
    procedure PlaceBeingTypedIsNoErrorYet;
    /// <summary>Vorschläge stehen vor den Treffern, die Statuszeile nennt die Fehlerstelle.</summary>
    [Test]
    procedure GroupGetsRowsAndStatus;
    /// <summary>Ohne Vorschläge und Fehler bleibt die Gruppe, wie sie ist.</summary>
    [Test]
    procedure EmptyAnswerChangesNothing;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Internals.PaletteSearch,
  Atlas.IDE.Tracker.Issues.Internals.PaletteAssistTexts,
  Atlas.IDE.Tracker.Issues.Internals.PaletteAssistPlan;

{ TAtlasPaletteAssistPlanTests }

function TAtlasPaletteAssistPlanTests.Suggestion(const AOption: string;
  AStart, ALength: Integer): TAtlasQuerySuggestion;
begin
  Result := TAtlasQuerySuggestion.Create(AOption, 'Wert von State', TAtlasQueryRange.Create(AStart, ALength));
end;

function TAtlasPaletteAssistPlanTests.Parts(const AProvider, APattern: string): string;
var
  mTarget: TAtlasTrackerTarget;
  mPrefix, mText: string;
begin
  mTarget := Default(TAtlasTrackerTarget);
  mTarget.Provider := AProvider;
  mTarget.Project := 'ATL';
  Result := '-';
  if TAtlasPaletteAssistPlan.Split(APattern, TAtlasIssuePaletteSearch.Parse(mTarget, APattern), mPrefix, mText) then
  begin
    Result := mPrefix + '/' + mText;
  end;
end;

procedure TAtlasPaletteAssistPlanTests.AsksOnlyForQueries;
begin
  Assert.AreEqual('#/State: Of', Parts('youtrack', '#State: Of'));
  Assert.AreEqual('#/State: ', Parts('youtrack', '#State: '), 'hinter dem Doppelpunkt kommen die Werte');
  Assert.AreEqual(' # /State:', Parts('youtrack', ' # State:'));
  Assert.AreEqual('atl-/State: Of', Parts('youtrack', 'atl-State: Of'));
  Assert.AreEqual('#/is:op', Parts('github', '#is:op'));
  Assert.AreEqual('-', Parts('youtrack', '#Speicherleck'), 'Text ohne Doppelpunkt');
  Assert.AreEqual('-', Parts('youtrack', '#42'), 'Kennung');
  Assert.AreEqual('-', Parts('youtrack', 'Datei: Neu'), 'gehört den Befehlen');
end;

procedure TAtlasPaletteAssistPlanTests.RowShowsTheCompletedText;
var
  mAnswer: TAtlasQueryAnswer;
  mRows: TArray<TAtlasCommand>;
begin
  mAnswer := TAtlasQueryAnswer.None('State: Of', 9);
  mAnswer.Suggestions := [Suggestion('Offen', 7, 2)];
  mAnswer.Suggestions[0].Suffix := ' ';
  mRows := TAtlasPaletteAssistPlan.Rows('#', mAnswer);
  Assert.AreEqual(1, Integer(Length(mRows)));
  Assert.AreEqual('#State: Offen ', mRows[0].Rewrite, 'Suchtext mit dem Leerzeichen zum Weitertippen');
  Assert.AreEqual('#State: Offen', mRows[0].Caption);
  Assert.AreEqual('Wert von State', mRows[0].Path);
  Assert.AreEqual('', mRows[0].Id, 'kein Issue');
end;

procedure TAtlasPaletteAssistPlanTests.RowsSkipTheTypedTextAndEndAtFive;
var
  mAnswer: TAtlasQueryAnswer;
  mIndex: Integer;
begin
  mAnswer := TAtlasQueryAnswer.None('State: offen', 12);
  mAnswer.Suggestions := [Suggestion('Offen', 7, 5)];
  Assert.AreEqual(0, Integer(Length(TAtlasPaletteAssistPlan.Rows('#', mAnswer))), 'steht schon da');
  for mIndex := 1 to 9 do
  begin
    mAnswer.Suggestions := mAnswer.Suggestions + [Suggestion('Offen' + IntToStr(mIndex), 7, 5)];
  end;
  Assert.AreEqual(5, Integer(Length(TAtlasPaletteAssistPlan.Rows('#', mAnswer))));
  Assert.AreEqual('#State: Offen1', TAtlasPaletteAssistPlan.Rows('#', mAnswer)[0].Rewrite);
end;

procedure TAtlasPaletteAssistPlanTests.NoRowsBehindAFinishedWord;
var
  mAnswer: TAtlasQueryAnswer;
begin
  mAnswer := TAtlasQueryAnswer.None('is:open ', 8);
  mAnswer.Suggestions := [Suggestion('assignee:', 8, 0), Suggestion('author:', 8, 0)];
  Assert.AreEqual(0, Integer(Length(TAtlasPaletteAssistPlan.Rows('#', mAnswer))), 'es ist kein Wort begonnen');
  mAnswer := TAtlasQueryAnswer.None('State: ', 7);
  mAnswer.Suggestions := [Suggestion('Offen', 7, 0)];
  Assert.AreEqual(1, Integer(Length(TAtlasPaletteAssistPlan.Rows('#', mAnswer))), 'Werte des Felds');
end;

procedure TAtlasPaletteAssistPlanTests.PlaceBeingTypedIsNoErrorYet;
var
  mAnswer: TAtlasQueryAnswer;
begin
  mAnswer := TAtlasQueryAnswer.None('Stat: Off', 9);
  mAnswer.Errors := [TAtlasQueryRange.Create(6, 3)];
  Assert.AreEqual('Off', TAtlasPaletteAssistPlan.Misunderstood(mAnswer), 'dafür gibt es keinen Vorschlag');
  mAnswer.Suggestions := [Suggestion('Offen', 6, 3)];
  Assert.AreEqual('', TAtlasPaletteAssistPlan.Misunderstood(mAnswer), 'wird noch getippt');
  mAnswer.Errors := [TAtlasQueryRange.Create(6, 3), TAtlasQueryRange.Create(0, 4)];
  Assert.AreEqual('Stat', TAtlasPaletteAssistPlan.Misunderstood(mAnswer), 'steht vor dem getippten Wort');
end;

procedure TAtlasPaletteAssistPlanTests.GroupGetsRowsAndStatus;
var
  mAnswer: TAtlasQueryAnswer;
  mGroup: TAtlasPaletteGroup;
  mHit: TAtlasCommand;
begin
  mAnswer := TAtlasQueryAnswer.None('Stat: Off', 9);
  mAnswer.Suggestions := [Suggestion('Offen', 6, 3)];
  mAnswer.Errors := [TAtlasQueryRange.Create(0, 4)];
  mHit := Default(TAtlasCommand);
  mHit.Id := 'ATL-1';
  mGroup := TAtlasPaletteAssistPlan.Extended(TAtlasPaletteGroup.Create('Issues', 'Enter öffnet', 'Off', [mHit]), '#',
    mAnswer);
  Assert.AreEqual('Issues', mGroup.Title);
  Assert.AreEqual('Off', mGroup.Highlight);
  Assert.AreEqual(2, Integer(Length(mGroup.Items)));
  Assert.AreEqual('#Stat: Offen', mGroup.Items[0].Rewrite);
  Assert.AreEqual('ATL-1', mGroup.Items[1].Id);
  Assert.AreEqual(TAtlasPaletteAssistStrings.NotUnderstood('Stat'), mGroup.Status);
end;

procedure TAtlasPaletteAssistPlanTests.EmptyAnswerChangesNothing;
var
  mGroup: TAtlasPaletteGroup;
begin
  mGroup := TAtlasPaletteAssistPlan.Extended(TAtlasPaletteGroup.Create('Issues', 'Suche …', '', nil), '#',
    TAtlasQueryAnswer.None('State: x', 8));
  Assert.AreEqual('Suche …', mGroup.Status);
  Assert.AreEqual(0, Integer(Length(mGroup.Items)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasPaletteAssistPlanTests);

end.
