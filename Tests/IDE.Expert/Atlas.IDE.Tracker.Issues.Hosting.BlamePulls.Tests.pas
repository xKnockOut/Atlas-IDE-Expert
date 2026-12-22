unit Atlas.IDE.Tracker.Issues.Hosting.BlamePulls.Tests;

// Links zum Pull Request im Hover der Zeilenhistorie (#2588): Zeile mit Zustand, Begründung nur mit Text, höchstens
// drei Pull Requests, Texte deutsch und englisch.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.CommitPulls;

type
  /// <summary>Tests der Links ohne Fenster.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasBlamePullsTests = class
  private
    FLanguage: TAtlasLanguage;
    FView: TAtlasCommitPullView;
    /// <summary>Pull Request ANumber mit AState und dem Text ABody anhängen.</summary>
    procedure Add(ANumber: Integer; AState: TAtlasTrackerPullState; const ABody: string);
    /// <summary>Zeilen und Ziele des Hovers als „Zeile|Kennung|B“ (B: Browser), mit Zeilenumbruch.</summary>
    function Shown: string;
  public
    /// <summary>Deutsche Texte, Repository beispiel/atlas ohne Pull Request.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Sprache zurück, Arrays leeren.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Pull Request keine Zeile.</summary>
    [Test]
    procedure WithoutPullNothing;
    /// <summary>Gemergt mit Text: Browser und Begründung.</summary>
    [Test]
    procedure PullWithReason;
    /// <summary>Ohne Text keine Begründung.</summary>
    [Test]
    procedure EmptyBodyHasNoReason;
    /// <summary>Alle Zustände und höchstens drei Pull Requests.</summary>
    [Test]
    procedure AtMostThreePulls;
    /// <summary>Englische Texte.</summary>
    [Test]
    procedure EnglishTexts;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Hosting.BlamePulls;

{ TAtlasBlamePullsTests }

procedure TAtlasBlamePullsTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FView := Default(TAtlasCommitPullView);
  FView.Target := TAtlasTrackerTarget.Create('github', '', 'beispiel/atlas', '');
end;

procedure TAtlasBlamePullsTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
  FView := Default(TAtlasCommitPullView);
end;

procedure TAtlasBlamePullsTests.Add(ANumber: Integer; AState: TAtlasTrackerPullState; const ABody: string);
var
  mCount: Integer;
begin
  mCount := Length(FView.Pulls);
  SetLength(FView.Pulls, mCount + 1);
  FView.Pulls[mCount].Number := ANumber;
  FView.Pulls[mCount].Title := 'Belege erneut drucken';
  FView.Pulls[mCount].Body := ABody;
  FView.Pulls[mCount].State := AState;
end;

function TAtlasBlamePullsTests.Shown: string;
var
  mLines: TArray<string>;
  mLinks: TArray<TAtlasBlameLink>;
  mIndex: Integer;
begin
  Result := '';
  mLinks := TAtlasBlamePulls.Links(FView, mLines);
  Assert.AreEqual(Integer(Length(mLinks)), Integer(Length(mLines)), 'zu jeder Zeile ein Ziel');
  for mIndex := 0 to High(mLines) do
  begin
    Assert.AreEqual('beispiel/atlas', mLinks[mIndex].Target.Project);
    Result := Result + mLines[mIndex] + '|' + mLinks[mIndex].Key;
    if mLinks[mIndex].Browse then
    begin
      Result := Result + '|B';
    end;
    Result := Result + #10;
  end;
end;

procedure TAtlasBlamePullsTests.WithoutPullNothing;
begin
  Assert.AreEqual('', Shown);
end;

procedure TAtlasBlamePullsTests.PullWithReason;
begin
  Add(418, TAtlasTrackerPullState.Merged, 'Closes #412');
  Assert.AreEqual('Pull Request #418 · Belege erneut drucken (gemergt)|#418|B'#10'Begründung anzeigen …|#418'#10,
    Shown);
end;

procedure TAtlasBlamePullsTests.EmptyBodyHasNoReason;
begin
  Add(418, TAtlasTrackerPullState.Closed, ' '#13#10);
  Assert.AreEqual('Pull Request #418 · Belege erneut drucken (geschlossen)|#418|B'#10, Shown);
end;

procedure TAtlasBlamePullsTests.AtMostThreePulls;
begin
  Add(1, TAtlasTrackerPullState.Open, '');
  Add(2, TAtlasTrackerPullState.Draft, '');
  Add(3, TAtlasTrackerPullState.Merged, '');
  Add(4, TAtlasTrackerPullState.Merged, '');
  Assert.AreEqual('Pull Request #1 · Belege erneut drucken (offen)|#1|B'#10 +
    'Pull Request #2 · Belege erneut drucken (Entwurf)|#2|B'#10 +
    'Pull Request #3 · Belege erneut drucken (gemergt)|#3|B'#10, Shown);
end;

procedure TAtlasBlamePullsTests.EnglishTexts;
begin
  TAtlasStrings.Language := TAtlasLanguage.English;
  Add(418, TAtlasTrackerPullState.Merged, 'x');
  Assert.AreEqual('Pull request #418 · Belege erneut drucken (merged)|#418|B'#10'Show reasoning …|#418'#10, Shown);
end;

end.
