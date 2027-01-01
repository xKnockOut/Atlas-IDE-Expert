unit Atlas.IDE.Editor.Settings.Hosting.CodeSection.Tests;

// Abschnitt „Editor“, Bearbeiten, des Moduls Editor (#1455): neu zugewiesene Variablen (#712), Typ des Ausdrucks
// (#689), Methodenreihenfolge (#660), Regionen (#1814), Rekursionssymbole (#623), Umschließen (#672), Kommentare
// (#696), Anweisungen (#697), Formatieren (#43), Muster (#671), Einfügemarken (#589) und Einfügen (#515); Laden und
// Speichern über die Seite.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Base.Foundation.SettingsSections,
  Atlas.IDE.Editor.Settings.Hosting.CodeSection,
  Atlas.Plugin.Registration.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TEditorCodeSectionTests = class
  private
    FSection: TAtlasEditorCodeSection;
    FSectionRef: IAtlasSettingsSection;
    FRegistration: IAtlasRegistration;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Unterstreichung, Ausdruckstyp, Methodenreihenfolge, Regionen, Rekursion und Umschließen.</summary>
    [Test]
    procedure MarkersRoundTrip;
    [Test]
    procedure ContinueCommentsRoundTrip;
    [Test]
    procedure CompleteStatementRoundTrip;
    [Test]
    procedure FormatCodeRoundTrip;
    [Test]
    procedure ContinuePatternRoundTrip;
    [Test]
    procedure MultiCursorRoundTrip;
    [Test]
    procedure SmartPasteRoundTrip;
  end;

implementation

uses
  System.Classes,
  Vcl.Menus,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.Reassigned,
  Atlas.IDE.Base.Core.SettingsSection,
  Atlas.IDE.Base.Settings.Hosting.Page,
  Atlas.IDE.Base.Settings.Hosting.Page.TestSupport,
  Atlas.IDE.Editor.ExpressionType.Hosting.Settings,
  Atlas.IDE.Editor.Folds.Hosting.Settings,
  Atlas.IDE.Editor.MultiCursor.Hosting.Settings,
  Atlas.IDE.Editor.Typing.Hosting.Settings;

{ TEditorCodeSectionTests }

procedure TEditorCodeSectionTests.Setup;
begin
  FSection := TAtlasEditorCodeSection.Create;
  FSectionRef := TAtlasSettingsSectionAdapter.Create('atlas.editor', FSection);
  FRegistration := ProvideSection(FSectionRef);
end;

procedure TEditorCodeSectionTests.TearDown;
begin
  FSection := nil;
  RevokeSection(FRegistration, FSectionRef);
end;

/// <summary>Vorgaben und Änderungen der Markierungen; ASection ist der Abschnitt auf APage.</summary>
procedure EditMarkers(APage: TAtlasSettingsPage; ASection: TAtlasEditorCodeSection);
begin
  Assert.IsTrue(CheckOf(APage, 'RecursionMarkers').Checked, 'Rekursionssymbole standardmäßig an (#623)');
  Assert.AreEqual('4', EditOf(APage, 'RecursionMarkersDepth').Text);
  Assert.IsTrue(CheckOf(APage, 'Reassigned').Checked, 'Unterstreichung standardmaessig an (#712)');
  Assert.IsTrue(ASection.ReassignedTargetCheck(TAtlasReassignedTarget.Locals).Checked);
  Assert.IsFalse(ASection.ReassignedTargetCheck(TAtlasReassignedTarget.LoopVars).Checked);
  Assert.IsTrue(ASection.ReassignedTargetCheck(TAtlasReassignedTarget.ValueParams).Checked);
  Assert.IsFalse(ASection.ReassignedTargetCheck(TAtlasReassignedTarget.Fields).Checked);
  Assert.AreEqual(0, ChoiceOf(APage, 'ReassignedStyle').Choice, 'gepunktet');
  Assert.AreEqual('theme', ASection.ReassignedColorEdit.Text);
  Assert.IsTrue(CheckOf(APage, 'ExpressionType').Checked, 'Typ des Ausdrucks standardmaessig an (#689)');
  Assert.IsTrue(CheckOf(APage, 'ExpressionTypeConversions').Checked);
  Assert.IsTrue(CheckOf(APage, 'ExpressionTypeConstValue').Checked);
  Assert.AreEqual(ShortCutToText($6054), EditOf(APage, 'ExpressionTypeKey').Text);
  Assert.AreEqual(0, ChoiceOf(APage, 'MethodPlacement').Choice, 'Methoden wie die Deklaration (#660)');
  Assert.AreEqual(0, ChoiceOf(APage, 'RegionFolds').Choice, 'Regionen unveraendert (#1814)');
  Assert.IsTrue(CheckOf(APage, 'WrapSelection').Checked, 'Umschließen standardmäßig an (#672)');
  Assert.AreEqual('([{''', EditOf(APage, 'WrapSelectionChars').Text);
  EditOf(APage, 'WrapSelectionChars').Text := ' ([<';
  CheckOf(APage, 'RecursionMarkers').Checked := False;
  EditOf(APage, 'RecursionMarkersDepth').Text := '2';
  CheckOf(APage, 'Reassigned').Checked := False;
  ASection.ReassignedTargetCheck(TAtlasReassignedTarget.ValueParams).Checked := False;
  ASection.ReassignedTargetCheck(TAtlasReassignedTarget.VarParams).Checked := True;
  ChoiceOf(APage, 'ReassignedStyle').Choice := 1;
  ASection.ReassignedColorEdit.Text := 'rot';
  CheckOf(APage, 'ExpressionType').Checked := False;
  CheckOf(APage, 'ExpressionTypeConstValue').Checked := False;
  EditOf(APage, 'ExpressionTypeKey').Text := '';
  ChoiceOf(APage, 'MethodPlacement').Choice := 3;
  ChoiceOf(APage, 'RegionFolds').Choice := 1;
end;

/// <summary>Gespeichert: Rekursion, Unterstreichung, Ausdruckstyp, Methodenreihenfolge, Regionen, Umschließen.
/// </summary>
procedure AssertMarkersSaved(const ASaved: TAtlasPluginSettings);
begin
  Assert.IsFalse(ASaved.RecursionMarkers);
  Assert.AreEqual(2, ASaved.RecursionMarkersDepth);
  Assert.IsFalse(ASaved.Reassigned);
  Assert.AreEqual('locals,varParams', ASaved.ReassignedTargets);
  Assert.AreEqual('solid', ASaved.ReassignedStyle);
  Assert.AreEqual('theme', ASaved.ReassignedColor, 'Unlesbares wird theme');
  Assert.IsFalse(ASaved.ExpressionType);
  Assert.IsTrue(TAtlasExpressionTypeSettings.From(ASaved).ExpressionTypeConversions);
  Assert.IsFalse(TAtlasExpressionTypeSettings.From(ASaved).ExpressionTypeConstValue);
  Assert.AreEqual(0, ASaved.ExpressionTypeKey, 'leer = kein Kuerzel');
  Assert.AreEqual('off', ASaved.MethodPlacement, 'Methodenreihenfolge abschaltbar');
  Assert.AreEqual('collapse', TAtlasFoldsSettings.From(ASaved).RegionFolds, 'Regionen beim Oeffnen zuklappen (#1814)');
  Assert.IsTrue(TAtlasMultiCursorSettings.From(ASaved).WrapSelection);
  Assert.AreEqual('([<', TAtlasMultiCursorSettings.From(ASaved).WrapSelectionChars);
end;

procedure TEditorCodeSectionTests.MarkersRoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    EditMarkers(mPage, FSection);
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    AssertMarkersSaved(mSaved);
    mPage.LoadFrom(mSaved);
    Assert.IsFalse(CheckOf(mPage, 'RecursionMarkers').Checked);
    Assert.IsFalse(CheckOf(mPage, 'Reassigned').Checked);
    Assert.IsTrue(FSection.ReassignedTargetCheck(TAtlasReassignedTarget.VarParams).Checked);
    Assert.AreEqual(1, ChoiceOf(mPage, 'ReassignedStyle').Choice);
    Assert.IsFalse(CheckOf(mPage, 'ExpressionType').Checked);
    Assert.IsFalse(CheckOf(mPage, 'ExpressionTypeConstValue').Checked);
    Assert.AreEqual(3, ChoiceOf(mPage, 'MethodPlacement').Choice);
    Assert.AreEqual(1, ChoiceOf(mPage, 'RegionFolds').Choice);
  finally
    mPage.Free;
  end;
end;

procedure TEditorCodeSectionTests.ContinueCommentsRoundTrip;
var
  mTyping: TAtlasTypingValues;
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  // #696: Schalter und Präfix; Leerraum am Rand des Präfixes bleibt.
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    Assert.IsTrue(CheckOf(mPage, 'ContinueComments').Checked);
    Assert.IsTrue(CheckOf(mPage, 'ContinueCommentsLists').Checked);
    Assert.AreEqual('', FSection.ContinueCommentsBlockPrefix.Text);
    CheckOf(mPage, 'ContinueComments').Checked := False;
    CheckOf(mPage, 'ContinueCommentsLists').Checked := False;
    FSection.ContinueCommentsBlockPrefix.Text := ' * ';
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    mTyping := TAtlasTypingSettings.From(mSaved);
    Assert.IsFalse(mTyping.ContinueComments);
    Assert.IsFalse(mTyping.ContinueCommentsLists);
    Assert.IsTrue(mTyping.ContinueCommentsLineComments);
    Assert.AreEqual(' * ', mTyping.ContinueCommentsBlockPrefix);
  finally
    mPage.Free;
  end;
end;

procedure TEditorCodeSectionTests.CompleteStatementRoundTrip;
var
  mTyping: TAtlasTypingValues;
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  // #697: Schalter, Taste und beide Auswahlen.
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    Assert.IsTrue(CheckOf(mPage, 'CompleteStatement').Checked);
    Assert.AreEqual(ShortCutToText(TShortCut($600D)), EditOf(mPage, 'CompleteStatementKey').Text);
    Assert.AreEqual(1, FSection.CompleteStatementBeginEnd.Choice);
    Assert.AreEqual(0, ChoiceOf(mPage, 'CompleteStatementTryKind').Choice);
    CheckOf(mPage, 'CompleteStatement').Checked := False;
    EditOf(mPage, 'CompleteStatementKey').Text := '';
    FSection.CompleteStatementBeginEnd.Choice := 2;
    ChoiceOf(mPage, 'CompleteStatementTryKind').Choice := 2;
    CheckOf(mPage, 'CompleteStatementMethodBody').Checked := False;
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    mTyping := TAtlasTypingSettings.From(mSaved);
    Assert.IsFalse(mSaved.CompleteStatement);
    Assert.AreEqual(0, mSaved.CompleteStatementKey);
    Assert.AreEqual('never', mTyping.CompleteStatementBeginEnd);
    Assert.AreEqual('ask', mTyping.CompleteStatementTryKind);
    Assert.IsFalse(mTyping.CompleteStatementMethodBody);
  finally
    mPage.Free;
  end;
end;

procedure TEditorCodeSectionTests.FormatCodeRoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  // #43: Schalter und Taste.
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    Assert.IsTrue(CheckOf(mPage, 'FormatCode').Checked);
    Assert.AreEqual(ShortCutToText(TShortCut($E04C)), EditOf(mPage, 'FormatCodeKey').Text);
    CheckOf(mPage, 'FormatCode').Checked := False;
    EditOf(mPage, 'FormatCodeKey').Text := '';
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    Assert.IsFalse(mSaved.FormatCode);
    Assert.AreEqual(0, mSaved.FormatCodeKey);
  finally
    mPage.Free;
  end;
end;

procedure TEditorCodeSectionTests.ContinuePatternRoundTrip;
var
  mTyping: TAtlasTypingValues;
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  // #671: Schalter und Mindestzeilen.
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    Assert.IsTrue(CheckOf(mPage, 'ContinuePattern').Checked);
    Assert.AreEqual('2', EditOf(mPage, 'ContinuePatternMinLines').Text);
    CheckOf(mPage, 'ContinuePattern').Checked := False;
    EditOf(mPage, 'ContinuePatternMinLines').Text := '3';
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    mTyping := TAtlasTypingSettings.From(mSaved);
    Assert.IsFalse(mTyping.ContinuePattern);
    Assert.AreEqual(3, mTyping.ContinuePatternMinLines);
  finally
    mPage.Free;
  end;
end;

procedure TEditorCodeSectionTests.MultiCursorRoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  // #589: Schalter, Klicktaste und die fünf Kürzel.
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    Assert.IsFalse(CheckOf(mPage, 'MultiCursor').Checked);
    // #658 steht daneben, ebenfalls experimentell und aus.
    Assert.IsFalse(CheckOf(mPage, 'LinkedEditing').Checked);
    Assert.AreEqual(0, ChoiceOf(mPage, 'MultiCursorModifier').Choice);
    // Strg+Alt+D: Strg+D gehört seit #2938 „Methode suchen …“.
    Assert.AreEqual(ShortCutToText(TShortCut($C044)), EditOf(mPage, 'MultiCursorNextKey').Text);
    Assert.AreEqual(ShortCutToText(TShortCut($4044)), EditOf(mPage, 'MultiCursorSkipKey').Text);
    Assert.AreEqual(ShortCutToText(TShortCut($A049)), EditOf(mPage, 'MultiCursorLineEndsKey').Text);
    Assert.AreEqual(ShortCutToText(TShortCut($C026)), EditOf(mPage, 'MultiCursorAboveKey').Text);
    Assert.AreEqual(ShortCutToText(TShortCut($C028)), EditOf(mPage, 'MultiCursorBelowKey').Text);
    CheckOf(mPage, 'MultiCursor').Checked := True;
    CheckOf(mPage, 'LinkedEditing').Checked := True;
    ChoiceOf(mPage, 'MultiCursorModifier').Choice := 1;
    EditOf(mPage, 'MultiCursorNextKey').Text := '';
    EditOf(mPage, 'MultiCursorSkipKey').Text := ShortCutToText(TShortCut($4053));
    EditOf(mPage, 'MultiCursorLineEndsKey').Text := ShortCutToText(TShortCut($C049));
    EditOf(mPage, 'MultiCursorAboveKey').Text := ShortCutToText(TShortCut($A026));
    EditOf(mPage, 'MultiCursorBelowKey').Text := ShortCutToText(TShortCut($A028));
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    Assert.IsTrue(mSaved.MultiCursor);
    Assert.IsTrue(mSaved.LinkedEditing);
    Assert.AreEqual('ctrl', TAtlasMultiCursorSettings.From(mSaved).MultiCursorModifier);
    Assert.AreEqual(0, mSaved.MultiCursorNextKey);
    Assert.AreEqual($4053, mSaved.MultiCursorSkipKey);
    Assert.AreEqual($C049, mSaved.MultiCursorLineEndsKey);
    Assert.AreEqual($A026, mSaved.MultiCursorAboveKey);
    Assert.AreEqual($A028, mSaved.MultiCursorBelowKey);
  finally
    mPage.Free;
  end;
end;

procedure TEditorCodeSectionTests.SmartPasteRoundTrip;
const
  cValues: array[0..3] of string = ('off', 'uses', 'indent', 'both');
var
  mPage: TAtlasSettingsPage;
  mSettings, mSaved: TAtlasPluginSettings;
  mIndex: Integer;
begin
  // #515: Auswahl mit vier Einträgen, Vorgabe aus.
  mSettings := TAtlasPluginSettings.Defaults;
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(mSettings);
    Assert.AreEqual(0, ChoiceOf(mPage, 'SmartPaste').Choice);
    for mIndex := 0 to High(cValues) do
    begin
      mSettings.SmartPaste := cValues[mIndex];
      mPage.LoadFrom(mSettings);
      Assert.AreEqual(mIndex, ChoiceOf(mPage, 'SmartPaste').Choice);
      mSaved := TAtlasPluginSettings.Defaults;
      mPage.SaveTo(mSaved);
      Assert.AreEqual(cValues[mIndex], mSaved.SmartPaste);
    end;
  finally
    mPage.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TEditorCodeSectionTests);

end.
