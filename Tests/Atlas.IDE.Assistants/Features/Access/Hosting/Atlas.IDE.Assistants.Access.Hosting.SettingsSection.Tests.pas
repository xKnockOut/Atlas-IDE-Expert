unit Atlas.IDE.Assistants.Access.Hosting.SettingsSection.Tests;

// Seite „KI-Assistenten“ (#1906), Abschnitt des Features Access: Modulschalter, Schreiben in offene Dateien, Builds,
// Debuggen und Kopplung für KI-Assistenten auf einer eigenen Seite des Moduls; die Werte bleiben unter ihren
// Schlüsseln.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Registration.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Assistants')]
  TAssistantsAccessSectionTests = class
  private
    FRegistrations: TArray<IAtlasRegistration>;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure OwnPageRoundTrips;
    /// <summary>Randmarken geänderter Zeilen (#2616): standardmäßig an, abschaltbar.</summary>
    [Test]
    procedure EditMarksRoundTrip;
    /// <summary>#2377: Verbundene IDE, Vorgabe aus, Auswahl und Vergleich an.</summary>
    [Test]
    procedure LinkSettingsRoundTrip;
  end;

implementation

uses
  Atlas.Plugin.Settings.StoreIo,
  Atlas.IDE.Base.Settings.Hosting.Page,
  Atlas.IDE.Base.Settings.Hosting.Page.TestSupport,
  Atlas.IDE.Assistants.Access.Hosting.SettingsSection,
  Atlas.IDE.Assistants.Access.Internals.Settings,
  Atlas.IDE.Assistants.Instructions.Internals.Settings,
  Atlas.IDE.Assistants.Shell.Settings;

{ TAssistantsAccessSectionTests }

procedure TAssistantsAccessSectionTests.Setup;
begin
  FRegistrations := ProvideSections([TAtlasAssistantsAccessSection]);
end;

procedure TAssistantsAccessSectionTests.TearDown;
begin
  RevokeAll(FRegistrations);
end;

procedure TAssistantsAccessSectionTests.OwnPageRoundTrips;
var
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    Assert.IsTrue(CheckOf(mPage, 'McpBuild').Checked, 'Builds für KI-Assistenten standardmäßig an');
    Assert.AreSame(SheetOf(CheckOf(mPage, 'AssistantsEnabled')), SheetOf(CheckOf(mPage, 'McpBuild')),
      'alle Schalter auf der Seite des Moduls');
    Assert.AreSame(SheetOf(CheckOf(mPage, 'AssistantsEnabled')), SheetOf(CheckOf(mPage, 'AssistantsEdit')));
    // Debuggen durch KI-Assistenten (#1874): Vorgabe aus, Leiste an, alles auf derselben Seite.
    Assert.IsFalse(CheckOf(mPage, 'DebugMcp').Checked, 'Debuggen durch KI-Assistenten standardmäßig aus');
    Assert.IsFalse(CheckOf(mPage, 'DebugMcpSideEffects').Checked);
    Assert.IsFalse(CheckOf(mPage, 'DebugMcpModify').Checked);
    Assert.IsFalse(CheckOf(mPage, 'DebugMcpAttach').Checked);
    Assert.IsTrue(CheckOf(mPage, 'DebugMcpBanner').Checked);
    Assert.AreSame(SheetOf(CheckOf(mPage, 'AssistantsEnabled')), SheetOf(CheckOf(mPage, 'DebugMcp')));
    CheckOf(mPage, 'DebugMcp').Checked := True;
    Assert.AreSame(SheetOf(CheckOf(mPage, 'AssistantsEnabled')), SheetOf(CheckOf(mPage, 'AssistantsBanner')),
      'Anzeige mit Pause auf der Seite des Moduls (#1906)');
    Assert.IsTrue(CheckOf(mPage, 'AssistantsBanner').Checked, 'Anzeige standardmäßig an');
    // #2615: Hinweis auf veraltete Anweisungsdateien, standardmäßig an, auf derselben Seite.
    Assert.IsTrue(CheckOf(mPage, 'AssistantsInstructionsHint').Checked);
    Assert.AreSame(SheetOf(CheckOf(mPage, 'AssistantsEnabled')), SheetOf(CheckOf(mPage, 'AssistantsInstructionsHint')));
    CheckOf(mPage, 'AssistantsInstructionsHint').Checked := False;
    CheckOf(mPage, 'McpBuild').Checked := False;
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    Assert.IsFalse(TAtlasAssistantsShellSettings.From(mSaved).McpBuild, 'abschaltbar, Schlüssel unverändert');
    Assert.IsFalse(TAtlasInstructionsSettings.From(mSaved).AssistantsInstructionsHint);
    Assert.IsTrue(TAtlasAssistantsShellSettings.From(mSaved).DebugMcp, 'einschaltbar');
    mPage.LoadFrom(mSaved);
    Assert.IsFalse(CheckOf(mPage, 'McpBuild').Checked);
    // IDE-Zustand für get_ide_context (#2050) auf derselben Seite, standardmäßig an.
    Assert.AreSame(SheetOf(CheckOf(mPage, 'AssistantsEnabled')), SheetOf(CheckOf(mPage, 'AssistantsContext')));
    Assert.IsTrue(CheckOf(mPage, 'AssistantsContextSelection').Checked);
    CheckOf(mPage, 'AssistantsContext').Checked := False;
    mPage.SaveTo(mSaved);
    Assert.IsFalse(TAtlasAssistantsShellSettings.From(mSaved).AssistantsContext);
    // Zurückhalten (#2605), Fragen in der IDE (#2620) und KI-Protokoll (#2049): standardmäßig an, abschaltbar.
    Assert.AreSame(SheetOf(CheckOf(mPage, 'AssistantsEnabled')),
      SheetOf(CheckOf(mPage, 'AssistantsEditHoldModified')));
    Assert.IsTrue(CheckOf(mPage, 'AssistantsEditHoldModified').Checked);
    Assert.IsTrue(CheckOf(mPage, 'AssistantsQuestionsInIde').Checked);
    Assert.IsTrue(CheckOf(mPage, 'AssistantsLog').Checked);
    CheckOf(mPage, 'AssistantsEditHoldModified').Checked := False;
    CheckOf(mPage, 'AssistantsQuestionsInIde').Checked := False;
    CheckOf(mPage, 'AssistantsLog').Checked := False;
    mPage.SaveTo(mSaved);
    Assert.IsFalse(TAtlasAssistantsAccessSettings.From(mSaved).AssistantsEditHoldModified);
    Assert.IsFalse(TAtlasAssistantsShellSettings.From(mSaved).AssistantsQuestionsInIde);
    Assert.IsFalse(TAtlasAssistantsShellSettings.From(mSaved).AssistantsLog);
  finally
    mPage.Free;
  end;
end;

procedure TAssistantsAccessSectionTests.EditMarksRoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    Assert.AreSame(SheetOf(CheckOf(mPage, 'AssistantsEnabled')), SheetOf(CheckOf(mPage, 'AssistantsEditMarks')));
    Assert.IsTrue(CheckOf(mPage, 'AssistantsEditMarks').Checked);
    CheckOf(mPage, 'AssistantsEditMarks').Checked := False;
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    Assert.IsFalse(TAtlasAssistantsShellSettings.From(mSaved).AssistantsEditMarks);
  finally
    mPage.Free;
  end;
end;

procedure TAssistantsAccessSectionTests.LinkSettingsRoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    mSaved := TAtlasPluginSettings.Defaults;
    Assert.AreSame(SheetOf(CheckOf(mPage, 'AssistantsEnabled')), SheetOf(CheckOf(mPage, 'AssistantsLink')));
    Assert.IsFalse(CheckOf(mPage, 'AssistantsLink').Checked, 'Kopplung standardmäßig aus');
    Assert.IsTrue(CheckOf(mPage, 'AssistantsLinkShareSelection').Checked);
    Assert.IsTrue(CheckOf(mPage, 'AssistantsLinkDiffPreview').Checked);
    CheckOf(mPage, 'AssistantsLink').Checked := True;
    CheckOf(mPage, 'AssistantsLinkDiffPreview').Checked := False;
    mPage.SaveTo(mSaved);
    Assert.IsTrue(mSaved.AssistantsLink, 'einschaltbar');
    Assert.IsFalse(TAtlasAssistantsAccessSettings.From(mSaved).AssistantsLinkDiffPreview);
  finally
    mPage.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAssistantsAccessSectionTests);

end.
