/// <summary>Prüft die Texte der Auswahl in „Meine Issues“ (#3804), die von Zahlen und Stand abhängen.</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.MyIssues.SelectionTexts.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  /// <summary>Tests von TAtlasIssuesPickStrings.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssuesPickStringsTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
  public
    /// <summary>Deutsche Texte.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Sprache zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>„Alle Treffer“ mit, ohne und mit zu großer Anzahl.</summary>
    [Test]
    procedure AllHitsNamesTheCount;
    /// <summary>Hundert geholte Treffer heißen nicht „alle“: Dahinter kann es weitere geben.</summary>
    [Test]
    procedure FullAnswerIsNotAll;
    /// <summary>Kopf des Dialogs: Filter vor Abfrage, bei mehreren Trackern keine.</summary>
    [Test]
    procedure SourceNamesTheQuery;
    /// <summary>Jeder Text ist in beiden Sprachen da.</summary>
    [Test]
    procedure EveryTextInBothLanguages;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.BulkDialog,
  Atlas.IDE.Tracker.Issues.Contract.BulkPick,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Hosting.MyIssues.Selection,
  Atlas.IDE.Tracker.Issues.Hosting.MyIssues.SelectionTexts;

/// <summary>Angebot mit ACount Treffern.</summary>
function HitsWith(ACount: Integer): TAtlasPickHits;
begin
  Result.Offered := True;
  Result.Asks := True;
  Result.Count := ACount;
end;

{ TAtlasIssuesPickStringsTests }

procedure TAtlasIssuesPickStringsTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasIssuesPickStringsTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasIssuesPickStringsTests.AllHitsNamesTheCount;
begin
  Assert.AreEqual('Alle Treffer (37)', TAtlasIssuesPickStrings.AllText(HitsWith(37), False));
  Assert.AreEqual('Alle Treffer', TAtlasIssuesPickStrings.AllText(HitsWith(-1), False));
  Assert.AreEqual('Alle Treffer (100)', TAtlasIssuesPickStrings.AllText(HitsWith(cAtlasPickMaxHits), False));
  Assert.AreEqual('Die ersten 100 Treffer', TAtlasIssuesPickStrings.AllText(HitsWith(cAtlasPickMaxHits + 1), False));
  Assert.AreEqual('Treffer werden geholt …', TAtlasIssuesPickStrings.AllText(HitsWith(37), True));
end;

procedure TAtlasIssuesPickStringsTests.FullAnswerIsNotAll;
var
  mSelection: TAtlasIssuesSelection;
  mIssues: TArray<TAtlasBulkIssue>;
  mIndex: Integer;
begin
  mSelection := TAtlasIssuesSelection.Create;
  try
    SetLength(mIssues, cAtlasPickMaxHits);
    for mIndex := 0 to High(mIssues) do
    begin
      mIssues[mIndex] := TAtlasBulkIssue.Create('ATL-' + IntToStr(mIndex), '');
    end;
    mSelection.Show('x', TArray<TAtlasPickRow>.Create(TAtlasPickRow.Create('y', 'P', 'ATL-0', '')));
    mSelection.Start;
    mSelection.TakeAll(mSelection.AskAll, mIssues, '');
    Assert.AreEqual('Die Kachel zeigt die ersten Treffer; ausgewählt sind die ersten 100.',
      TAtlasIssuesPickStrings.FooterText(mSelection));
    mSelection.Toggle(0);
    Assert.AreEqual('99 ausgewählte Issues stehen nicht in dieser Liste.',
      TAtlasIssuesPickStrings.FooterText(mSelection));
  finally
    mSelection.Free;
  end;
end;

procedure TAtlasIssuesPickStringsTests.SourceNamesTheQuery;
var
  mView: TAtlasIssuesView;
begin
  mView := Default(TAtlasIssuesView);
  mView.QueryIndex := -1;
  Assert.AreEqual('', TAtlasIssuesPickStrings.SourceOf(mView));
  mView.Queries := TArray<TAtlasTrackerQuery>.Create(TAtlasTrackerQuery.Create('Release', '', '', ''));
  mView.QueryIndex := 0;
  Assert.AreEqual('Release', TAtlasIssuesPickStrings.SourceOf(mView));
  mView.Filter := '„Sprint 12“, meine offen';
  Assert.AreEqual(mView.Filter, TAtlasIssuesPickStrings.SourceOf(mView));
  mView.Filter := '';
  mView.Together.Active := True;
  Assert.AreEqual('', TAtlasIssuesPickStrings.SourceOf(mView));
end;

procedure TAtlasIssuesPickStringsTests.EveryTextInBothLanguages;
var
  mId: TAtlasIssuesPickTextId;
  mGerman: string;
begin
  for mId := Low(TAtlasIssuesPickTextId) to High(TAtlasIssuesPickTextId) do
  begin
    TAtlasStrings.Language := TAtlasLanguage.German;
    mGerman := TAtlasIssuesPickStrings.Text(mId);
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreNotEqual('', mGerman);
    Assert.AreNotEqual(mGerman, TAtlasIssuesPickStrings.Text(mId));
  end;
end;

end.
