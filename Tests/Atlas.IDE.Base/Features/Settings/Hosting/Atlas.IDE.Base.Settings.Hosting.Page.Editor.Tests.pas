unit Atlas.IDE.Base.Settings.Hosting.Page.Editor.Tests;

// Tests der Einstellungsseite: Seiten für Editorbefehle und Leisten.

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Seiten für Editorbefehle und Leisten.</summary>
  [TestFixture]
  TAtlasSettingsPageEditorTests = class
  public
    /// <summary>Erzeugen-Menü (#719) auf dem Reiter Befehle.</summary>
    [Test]
    procedure GenerateMenuRoundTrip;
    /// <summary>Taste „Element ausblenden …“ (#628) und die Einstellungen von Base daneben laden und speichern.
    /// </summary>
    [Test]
    procedure HideElementRoundTrip;
    [Test]
    procedure MethodToggleRoundTrip;
    [Test]
    procedure MoveLinesRoundTrip;
    [Test]
    procedure EditorStatusBarRoundTrip;
    /// <summary>#1122: Kontrollkästchen „Aufrufdiagramm“ liest und schreibt callHierarchy.diagram.</summary>
    [Test]
    procedure CallHierarchyDiagramRoundTrip;
    /// <summary>#898: Vergleichsbasis der Änderungsmarken; ein Branch aus der Datei bleibt erhalten.</summary>
    [Test]
    procedure CompareBaseRoundTrip;
    /// <summary>#1744: Kürzel „Datei jetzt prüfen“ auf der Seite Befehle.</summary>
    [Test]
    procedure CheckFileKeyRoundTrip;
  end;

implementation

uses
  System.Classes,
  System.SysUtils,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Base.Settings.Hosting.Page,
  Vcl.Menus,
  Atlas.IDE.Base.Settings.Hosting.Page.TestSupport,
  Atlas.IDE.Base.Settings.Hosting.Page.Commands,
  Atlas.IDE.Base.Settings.Hosting.Page.EditorCode,
  Atlas.IDE.Base.Settings.Hosting.Page.EditorView;

{ TAtlasSettingsPageEditorTests }

/// <summary>Vorgaben und Änderungen: Taste „Element ausblenden …“, Datenfluss, Austrittspunkte. Was das Modul Editor
/// zeigt (Blockende, Unterstreichung, Ausdruckstyp), testen dessen Abschnitte.</summary>
procedure EditHideElementMarkers(APage: TAtlasSettingsPage);
begin
  Assert.AreEqual(ShortCutToText($40BE), EditOf(APage, 'HideElementKey').Text, 'Strg+.');
  // Datenfluss (#690).
  Assert.IsTrue(CheckOf(APage, 'DataFlow').Checked, 'navigation.dataFlow (#690)');
  Assert.AreEqual('6', EditOf(APage, 'DataFlowMaxDepth').Text);
  Assert.IsFalse(CheckOf(APage, 'DataFlowExcludeTests').Checked);
  CheckOf(APage, 'DataFlow').Checked := False;
  EditOf(APage, 'DataFlowMaxDepth').Text := '9';
  CheckOf(APage, 'DataFlowExcludeTests').Checked := True;
  Assert.IsTrue(CheckOf(APage, 'ExitPoints').Checked, 'Austrittspunkte standardmaessig an (#698)');
  Assert.IsTrue(CheckOf(APage, 'ExitPointsExceptions').Checked);
  Assert.IsTrue(CheckOf(APage, 'ExitPointsLoops').Checked);
  Assert.IsTrue(CheckOf(APage, 'ExitPointsBadge').Checked);
end;
/// <summary>Vorgaben und Änderungen: Blockkommentar und Gliederung.</summary>
procedure EditHideElementSelection(APage: TAtlasSettingsPage);
begin
  // Blockkommentar umschalten (#703).
  Assert.IsTrue(CheckOf(APage, 'ToggleBlockComment').Checked, 'Blockkommentar umschalten standardmäßig an (#703)');
  Assert.AreEqual(ShortCutToText($A041), EditOf(APage, 'ToggleBlockCommentKey').Text);
  Assert.AreEqual(0, APage.Part<TAtlasSettingsCommandsPart>.ToggleBlockCommentStyle.Choice);
  Assert.AreEqual(0, APage.Part<TAtlasSettingsCommandsPart>.ToggleBlockCommentFallback.Choice);
  Assert.IsFalse(CheckOf(APage, 'ToggleBlockCommentOwnLines').Checked);
  Assert.AreEqual(0, APage.Part<TAtlasSettingsCommandsPart>.ToggleBlockCommentScope.Choice);
  APage.Part<TAtlasSettingsCommandsPart>.ToggleBlockCommentStyle.Choice := 1;
  APage.Part<TAtlasSettingsCommandsPart>.ToggleBlockCommentFallback.Choice := 1;
  CheckOf(APage, 'ToggleBlockCommentOwnLines').Checked := True;
  APage.Part<TAtlasSettingsCommandsPart>.ToggleBlockCommentScope.Choice := 1;
  // Ordnung der Gliederung (#2580): Vorgabe Quelltext.
  Assert.AreEqual(0, APage.Part<TAtlasSettingsCommandsPart>.OutlineSort.Choice);
  APage.Part<TAtlasSettingsCommandsPart>.OutlineSort.Choice := 2;
  // Strukturansicht (#2655): Vorgabe „Wenn leer“ (fallback).
  Assert.AreEqual(1, APage.Part<TAtlasSettingsCommandsPart>.OutlineStructureView.Choice);
  APage.Part<TAtlasSettingsCommandsPart>.OutlineStructureView.Choice := 0;
end;
/// <summary>Vorgaben und Änderungen: Zeilen, Umschließung entfernen, Löschen, Fehlertext, Abschalten.</summary>
procedure EditHideElementCommands(APage: TAtlasSettingsPage);
begin
  // Neue Zeile ober- oder unterhalb (#700).
  Assert.IsTrue(CheckOf(APage, 'NewLineAround').Checked, 'Neue Zeile ober-/unterhalb standardmäßig an (#700)');
  Assert.AreEqual(ShortCutToText($200D), EditOf(APage, 'NewLineBelowKey').Text);
  Assert.AreEqual(ShortCutToText($C00D), EditOf(APage, 'NewLineAboveKey').Text);
  Assert.IsTrue(CheckOf(APage, 'NewLineAroundStatementAware').Checked);
  CheckOf(APage, 'NewLineAroundStatementAware').Checked := False;
  // Umschließung entfernen (#657).
  Assert.IsTrue(CheckOf(APage, 'Unwrap').Checked, 'Umschließung entfernen standardmäßig an (#657)');
  Assert.AreEqual(ShortCutToText($602E), EditOf(APage, 'UnwrapKey').Text);
  CheckOf(APage, 'Unwrap').Checked := False;
  // Sicher löschen (#716).
  Assert.IsTrue(CheckOf(APage, 'SafeDelete').Checked, 'Sicher löschen standardmäßig an (#716)');
  Assert.AreEqual(ShortCutToText($802E), EditOf(APage, 'SafeDeleteKey').Text);
  CheckOf(APage, 'SafeDelete').Checked := False;
  // Fehlertext am Zeilenende, Zähler und Sprungtasten (#509).
  Assert.AreEqual(1, APage.Part<TAtlasSettingsEditorCodePart>.InlineDiagnostics.Choice, 'nur Fehler');
  Assert.IsTrue(CheckOf(APage, 'ProblemsStatusCounter').Checked);
  Assert.AreEqual(ShortCutToText($C077), EditOf(APage, 'NextProblemKey').Text);
  CheckOf(APage, 'ExitPoints').Checked := False;
  CheckOf(APage, 'ExitPointsBadge').Checked := False;
  APage.Part<TAtlasSettingsEditorCodePart>.InlineDiagnostics.Choice := 2;
  CheckOf(APage, 'ProblemsStatusCounter').Checked := False;
  EditOf(APage, 'PreviousProblemKey').Text := '';
  EditOf(APage, 'HideElementKey').Text := '';
end;
/// <summary>Gespeichert: Datenfluss und Austrittspunkte.</summary>
procedure AssertHideElementSavedMarkers(const ASaved: TAtlasPluginSettings);
begin
  Assert.IsFalse(ASaved.DataFlow);
  Assert.AreEqual(9, ASaved.DataFlowMaxDepth);
  Assert.IsTrue(ASaved.DataFlowExcludeTests);
  Assert.IsFalse(ASaved.ExitPoints);
  Assert.IsTrue(ASaved.ExitPointsExceptions);
  Assert.IsTrue(ASaved.ExitPointsLoops);
  Assert.IsFalse(ASaved.ExitPointsBadge);
end;
/// <summary>Gespeichert: Blockkommentar, Zeilen, Umschließung entfernen, Löschen, Fehlertext.</summary>
procedure AssertHideElementSavedEditing(const ASaved: TAtlasPluginSettings);
begin
  Assert.IsTrue(ASaved.ToggleBlockComment);
  Assert.AreEqual($A041, ASaved.ToggleBlockCommentKey);
  Assert.AreEqual('parens', ASaved.ToggleBlockCommentStyle);
  Assert.AreEqual('refuse', ASaved.ToggleBlockCommentFallback);
  Assert.IsTrue(FlagSetting(ASaved, 'ToggleBlockCommentOwnLines'));
  Assert.AreEqual('line', ASaved.ToggleBlockCommentWithoutSelection);
  Assert.IsTrue(ASaved.NewLineAround);
  Assert.AreEqual($200D, ASaved.NewLineBelowKey);
  Assert.AreEqual($C00D, ASaved.NewLineAboveKey);
  Assert.IsFalse(FlagSetting(ASaved, 'NewLineAroundStatementAware'));
  Assert.IsFalse(ASaved.Unwrap);
  Assert.AreEqual($602E, ASaved.UnwrapKey);
  Assert.IsFalse(ASaved.SafeDelete);
  Assert.AreEqual($802E, ASaved.SafeDeleteKey);
  Assert.AreEqual('errorsAndWarnings', ASaved.InlineDiagnostics);
  Assert.IsFalse(ASaved.ProblemsStatusCounter);
  Assert.AreEqual($C077, ASaved.NextProblemKey);
  Assert.AreEqual(0, ASaved.PreviousProblemKey);
  Assert.AreEqual(0, ASaved.HideElementKey, 'leer = keine Taste');
end;
/// <summary>Seite nach erneutem Laden.</summary>
procedure AssertHideElementReloaded(APage: TAtlasSettingsPage);
begin
  Assert.IsFalse(CheckOf(APage, 'ExitPoints').Checked);
  Assert.IsFalse(CheckOf(APage, 'ExitPointsBadge').Checked);
  Assert.AreEqual(1, APage.Part<TAtlasSettingsCommandsPart>.ToggleBlockCommentScope.Choice);
  Assert.AreEqual(2, APage.Part<TAtlasSettingsCommandsPart>.OutlineSort.Choice);
  Assert.AreEqual(0, APage.Part<TAtlasSettingsCommandsPart>.OutlineStructureView.Choice);
  Assert.AreEqual(2, APage.Part<TAtlasSettingsEditorCodePart>.InlineDiagnostics.Choice);
  Assert.AreEqual('', EditOf(APage, 'HideElementKey').Text);
end;
procedure TAtlasSettingsPageEditorTests.GenerateMenuRoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    Assert.IsTrue(CheckOf(mPage, 'GenerateMenu').Checked, 'standardmäßig an');
    Assert.AreEqual(ShortCutToText($802D), EditOf(mPage, 'GenerateMenuKey').Text, 'Alt+Einfg');
    Assert.AreEqual('generate,surround,templates', EditOf(mPage, 'GenerateMenuGroups').Text);
    Assert.AreEqual('', EditOf(mPage, 'GenerateMenuHidden').Text);
    Assert.IsTrue(CheckOf(mPage, 'GenerateMenuRecentFirst').Checked);
    Assert.IsTrue(CheckOf(mPage, 'GenerateMenuShowCommandNames').Checked);
    CheckOf(mPage, 'GenerateMenu').Checked := False;
    EditOf(mPage, 'GenerateMenuKey').Text := '';
    EditOf(mPage, 'GenerateMenuGroups').Text := 'templates';
    EditOf(mPage, 'GenerateMenuHidden').Text := '/json';
    CheckOf(mPage, 'GenerateMenuRecentFirst').Checked := False;
    CheckOf(mPage, 'GenerateMenuShowCommandNames').Checked := False;
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    Assert.IsFalse(mSaved.GenerateMenu, 'abschaltbar');
    Assert.AreEqual(0, mSaved.GenerateMenuKey, 'leer = keine Taste');
    Assert.AreEqual('templates', mSaved.GenerateMenuGroups);
    Assert.AreEqual('/json', mSaved.GenerateMenuHidden);
    Assert.IsFalse(mSaved.GenerateMenuRecentFirst);
    Assert.IsFalse(mSaved.GenerateMenuShowCommandNames);
    mPage.LoadFrom(mSaved);
    Assert.IsFalse(CheckOf(mPage, 'GenerateMenu').Checked);
    Assert.AreEqual('/json', EditOf(mPage, 'GenerateMenuHidden').Text);
  finally
    mPage.Free;
  end;
end;
procedure TAtlasSettingsPageEditorTests.HideElementRoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    EditHideElementMarkers(mPage);
    EditHideElementSelection(mPage);
    EditHideElementCommands(mPage);
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    AssertHideElementSavedMarkers(mSaved);
    AssertHideElementSavedEditing(mSaved);
    mPage.LoadFrom(mSaved);
    AssertHideElementReloaded(mPage);
  finally
    mPage.Free;
  end;
end;
procedure TAtlasSettingsPageEditorTests.MethodToggleRoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSettings, mSaved: TAtlasPluginSettings;
begin
  // #775: Schalter und beide Tasten; leeres Feld = keine Taste.
  mSettings := TAtlasPluginSettings.Defaults;
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(mSettings);
    Assert.IsTrue(CheckOf(mPage, 'MethodToggle').Checked);
    Assert.AreEqual(ShortCutToText(TShortCut($6026)), EditOf(mPage, 'MethodToggleUpKey').Text);
    Assert.AreEqual(ShortCutToText(TShortCut($6028)), EditOf(mPage, 'MethodToggleDownKey').Text);
    CheckOf(mPage, 'MethodToggle').Checked := False;
    EditOf(mPage, 'MethodToggleUpKey').Text := '';
    EditOf(mPage, 'MethodToggleDownKey').Text := ShortCutToText(TShortCut($C044));
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    Assert.IsFalse(mSaved.MethodToggle);
    Assert.AreEqual(0, mSaved.MethodToggleUpKey);
    Assert.AreEqual($C044, mSaved.MethodToggleDownKey);
  finally
    mPage.Free;
  end;
end;
procedure TAtlasSettingsPageEditorTests.MoveLinesRoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSettings, mSaved: TAtlasPluginSettings;
begin
  // #634: Schalter und Tasten; leeres Feld = keine Taste.
  mSettings := TAtlasPluginSettings.Defaults;
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(mSettings);
    Assert.IsTrue(CheckOf(mPage, 'MoveLines').Checked);
    Assert.AreEqual(ShortCutToText(TShortCut($8026)), EditOf(mPage, 'MoveLinesUpKey').Text);
    Assert.AreEqual(ShortCutToText(TShortCut($A028)), EditOf(mPage, 'DuplicateLinesDownKey').Text);
    CheckOf(mPage, 'MoveLines').Checked := False;
    EditOf(mPage, 'MoveLinesUpKey').Text := '';
    EditOf(mPage, 'DuplicateLinesDownKey').Text := ShortCutToText(TShortCut($C044));
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    Assert.IsFalse(mSaved.MoveLines);
    Assert.AreEqual(0, mSaved.MoveLinesUpKey);
    Assert.AreEqual($8028, mSaved.MoveLinesDownKey);
    Assert.AreEqual($C044, mSaved.DuplicateLinesDownKey);
  finally
    mPage.Free;
  end;
end;
procedure TAtlasSettingsPageEditorTests.EditorStatusBarRoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSettings, mSaved: TAtlasPluginSettings;
begin
  // #1155: Schalter und Elemente als Text; beim Speichern bereinigt (unbekannte weg, doppelte einmal).
  mSettings := TAtlasPluginSettings.Defaults;
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(mSettings);
    Assert.AreEqual('status,findings,liveCheck,method',
      mPage.Part<TAtlasSettingsEditorViewPart>.EditorStatusBarItemsEdit.Text);
    mPage.Part<TAtlasSettingsEditorViewPart>.EditorStatusBarItemsEdit.Text := ' method , foo, status, method ';
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    Assert.AreEqual('method,status', mSaved.EditorStatusBarItems);
    Assert.IsTrue(mSaved.EditorStatusBar);
  finally
    mPage.Free;
  end;
end;
procedure TAtlasSettingsPageEditorTests.CallHierarchyDiagramRoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSettings, mSaved: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.CallHierarchyDiagram := False;
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(mSettings);
    mSaved := TAtlasPluginSettings.Defaults;
    Assert.IsTrue(mSaved.CallHierarchyDiagram);
    mPage.SaveTo(mSaved);
    Assert.IsFalse(mSaved.CallHierarchyDiagram, 'aus bleibt aus');
    mSettings.CallHierarchyDiagram := True;
    mPage.LoadFrom(mSettings);
    mPage.SaveTo(mSaved);
    Assert.IsTrue(mSaved.CallHierarchyDiagram, 'an bleibt an');
  finally
    mPage.Free;
  end;
end;
procedure TAtlasSettingsPageEditorTests.CompareBaseRoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSettings, mSaved: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.GitGutterBase := 'branch:develop';
  PutSetting(mSettings, 'ShelveHunks', False);
  PutSetting(mSettings, 'GitInlineDiff', False);
  PutSetting(mSettings, 'GitStageHunks', False);
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(mSettings);
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    Assert.AreEqual('branch:develop', mSaved.GitGutterBase, 'unverändert');
    Assert.IsFalse(FlagSetting(mSaved, 'ShelveHunks'));
    Assert.IsFalse(FlagSetting(mSaved, 'GitInlineDiff'));
    Assert.IsFalse(FlagSetting(mSaved, 'GitStageHunks'));
    mPage.Part<TAtlasSettingsEditorViewPart>.GitGutterBase.Choice := 2;
    mPage.SaveTo(mSaved);
    Assert.AreEqual('branchPoint', mSaved.GitGutterBase);
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    Assert.AreEqual(0, mPage.Part<TAtlasSettingsEditorViewPart>.GitGutterBase.Choice, 'Arbeitskopie');
  finally
    mPage.Free;
  end;
end;
procedure TAtlasSettingsPageEditorTests.CheckFileKeyRoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    Assert.AreEqual(ShortCutToText(TShortCut($E050)), EditOf(mPage, 'CheckFileKey').Text, 'Strg+Umschalt+Alt+P');
    EditOf(mPage, 'CheckFileKey').Text := ShortCutToText(TShortCut($C04D));
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    Assert.AreEqual($C04D, mSaved.CheckFileKey, 'Strg+Alt+M');
    EditOf(mPage, 'CheckFileKey').Text := '';
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    Assert.AreEqual(0, mSaved.CheckFileKey, 'leer = keine Taste');
  finally
    mPage.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSettingsPageEditorTests);

end.
