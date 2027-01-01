unit Atlas.IDE.Editor.Hide.Hosting.Popup.Tests;

// Ausblenden am Element (#628), Fensterteil: Menü mit den Bereichen, die das
// Element anbietet (dazu „In dieser Datei“), Untermenüs
// bei mehreren Elementen, Wahl an OnChoose; Hinweis „Ausgeblendet ·
// Rückgängig“ mit Lage unter dem Element und Klick auf „Rückgängig“; die
// Optionsseite kennt zu jedem Element und jedem Bereich der Willkommensseite
// die Zeile (Reveal, „Einstellungen dazu …“).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasHideUiTests = class
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure MenuOfBlockEndLabelLikeMockup;
    [Test]
    procedure MenuOnlyOffersScopesOfElement;
    /// <summary>Issue-Hinweis an der unit-Zeile (#2440): einmal je Datei, also ohne „Nur hier“; Namen in beiden
    /// Sprachen.</summary>
    [Test]
    procedure IssueHintOffersFileAndEverywhere;
    [Test]
    procedure SeveralElementsGetSubmenus;
    [Test]
    procedure ChoiceReachesOnChoose;
    [Test]
    procedure EveryElementHasNames;
    [Test]
    procedure NoticeSitsBelowElementInsideWorkArea;
    [Test]
    procedure NoticeUndoRaisesEventAndHides;
    [Test]
    procedure PageRevealsEverySettingOfElementsAndWelcome;
  end;

implementation

uses
  Atlas.IDE.Welcome.Page.Hosting.TestSupport,
  System.SysUtils,
  System.Types,
  System.UITypes,
  System.Classes,
  Vcl.Forms,
  Vcl.Controls,
  Vcl.ComCtrls,
  Vcl.StdCtrls,
  Vcl.Graphics,
  Atlas.Vcl.Popup.Window,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Editor.Elements,
  Atlas.Plugin.Editor.Hide,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Editor.Hide.Hosting.Texts,
  Atlas.IDE.Editor.Hide.Hosting.Popup,
  Atlas.IDE.Base.Settings.Hosting.Page,
  Atlas.IDE.Base.Settings.Hosting.Page.TestSupport,
  Atlas.IDE.Analysis.MetricsLens.Hosting.SettingsSection,
  Atlas.IDE.Tests.Testing.Hosting.SettingsSection,
  Atlas.IDE.Bookmarks.Marks.Hosting.SettingsSection,
  Atlas.IDE.Debugger.Debug.Hosting.SettingsSection,
  Atlas.IDE.Rules.Settings.Hosting.EditorSection,
  Atlas.IDE.Assistants.Access.Hosting.SettingsSection,
  Atlas.IDE.Assistants.Ai.Hosting.SettingsSection,
  Atlas.IDE.Tracker.Issues.Hosting.SettingsSection.TestSupport,
  Atlas.IDE.Base.Core.SettingsSection,
  Atlas.IDE.Base.Foundation.SettingsSections,
  Atlas.IDE.Editor.Settings.Hosting.ViewSection,
  Atlas.IDE.Editor.Settings.Hosting.CodeSection,
  Atlas.IDE.Editor.Completion.Hosting.SettingsSection,
  Atlas.Plugin.Registration.Contract;

type
  /// <summary>Zählt „Rückgängig“ (TNotifyEvent braucht eine Methode).</summary>
  TUndoCounter = class
  public
    Count: Integer;
    procedure UndoClick(Sender: TObject);
  end;

var
  Language: TAtlasLanguage;

{ TUndoCounter }

procedure TUndoCounter.UndoClick(Sender: TObject);
begin
  Inc(Count);
end;

function Target(AElement: TAtlasDrawnElement): TAtlasHideTarget;
begin
  Result := TAtlasHideTarget.Create(AElement, 'C:\Projekt\Kunde.pas', 41, 'TKunde.Speichern');
end;

{ TAtlasHideUiTests }

procedure TAtlasHideUiTests.Setup;
begin
  Language := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasHideUiTests.TearDown;
begin
  TAtlasStrings.Language := Language;
end;

procedure TAtlasHideUiTests.MenuOfBlockEndLabelLikeMockup;
var
  mMenu: TAtlasHideMenu;
begin
  mMenu := TAtlasHideMenu.Create(nil);
  try
    mMenu.Build([Target(TAtlasDrawnElement.BlockEndLabels)]);
    Assert.AreEqual(5, Integer(mMenu.Menu.Items.Count));
    Assert.AreEqual('Nur hier ausblenden', mMenu.Menu.Items[0].Caption);
    Assert.AreEqual('In dieser Datei ausblenden', mMenu.Menu.Items[1].Caption);
    Assert.AreEqual('Blockende-Beschriftungen überall ausblenden', mMenu.Menu.Items[2].Caption);
    Assert.IsTrue(mMenu.Menu.Items[3].IsLine, 'Trennlinie');
    Assert.AreEqual('Einstellungen dazu …', mMenu.Menu.Items[4].Caption);
    Assert.AreEqual(4, Integer(Length(mMenu.Choices)));
    Assert.IsTrue(mMenu.Choices[3].Settings);
  finally
    mMenu.Free;
  end;
end;

procedure TAtlasHideUiTests.MenuOnlyOffersScopesOfElement;
var
  mMenu: TAtlasHideMenu;
begin
  mMenu := TAtlasHideMenu.Create(nil);
  try
    // Klammerfarben gelten je Datei: kein „Nur hier“.
    mMenu.Build([Target(TAtlasDrawnElement.PairColors)]);
    Assert.AreEqual(4, Integer(mMenu.Menu.Items.Count));
    Assert.AreEqual('In dieser Datei ausblenden', mMenu.Menu.Items[0].Caption);
    Assert.AreEqual('Klammerfarben überall ausblenden', mMenu.Menu.Items[1].Caption);
    // Die Vorschau der Vervollständigung nur überall.
    mMenu.Build([Target(TAtlasDrawnElement.CompletionPreview)]);
    Assert.AreEqual(3, Integer(mMenu.Menu.Items.Count));
    Assert.AreEqual(2, Integer(Length(mMenu.Choices)));
    Assert.AreEqual<TAtlasHideScope>(TAtlasHideScope.Everywhere, mMenu.Choices[0].Scope);
  finally
    mMenu.Free;
  end;
end;

procedure TAtlasHideUiTests.IssueHintOffersFileAndEverywhere;
var
  mMenu: TAtlasHideMenu;
begin
  mMenu := TAtlasHideMenu.Create(nil);
  try
    mMenu.Build([Target(TAtlasDrawnElement.IssueCounts)]);
    Assert.AreEqual(4, Integer(mMenu.Menu.Items.Count));
    Assert.AreEqual('In dieser Datei ausblenden', mMenu.Menu.Items[0].Caption);
    Assert.AreEqual('Issue-Hinweise an der unit-Zeile überall ausblenden', mMenu.Menu.Items[1].Caption);
    Assert.AreEqual('Issue-Hinweis an der unit-Zeile', TAtlasHideMenu.ElementName(TAtlasDrawnElement.IssueCounts,
      False));
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('issue hint at the unit line', TAtlasHideMenu.ElementName(TAtlasDrawnElement.IssueCounts, False));
    Assert.AreEqual('issue hints at the unit line', TAtlasHideMenu.ElementName(TAtlasDrawnElement.IssueCounts, True));
  finally
    mMenu.Free;
  end;
end;

procedure TAtlasHideUiTests.SeveralElementsGetSubmenus;
var
  mMenu: TAtlasHideMenu;
begin
  mMenu := TAtlasHideMenu.Create(nil);
  try
    mMenu.Build([TAtlasHideTarget.Finding('C:\Projekt\Kunde.pas', 3, 'unused-variable', '  X := 1;'),
      Target(TAtlasDrawnElement.InlayHints), Target(TAtlasDrawnElement.InlayHints)]);
    Assert.AreEqual(2, Integer(mMenu.Menu.Items.Count), 'gleiches Element nur einmal');
    Assert.AreEqual('Befund-Unterstreichung', mMenu.Menu.Items[0].Caption);
    Assert.AreEqual('Inlay-Hint', mMenu.Menu.Items[1].Caption);
    Assert.AreEqual(5, Integer(mMenu.Menu.Items[0].Count));
    Assert.AreEqual('Befund-Unterstreichungen überall ausblenden', mMenu.Menu.Items[0].Items[2].Caption);
    Assert.AreEqual(8, Integer(Length(mMenu.Choices)));
    Assert.AreEqual('unused-variable', mMenu.Choices[0].Target.RuleId);
  finally
    mMenu.Free;
  end;
end;

procedure TAtlasHideUiTests.ChoiceReachesOnChoose;
var
  mMenu: TAtlasHideMenu;
  mChosen: TAtlasHideChoice;
  mCalls: Integer;
begin
  mCalls := 0;
  mChosen := Default(TAtlasHideChoice);
  mMenu := TAtlasHideMenu.Create(nil);
  try
    mMenu.OnChoose :=
      procedure(AChoice: TAtlasHideChoice)
      begin
        Inc(mCalls);
        mChosen := AChoice;
      end;
    mMenu.Build([Target(TAtlasDrawnElement.BlockEndLabels)]);
    // Wie ein Klick auf „Blockende-Beschriftungen überall ausblenden“.
    mMenu.Menu.Items[2].Click;
    Assert.AreEqual(1, mCalls);
    Assert.AreEqual<TAtlasHideScope>(TAtlasHideScope.Everywhere, mChosen.Scope);
    Assert.IsFalse(mChosen.Settings);
    Assert.AreEqual('BlockEndLabels', mChosen.Target.SettingKey);
    mMenu.Menu.Items[4].Click;
    Assert.AreEqual(2, mCalls);
    Assert.IsTrue(mChosen.Settings, '„Einstellungen dazu …“');
    mMenu.Choose(99);
    Assert.AreEqual(2, mCalls, 'unbekannter Eintrag: nichts');
  finally
    mMenu.Free;
    mChosen := Default(TAtlasHideChoice);
  end;
end;

procedure TAtlasHideUiTests.EveryElementHasNames;
var
  mElement: TAtlasDrawnElement;
  mScope: TAtlasHideScope;
begin
  for mElement := Low(TAtlasDrawnElement) to High(TAtlasDrawnElement) do
  begin
    Assert.AreNotEqual('', TAtlasHideMenu.ElementName(mElement, False), 'Einzahl ' + IntToStr(Ord(mElement)));
    Assert.AreNotEqual('', TAtlasHideMenu.ElementName(mElement, True), 'Mehrzahl ' + IntToStr(Ord(mElement)));
    for mScope := Low(TAtlasHideScope) to High(TAtlasHideScope) do
    begin
      Assert.AreNotEqual('', TAtlasHideMenu.ScopeCaption(mElement, mScope));
    end;
  end;
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('Hide block end labels everywhere',
    TAtlasHideMenu.ScopeCaption(TAtlasDrawnElement.BlockEndLabels, TAtlasHideScope.Everywhere));
end;

procedure TAtlasHideUiTests.NoticeSitsBelowElementInsideWorkArea;
var
  mBounds: TRect;
begin
  mBounds := TAtlasAreaMonitor.PlaceBelow(Point(100, 200), 180, 40, 4, Rect(0, 0, 1000, 800));
  Assert.AreEqual(100, mBounds.Left);
  Assert.AreEqual(204, mBounds.Top);
  Assert.AreEqual(180, mBounds.Width);
  // Unten kein Platz: darüber; rechts kein Platz: nach links.
  mBounds := TAtlasAreaMonitor.PlaceBelow(Point(950, 790), 180, 40, 4, Rect(0, 0, 1000, 800));
  Assert.AreEqual(746, mBounds.Top);
  Assert.AreEqual(820, mBounds.Left);
end;

procedure TAtlasHideUiTests.NoticeUndoRaisesEventAndHides;
var
  mWindow: TAtlasHideNoticeWindow;
  mCounter: TUndoCounter;
begin
  mCounter := TUndoCounter.Create;
  mWindow := TAtlasHideNoticeWindow.Create(nil);
  try
    mWindow.Colors := TAtlasColors.Light;
    mWindow.SetScaling(96, 1, 'Segoe UI', 9);
    mWindow.OnUndo := mCounter.UndoClick;
    mWindow.ShowNotice(TAtlasHideTexts.Text(TAtlasHideTextId.HideNotice),
      'Einstellung „Blockende-Beschriftungen“ ausgeschaltet.', True, Point(200, 200));
    try
      Assert.IsTrue(mWindow.IsShown);
      Assert.IsTrue(mWindow.Timer.Enabled, 'verschwindet von selbst');
      Assert.AreEqual(TAtlasHideNoticeWindow.cVisibleMs, Integer(mWindow.Timer.Interval));
      Assert.IsFalse(mWindow.UndoRect.IsEmpty, '„Rückgängig“ ist da');
      Assert.AreEqual('Ausgeblendet', mWindow.Title);
      mWindow.ClickUndo;
      Assert.AreEqual(1, Integer(mCounter.Count));
      Assert.IsFalse(mWindow.IsShown, 'Klick blendet aus');
      // Ohne Rückgängig (etwa ein abgelehnter Bereich): kein Link, Klick ohne Wirkung.
      mWindow.ShowNotice('', TAtlasHideTexts.Text(TAtlasHideTextId.HideRefusedAlready), False, Point(200, 200));
      Assert.IsTrue(mWindow.UndoRect.IsEmpty);
      mWindow.ClickUndo;
      Assert.AreEqual(1, Integer(mCounter.Count));
    finally
      mWindow.Dismiss;
    end;
  finally
    mWindow.Free;
    mCounter.Free;
  end;
end;

procedure TAtlasHideUiTests.PageRevealsEverySettingOfElementsAndWelcome;
var
  mWelcome: IAtlasRegistration;
  mModules: TArray<IAtlasRegistration>;
  mHost: TForm;
  mPage: TAtlasSettingsPage;
  mElement: TAtlasDrawnElement;
  mSection: string;
  mKey: string;
  mControl: TControl;
  mParent: TWinControl;
begin
  mWelcome := ProvideWelcomeSettings;
  // Zeilen der Module (#1456): Code Lens an Testmethoden, Notizen und Lesezeichen; dazu Threads im Quelltext
  // (Debugger, #852), „Wer gibt das frei?“ (Prüfregeln, #1877) und Mutationslauf (Tests, #1460).
  mModules := ProvideSections([TAtlasTestsEditorSection, TAtlasBookmarksEditorSection, TAtlasMetricsLensSettingsSection,
    TAtlasDebugSettingsSection, TAtlasRulesEditorSection, TAtlasTestsCompilerSection,
    // Blockende, uses abblenden, Unterstreichung und die übrigen Zeilen des Moduls Editor (#1455).
    TAtlasEditorViewSection, TAtlasEditorCodeSection,
    // Vorschau der Vervollständigung (Reiter Vervollständigung des Moduls Editor, #1455).
    TAtlasEditorCompletionSection,
    // Änderungsmarken der KI-Assistenten (#2616).
    TAtlasAssistantsAccessSection,
    TAtlasAssistantsAiSection]);
  // Issue-Hinweis an der unit-Zeile (#2440).
  mModules := mModules + [ProvideSection(TAtlasSettingsSectionAdapter.Create('atlas.tracker', NewTrackerSection) as
    IAtlasSettingsSection)];
  mHost := TForm.CreateNew(nil);
  try
    mPage := TAtlasSettingsPage.Create(mHost);
    mPage.Parent := mHost;
    mPage.HandleNeeded;
    for mElement := Low(TAtlasDrawnElement) to High(TAtlasDrawnElement) do
    begin
      mKey := TAtlasDrawnElements.SettingKey(mElement);
      Assert.IsNotNull(mPage.ControlOf(mKey), 'Zeile für ' + mKey);
    end;
    // Bereiche der Willkommensseite (#767) über ihren Schlüssel.
    for mSection in TAtlasDrawnElements.KnownSections do
    begin
      Assert.IsNotNull(mPage.ControlOf(TAtlasDrawnElements.SectionSetting(mSection)), 'Zeile für ' + mSection);
    end;
    Assert.IsNull(mPage.ControlOf('GibtEsNicht'));
    Assert.IsFalse(mPage.Reveal('GibtEsNicht'));
    // Reveal wählt den Reiter der Zeile und hebt sie hervor.
    Assert.IsTrue(mPage.Reveal('BlockEndLabels'));
    mControl := mPage.ControlOf('BlockEndLabels');
    mParent := mControl.Parent;
    while (mParent <> nil) and not (mParent is TTabSheet) do
    begin
      mParent := mParent.Parent;
    end;
    Assert.IsNotNull(mParent);
    Assert.AreSame(mParent, mPage.Pages.ActivePage, 'Reiter der Zeile gewählt');
    Assert.IsTrue(fsBold in TCheckBox(mControl).Font.Style, 'Zeile hervorgehoben');
  finally
    mHost.Free;
    mWelcome.Revoke;
    RevokeAll(mModules);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasHideUiTests);

end.
