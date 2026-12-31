/// <summary>Reiter „Editorbefehle“: Tasten, Blockkommentar, Kontextmenü des Editors und Gegenstück.</summary>
/// <remarks>
/// Reiter „Editorbefehle“ (#399): Tasten der Befehle und Blockkommentar (#703),
/// Untermenü Atlas im Kontextmenü des Editors (#2102), Gegenstück (#2564).</remarks>
unit Atlas.IDE.Base.Settings.Hosting.Page.Commands;

interface

uses
  Vcl.StdCtrls,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.ContextMenuGroups,
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.IDE.Base.Settings.Hosting.Page.Host;

type
  /// <summary>Reiter „Editorbefehle“ (#399): Tasten der Befehle und Blockkommentar (#703).</summary>
  TAtlasSettingsCommandsPart = class(TAtlasSettingsPagePart)
  private
    FToggleBlockCommentStyle: TAtlasChoiceBox;
    FToggleBlockCommentFallback: TAtlasChoiceBox;
    FToggleBlockCommentScope: TAtlasChoiceBox;
    /// <summary>Ordnung der Gliederung (#2580, outline.sort).</summary>
    FOutlineSort: TAtlasChoiceBox;
    /// <summary>Atlas-Gliederung in der Strukturansicht (#2655, outline.structureView).</summary>
    FOutlineStructureView: TAtlasChoiceBox;
    /// <summary>Gegenstück rechts oder unten (#2564).</summary>
    FCounterpartPosition: TAtlasChoiceBox;
    /// <summary>Gezeigte Untermenüs im Kontextmenü Atlas des Editors (#2102), je Gruppe ein Häkchen.</summary>
    FContextGroups: array[TAtlasContextMenuGroup] of TCheckBox;
    /// <summary>Baut den Abschnitt zum Untermenü Atlas im Kontextmenü des Editors.</summary>
    procedure BuildContextMenu;
    /// <summary>Gliederung (#537): Fenster, Ordnung, Strukturansicht (#2655).</summary>
    procedure BuildOutline;
  public
    /// <summary>Baut den ersten Teil des Reiters: Tasten der Befehle.</summary>
    procedure Build;
    /// <summary>Baut den zweiten Teil des Reiters: Definition einblenden und weitere.</summary>
    procedure Build2;
    procedure Load(const ASettings: TAtlasPluginSettings); override;
    procedure Save(var ASettings: TAtlasPluginSettings); override;
    procedure BindMarks; override;
    /// <summary>Stil des Blockkommentars.</summary>
    property ToggleBlockCommentStyle: TAtlasChoiceBox read FToggleBlockCommentStyle;
    /// <summary>Ausweichstil des Blockkommentars.</summary>
    property ToggleBlockCommentFallback: TAtlasChoiceBox read FToggleBlockCommentFallback;
    /// <summary>Bereich des Blockkommentars.</summary>
    property ToggleBlockCommentScope: TAtlasChoiceBox read FToggleBlockCommentScope;
    /// <summary>Sortierung der Gliederung.</summary>
    property OutlineSort: TAtlasChoiceBox read FOutlineSort;
    /// <summary>Strukturansicht der Gliederung.</summary>
    property OutlineStructureView: TAtlasChoiceBox read FOutlineStructureView;
    /// <summary>Lage des Gegenstücks.</summary>
    property CounterpartPosition: TAtlasChoiceBox read FCounterpartPosition;
  end;

implementation

uses
  System.Math,
  System.StrUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Base.Settings.Hosting.Texts;

const
  /// <summary>Werte von outline.sort in der Reihenfolge der Auswahl.</summary>
  cOutlineSortValues: array[0..2] of string = ('source', 'alphabetical', 'calls');
  /// <summary>Werte von outline.structureView in der Reihenfolge der Auswahl.</summary>
  cStructureViewValues: array[0..2] of string = ('replace', 'fallback', 'off');
  /// <summary>Wahl für fallback, den Standard.</summary>
  cStructureViewDefault = 1;

{ TAtlasSettingsCommandsPart }

procedure TAtlasSettingsCommandsPart.Load(const ASettings: TAtlasPluginSettings);
var
  mGroup: TAtlasContextMenuGroup;
  mGroups: TAtlasContextMenuGroups;
begin
  mGroups := TAtlasContextMenuGroupNames.Parse(ASettings.EditorContextMenuGroups);
  for mGroup := Low(TAtlasContextMenuGroup) to High(TAtlasContextMenuGroup) do
  begin
    FContextGroups[mGroup].Checked := mGroup in mGroups;
  end;
  FToggleBlockCommentStyle.Choice := Max(0, IndexText(ASettings.ToggleBlockCommentStyle, ['braces', 'parens']));
  FToggleBlockCommentFallback.Choice := Max(0, IndexText(ASettings.ToggleBlockCommentFallback,
    ['lineComments', 'refuse']));
  FToggleBlockCommentScope.Choice := Max(0, IndexText(ASettings.ToggleBlockCommentWithoutSelection,
    ['statement', 'line']));
  FOutlineSort.Choice := Max(0, IndexText(ASettings.OutlineSort, cOutlineSortValues));
  FOutlineStructureView.Choice := IndexText(ASettings.OutlineStructureView, cStructureViewValues);
  if FOutlineStructureView.Choice < 0 then
  begin
    FOutlineStructureView.Choice := cStructureViewDefault;
  end;
  FCounterpartPosition.Choice := Max(0, IndexText(ASettings.CounterpartPosition, ['right', 'bottom']));
end;

procedure TAtlasSettingsCommandsPart.Save(var ASettings: TAtlasPluginSettings);
var
  mGroup: TAtlasContextMenuGroup;
  mGroups: TAtlasContextMenuGroups;
begin
  mGroups := [];
  for mGroup := Low(TAtlasContextMenuGroup) to High(TAtlasContextMenuGroup) do
  begin
    if FContextGroups[mGroup].Checked then
    begin
      Include(mGroups, mGroup);
    end;
  end;
  ASettings.EditorContextMenuGroups := TAtlasContextMenuGroupNames.Text(mGroups);
  ASettings.ToggleBlockCommentStyle := 'braces';
  if FToggleBlockCommentStyle.Choice = 1 then
  begin
    ASettings.ToggleBlockCommentStyle := 'parens';
  end;
  ASettings.ToggleBlockCommentFallback := 'lineComments';
  if FToggleBlockCommentFallback.Choice = 1 then
  begin
    ASettings.ToggleBlockCommentFallback := 'refuse';
  end;
  ASettings.ToggleBlockCommentWithoutSelection := 'statement';
  if FToggleBlockCommentScope.Choice = 1 then
  begin
    ASettings.ToggleBlockCommentWithoutSelection := 'line';
  end;
  ASettings.OutlineSort := cOutlineSortValues[EnsureRange(FOutlineSort.Choice, 0, High(cOutlineSortValues))];
  ASettings.OutlineStructureView := cStructureViewValues[EnsureRange(FOutlineStructureView.Choice, 0,
    High(cStructureViewValues))];
  ASettings.CounterpartPosition := 'right';
  if FCounterpartPosition.Choice = 1 then
  begin
    ASettings.CounterpartPosition := 'bottom';
  end;
end;

procedure TAtlasSettingsCommandsPart.BindMarks;
var
  mGroup: TAtlasContextMenuGroup;
begin
  for mGroup := Low(TAtlasContextMenuGroup) to High(TAtlasContextMenuGroup) do
  begin
    FPage.Marks.Bind(FContextGroups[mGroup], ['EditorContextMenuGroups']);
  end;
  FPage.Marks.Bind(FToggleBlockCommentStyle, ['ToggleBlockCommentStyle']);
  FPage.Marks.Bind(FToggleBlockCommentFallback, ['ToggleBlockCommentFallback']);
  FPage.Marks.Bind(FToggleBlockCommentScope, ['ToggleBlockCommentWithoutSelection']);
  FPage.Marks.Bind(FOutlineSort, ['OutlineSort']);
  FPage.Marks.Bind(FOutlineStructureView, ['OutlineStructureView']);
  FPage.Marks.Bind(FCounterpartPosition, ['CounterpartPosition']);
end;

procedure TAtlasSettingsCommandsPart.BuildContextMenu;
const
  // Eine Zeile Text über den Häkchen der Untermenüs.
  cGroupsLabelHeight = 20;
  cTexts: array[TAtlasContextMenuGroup] of TAtlasSettingsTextId = (TAtlasSettingsTextId.SettingsContextGroupNavigation,
    TAtlasSettingsTextId.SettingsContextGroupEdit, TAtlasSettingsTextId.SettingsContextGroupAnalysis,
    TAtlasSettingsTextId.SettingsContextGroupFindings, TAtlasSettingsTextId.SettingsContextGroupDebug,
    TAtlasSettingsTextId.SettingsContextGroupTests, TAtlasSettingsTextId.SettingsContextGroupNotes);
var
  mGroup: TAtlasContextMenuGroup;
begin
  // Untermenü Atlas im Kontextmenü des Editors (#2102): nur Passendes und je Untermenü ein Häkchen.
  BindCheck('EditorContextMenuContextual',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsEditorContextMenuContextual)));
  AddWrappedLabel(cGroupsLabelHeight, TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsEditorContextMenuGroups));
  for mGroup := Low(TAtlasContextMenuGroup) to High(TAtlasContextMenuGroup) do
  begin
    FContextGroups[mGroup] := AddCheck(TAtlasSettingsStrings.Text(cTexts[mGroup]));
  end;
  // Hauptmenü Atlas: Debuggen und Haltepunkte nur mit offenem Projekt.
  BindCheck('AtlasMenuContextual',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsAtlasMenuContextual)));
  // Ansicht › Atlas: alle andockbaren Atlas-Fenster.
  BindCheck('AtlasViewMenu', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsAtlasViewMenu)));
end;

procedure TAtlasSettingsCommandsPart.Build;
begin
  // Editorbefehle (#399): ein Vorrang für alle.
  AddSheet(TAtlasSettingsTextId.SettingsTabCommands);
  BindKey('ActionsKey', AddKey(TAtlasStrings.Text(TAtlasTextId.EditorActions)));
  BindKey('ExpandKey', AddKey(TAtlasStrings.Text(TAtlasTextId.EditorExpand)));
  BindKey('ShrinkKey', AddKey(TAtlasStrings.Text(TAtlasTextId.EditorShrink)));
  BindKey('ImplementationKey', AddKey(TAtlasStrings.Text(TAtlasTextId.MenuImplementations)));
  BindKey('TypeDefinitionKey', AddKey(TAtlasStrings.Text(TAtlasTextId.EditorTypeDefinition)));
  // Deklaration ⇄ Implementierung (#775); aus: Klassennavigation der IDE.
  BindCheck('MethodToggle', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsMethodToggle)));
  BindKey('MethodToggleUpKey', AddKey(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsMethodToggleUp)));
  BindKey('MethodToggleDownKey', AddKey(TAtlasStrings.Text(TAtlasTextId.SettingsMethodToggleDown)));
  // Sprung zum Gegenstück (#635); aus: beide Tasten bleiben frei.
  BindCheck('JumpToMatch', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsJumpToMatch)));
  BindKey('JumpToMatchKey', AddKey(TAtlasStrings.Text(TAtlasTextId.JumpToMatchCommand)));
  BindKey('JumpToMatchSelectKey', AddKey(TAtlasStrings.Text(TAtlasTextId.JumpToMatchSelectCommand)));
  // Zeilen verschieben und duplizieren (#634); aus: die Tasten bleiben der IDE.
  BindCheck('MoveLines', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsMoveLines)));
  BindKey('MoveLinesUpKey', AddKey(TAtlasStrings.Text(TAtlasTextId.MoveLinesUpCommand)));
  BindKey('MoveLinesDownKey', AddKey(TAtlasStrings.Text(TAtlasTextId.MoveLinesDownCommand)));
  BindKey('DuplicateLinesUpKey', AddKey(TAtlasStrings.Text(TAtlasTextId.DuplicateLinesUpCommand)));
  BindKey('DuplicateLinesDownKey', AddKey(TAtlasStrings.Text(TAtlasTextId.DuplicateLinesDownCommand)));
  // Blockkommentar umschalten (#703).
  BindCheck('ToggleBlockComment',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsToggleBlockComment)));
  BindKey('ToggleBlockCommentKey', AddKey(TAtlasStrings.Text(TAtlasTextId.ToggleBlockCommentCommand)));
  FToggleBlockCommentStyle := AddChoice(TAtlasSettingsStrings.Text(
    TAtlasSettingsTextId.SettingsToggleBlockCommentStyle),
    [TAtlasSettingsStrings.Text(TAtlasSettingsTextId.ToggleBlockCommentBraces),
    TAtlasSettingsStrings.Text(TAtlasSettingsTextId.ToggleBlockCommentParens)]);
  FToggleBlockCommentFallback := AddChoice(TAtlasSettingsStrings.Text(
    TAtlasSettingsTextId.SettingsToggleBlockCommentFallback),
    [TAtlasSettingsStrings.Text(TAtlasSettingsTextId.ToggleBlockCommentLineComments),
    TAtlasSettingsStrings.Text(TAtlasSettingsTextId.ToggleBlockCommentRefuse)]);
  BindCheck('ToggleBlockCommentOwnLines',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsToggleBlockCommentOwnLines)));
  FToggleBlockCommentScope := AddChoice(TAtlasSettingsStrings.Text(
    TAtlasSettingsTextId.SettingsToggleBlockCommentScope),
    [TAtlasSettingsStrings.Text(TAtlasSettingsTextId.ToggleBlockCommentStatement),
    TAtlasSettingsStrings.Text(TAtlasSettingsTextId.ToggleBlockCommentLine)]);
  // Neue Zeile ober- oder unterhalb (#700).
  BindCheck('NewLineAround', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsNewLineAround)));
  BindKey('NewLineBelowKey', AddKey(TAtlasStrings.Text(TAtlasTextId.NewLineBelowCommand)));
  BindKey('NewLineAboveKey', AddKey(TAtlasStrings.Text(TAtlasTextId.NewLineAboveCommand)));
  BindCheck('NewLineAroundStatementAware',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsNewLineAroundStatementAware)));
  // Umschließung entfernen (#657).
  BindCheck('Unwrap', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsUnwrap)));
  BindKey('UnwrapKey', AddKey(TAtlasStrings.Text(TAtlasTextId.UnwrapCommand)));
  // Sicher löschen (#716).
  BindCheck('SafeDelete', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsSafeDelete)));
  BindKey('SafeDeleteKey', AddKey(TAtlasStrings.Text(TAtlasTextId.SafeDeleteCommand)));
  BindKey('TestUnitKey', AddKey(TAtlasStrings.Text(TAtlasTextId.EditorTestUnit)));
  // Abschnittssprünge der Editorleiste (#1101), auch ohne die Leiste.
  BindKey('GotoInterfaceKey', AddKey(TAtlasStrings.Text(TAtlasTextId.GotoInterfaceCommand)));
  BindKey('GotoImplementationKey', AddKey(TAtlasStrings.Text(TAtlasTextId.GotoImplementationCommand)));
  // Navigationsverlauf über Dateien (#504).
  BindCheck('NavHistory', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsNavHistory)));
  BindKey('NavBackKey', AddKey(TAtlasStrings.Text(TAtlasTextId.NavBackCommand)));
  BindKey('NavForwardKey', AddKey(TAtlasStrings.Text(TAtlasTextId.NavForwardCommand)));
  BindKey('LastEditKey', AddKey(TAtlasStrings.Text(TAtlasTextId.NavLastEditCommand)));
end;

procedure TAtlasSettingsCommandsPart.BuildOutline;
begin
  BindCheck('Outline', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsOutline)));
  FOutlineSort := AddChoice(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsOutlineSort),
    [TAtlasSettingsStrings.Text(TAtlasSettingsTextId.OutlineSortSource),
    TAtlasSettingsStrings.Text(TAtlasSettingsTextId.OutlineSortAlphabetical),
    TAtlasSettingsStrings.Text(TAtlasSettingsTextId.OutlineSortCalls)]);
  BindCheck('OutlineFollowCursor',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsOutlineFollowCursor)));
  BindCheck('OutlineConditions', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsOutlineConditions)));
  BindCheck('OutlineInherited', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsOutlineInherited)));
  BindCheck('OutlineDragMembers',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsOutlineDragMembers)));
  BindCheck('OutlineChangeMarks',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsOutlineChangeMarks)));
  FOutlineStructureView := AddChoice(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsOutlineStructureView),
    [TAtlasSettingsStrings.Text(TAtlasSettingsTextId.StructureViewReplace),
    TAtlasSettingsStrings.Text(TAtlasSettingsTextId.StructureViewFallback),
    TAtlasSettingsStrings.Text(TAtlasSettingsTextId.StructureViewOff)]);
  BindCheck('OutlineStructureViewFindings',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsOutlineStructureViewFindings)));
end;

procedure TAtlasSettingsCommandsPart.Build2;
begin
  // Definition und Referenzen einblenden (#505).
  BindCheck('Peek', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsPeek)));
  BindText('PeekHeightLines', AddNumber(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsPeekHeight)));
  BindCheck('PeekShowImplementation',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsPeekImplementation)));
  BindKey('PeekDefinitionKey', AddKey(TAtlasStrings.Text(TAtlasTextId.PeekDefinitionCommand)));
  BindKey('PeekReferencesKey', AddKey(TAtlasStrings.Text(TAtlasTextId.PeekReferencesCommand)));
  // Gegenstück neben dem Editor (#2564).
  BindKey('CounterpartViewKey', AddKey(TAtlasStrings.Text(TAtlasTextId.CounterpartViewCommand)));
  FCounterpartPosition := AddChoice(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsCounterpartPosition),
    [TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsCounterpartRight),
    TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsCounterpartBottom)]);
  BindText('CounterpartWidth', AddNumber(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsCounterpartWidth)));
  // Treffersicherheit der Verwendungen (#1119).
  BindCheck('ReferencesInferred',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsReferencesInferred)));
  BindCheck('ReferencesTextMatches',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsReferencesTextMatches)));
  // Zugriffsart der Verwendungen (#2994).
  BindCheck('ReferencesAccess',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsReferencesAccess)));
  // Auswirkungsanalyse (#1120).
  BindCheck('Impact', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsImpact)));
  BindText('ImpactDepth', AddNumber(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsImpactDepth)));
  // Datenfluss im Ergebnisfenster (#690).
  BindCheck('DataFlow', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsDataFlow)));
  BindText('DataFlowMaxDepth', AddNumber(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsDataFlowMaxDepth)));
  BindCheck('DataFlowExcludeTests',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsDataFlowExcludeTests)));
  BuildOutline;
  // „Element ausblenden …“ am gezeichneten Element (#628).
  BindKey('HideElementKey', AddKey(TAtlasStrings.Text(TAtlasTextId.HideElementCommand)));
  // Nächster/vorheriger Befund (#509).
  BindKey('NextProblemKey', AddKey(TAtlasStrings.Text(TAtlasTextId.ProblemNextCommand)));
  BindKey('PreviousProblemKey', AddKey(TAtlasStrings.Text(TAtlasTextId.ProblemPreviousCommand)));
  // Fenster „Atlas-Prüfung“ (#909).
  BindKey('ProblemsWindowKey', AddKey(TAtlasStrings.Text(TAtlasTextId.ProblemsWindowCommand)));
  // „Datei jetzt prüfen“ (#1744).
  BindKey('CheckFileKey', AddKey(TAtlasStrings.Text(TAtlasTextId.ProblemsCheckFileCommand)));
  // „Issue anlegen …“ (#1268), ohne Vorgabe.
  BindKey('CreateIssueKey', AddKey(TAtlasStrings.Text(TAtlasTextId.CreateIssueCommand)));
  BindKey('UndoKey', AddKey(TAtlasStrings.Text(TAtlasTextId.UndoMenu)));
  BindKey('RedoKey', AddKey(TAtlasStrings.Text(TAtlasTextId.RedoMenu)));
  BindCheck('EditorKeysPriority',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsEditorKeysPriority)));
  BindCheck('SlashCommands', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsSlashCommands)));
  // Einstellungen mit @ in der Befehlspalette (#1884).
  BindCheck('PaletteSettingsPrefix', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.PaletteSettingsPrefix)));
  // Erzeugen-Menü (#719): Schnellbefehle, Vorlagen und Code-Aktionen an der Cursorstelle.
  BindCheck('GenerateMenu', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsGenerateMenu)));
  BindKey('GenerateMenuKey', AddKey(TAtlasStrings.Text(TAtlasTextId.GenerateMenuCommand)));
  BindText('GenerateMenuGroups',
    AddTextLine(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsGenerateMenuGroups)));
  BindText('GenerateMenuHidden',
    AddTextLine(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsGenerateMenuHidden)));
  BindCheck('GenerateMenuRecentFirst',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsGenerateMenuRecentFirst)));
  BindCheck('GenerateMenuShowCommandNames',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsGenerateMenuShowCommandNames)));
  // Untermenü Atlas in der Projektverwaltung (#1817).
  BindCheck('ProjectContextMenu',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsProjectContextMenu)));
  // Assistenten in Datei › Neu › Weitere (#1821).
  BindCheck('GalleryWizards', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsGalleryWizards)));
  BuildContextMenu;
  // Liste der Benachrichtigungen (#601).
  BindKey('NotificationsKey', AddKey(TAtlasStrings.Text(TAtlasTextId.NotificationsCommand)));
end;

end.
