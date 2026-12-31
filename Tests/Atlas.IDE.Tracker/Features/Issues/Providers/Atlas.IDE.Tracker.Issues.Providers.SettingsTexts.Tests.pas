unit Atlas.IDE.Tracker.Issues.Providers.SettingsTexts.Tests;

// Texte der Seite Issue-Tracker über den Vertrag: Vorgaben in der Sprache der Oberfläche, Pfadlisten, Vorlagen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TTrackerSettingsTextsTests = class
  public
    /// <summary>Eine unveränderte Vorgabe wechselt die Sprache, ein eigener Text nicht.</summary>
    [Test]
    procedure DefaultCommentsFollowLanguage;
    /// <summary>Zeilen und Semikolon trennen; doppelte und leere Pfade entfallen.</summary>
    [Test]
    procedure PathsAreSplitWithoutDuplicates;
    /// <summary>Mit Sprache kommen nur deren Vorlagen, ohne Sprache beide.</summary>
    [Test]
    procedure TemplatesOfOneLanguage;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.SettingsTexts,
  Atlas.IDE.Tracker.Issues.Contract.Templates,
  Atlas.IDE.Tracker.Issues.Providers.SettingsTexts,
  Atlas.IDE.Tracker.Issues.Internals.Review,
  Atlas.IDE.Tracker.Issues.Internals.Workflow;

/// <summary>Texte über den Vertrag, wie die Seite sie nutzt.</summary>
function Texts: IAtlasTrackerSettingsTexts;
begin
  Result := TAtlasTrackerSettingsTexts.Create;
end;

procedure TTrackerSettingsTextsTests.DefaultCommentsFollowLanguage;
begin
  Assert.AreEqual(TAtlasTrackerWorkflow.cDefaultEndCommentEn, Texts.EndComment(TAtlasTrackerWorkflow.cDefaultEndComment,
    True));
  Assert.AreEqual('Fertig', Texts.EndComment('Fertig', True));
  Assert.AreEqual(TAtlasTrackerReview.cDefaultComment, Texts.ReviewComment(TAtlasTrackerReview.cDefaultCommentEn,
    False));
  Assert.AreEqual('', Texts.ReviewComment('', True));
end;

procedure TTrackerSettingsTextsTests.PathsAreSplitWithoutDuplicates;
var
  mPaths: TArray<string>;
begin
  mPaths := Texts.SplitPaths('C:\A\' + #13#10 + 'c:\a; ;D:\B');
  Assert.AreEqual(2, Integer(Length(mPaths)));
  Assert.AreEqual('C:\A', mPaths[0]);
  Assert.AreEqual('D:\B', mPaths[1]);
end;

procedure TTrackerSettingsTextsTests.TemplatesOfOneLanguage;
var
  mTemplate: TAtlasTrackerTemplate;
  mGerman, mAll: Integer;
begin
  mGerman := 0;
  for mTemplate in Texts.Templates(TAtlasTrackerTarget.cYouTrack, TAtlasTrackerTemplate.cGerman) do
  begin
    Assert.AreEqual(TAtlasTrackerTemplate.cGerman, mTemplate.Language);
    Inc(mGerman);
  end;
  mAll := Integer(Length(Texts.Templates(TAtlasTrackerTarget.cYouTrack, '')));
  Assert.IsTrue((mGerman > 0) and (mAll > mGerman), 'beide Sprachen');
end;

initialization
  TDUnitX.RegisterTestFixture(TTrackerSettingsTextsTests);

end.
