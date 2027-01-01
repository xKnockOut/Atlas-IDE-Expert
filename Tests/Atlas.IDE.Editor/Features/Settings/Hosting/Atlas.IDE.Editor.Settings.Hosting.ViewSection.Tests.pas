unit Atlas.IDE.Editor.Settings.Hosting.ViewSection.Tests;

// Abschnitt „Editor“, Ansicht, des Moduls Editor (#1455): Tooltip und Hover (#227), Paarfarben (#1788), Blockende
// (#620), uses abblenden (#621), Editorleiste (#1101), mitlaufender Kopf (#506), Minimap (#873), Atlas-Spalte (#768)
// und gleiche Stellen (#709); Laden und Speichern über die Seite. Dazu der Baum der Optionsseite mit diesen
// Einstellungen: Unterpunkte, Hauptschalter und ihre Sperren (#890).

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Base.Foundation.SettingsSections,
  Atlas.IDE.Editor.Settings.Hosting.ViewSection,
  Atlas.Plugin.Registration.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TEditorViewSectionTests = class
  private
    FSection: TAtlasEditorViewSection;
    FSectionRef: IAtlasSettingsSection;
    FRegistration: IAtlasRegistration;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Tooltip, Hover, Paarfarben und lokale Routinen im Rundweg.</summary>
    [Test]
    procedure HoverAndPairsRoundTrip;
    /// <summary>Blockende (#620), uses abblenden (#621), Atlas-Spalte (#768) und gleiche Stellen (#709).</summary>
    [Test]
    procedure MarksAndSelectionRoundTrip;
    [Test]
    procedure StickyScrollRoundTrip;
    [Test]
    procedure EditorToolbarRoundTrip;
  end;

  /// <summary>Baum der Optionsseite (#890) mit den Einstellungen des Abschnitts; je Seite ein neuer Abschnitt.
  /// </summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TEditorViewSectionTreeTests = class
  private
    FRegistrations: TArray<IAtlasRegistration>;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Unterpunkt „Minikarte“ unter „Editor“ mit ihren Einstellungen; Auswahl bis zum nächsten Öffnen.
    /// </summary>
    [Test]
    procedure MinimapNodeRemembered;
    /// <summary>Hauptschalter sperrt seine Gruppe; experimentell aus sperrt auch ihn (#890).</summary>
    [Test]
    procedure MasterLocksItsGroup;
    /// <summary>Hauptschalter auf einer anderen Seite sperrt mit Grund im Rahmen (#890).</summary>
    [Test]
    procedure MasterOnOtherPageLocks;
    /// <summary>Übersicht auf dem Hauptknoten spiegelt die Hauptschalter (#890).</summary>
    [Test]
    procedure OverviewMirrorsMasters;
    /// <summary>Reveal einer gesperrten Einstellung hebt den Hauptschalter hervor (#890, #628).</summary>
    [Test]
    procedure RevealLockedShowsMaster;
    /// <summary>„Details“ in der Übersicht öffnet den Unterpunkt, auch mit dem Fokus auf dem Hauptknoten (#3298).
    /// </summary>
    [Test]
    procedure DetailsOpensNodePage;
    /// <summary>Filter im Baum und „Seite zurücksetzen“ je Knoten (#890).</summary>
    [Test]
    procedure FilterAndResetPerNode;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TEditorViewSectionCustomizeTests = class
  private
    FSection: TAtlasEditorViewSection;
    FSectionRef: IAtlasSettingsSection;
    FRegistration: IAtlasRegistration;
    /// <summary>ASection bei der Seite anmelden.</summary>
    procedure Provide(ASection: TAtlasEditorViewSection);
  public
    [TearDown]
    procedure TearDown;
    /// <summary>„Leiste anpassen …“ (#1101) übernimmt die Werte des Dialogs auf die Seite.</summary>
    [Test]
    procedure CustomizeTakesDialogValues;
    /// <summary>Ohne Dialog tut der Knopf nichts.</summary>
    [Test]
    procedure CustomizeWithoutDialogDoesNothing;
  end;

implementation

uses
  System.SysUtils,
  System.UITypes,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.Forms,
  Vcl.ComCtrls,
  Vcl.StdCtrls,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.Vcl.Options.Group,
  Atlas.IDE.Base.Core.SettingsSection,
  Atlas.IDE.Base.Settings.Hosting.Page,
  Atlas.IDE.Base.Settings.Hosting.Page.Tree,
  Atlas.IDE.Base.Settings.Hosting.Page.General,
  Atlas.IDE.Base.Settings.Hosting.Texts,
  Atlas.IDE.Base.Settings.Hosting.Page.TestSupport,
  Atlas.IDE.Editor.Gutter.Hosting.Settings,
  Atlas.IDE.Editor.Hover.Hosting.Settings,
  Atlas.IDE.Editor.Overview.Hosting.Settings,
  Atlas.IDE.Editor.Structure.Hosting.Settings,
  Atlas.IDE.Editor.Structure.Internals.Settings,
  Atlas.IDE.Editor.Settings.Contract,
  Atlas.IDE.Editor.Toolbar.Hosting.Settings;

{ TEditorViewSectionTests }

procedure TEditorViewSectionTests.Setup;
begin
  FSection := TAtlasEditorViewSection.Create;
  FSectionRef := TAtlasSettingsSectionAdapter.Create('atlas.editor', FSection);
  FRegistration := ProvideSection(FSectionRef);
end;

procedure TEditorViewSectionTests.TearDown;
begin
  FSection := nil;
  RevokeSection(FRegistration, FSectionRef);
end;

procedure TEditorViewSectionTests.HoverAndPairsRoundTrip;
var
  mStructure: TAtlasStructureValues;
  mPage: TAtlasSettingsPage;
  mSettings, mSaved: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.HoverTooltip := False;
  PutSetting(mSettings, 'HoverProblemActions', False);
  mSettings.XmlDocExpand := 'collapsed';
  mSettings.XmlDocMaxLines := 7;
  mSettings.PairOwners := False;
  PutSetting(mSettings, 'PairGuideWidth', 3);
  PutSetting(mSettings, 'PairGuideOpacity', 70);
  mSettings.NestedRoutines := 'outer';
  mSettings.NestedRoutineBand := True;
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(mSettings);
    Assert.IsFalse(CheckOf(mPage, 'HoverProblemActions').Checked, 'Hover-Aktionen geladen');
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    mStructure := TAtlasStructureSettings.From(mSaved);
  finally
    mPage.Free;
  end;
  Assert.IsFalse(mSaved.HoverTooltip);
  Assert.IsFalse(TAtlasHoverSettings.From(mSaved).HoverProblemActions, 'Hover-Aktionen gespeichert');
  Assert.AreEqual('collapsed', mSaved.XmlDocExpand);
  Assert.AreEqual(7, mSaved.XmlDocMaxLines);
  Assert.IsFalse(mSaved.PairOwners);
  Assert.AreEqual(3, mStructure.PairGuideWidth);
  Assert.AreEqual(70, mStructure.PairGuideOpacity);
  Assert.AreEqual('outer', mSaved.NestedRoutines, 'Färbung lokaler Routinen (#1788)');
  Assert.IsTrue(mSaved.NestedRoutineBand, 'Band lokaler Routinen (#1788)');
end;

procedure TEditorViewSectionTests.MarksAndSelectionRoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    Assert.IsTrue(CheckOf(mPage, 'BlockEndLabels').Checked, 'standardmäßig an');
    Assert.AreEqual('25', EditOf(mPage, 'BlockEndLabelsMinLines').Text, 'Mindestlänge (#620)');
    Assert.IsTrue(CheckOf(mPage, 'DimUnusedUses').Checked, 'uses abblenden standardmäßig an (#621)');
    Assert.IsTrue(CheckOf(mPage, 'HighlightMovableUses').Checked, 'verschiebbare uses standardmäßig an (#2465)');
    // Atlas-Spalte in der Zeilenleiste (#768).
    Assert.IsTrue(CheckOf(mPage, 'GutterColumn').Checked, 'Atlas-Spalte standardmäßig an (#768)');
    Assert.IsTrue(CheckOf(mPage, 'GutterColumnProblems').Checked);
    Assert.IsTrue(CheckOf(mPage, 'GutterColumnCodeActions').Checked);
    Assert.IsTrue(CheckOf(mPage, 'GutterColumnOverrides').Checked);
    // Gleichen Text hervorheben (#709).
    Assert.IsTrue(CheckOf(mPage, 'SelectionMatches').Checked, 'gleichen Text hervorheben standardmäßig an (#709)');
    Assert.AreEqual('3', EditOf(mPage, 'SelectionMatchesMinLength').Text);
    Assert.IsFalse(CheckOf(mPage, 'SelectionMatchesCaseSensitive').Checked);
    Assert.IsFalse(CheckOf(mPage, 'SelectionMatchesWholeWord').Checked);
    Assert.IsTrue(CheckOf(mPage, 'SelectionMatchesNavigateF3').Checked);
    Assert.AreEqual('1000', EditOf(mPage, 'SelectionMatchesMaxMatches').Text);
    CheckOf(mPage, 'BlockEndLabels').Checked := False;
    EditOf(mPage, 'BlockEndLabelsMinLines').Text := '30';
    CheckOf(mPage, 'DimUnusedUses').Checked := False;
    CheckOf(mPage, 'HighlightMovableUses').Checked := False;
    CheckOf(mPage, 'GutterColumnCodeActions').Checked := False;
    CheckOf(mPage, 'GutterColumnOverrides').Checked := False;
    EditOf(mPage, 'SelectionMatchesMinLength').Text := '4';
    CheckOf(mPage, 'SelectionMatchesWholeWord').Checked := True;
    CheckOf(mPage, 'SelectionMatchesNavigateF3').Checked := False;
    EditOf(mPage, 'SelectionMatchesMaxMatches').Text := '50';
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    Assert.IsFalse(mSaved.BlockEndLabels, 'abschaltbar');
    Assert.AreEqual(30, mSaved.BlockEndLabelsMinLines);
    Assert.IsFalse(mSaved.DimUnusedUses);
    Assert.IsFalse(mSaved.HighlightMovableUses);
    Assert.IsTrue(mSaved.GutterColumn);
    Assert.IsTrue(TAtlasGutterColumnSettings.From(mSaved).GutterColumnProblems);
    Assert.IsFalse(TAtlasGutterColumnSettings.From(mSaved).GutterColumnCodeActions);
    Assert.IsFalse(TAtlasGutterColumnSettings.From(mSaved).GutterColumnOverrides);
    Assert.IsTrue(mSaved.SelectionMatches);
    Assert.AreEqual(4, mSaved.SelectionMatchesMinLength);
    Assert.IsFalse(mSaved.SelectionMatchesCaseSensitive);
    Assert.IsTrue(mSaved.SelectionMatchesWholeWord);
    Assert.IsFalse(mSaved.SelectionMatchesNavigateF3);
    Assert.AreEqual(50, mSaved.SelectionMatchesMaxMatches);
    mPage.LoadFrom(mSaved);
    Assert.IsFalse(CheckOf(mPage, 'BlockEndLabels').Checked);
    Assert.IsFalse(CheckOf(mPage, 'DimUnusedUses').Checked);
    Assert.IsFalse(CheckOf(mPage, 'HighlightMovableUses').Checked);
    Assert.IsFalse(CheckOf(mPage, 'GutterColumnOverrides').Checked);
    Assert.IsTrue(CheckOf(mPage, 'SelectionMatchesWholeWord').Checked);
  finally
    mPage.Free;
  end;
end;

procedure TEditorViewSectionTests.StickyScrollRoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  // #506: Schalter und Höchstzahl der Zeilen.
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    Assert.IsTrue(CheckOf(mPage, 'StickyScroll').Checked);
    Assert.AreEqual('3', EditOf(mPage, 'StickyScrollMaxLines').Text);
    CheckOf(mPage, 'StickyScroll').Checked := True;
    EditOf(mPage, 'StickyScrollMaxLines').Text := '2';
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    Assert.IsTrue(TAtlasStructureSettings.From(mSaved).StickyScroll);
    Assert.AreEqual(2, TAtlasStructureSettings.From(mSaved).StickyScrollMaxLines);
    // Was der Kopf zeigt: je Art ein Schalter.
    Assert.IsTrue(CheckOf(mPage, 'StickyScrollTypes').Checked and CheckOf(mPage, 'StickyScrollRoutines').Checked);
    Assert.IsFalse(CheckOf(mPage, 'StickyScrollTry').Checked);
    CheckOf(mPage, 'StickyScrollRoutines').Checked := False;
    CheckOf(mPage, 'StickyScrollTry').Checked := True;
    CheckOf(mPage, 'StickyScrollWith').Checked := True;
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    Assert.IsTrue(TAtlasStickyLinesSettings.From(mSaved).StickyScrollTypes);
    Assert.IsFalse(TAtlasStickyLinesSettings.From(mSaved).StickyScrollRoutines);
    Assert.IsFalse(TAtlasStickyLinesSettings.From(mSaved).StickyScrollLoops);
    Assert.IsTrue(TAtlasStickyLinesSettings.From(mSaved).StickyScrollTry);
    Assert.IsFalse(TAtlasStickyLinesSettings.From(mSaved).StickyScrollCase);
    Assert.IsTrue(TAtlasStickyLinesSettings.From(mSaved).StickyScrollWith);
  finally
    mPage.Free;
  end;
end;

procedure TEditorViewSectionTests.EditorToolbarRoundTrip;
var
  mToolbar: TAtlasEditorToolbarValues;
  mPage: TAtlasSettingsPage;
  mSettings, mSaved: TAtlasPluginSettings;
begin
  // #1101: Position als Auswahl, Belegung als Text (beim Speichern bereinigt), „Leiste anpassen …“ vorhanden.
  mSettings := TAtlasPluginSettings.Defaults;
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(mSettings);
    Assert.AreEqual(TAtlasEditorToolbarSettings.From(mSettings).EditorToolbarItems, FSection.ToolbarItemsEdit.Text);
    Assert.AreEqual(0, FSection.ToolbarPositionBox.Choice);
    Assert.IsNotNull(FSection.ToolbarCustomizeButton);
    FSection.ToolbarPositionBox.Choice := 2;
    FSection.ToolbarItemsEdit.Text := ' Atlas.NavBack , | , | ';
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    mToolbar := TAtlasEditorToolbarSettings.From(mSaved);
    Assert.AreEqual('inBreadcrumbs', mToolbar.EditorToolbarPosition);
    Assert.AreEqual('Atlas.NavBack', mToolbar.EditorToolbarItems);
    Assert.IsTrue(mToolbar.EditorToolbar);
    Assert.IsTrue(mToolbar.EditorToolbarReturnButton);
  finally
    mPage.Free;
  end;
end;

{ TEditorViewSectionTreeTests }

procedure TEditorViewSectionTreeTests.Setup;
begin
  FRegistrations := ProvideSections([TAtlasEditorViewSection]);
end;

procedure TEditorViewSectionTreeTests.TearDown;
begin
  RevokeAll(FRegistrations);
end;

/// <summary>Link „Details“ in der Zeile der Übersicht, in der AMirror steht; nil ohne.</summary>
function DetailsBeside(AMirror: TControl): TLabel;
var
  mIndex: Integer;
  mRow: TWinControl;
begin
  Result := nil;
  mRow := AMirror.Parent;
  for mIndex := 0 to mRow.ControlCount - 1 do
  begin
    if (mRow.Controls[mIndex] is TLabel) and Assigned(TLabel(mRow.Controls[mIndex]).OnClick) then
    begin
      Exit(TLabel(mRow.Controls[mIndex]));
    end;
  end;
end;

procedure TEditorViewSectionTreeTests.MinimapNodeRemembered;
var
  mHost: TForm;
  mPage: TAtlasSettingsPage;
  mNode: TTreeNode;
  mMinimap: TTabSheet;
begin
  // #890: Unterpunkt „Minikarte“ unter „Editor“ mit ihren Einstellungen und nichts sonst.
  TAtlasSettingsPageTree.ForgetTreeState;
  mHost := TForm.CreateNew(nil);
  try
    mPage := TAtlasSettingsPage.Create(mHost);
    mPage.Parent := mHost;
    mPage.HandleNeeded;
    mMinimap := mPage.NodeSheet('editor.minimap');
    Assert.IsNotNull(mMinimap);
    Assert.AreEqual('editor.minimap', mPage.NodeOfSheet(mMinimap));
    Assert.AreSame(mMinimap, SheetOf(EditOf(mPage, 'MinimapWidth')));
    Assert.AreNotSame(mMinimap, SheetOf(CheckOf(mPage, 'StickyScroll')));
    mNode := TreeNodeOf(mPage, mMinimap);
    Assert.IsNotNull(mNode, 'Knoten im Baum');
    Assert.AreEqual(1, mNode.Level);
    Assert.AreEqual(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsTabEditor), mNode.Parent.Text);
    mPage.Navigation.OnChange(mPage.Navigation, mNode);
    Assert.AreSame(mMinimap, mPage.Pages.ActivePage, 'Klick im Baum schaltet die Seite');
  finally
    mHost.Free;
  end;
  // Beim nächsten Öffnen dieselbe Seite, ihr Bereich aufgeklappt.
  mHost := TForm.CreateNew(nil);
  try
    mPage := TAtlasSettingsPage.Create(mHost);
    mPage.Parent := mHost;
    mPage.HandleNeeded;
    Assert.AreSame(mPage.NodeSheet('editor.minimap'), mPage.Pages.ActivePage, 'Auswahl gemerkt');
    Assert.IsNotNull(mPage.Navigation.Selected);
    Assert.IsTrue(mPage.Navigation.Selected.Parent.Expanded, 'Bereich aufgeklappt');
  finally
    mHost.Free;
    TAtlasSettingsPageTree.ForgetTreeState;
  end;
end;

procedure TEditorViewSectionTreeTests.MasterLocksItsGroup;
var
  mPage: TAtlasSettingsPage;
  mSettings, mSaved: TAtlasPluginSettings;
  mFrame: TAtlasSettingsGroup;
begin
  // #890: Hauptschalter aus ⇒ jede Unteroption gesperrt; die Werte bleiben und werden gespeichert.
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mSettings := TAtlasPluginSettings.Defaults;
    mSettings.ExperimentalEnabled := True;
    PutSetting(mSettings, 'Minimap', True);
    PutSetting(mSettings, 'MinimapWidth', 90);
    mPage.LoadFrom(mSettings);
    mFrame := mPage.FrameOf('Minimap');
    Assert.IsNotNull(mFrame, 'Minikarte hat einen Rahmen');
    Assert.AreSame(CheckOf(mPage, 'Minimap'), mFrame.Master, 'Hauptschalter oben im Rahmen');
    Assert.IsTrue(ChoiceOf(mPage, 'MinimapRender').Enabled and EditOf(mPage, 'MinimapWidth').Enabled);
    Assert.IsFalse(mPage.SheetGray(mPage.NodeSheet('editor.minimap')));
    CheckOf(mPage, 'Minimap').Checked := False;
    Assert.IsTrue(CheckOf(mPage, 'Minimap').Enabled, 'der Hauptschalter bleibt bedienbar');
    Assert.IsFalse(ChoiceOf(mPage, 'MinimapRender').Enabled, 'Auswahl gesperrt');
    Assert.IsFalse(EditOf(mPage, 'MinimapWidth').Enabled, 'Textfeld gesperrt');
    Assert.IsFalse(mFrame.Reason.Visible, 'kein Grund: Der Schalter steht im Rahmen');
    Assert.IsTrue(mPage.SheetGray(mPage.NodeSheet('editor.minimap')), 'Knoten grau');
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    Assert.AreEqual(90, TAtlasOverviewSettings.From(mSaved).MinimapWidth, 'Wert bleibt erhalten');
    CheckOf(mPage, 'Minimap').Checked := True;
    Assert.IsTrue(ChoiceOf(mPage, 'MinimapRender').Enabled and EditOf(mPage, 'MinimapWidth').Enabled,
      'wieder frei');
    // Experimentelle Funktionen aus: auch der Hauptschalter gesperrt, mit Grund im Rahmen.
    mPage.Part<TAtlasSettingsGeneralPart>.ExperimentalEnabled.Checked := False;
    Assert.IsFalse(CheckOf(mPage, 'Minimap').Enabled);
    Assert.IsFalse(EditOf(mPage, 'MinimapWidth').Enabled);
    Assert.IsTrue(mFrame.Reason.Visible);
    Assert.AreEqual(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsLockedExperimental),
      mFrame.Reason.Caption);
    Assert.IsTrue(CheckOf(mPage, 'Minimap').Checked, 'Wert bleibt');
    mPage.Part<TAtlasSettingsGeneralPart>.ExperimentalEnabled.Checked := True;
    Assert.IsTrue(CheckOf(mPage, 'Minimap').Enabled);
    Assert.IsFalse(mFrame.Reason.Visible);
  finally
    mPage.Free;
  end;
end;

procedure TEditorViewSectionTreeTests.MasterOnOtherPageLocks;
var
  mPage: TAtlasSettingsPage;
  mSettings: TAtlasPluginSettings;
  mFrame: TAtlasSettingsGroup;
  mMaster: TCheckBox;
begin
  // #890: Abhängigkeit über Seiten hinweg: Atlas-Code-Insight (Allgemein) aus sperrt den mitlaufenden Kopf.
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mSettings := TAtlasPluginSettings.Defaults;
    mSettings.ExperimentalEnabled := True;
    PutSetting(mSettings, 'StickyScroll', True);
    mPage.LoadFrom(mSettings);
    mFrame := mPage.FrameOf('StickyScroll');
    Assert.IsNotNull(mFrame);
    Assert.IsTrue(CheckOf(mPage, 'StickyScroll').Enabled and EditOf(mPage, 'StickyScrollMaxLines').Enabled);
    mMaster := mPage.FrameOf('Enabled').Master as TCheckBox;
    mMaster.Checked := False;
    Assert.IsFalse(CheckOf(mPage, 'StickyScroll').Enabled, 'Hauptschalter gesperrt');
    Assert.IsFalse(EditOf(mPage, 'StickyScrollMaxLines').Enabled, 'Unteroption gesperrt');
    Assert.IsTrue(mFrame.Reason.Visible, 'Grund im Rahmen');
    Assert.IsTrue(Pos(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsEnabled).Replace('&', ''),
      mFrame.Reason.Caption) > 0,
      mFrame.Reason.Caption);
    Assert.IsFalse(mPage.ControlOf('PairGuides').Enabled, 'auch Klammerfarben');
    mMaster.Checked := True;
    Assert.IsTrue(CheckOf(mPage, 'StickyScroll').Enabled and EditOf(mPage, 'StickyScrollMaxLines').Enabled);
    Assert.IsFalse(mFrame.Reason.Visible);
  finally
    mPage.Free;
  end;
end;

procedure TEditorViewSectionTreeTests.OverviewMirrorsMasters;
var
  mPage: TAtlasSettingsPage;
  mSettings: TAtlasPluginSettings;
  mMirror: TCheckBox;
begin
  // #890: Der Hauptknoten „Editor“ zeigt je Funktion ihren Hauptschalter; beide folgen einander.
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mSettings := TAtlasPluginSettings.Defaults;
    mSettings.ExperimentalEnabled := True;
    PutSetting(mSettings, 'Minimap', True);
    mPage.LoadFrom(mSettings);
    mMirror := mPage.OverviewMirror('Minimap');
    Assert.IsNotNull(mMirror);
    Assert.AreEqual('', mPage.NodeOfSheet(SheetOf(mMirror)), 'auf dem Hauptknoten');
    Assert.IsNotNull(SheetOf(mMirror));
    Assert.IsTrue(mMirror.Checked);
    mMirror.Checked := False;
    Assert.IsFalse(CheckOf(mPage, 'Minimap').Checked, 'Spiegel schaltet');
    Assert.IsFalse(EditOf(mPage, 'MinimapWidth').Enabled);
    CheckOf(mPage, 'Minimap').Checked := True;
    Assert.IsTrue(mMirror.Checked, 'Spiegel folgt');
    mPage.Part<TAtlasSettingsGeneralPart>.ExperimentalEnabled.Checked := False;
    Assert.IsFalse(mMirror.Enabled, 'gesperrt wie das Original');
  finally
    mPage.Free;
  end;
end;

procedure TEditorViewSectionTreeTests.RevealLockedShowsMaster;
var
  mHost: TForm;
  mPage: TAtlasSettingsPage;
  mSettings: TAtlasPluginSettings;
  mMaster: TCheckBox;
begin
  // #890: Eine gesperrte Einstellung zeigen: Ihr Hauptschalter ist hervorgehoben.
  TAtlasSettingsPageTree.ForgetTreeState;
  mHost := TForm.CreateNew(nil);
  try
    mPage := TAtlasSettingsPage.Create(mHost);
    mPage.Parent := mHost;
    mPage.HandleNeeded;
    mSettings := TAtlasPluginSettings.Defaults;
    mSettings.PairColors := False;
    mPage.LoadFrom(mSettings);
    mMaster := mPage.ControlOf('PairColors') as TCheckBox;
    Assert.IsTrue(mPage.Reveal('PairGuides'));
    Assert.IsTrue(fsBold in mMaster.Font.Style, 'Hauptschalter hervorgehoben');
    Assert.AreSame(SheetOf(mMaster), mPage.Pages.ActivePage, 'dessen Seite gewählt');
    Assert.IsNotNull(mPage.Navigation.Selected);
  finally
    mHost.Free;
    TAtlasSettingsPageTree.ForgetTreeState;
  end;
end;

procedure TEditorViewSectionTreeTests.DetailsOpensNodePage;
var
  mHost: TForm;
  mPage: TAtlasSettingsPage;
  mSettings: TAtlasPluginSettings;
  mMirror: TCheckBox;
  mDetails: TLabel;
  mMinimap: TTabSheet;
begin
  // #3298: Der Fokus steht auf dem Spiegel im Hauptknoten „Editor“; „Details“ zeigt die Seite der Minikarte und
  // wählt ihren Knoten im Baum, wie ein Klick im Baum.
  TAtlasSettingsPageTree.ForgetTreeState;
  mHost := TForm.CreateNew(nil);
  try
    mHost.SetBounds(0, 0, 900, 700);
    mPage := TAtlasSettingsPage.Create(mHost);
    mPage.Parent := mHost;
    mPage.Align := alClient;
    mSettings := TAtlasPluginSettings.Defaults;
    mSettings.ExperimentalEnabled := True;
    PutSetting(mSettings, 'Minimap', True);
    mPage.LoadFrom(mSettings);
    mHost.Show;
    mMirror := mPage.OverviewMirror('Minimap');
    Assert.IsNotNull(mMirror);
    mPage.Navigation.OnChange(mPage.Navigation, TreeNodeOf(mPage, SheetOf(mMirror)));
    Assert.AreSame(SheetOf(mMirror), mPage.Pages.ActivePage, 'Hauptknoten gezeigt');
    mMirror.SetFocus;
    mDetails := DetailsBeside(mMirror);
    Assert.IsNotNull(mDetails, 'Link Details');
    mDetails.OnClick(mDetails);
    mMinimap := mPage.NodeSheet('editor.minimap');
    Assert.AreSame(mMinimap, mPage.Pages.ActivePage, 'Seite des Unterpunkts');
    Assert.AreSame(TreeNodeOf(mPage, mMinimap), mPage.Navigation.Selected, 'Knoten im Baum gewählt');
  finally
    mHost.Free;
    TAtlasSettingsPageTree.ForgetTreeState;
  end;
end;

procedure TEditorViewSectionTreeTests.FilterAndResetPerNode;
var
  mHost: TForm;
  mPage: TAtlasSettingsPage;
  mSettings, mSaved: TAtlasPluginSettings;
  mMinimap: TTabSheet;
begin
  // #890: Der Filter blendet Knoten ohne Treffer aus; „Seite zurücksetzen“ wirkt auf den gewählten Knoten.
  TAtlasSettingsPageTree.ForgetTreeState;
  mHost := TForm.CreateNew(nil);
  try
    mPage := TAtlasSettingsPage.Create(mHost);
    mPage.Parent := mHost;
    mPage.HandleNeeded;
    mSettings := TAtlasPluginSettings.Defaults;
    mSettings.ExperimentalEnabled := True;
    PutSetting(mSettings, 'Minimap', True);
    mPage.LoadFrom(mSettings);
    mMinimap := mPage.NodeSheet('editor.minimap');
    mPage.Filter.Choice := 2;
    mPage.Filter.OnChange(mPage.Filter);
    Assert.IsNotNull(TreeNodeOf(mPage, mMinimap), 'Minikarte ist experimentell');
    mPage.Filter.Choice := 0;
    mPage.Filter.OnChange(mPage.Filter);
    // Zurücksetzen auf dem Unterpunkt: nur die Minikarte.
    EditOf(mPage, 'MinimapWidth').Text := '90';
    EditOf(mPage, 'StickyScrollMaxLines').Text := '7';
    mPage.Navigation.OnChange(mPage.Navigation, TreeNodeOf(mPage, mMinimap));
    mPage.ResetPage;
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    Assert.AreEqual(TAtlasOverviewSettings.Defaults.MinimapWidth, TAtlasOverviewSettings.From(mSaved).MinimapWidth,
      'zurückgesetzt');
    Assert.AreEqual(7, TAtlasStructureSettings.From(mSaved).StickyScrollMaxLines, 'anderer Unterpunkt bleibt');
    Assert.IsTrue(mSaved.ExperimentalEnabled);
  finally
    mHost.Free;
    TAtlasSettingsPageTree.ForgetTreeState;
  end;
end;

{ TEditorViewSectionCustomizeTests }

procedure TEditorViewSectionCustomizeTests.Provide(ASection: TAtlasEditorViewSection);
begin
  FSection := ASection;
  FSectionRef := TAtlasSettingsSectionAdapter.Create('atlas.editor', ASection);
  FRegistration := ProvideSection(FSectionRef);
end;

procedure TEditorViewSectionCustomizeTests.TearDown;
begin
  FSection := nil;
  RevokeSection(FRegistration, FSectionRef);
end;

procedure TEditorViewSectionCustomizeTests.CustomizeTakesDialogValues;
var
  mToolbar: TAtlasEditorToolbarValues;
  mCalls: Integer;
  mCustomize: TAtlasToolbarPageCustomize;
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  mCalls := 0;
  mCustomize :=
    function(var AValues: TAtlasToolbarPageValues): Boolean
    begin
      Inc(mCalls);
      AValues.Items := 'Atlas.NavBack';
      AValues.Position := 'inBreadcrumbs';
      Result := True;
    end;
  Provide(TAtlasEditorViewSection.New(mCustomize));
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    FSection.ToolbarCustomizeButton.Click;
    Assert.AreEqual(1, mCalls);
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    mToolbar := TAtlasEditorToolbarSettings.From(mSaved);
    Assert.AreEqual('Atlas.NavBack', mToolbar.EditorToolbarItems);
    Assert.AreEqual('inBreadcrumbs', mToolbar.EditorToolbarPosition);
  finally
    mPage.Free;
  end;
end;

procedure TEditorViewSectionCustomizeTests.CustomizeWithoutDialogDoesNothing;
var
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  Provide(TAtlasEditorViewSection.New(nil));
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    FSection.ToolbarCustomizeButton.Click;
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    Assert.AreEqual(TAtlasEditorToolbarSettings.Defaults.EditorToolbarItems,
      TAtlasEditorToolbarSettings.From(mSaved).EditorToolbarItems);
  finally
    mPage.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TEditorViewSectionTests);
  TDUnitX.RegisterTestFixture(TEditorViewSectionTreeTests);
  TDUnitX.RegisterTestFixture(TEditorViewSectionCustomizeTests);

end.
