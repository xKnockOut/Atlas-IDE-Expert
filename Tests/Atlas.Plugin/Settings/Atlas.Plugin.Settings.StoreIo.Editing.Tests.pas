unit Atlas.Plugin.Settings.StoreIo.Editing.Tests;

// Tests der Einstellungen für Bearbeitungsbefehle im Editor.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.ModuleRules.TestSupport;

type
  /// <summary>Einstellungen der Bearbeitungsbefehle im Editor.</summary>
  [TestFixture]
  TAtlasEditingSettingsTests = class
  private
    /// <summary>Grenzen aller Module, wie im Plugin.</summary>
    FRules: TAllModuleRules;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure MoveLinesOptions;
    /// <summary>Kommentar beim Enter fortsetzen (#696): Vorgaben, Speichern, Laden, Präfix normalisieren.</summary>
    [Test]
    procedure ContinueCommentsOptions;
    /// <summary>Anweisung vervollständigen (#697): Vorgaben, Speichern, Laden, unbekannte Werte.</summary>
    [Test]
    procedure CompleteStatementOptions;
    /// <summary>#43: Befehl „Formatieren“ mit eigenem Kürzel.</summary>
    [Test]
    procedure FormatCodeOptions;
    /// <summary>Einfügen als Delphi-Typen (#2558): Art der Objekte und Kürzel.</summary>
    [Test]
    procedure PasteAsOptions;
    [Test]
    procedure ContinuePatternOptions;
    [Test]
    procedure MultiCursorOptions;
    /// <summary>Mausrad und Rückgängig im Editor (#3412): Vorgaben, Speichern und Laden.</summary>
    [Test]
    procedure WheelAndUndoOptions;
    /// <summary>Code-Vorlagen mit Atlas-Platzhaltern (#2656): Vorgaben an, Speichern und Laden.</summary>
    [Test]
    procedure TemplateScriptsOptions;
    [Test]
    procedure CommandKeysMoveOldMultiCursorDefault;
    /// <summary>Tasten für IDE-Befehle (#3759): Vorgaben an und leer, Speichern und Laden.</summary>
    [Test]
    procedure IdeCommandKeysOptions;
    [Test]
    procedure SmartPasteOptions;
    /// <summary>Blockkommentar umschalten (#703): Vorgaben, Auswahlwerte normalisiert, Speichern und Laden.</summary>
    [Test]
    procedure ToggleBlockCommentOptions;
    /// <summary>Neue Zeile ober- oder unterhalb (#700): Vorgaben, Speichern und Laden.</summary>
    [Test]
    procedure NewLineAroundOptions;
    /// <summary>Umschließung entfernen (#657): Vorgaben, Speichern und Laden, Kürzel normalisiert.</summary>
    [Test]
    procedure UnwrapOptions;
    /// <summary>Methodenrümpfe in Deklarationsreihenfolge (#660): Vorgabe, Werte normalisiert, Speichern und
    /// Laden.</summary>
    [Test]
    procedure MethodPlacementOptions;
    /// <summary>Regionen beim Öffnen (#1814): Vorgabe keep, Werte normalisiert, off gespeichert.</summary>
    [Test]
    procedure RegionFoldsOptions;
    /// <summary>Große Blöcke einklappen (#2795): Vorgabe an ab 15 Zeilen, Grenzen, abschaltbar.</summary>
    [Test]
    procedure BlockFoldsOptions;
    [Test]
    procedure SafeDeleteOptions;
    /// <summary>Markierung beim Tippen umschließen (#672): Vorgaben, Speichern und Laden.</summary>
    [Test]
    procedure WrapSelectionOptions;
    /// <summary>Dateimasken der Suchleiste (#2287): Vorgaben, Speichern und Laden.</summary>
    [Test]
    procedure SearchFileMasksOptions;
    /// <summary>Werte suchen (#2607): Vorgaben, Speichern und Laden.</summary>
    [Test]
    procedure SearchValueOptions;
    /// <summary>Erzeugen-Menü (#719): Vorgaben, Normalisieren, Speichern und Laden.</summary>
    [Test]
    procedure GenerateMenuOptions;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.Plugin.Settings.Contract.Store;

{ TAtlasEditingSettingsTests }

procedure TAtlasEditingSettingsTests.Setup;
begin
  FRules := TAllModuleRules.Create;
end;

procedure TAtlasEditingSettingsTests.TearDown;
begin
  FreeAndNil(FRules);
end;

procedure TAtlasEditingSettingsTests.MoveLinesOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.MoveLines);
  Assert.AreEqual($8026, mSettings.MoveLinesUpKey, 'Alt+↑');
  Assert.AreEqual($8028, mSettings.MoveLinesDownKey, 'Alt+↓');
  Assert.AreEqual($A026, mSettings.DuplicateLinesUpKey, 'Umschalt+Alt+↑');
  Assert.AreEqual($A028, mSettings.DuplicateLinesDownKey, 'Umschalt+Alt+↓');
  mSettings.MoveLines := False;
  mSettings.MoveLinesUpKey := 0;
  mSettings.DuplicateLinesDownKey := $C044;
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(mLoaded.MoveLines);
  Assert.AreEqual(0, mLoaded.MoveLinesUpKey);
  Assert.AreEqual($8028, mLoaded.MoveLinesDownKey);
  Assert.AreEqual($C044, mLoaded.DuplicateLinesDownKey);
  mLoaded.DuplicateLinesUpKey := $20000;
  mLoaded.Normalize;
  Assert.AreEqual($FFFF, mLoaded.DuplicateLinesUpKey);
end;
procedure TAtlasEditingSettingsTests.ContinueCommentsOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(FlagSetting(mSettings, 'ContinueComments'));
  Assert.IsTrue(FlagSetting(mSettings, 'ContinueCommentsLineComments'));
  Assert.IsTrue(FlagSetting(mSettings, 'ContinueCommentsLists'));
  Assert.AreEqual('', TextSetting(mSettings, 'ContinueCommentsBlockPrefix'));
  PutSetting(mSettings, 'ContinueComments', False);
  PutSetting(mSettings, 'ContinueCommentsLists', False);
  PutSetting(mSettings, 'ContinueCommentsBlockPrefix', ' * ');
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(FlagSetting(mLoaded, 'ContinueComments'));
  Assert.IsTrue(FlagSetting(mLoaded, 'ContinueCommentsLineComments'));
  Assert.IsFalse(FlagSetting(mLoaded, 'ContinueCommentsLists'));
  // Leerraum am Rand bleibt.
  Assert.AreEqual(' * ', TextSetting(mLoaded, 'ContinueCommentsBlockPrefix'));
  PutSetting(mLoaded, 'ContinueCommentsBlockPrefix', ' *'#9'1234567890');
  mLoaded.Normalize;
  Assert.AreEqual(' * 12345', TextSetting(mLoaded, 'ContinueCommentsBlockPrefix'));
  PutSetting(mLoaded, 'ContinueCommentsBlockPrefix', '   ');
  mLoaded.Normalize;
  Assert.AreEqual('', TextSetting(mLoaded, 'ContinueCommentsBlockPrefix'));
end;
procedure TAtlasEditingSettingsTests.CompleteStatementOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.CompleteStatement);
  Assert.AreEqual($600D, mSettings.CompleteStatementKey, 'Strg+Umschalt+Enter');
  Assert.AreEqual('multiLine', TextSetting(mSettings, 'CompleteStatementBeginEnd'));
  Assert.AreEqual('finally', TextSetting(mSettings, 'CompleteStatementTryKind'));
  Assert.IsTrue(FlagSetting(mSettings, 'CompleteStatementMethodBody'));
  mSettings.CompleteStatement := False;
  mSettings.CompleteStatementKey := 0;
  PutSetting(mSettings, 'CompleteStatementBeginEnd', 'always');
  PutSetting(mSettings, 'CompleteStatementTryKind', 'ask');
  PutSetting(mSettings, 'CompleteStatementMethodBody', False);
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(mLoaded.CompleteStatement);
  Assert.AreEqual(0, mLoaded.CompleteStatementKey);
  Assert.AreEqual('always', TextSetting(mLoaded, 'CompleteStatementBeginEnd'));
  Assert.AreEqual('ask', TextSetting(mLoaded, 'CompleteStatementTryKind'));
  Assert.IsFalse(FlagSetting(mLoaded, 'CompleteStatementMethodBody'));
  // Unbekannte Werte fallen auf die Vorgabe zurück, Groß-/Kleinschreibung wird angeglichen.
  PutSetting(mLoaded, 'CompleteStatementBeginEnd', 'MULTILINE');
  PutSetting(mLoaded, 'CompleteStatementTryKind', 'irgendwas');
  mLoaded.Normalize;
  Assert.AreEqual('multiLine', TextSetting(mLoaded, 'CompleteStatementBeginEnd'));
  Assert.AreEqual('finally', TextSetting(mLoaded, 'CompleteStatementTryKind'));
end;
procedure TAtlasEditingSettingsTests.PasteAsOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.AreEqual('record', TextSetting(mSettings, 'PasteAsObjectKind'));
  Assert.AreEqual($E056, mSettings.PasteAsKey, 'Strg+Umschalt+Alt+V');
  PutSetting(mSettings, 'PasteAsObjectKind', 'class');
  mSettings.PasteAsKey := 0;
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.AreEqual('class', TextSetting(mLoaded, 'PasteAsObjectKind'));
  Assert.AreEqual(0, mLoaded.PasteAsKey);
  PutSetting(mLoaded, 'PasteAsObjectKind', 'CLASS');
  mLoaded.Normalize;
  Assert.AreEqual('class', TextSetting(mLoaded, 'PasteAsObjectKind'));
  PutSetting(mLoaded, 'PasteAsObjectKind', 'interface');
  mLoaded.PasteAsKey := $1FFFF;
  mLoaded.Normalize;
  Assert.AreEqual('record', TextSetting(mLoaded, 'PasteAsObjectKind'));
  Assert.AreEqual($FFFF, mLoaded.PasteAsKey);
end;
procedure TAtlasEditingSettingsTests.FormatCodeOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.FormatCode);
  Assert.AreEqual($E04C, mSettings.FormatCodeKey, 'Strg+Umschalt+Alt+L');
  mSettings.FormatCode := False;
  mSettings.FormatCodeKey := $C046;
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(mLoaded.FormatCode);
  Assert.AreEqual($C046, mLoaded.FormatCodeKey);
  mLoaded.FormatCodeKey := -5;
  mLoaded.Normalize;
  Assert.AreEqual(0, mLoaded.FormatCodeKey);
end;
procedure TAtlasEditingSettingsTests.ContinuePatternOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(FlagSetting(mSettings, 'ContinuePattern'));
  Assert.AreEqual(2, NumberSetting(mSettings, 'ContinuePatternMinLines'));
  PutSetting(mSettings, 'ContinuePattern', False);
  PutSetting(mSettings, 'ContinuePatternMinLines', 4);
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(FlagSetting(mLoaded, 'ContinuePattern'));
  Assert.AreEqual(4, NumberSetting(mLoaded, 'ContinuePatternMinLines'));
  // Nur 2 bis 5 Zeilen.
  PutSetting(mLoaded, 'ContinuePatternMinLines', 1);
  mLoaded.Normalize;
  Assert.AreEqual(2, NumberSetting(mLoaded, 'ContinuePatternMinLines'));
  PutSetting(mLoaded, 'ContinuePatternMinLines', 9);
  mLoaded.Normalize;
  Assert.AreEqual(5, NumberSetting(mLoaded, 'ContinuePatternMinLines'));
end;
procedure TAtlasEditingSettingsTests.CommandKeysMoveOldMultiCursorDefault;
var
  mStore: IAtlasSettingsStore;
  mLoaded: TAtlasPluginSettings;
begin
  // #2938: Gespeichert vor keys.commands mit der alten Vorgabe Strg+D: Das nächste Vorkommen bekommt Strg+Alt+D.
  mStore := TMemoryStore.Create;
  mStore.WriteInteger('MultiCursorNextKey', $4044);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.AreEqual($C044, mLoaded.MultiCursorNextKey, 'alte Vorgabe umgezogen');
  Assert.AreEqual('Atlas.FindMethod=16452', mLoaded.CommandKeys);
  // Eigene Wahl bleibt.
  mStore := TMemoryStore.Create;
  mStore.WriteInteger('MultiCursorNextKey', $4053);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.AreEqual($4053, mLoaded.MultiCursorNextKey, 'eigene Taste');
  // Mit keys.commands gespeichert: Strg+D für die Mehrfachmarken ist dann bewusst gewählt.
  mStore := TMemoryStore.Create;
  mStore.WriteInteger('MultiCursorNextKey', $4044);
  mStore.WriteString('CommandKeys', '');
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.AreEqual($4044, mLoaded.MultiCursorNextKey, 'bewusst gewählt');
  Assert.AreEqual('', mLoaded.CommandKeys, 'leere Liste bleibt leer');
end;

procedure TAtlasEditingSettingsTests.IdeCommandKeysOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.AssignIdeCommands, 'Vorgabe an');
  Assert.AreEqual('', mSettings.IdeCommandKeys, 'Vorgabe ohne Tasten');
  mSettings.AssignIdeCommands := False;
  mSettings.IdeCommandKeys := 'SaveDesktopCommand=49235';
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(mLoaded.AssignIdeCommands);
  Assert.AreEqual('SaveDesktopCommand=49235', mLoaded.IdeCommandKeys, 'bleibt auch abgeschaltet gespeichert');
end;

procedure TAtlasEditingSettingsTests.TemplateScriptsOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.TemplateScripts);
  Assert.IsTrue(FlagSetting(mSettings, 'TemplateBuiltins'));
  mSettings.TemplateScripts := False;
  PutSetting(mSettings, 'TemplateBuiltins', False);
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(mLoaded.TemplateScripts);
  Assert.IsFalse(FlagSetting(mLoaded, 'TemplateBuiltins'));
end;

procedure TAtlasEditingSettingsTests.WheelAndUndoOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  // #3412: Mausrad an, Strg+Z nur für Textänderungen aus (ändert das gewohnte Verhalten der IDE).
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(FlagSetting(mSettings, 'ShiftWheelHScroll'));
  Assert.IsTrue(FlagSetting(mSettings, 'SelectWhileWheel'));
  Assert.IsFalse(mSettings.UndoSingleStep);
  PutSetting(mSettings, 'ShiftWheelHScroll', False);
  PutSetting(mSettings, 'SelectWhileWheel', False);
  mSettings.UndoSingleStep := True;
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(FlagSetting(mLoaded, 'ShiftWheelHScroll'));
  Assert.IsFalse(FlagSetting(mLoaded, 'SelectWhileWheel'));
  Assert.IsTrue(mLoaded.UndoSingleStep);
end;

procedure TAtlasEditingSettingsTests.MultiCursorOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  // #589: experimentell, also aus; Klick mit Alt; Kürzel Strg+Alt+D (Strg+D hat „Methode suchen“, #2938),
  // Alt+Umschalt+I, Strg+Alt+↑/↓.
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsFalse(mSettings.MultiCursor);
  // #658 ebenso experimentell.
  Assert.IsFalse(mSettings.LinkedEditing);
  Assert.AreEqual('alt', TextSetting(mSettings, 'MultiCursorModifier'));
  Assert.AreEqual($C044, mSettings.MultiCursorNextKey, 'Strg+Alt+D');
  Assert.AreEqual('Atlas.FindMethod=16452', mSettings.CommandKeys, 'Strg+D für „Methode suchen“');
  Assert.AreEqual($4044, mSettings.MultiCursorSkipKey, 'Strg+K, Strg+D');
  Assert.AreEqual($A049, mSettings.MultiCursorLineEndsKey, 'Alt+Umschalt+I');
  Assert.AreEqual($C026, mSettings.MultiCursorAboveKey, 'Strg+Alt+Hoch');
  Assert.AreEqual($C028, mSettings.MultiCursorBelowKey, 'Strg+Alt+Runter');
  mSettings.MultiCursor := True;
  mSettings.LinkedEditing := True;
  PutSetting(mSettings, 'MultiCursorModifier', 'ctrl');
  mSettings.MultiCursorNextKey := 0;
  mSettings.MultiCursorSkipKey := $4053;
  mSettings.MultiCursorLineEndsKey := $C049;
  mSettings.MultiCursorAboveKey := $A026;
  mSettings.MultiCursorBelowKey := $A028;
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsTrue(mLoaded.MultiCursor);
  Assert.IsTrue(mLoaded.LinkedEditing);
  Assert.AreEqual('ctrl', TextSetting(mLoaded, 'MultiCursorModifier'));
  Assert.AreEqual(0, mLoaded.MultiCursorNextKey);
  Assert.AreEqual($4053, mLoaded.MultiCursorSkipKey);
  Assert.AreEqual($C049, mLoaded.MultiCursorLineEndsKey);
  Assert.AreEqual($A026, mLoaded.MultiCursorAboveKey);
  Assert.AreEqual($A028, mLoaded.MultiCursorBelowKey);
  // Unbekannte Taste fällt auf alt zurück; Kürzel bleiben ein Word.
  PutSetting(mLoaded, 'MultiCursorModifier', 'shift');
  mLoaded.MultiCursorBelowKey := $1FFFF;
  mLoaded.Normalize;
  Assert.AreEqual('alt', TextSetting(mLoaded, 'MultiCursorModifier'));
  Assert.AreEqual($FFFF, mLoaded.MultiCursorBelowKey);
  PutSetting(mLoaded, 'MultiCursorModifier', 'CTRL');
  mLoaded.Normalize;
  Assert.AreEqual('ctrl', TextSetting(mLoaded, 'MultiCursorModifier'));
end;
procedure TAtlasEditingSettingsTests.SmartPasteOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  // #515: experimentell, also aus; vier Werte, Unbekanntes fällt auf off zurück.
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.AreEqual('off', mSettings.SmartPaste);
  mSettings.SmartPaste := 'indent';
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.AreEqual('indent', mLoaded.SmartPaste);
  mLoaded.SmartPaste := 'BOTH';
  mLoaded.Normalize;
  Assert.AreEqual('both', mLoaded.SmartPaste);
  mLoaded.SmartPaste := 'immer';
  mLoaded.Normalize;
  Assert.AreEqual('off', mLoaded.SmartPaste);
end;
procedure TAtlasEditingSettingsTests.ToggleBlockCommentOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.ToggleBlockComment);
  Assert.AreEqual($A041, mSettings.ToggleBlockCommentKey, 'Umschalt+Alt+A');
  Assert.AreEqual('braces', mSettings.ToggleBlockCommentStyle);
  Assert.AreEqual('lineComments', mSettings.ToggleBlockCommentFallback);
  Assert.IsFalse(FlagSetting(mSettings, 'ToggleBlockCommentOwnLines'));
  Assert.AreEqual('statement', mSettings.ToggleBlockCommentWithoutSelection);
  mSettings.ToggleBlockComment := False;
  mSettings.ToggleBlockCommentKey := 0;
  mSettings.ToggleBlockCommentStyle := 'parens';
  mSettings.ToggleBlockCommentFallback := 'refuse';
  PutSetting(mSettings, 'ToggleBlockCommentOwnLines', True);
  mSettings.ToggleBlockCommentWithoutSelection := 'line';
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(mLoaded.ToggleBlockComment);
  Assert.AreEqual(0, mLoaded.ToggleBlockCommentKey);
  Assert.AreEqual('parens', mLoaded.ToggleBlockCommentStyle);
  Assert.AreEqual('refuse', mLoaded.ToggleBlockCommentFallback);
  Assert.IsTrue(FlagSetting(mLoaded, 'ToggleBlockCommentOwnLines'));
  Assert.AreEqual('line', mLoaded.ToggleBlockCommentWithoutSelection);
  // Unbekannte Werte fallen auf die Vorgabe zurück.
  mLoaded.ToggleBlockCommentStyle := 'eckig';
  mLoaded.ToggleBlockCommentFallback := '';
  mLoaded.ToggleBlockCommentWithoutSelection := 'block';
  mLoaded.Normalize;
  Assert.AreEqual('braces', mLoaded.ToggleBlockCommentStyle);
  Assert.AreEqual('lineComments', mLoaded.ToggleBlockCommentFallback);
  Assert.AreEqual('statement', mLoaded.ToggleBlockCommentWithoutSelection);
end;
procedure TAtlasEditingSettingsTests.NewLineAroundOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.NewLineAround);
  Assert.AreEqual($200D, mSettings.NewLineBelowKey, 'Umschalt+Enter');
  Assert.AreEqual($C00D, mSettings.NewLineAboveKey, 'Strg+Alt+Enter');
  Assert.IsTrue(FlagSetting(mSettings, 'NewLineAroundStatementAware'));
  mSettings.NewLineAround := False;
  mSettings.NewLineBelowKey := 0;
  mSettings.NewLineAboveKey := $600D;
  PutSetting(mSettings, 'NewLineAroundStatementAware', False);
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(mLoaded.NewLineAround);
  Assert.AreEqual(0, mLoaded.NewLineBelowKey);
  Assert.AreEqual($600D, mLoaded.NewLineAboveKey);
  Assert.IsFalse(FlagSetting(mLoaded, 'NewLineAroundStatementAware'));
  mLoaded.NewLineBelowKey := -5;
  mLoaded.Normalize;
  Assert.AreEqual(0, mLoaded.NewLineBelowKey);
end;
procedure TAtlasEditingSettingsTests.UnwrapOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.Unwrap);
  Assert.AreEqual($602E, mSettings.UnwrapKey, 'Strg+Umschalt+Entf');
  mSettings.Unwrap := False;
  mSettings.UnwrapKey := $402E;
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(mLoaded.Unwrap);
  Assert.AreEqual($402E, mLoaded.UnwrapKey);
  mLoaded.UnwrapKey := $1FFFF;
  mLoaded.Normalize;
  Assert.AreEqual($FFFF, mLoaded.UnwrapKey);
end;
procedure TAtlasEditingSettingsTests.MethodPlacementOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.AreEqual('grouped', mSettings.MethodPlacement, 'Vorgabe gruppiert (#1834)');
  mSettings.MethodPlacement := 'Declaration';
  mSettings.Normalize;
  Assert.AreEqual('declaration', mSettings.MethodPlacement);
  mSettings.MethodPlacement := 'Alphabetical';
  mSettings.Normalize;
  Assert.AreEqual('alphabetical', mSettings.MethodPlacement);
  mSettings.MethodPlacement := 'irgendwie';
  mSettings.Normalize;
  Assert.AreEqual('grouped', mSettings.MethodPlacement, 'Unbekanntes wird zur Vorgabe');
  mSettings.MethodPlacement := 'off';
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.AreEqual('off', mLoaded.MethodPlacement, 'abschaltbar');
end;
procedure TAtlasEditingSettingsTests.RegionFoldsOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.AreEqual('keep', TextSetting(mSettings, 'RegionFolds'));
  PutSetting(mSettings, 'RegionFolds', 'Collapse');
  mSettings.Normalize;
  Assert.AreEqual('collapse', TextSetting(mSettings, 'RegionFolds'));
  PutSetting(mSettings, 'RegionFolds', 'irgendwie');
  mSettings.Normalize;
  Assert.AreEqual('keep', TextSetting(mSettings, 'RegionFolds'), 'Unbekanntes wird zur Vorgabe');
  PutSetting(mSettings, 'RegionFolds', 'off');
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.AreEqual('off', TextSetting(mLoaded, 'RegionFolds'), 'abschaltbar');
end;
procedure TAtlasEditingSettingsTests.BlockFoldsOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(FlagSetting(mSettings, 'BlockFolds'));
  Assert.AreEqual(15, NumberSetting(mSettings, 'BlockFoldsMinLines'));
  PutSetting(mSettings, 'BlockFoldsMinLines', 1);
  mSettings.Normalize;
  Assert.AreEqual(3, NumberSetting(mSettings, 'BlockFoldsMinLines'), 'untere Grenze');
  PutSetting(mSettings, 'BlockFoldsMinLines', 5000);
  mSettings.Normalize;
  Assert.AreEqual(1000, NumberSetting(mSettings, 'BlockFoldsMinLines'), 'obere Grenze');
  PutSetting(mSettings, 'BlockFolds', False);
  PutSetting(mSettings, 'BlockFoldsMinLines', 40);
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(FlagSetting(mLoaded, 'BlockFolds'), 'abschaltbar');
  Assert.AreEqual(40, NumberSetting(mLoaded, 'BlockFoldsMinLines'));
end;
procedure TAtlasEditingSettingsTests.SafeDeleteOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.SafeDelete);
  Assert.AreEqual($802E, mSettings.SafeDeleteKey, 'Alt+Entf');
  mSettings.SafeDelete := False;
  mSettings.SafeDeleteKey := $402E;
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(mLoaded.SafeDelete);
  Assert.AreEqual($402E, mLoaded.SafeDeleteKey);
  mLoaded.SafeDeleteKey := -1;
  mLoaded.Normalize;
  Assert.AreEqual(0, mLoaded.SafeDeleteKey);
end;
procedure TAtlasEditingSettingsTests.WrapSelectionOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(FlagSetting(mSettings, 'WrapSelection'));
  Assert.AreEqual('([{''', TextSetting(mSettings, 'WrapSelectionChars'));
  PutSetting(mSettings, 'WrapSelection', False);
  PutSetting(mSettings, 'WrapSelectionChars', '(<');
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(FlagSetting(mLoaded, 'WrapSelection'));
  Assert.AreEqual('(<', TextSetting(mLoaded, 'WrapSelectionChars'));
end;
procedure TAtlasEditingSettingsTests.SearchFileMasksOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(FlagSetting(mSettings, 'SearchFileMasks'));
  Assert.AreEqual('', TextSetting(mSettings, 'SearchFileMasksDefault'));
  PutSetting(mSettings, 'SearchFileMasks', False);
  PutSetting(mSettings, 'SearchFileMasksDefault', '!Tests\*');
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(FlagSetting(mLoaded, 'SearchFileMasks'));
  Assert.AreEqual('!Tests\*', TextSetting(mLoaded, 'SearchFileMasksDefault'));
end;

procedure TAtlasEditingSettingsTests.SearchValueOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(FlagSetting(mSettings, 'SearchValue'));
  Assert.IsFalse(FlagSetting(mSettings, 'SearchValueSystemColors'));
  Assert.IsTrue(FlagSetting(mSettings, 'SearchHistoryVcs'), '#2289');
  Assert.IsTrue(FlagSetting(mSettings, 'SearchMeaning'), '#2294');
  Assert.IsTrue(FlagSetting(mSettings, 'SearchOutput'), '#2613');
  PutSetting(mSettings, 'SearchValue', False);
  PutSetting(mSettings, 'SearchValueSystemColors', True);
  PutSetting(mSettings, 'SearchHistoryVcs', False);
  PutSetting(mSettings, 'SearchMeaning', False);
  PutSetting(mSettings, 'SearchOutput', False);
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(FlagSetting(mLoaded, 'SearchValue'));
  Assert.IsTrue(FlagSetting(mLoaded, 'SearchValueSystemColors'));
  Assert.IsFalse(FlagSetting(mLoaded, 'SearchHistoryVcs'));
  Assert.IsFalse(FlagSetting(mLoaded, 'SearchMeaning'));
  Assert.IsFalse(FlagSetting(mLoaded, 'SearchOutput'));
end;

procedure TAtlasEditingSettingsTests.GenerateMenuOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.GenerateMenu, 'standardmäßig an');
  Assert.AreEqual($802D, mSettings.GenerateMenuKey, 'Alt+Einfg');
  Assert.AreEqual('generate,surround,templates', mSettings.GenerateMenuGroups);
  Assert.AreEqual('', mSettings.GenerateMenuHidden);
  Assert.IsTrue(mSettings.GenerateMenuRecentFirst);
  Assert.IsTrue(mSettings.GenerateMenuShowCommandNames);
  // Unbekannte Gruppen entfallen, Reihenfolge bleibt; Ausgeblendete ohne Leere und Doppelte.
  mSettings.GenerateMenuGroups := ' Templates; quatsch, generate ';
  mSettings.GenerateMenuHidden := '/json, , /json,tryf';
  mSettings.Normalize;
  Assert.AreEqual('templates,generate', mSettings.GenerateMenuGroups);
  Assert.AreEqual('/json, tryf', mSettings.GenerateMenuHidden);
  mSettings.GenerateMenuGroups := 'nichts';
  mSettings.Normalize;
  Assert.AreEqual('generate,surround,templates', mSettings.GenerateMenuGroups, 'ohne bekannte Gruppe: Vorgabe');
  // Speichern und Laden.
  mSettings.GenerateMenu := False;
  mSettings.GenerateMenuKey := 0;
  mSettings.GenerateMenuGroups := 'surround,generate';
  mSettings.GenerateMenuRecentFirst := False;
  mSettings.GenerateMenuShowCommandNames := False;
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(mLoaded.GenerateMenu, 'abschaltbar');
  Assert.AreEqual(0, mLoaded.GenerateMenuKey, '0 = keine Taste');
  Assert.AreEqual('surround,generate', mLoaded.GenerateMenuGroups);
  Assert.AreEqual('/json, tryf', mLoaded.GenerateMenuHidden);
  Assert.IsFalse(mLoaded.GenerateMenuRecentFirst);
  Assert.IsFalse(mLoaded.GenerateMenuShowCommandNames);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasEditingSettingsTests);

end.
