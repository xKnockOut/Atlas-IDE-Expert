/// <summary>Tests der Texte und Zeilen eigener Kacheln: Titelzusatz, Zustände, Fußzeile, Zahlen.</summary>
unit Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Lines.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.OwnTiles.Contract,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Welcome.Page.Contract.OwnTileStates;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasOwnTileLinesTests = class
  private
    FLanguage: TAtlasLanguage;
    /// <summary>Kachel der Art AKind mit dem Titel „Mein Titel“ für die Verbindung „Company“.</summary>
    function Tile(AKind: TAtlasOwnTileKind): TAtlasOwnTile;
    /// <summary>AShown gezeigte von ATotal Treffern, vor zwei Minuten geladen.</summary>
    function Hits(AShown, ATotal: Integer): TAtlasOwnTileHits;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure QueryNoteShowsCountAndAge;
    [Test]
    procedure QueryNoteFollowsTheState;
    [Test]
    procedure OtherKindsNameThemselves;
    [Test]
    procedure FootCountsWhatIsMissing;
    [Test]
    procedure EmptyResultNamesTheConnection;
    [Test]
    procedure ErrorOffersRetryAndEdit;
    [Test]
    procedure ErrorAfterLoadingKeepsTheIssues;
    [Test]
    procedure MissingTrackerAndProjectAreExplained;
    [Test]
    procedure NumbersCarryTheirMeaning;
    [Test]
    procedure UnknownNumbersAreNotZero;
    [Test]
    procedure TitleOfNumbersNamesTheProject;
    [Test]
    procedure UntitledTilesUseTheirKind;
    [Test]
    procedure TeamTilesSaySo;
  end;

  /// <summary>Beide Sprachen der Text-Unit.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasOwnTileTextsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
  end;

implementation

uses
  System.DateUtils,
  System.SysUtils,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Lines,
  Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Texts,
  Atlas.IDE.Welcome.Page.Providers.Rules;

/// <summary>Zeitpunkt der Tests (UTC).</summary>
function Noon: TDateTime;
begin
  Result := EncodeDateTime(2026, 12, 22, 12, 0, 0, 0);
end;

{ TAtlasOwnTileLinesTests }

procedure TAtlasOwnTileLinesTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.English;
end;

procedure TAtlasOwnTileLinesTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
end;

function TAtlasOwnTileLinesTests.Tile(AKind: TAtlasOwnTileKind): TAtlasOwnTile;
begin
  Result := Default(TAtlasOwnTile);
  Result.Id := 'a';
  Result.Title := 'Mein Titel';
  Result.Kind := AKind;
  Result.Enabled := True;
  Result.Connection := 'Company';
end;

function TAtlasOwnTileLinesTests.Hits(AShown, ATotal: Integer): TAtlasOwnTileHits;
begin
  Result := Default(TAtlasOwnTileHits);
  Result.Phase := TAtlasOwnTilePhase.Ready;
  Result.LoadedAt := IncMinute(Noon, -2);
  Result.Total := ATotal;
  SetLength(Result.Items, AShown);
end;

procedure TAtlasOwnTileLinesTests.QueryNoteShowsCountAndAge;
var
  mHits: TAtlasOwnTileHits;
begin
  mHits := Hits(5, 12);
  Assert.AreEqual('12 · 2 min ago', TAtlasOwnTileLines.QueryNote(mHits, Noon, TAtlasWelcomeRuleProviders.All.Work));
  mHits.More := True;
  Assert.AreEqual('12+ · 2 min ago', TAtlasOwnTileLines.QueryNote(mHits, Noon, TAtlasWelcomeRuleProviders.All.Work));
  Assert.AreEqual('', TAtlasOwnTileLines.QueryNote(Hits(0, 0), Noon, TAtlasWelcomeRuleProviders.All.Work),
    'nichts gefunden: kein Zusatz');
end;

procedure TAtlasOwnTileLinesTests.QueryNoteFollowsTheState;
var
  mHits: TAtlasOwnTileHits;
begin
  mHits := Default(TAtlasOwnTileHits);
  mHits.Phase := TAtlasOwnTilePhase.Loading;
  Assert.AreEqual('Loading …', TAtlasOwnTileLines.QueryNote(mHits, Noon, TAtlasWelcomeRuleProviders.All.Work));
  mHits.Phase := TAtlasOwnTilePhase.Failed;
  Assert.AreEqual('Failed', TAtlasOwnTileLines.QueryNote(mHits, Noon, TAtlasWelcomeRuleProviders.All.Work));
  mHits.Phase := TAtlasOwnTilePhase.NoTracker;
  Assert.AreEqual('', TAtlasOwnTileLines.QueryNote(mHits, Noon, TAtlasWelcomeRuleProviders.All.Work));
  mHits := Hits(5, 12);
  mHits.Phase := TAtlasOwnTilePhase.Failed;
  Assert.AreEqual('12 · 2 min ago', TAtlasOwnTileLines.QueryNote(mHits, Noon, TAtlasWelcomeRuleProviders.All.Work),
    'der alte Stand bleibt stehen');
end;

procedure TAtlasOwnTileLinesTests.OtherKindsNameThemselves;
begin
  Assert.AreEqual('Note', TAtlasOwnTileLines.KindText(TAtlasOwnTileKind.Note));
  Assert.AreEqual('Links', TAtlasOwnTileLines.KindText(TAtlasOwnTileKind.Links));
  Assert.AreEqual('Numbers', TAtlasOwnTileLines.KindText(TAtlasOwnTileKind.Numbers));
end;

procedure TAtlasOwnTileLinesTests.FootCountsWhatIsMissing;
var
  mHits: TAtlasOwnTileHits;
begin
  Assert.AreEqual('+ 7 more · Click opens the preview', TAtlasOwnTileLines.FootText(Hits(5, 12)));
  Assert.AreEqual('Click opens the preview', TAtlasOwnTileLines.FootText(Hits(3, 3)));
  mHits := Hits(5, 200);
  mHits.More := True;
  Assert.AreEqual('+ more than 195 more · Click opens the preview', TAtlasOwnTileLines.FootText(mHits));
  Assert.AreEqual('', TAtlasOwnTileLines.FootText(Hits(0, 0)));
end;

procedure TAtlasOwnTileLinesTests.EmptyResultNamesTheConnection;
var
  mMessage: TAtlasOwnTileMessage;
  mTile: TAtlasOwnTile;
begin
  mTile := Tile(TAtlasOwnTileKind.Query);
  mMessage := TAtlasOwnTileLines.QueryMessage(mTile, Hits(0, 0), True);
  Assert.AreEqual('No issues found. The query returns nothing for the connection “Company”.', mMessage.Text);
  Assert.IsFalse(mMessage.Failed or mMessage.Retry or mMessage.Edit);
  mTile.Connection := '';
  Assert.AreEqual('No issues found. The query returns nothing for the current project.',
    TAtlasOwnTileLines.QueryMessage(mTile, Hits(0, 0), True).Text);
  Assert.AreEqual('', TAtlasOwnTileLines.QueryMessage(mTile, Hits(2, 2), True).Text);
end;

procedure TAtlasOwnTileLinesTests.ErrorOffersRetryAndEdit;
var
  mHits: TAtlasOwnTileHits;
  mMessage: TAtlasOwnTileMessage;
begin
  mHits := Default(TAtlasOwnTileHits);
  mHits.Phase := TAtlasOwnTilePhase.Failed;
  mHits.ErrorText := 'the saved search “Bugs 2.6” does not exist any more (HTTP 404).';
  mMessage := TAtlasOwnTileLines.QueryMessage(Tile(TAtlasOwnTileKind.Query), mHits, True);
  Assert.AreEqual('Could not load: the saved search “Bugs 2.6” does not exist any more (HTTP 404).', mMessage.Text);
  Assert.IsTrue(mMessage.Failed and mMessage.Retry and mMessage.Edit);
  Assert.IsFalse(TAtlasOwnTileLines.QueryMessage(Tile(TAtlasOwnTileKind.Query), mHits, False).Edit);
end;

procedure TAtlasOwnTileLinesTests.ErrorAfterLoadingKeepsTheIssues;
var
  mHits: TAtlasOwnTileHits;
begin
  mHits := Hits(5, 12);
  mHits.Phase := TAtlasOwnTilePhase.Failed;
  mHits.ErrorText := 'x';
  Assert.IsTrue(TAtlasOwnTileLines.ShowsItems(mHits));
  Assert.AreEqual('Could not load: x', TAtlasOwnTileLines.QueryMessage(Tile(TAtlasOwnTileKind.Query), mHits,
    True).Text);
  mHits.Phase := TAtlasOwnTilePhase.Loading;
  Assert.IsTrue(TAtlasOwnTileLines.ShowsItems(mHits), 'beim Neuladen');
  Assert.AreEqual('', TAtlasOwnTileLines.QueryMessage(Tile(TAtlasOwnTileKind.Query), mHits, True).Text);
  mHits.Phase := TAtlasOwnTilePhase.NoTracker;
  Assert.IsFalse(TAtlasOwnTileLines.ShowsItems(mHits), 'ohne Tracker ginge kein Klick');
end;

procedure TAtlasOwnTileLinesTests.MissingTrackerAndProjectAreExplained;
var
  mHits: TAtlasOwnTileHits;
  mMessage: TAtlasOwnTileMessage;
begin
  mHits := Default(TAtlasOwnTileHits);
  mHits.Phase := TAtlasOwnTilePhase.NoTracker;
  mMessage := TAtlasOwnTileLines.QueryMessage(Tile(TAtlasOwnTileKind.Query), mHits, True);
  Assert.Contains(mMessage.Text, 'tracker');
  Assert.IsFalse(mMessage.Failed or mMessage.Retry);
  mHits.Phase := TAtlasOwnTilePhase.NoProject;
  Assert.Contains(TAtlasOwnTileLines.QueryMessage(Tile(TAtlasOwnTileKind.Query), mHits, True).Text, 'No project');
  mHits.Phase := TAtlasOwnTilePhase.Loading;
  Assert.IsTrue(TAtlasOwnTileLines.QueryMessage(Tile(TAtlasOwnTileKind.Query), mHits, True).Text.EndsWith('…'));
end;

procedure TAtlasOwnTileLinesTests.NumbersCarryTheirMeaning;
var
  mNumbers: TAtlasOwnTileNumbers;
  mCells: TArray<TAtlasOwnTileNumberCell>;
begin
  mNumbers := Default(TAtlasOwnTileNumbers);
  mNumbers.Project := 'MyProject';
  mNumbers.FindingsKnown := True;
  mNumbers.Errors := 3;
  mNumbers.Warnings := 41;
  mNumbers.TestsKnown := True;
  mNumbers.TestsPassed := 212;
  mNumbers.TestsTotal := 214;
  mNumbers.TodosKnown := True;
  mNumbers.Todos := 17;
  mCells := TAtlasOwnTileLines.Cells(mNumbers);
  Assert.AreEqual(4, Integer(Length(mCells)));
  Assert.AreEqual('3|Errors', mCells[0].Value + '|' + mCells[0].Caption);
  Assert.AreEqual('41|Warnings', mCells[1].Value + '|' + mCells[1].Caption);
  Assert.AreEqual('212/214|Tests passed', mCells[2].Value + '|' + mCells[2].Caption);
  Assert.AreEqual('17|Open TODOs', mCells[3].Value + '|' + mCells[3].Caption);
  Assert.IsTrue(mCells[0].Tone = TAtlasOwnTileTone.Failure);
  Assert.IsTrue(mCells[1].Tone = TAtlasOwnTileTone.Warning);
  Assert.IsTrue(mCells[2].Tone = TAtlasOwnTileTone.Success);
  Assert.IsTrue(mCells[3].Tone = TAtlasOwnTileTone.Plain);
  mNumbers.Errors := 0;
  Assert.IsTrue(TAtlasOwnTileLines.Cells(mNumbers)[0].Tone = TAtlasOwnTileTone.Plain, 'keine Fehler: nicht rot');
end;

procedure TAtlasOwnTileLinesTests.UnknownNumbersAreNotZero;
var
  mNumbers: TAtlasOwnTileNumbers;
  mCell: TAtlasOwnTileNumberCell;
begin
  mNumbers := Default(TAtlasOwnTileNumbers);
  Assert.AreEqual(0, Integer(Length(TAtlasOwnTileLines.Cells(mNumbers))), 'ohne Projekt keine Zahlen');
  mNumbers.Project := 'MyProject';
  for mCell in TAtlasOwnTileLines.Cells(mNumbers) do
  begin
    Assert.AreEqual('–', mCell.Value);
    Assert.AreNotEqual('', mCell.Hint);
    Assert.IsTrue(mCell.Tone = TAtlasOwnTileTone.Plain);
  end;
end;

procedure TAtlasOwnTileLinesTests.TitleOfNumbersNamesTheProject;
begin
  Assert.AreEqual('Mein Titel · MyProject', TAtlasOwnTileLines.Title(Tile(TAtlasOwnTileKind.Numbers), 'MyProject'));
  Assert.AreEqual('Mein Titel', TAtlasOwnTileLines.Title(Tile(TAtlasOwnTileKind.Numbers), ''));
  Assert.AreEqual('Mein Titel', TAtlasOwnTileLines.Title(Tile(TAtlasOwnTileKind.Note), 'MyProject'));
end;

procedure TAtlasOwnTileLinesTests.UntitledTilesUseTheirKind;
var
  mTile: TAtlasOwnTile;
begin
  mTile := Tile(TAtlasOwnTileKind.Links);
  mTile.Title := '';
  Assert.AreEqual('Links', TAtlasOwnTileLines.Title(mTile, ''));
end;

procedure TAtlasOwnTileLinesTests.TeamTilesSaySo;
var
  mTile: TAtlasOwnTile;
begin
  mTile := Tile(TAtlasOwnTileKind.Note);
  Assert.DoesNotContain(TAtlasOwnTileLines.Description(mTile), '.atlas');
  mTile.Source := TAtlasOwnTileSource.Team;
  Assert.Contains(TAtlasOwnTileLines.Description(mTile), '.atlas');
end;

{ TAtlasOwnTileTextsTests }

procedure TAtlasOwnTileTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasOwnTileTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasOwnTileTextId) to High(TAtlasOwnTileTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasOwnTileStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasOwnTileStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOwnTileLinesTests);
  TDUnitX.RegisterTestFixture(TAtlasOwnTileTextsTests);

end.
