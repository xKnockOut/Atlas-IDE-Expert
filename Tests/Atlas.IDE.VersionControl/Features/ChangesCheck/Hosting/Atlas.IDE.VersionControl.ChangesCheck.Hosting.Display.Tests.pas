/// <summary>Darstellung der Prüfung der Änderungen (#2585) für ihren Ablauf: Statuszeile, Meldungen, Liste und Hinweis.
/// </summary>
unit Atlas.IDE.VersionControl.ChangesCheck.Hosting.Display.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Status.Contract,
  Atlas.IDE.VersionControl.ChangesCheck.Contract.Flow;

type
  /// <summary>TAtlasChangesCheckDisplay auf Deutsch mit einer eigenen Registry.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasChangesCheckDisplayTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
    FRegistry: IAtlasStatusRegistry;
    FDisplay: IAtlasChangesCheckDisplay;
  public
    /// <summary>Deutsche Texte, leere Registry.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt Darstellung und Registry frei, stellt die Sprache wieder her.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Die Statuszeile steht in der übergebenen Registry, ihr Klick ruft die Aktion.</summary>
    [Test]
    procedure LineLivesInRegistry;
    /// <summary>Jede Meldung hat ihren eigenen Text.</summary>
    [Test]
    procedure NewsHaveOwnTexts;
    /// <summary>Fehler, Liste und Hinweis kommen aus den Beschriftungen.</summary>
    [Test]
    procedure PassesCaptionsOn;
  end;

implementation

uses
  Atlas.Plugin.Status.Registry,
  Atlas.IDE.VersionControl.ChangesCheck.Contract,
  Atlas.IDE.VersionControl.ChangesCheck.Hosting.Captions,
  Atlas.IDE.VersionControl.ChangesCheck.Hosting.Display,
  Atlas.IDE.VersionControl.ChangesCheck.Hosting.Texts;

{ TAtlasChangesCheckDisplayTests }

procedure TAtlasChangesCheckDisplayTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FRegistry := TAtlasStatusRegistry.Create;
  FDisplay := TAtlasChangesCheckDisplay.Create(FRegistry);
end;

procedure TAtlasChangesCheckDisplayTests.TearDown;
begin
  FDisplay := nil;
  FRegistry := nil;
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasChangesCheckDisplayTests.LineLivesInRegistry;
var
  mLine: IAtlasChangesCheckStatusLine;
  mStatus: TAtlasChangesCheckStatus;
  mItem: IAtlasStatusItem;
  mClicks: Integer;
begin
  mClicks := 0;
  mLine := FDisplay.NewLine(
    procedure
    begin
      Inc(mClicks);
    end);
  Assert.IsNull(FRegistry.Find('atlas.vcs.changes'), 'noch leer');
  mStatus := Default(TAtlasChangesCheckStatus);
  mStatus.State := TAtlasChangesCheckState.Running;
  mLine.Show(mStatus);
  mItem := FRegistry.Find('atlas.vcs.changes');
  Assert.IsNotNull(mItem, 'Zeile');
  mItem.Execute;
  Assert.AreEqual(1, mClicks, 'Klick');
end;

procedure TAtlasChangesCheckDisplayTests.NewsHaveOwnTexts;

  procedure Check(ANews: TAtlasChangesCheckNews; AText: TAtlasChangesCheckTextId);
  begin
    Assert.AreEqual(TAtlasChangesCheckTexts.Text(AText), FDisplay.NewsText(ANews));
  end;

begin
  Check(TAtlasChangesCheckNews.NoWorkingCopy, TAtlasChangesCheckTextId.NoWorkingCopy);
  Check(TAtlasChangesCheckNews.NoServer, TAtlasChangesCheckTextId.NoServer);
  Check(TAtlasChangesCheckNews.IndexLoading, TAtlasChangesCheckTextId.IndexLoading);
  Check(TAtlasChangesCheckNews.NoChanges, TAtlasChangesCheckTextId.NoChanges);
  Check(TAtlasChangesCheckNews.NothingChecked, TAtlasChangesCheckTextId.NothingChecked);
  Check(TAtlasChangesCheckNews.ChangedMeanwhile, TAtlasChangesCheckTextId.ChangedMeanwhile);
  Check(TAtlasChangesCheckNews.Cancelled, TAtlasChangesCheckTextId.Cancelled);
end;

procedure TAtlasChangesCheckDisplayTests.PassesCaptionsOn;
var
  mAnswer: TAtlasChangesCheckAnswer;
  mResult: TAtlasChangesCheckResult;
begin
  mAnswer := Default(TAtlasChangesCheckAnswer);
  mAnswer.Error := TAtlasChangesCheckError.NoWorkingCopy;
  Assert.AreEqual(TAtlasChangesCheckCaptions.Failure(mAnswer), FDisplay.Failure(mAnswer), 'Fehler');
  mResult := Default(TAtlasChangesCheckResult);
  mResult.Total := 2;
  Assert.AreEqual(TAtlasChangesCheckCaptions.Results(mResult).Title, FDisplay.Results(mResult).Title, 'Liste');
  Assert.AreEqual(TAtlasChangesCheckCaptions.Notice(mResult), FDisplay.Notice(mResult), 'Hinweis');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasChangesCheckDisplayTests);

end.
