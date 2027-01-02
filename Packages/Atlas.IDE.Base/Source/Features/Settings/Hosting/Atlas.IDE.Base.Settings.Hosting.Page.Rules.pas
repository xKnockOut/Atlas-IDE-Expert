/// <summary>Bereich „Prüfregeln“ (#909): Fenster „Atlas-Prüfung“, laufende Prüfung und Compiler vorab
/// (#1024).</summary>
/// <remarks>
/// Wege zu den Regeln, Profile, Baseline und Unterdrückungen trägt der Abschnitt des Moduls Prüfregeln bei (#1755).
/// </remarks>
unit Atlas.IDE.Base.Settings.Hosting.Page.Rules;

interface

uses
  Vcl.StdCtrls,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.IDE.Base.Settings.Hosting.Page.Host;

type
  /// <summary>Bereich „Prüfregeln“ (#909): Prüffenster und Compiler vorab (#1024); den Rest liefert das Modul
  /// Prüfregeln als Abschnitt (#1755).</summary>
  TAtlasSettingsRulesPart = class(TAtlasSettingsPagePart)
  private
    FProblemsWindowScope: TAtlasChoiceBox;
    FProblemsWindowGroupBy: TAtlasChoiceBox;
    FProblemsWindowClosedUnits: TAtlasChoiceBox;
    FProblemsNewCodeBase: TAtlasChoiceBox;
    FProblemsNewCodeDays: TEdit;
    FProblemsCompilerMerge: TAtlasChoiceBox;
    FProblemsUpdate: TAtlasChoiceBox;
    FProblemsLiveDelay: TEdit;
    FProblemsUnitSummaryMin: TEdit;
    FProblemsTypingHoldMs: TEdit;
    FProblemsTypingHoldSeverity: TAtlasChoiceBox;
    FProblemsIdeErrors: TCheckBox;
    /// <summary>problems.ideErrors beim Laden: Wer es wieder einschaltet, will Error Insight neu versuchen.</summary>
    FIdeErrorsWasOn: Boolean;
    /// <summary>Zeilen für „Nur neuer Code“: Schalter, Basis und Tage.</summary>
    procedure BuildNewCode;
  public
    /// <summary>Baut den Bereich.</summary>
    procedure Build;
    procedure Load(const ASettings: TAtlasPluginSettings); override;
    procedure Save(var ASettings: TAtlasPluginSettings); override;
    procedure BindMarks; override;
    /// <summary>Bereich des Fensters „Atlas-Prüfung“.</summary>
    property ProblemsWindowScopeChoice: TAtlasChoiceBox read FProblemsWindowScope;
    /// <summary>Gruppierung des Fensters.</summary>
    property ProblemsWindowGroupByChoice: TAtlasChoiceBox read FProblemsWindowGroupBy;
    /// <summary>Umgang mit nicht geöffneten Units.</summary>
    property ProblemsWindowClosedUnitsChoice: TAtlasChoiceBox read FProblemsWindowClosedUnits;
    /// <summary>Basis für „neuer Code“ (#2405).</summary>
    property ProblemsNewCodeBaseChoice: TAtlasChoiceBox read FProblemsNewCodeBase;
    /// <summary>Tage für die Basis „Letzte Tage“.</summary>
    property ProblemsNewCodeDaysEdit: TEdit read FProblemsNewCodeDays;
    /// <summary>Zusammenführen mit Compilermeldungen.</summary>
    property ProblemsCompilerMergeChoice: TAtlasChoiceBox read FProblemsCompilerMerge;
    /// <summary>Wann die Prüfung läuft.</summary>
    property ProblemsUpdateChoice: TAtlasChoiceBox read FProblemsUpdate;
    /// <summary>Verzögerung der laufenden Prüfung.</summary>
    property ProblemsLiveDelayEdit: TEdit read FProblemsLiveDelay;
    /// <summary>Mindestzahl für die Befundleiste der Unit.</summary>
    property ProblemsUnitSummaryMinEdit: TEdit read FProblemsUnitSummaryMin;
    /// <summary>Haltezeit beim Tippen.</summary>
    property ProblemsTypingHoldMsEdit: TEdit read FProblemsTypingHoldMs;
    /// <summary>Schwere, ab der die Haltezeit gilt.</summary>
    property ProblemsTypingHoldSeverityChoice: TAtlasChoiceBox read FProblemsTypingHoldSeverity;
  end;

implementation

uses
  System.Math,
  System.StrUtils,
  Atlas.Plugin.Problems.IdeErrors,
  Atlas.Plugin.Settings.ProblemsTypingHold,
  Atlas.Plugin.Localization.FoundationTexts,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Base.Settings.Hosting.Texts,
  Atlas.Vcl.Problems.ScopeBox;

const
  /// <summary>Werte von problems.window.scope und problems.window.groupBy in der Reihenfolge der Auswahl (#909).
  /// </summary>
  cScopeValues: array[0..2] of string = ('file', 'project', 'group');
  cGroupByValues: array[0..3] of string = ('none', 'file', 'rule', 'category');
  /// <summary>Werte von problems.window.closedUnits in der Reihenfolge der Auswahl (#1108).</summary>
  cClosedUnitsValues: array[0..2] of string = ('dimmed', 'normal', 'hidden');
  /// <summary>Werte von problems.newCode.base in der Reihenfolge der Auswahl (#2405).</summary>
  cNewCodeBaseValues: array[0..2] of string = ('branch', 'uncommitted', 'days');
  /// <summary>Werte von problems.compilerMerge in der Reihenfolge der Auswahl (#1024).</summary>
  cCompilerMergeValues: array[0..1] of string = ('merge', 'both');
  /// <summary>Werte von problems.update in der Reihenfolge der Auswahl (wie TAtlasProblemsRefresh).</summary>
  cProblemsUpdateValues: array[0..2] of string = ('live', 'save', 'manual');

{ TAtlasSettingsRulesPart }

procedure TAtlasSettingsRulesPart.Load(const ASettings: TAtlasPluginSettings);
begin
  FProblemsWindowScope.Choice := Max(0, IndexText(ASettings.ProblemsWindowScope, cScopeValues));
  FProblemsWindowGroupBy.Choice := Max(0, IndexText(ASettings.ProblemsWindowGroupBy, cGroupByValues));
  FProblemsWindowClosedUnits.Choice := Max(0, IndexText(ASettings.ProblemsWindowClosedUnits, cClosedUnitsValues));
  FProblemsNewCodeBase.Choice := Max(0, IndexText(ASettings.ProblemsNewCodeBase, cNewCodeBaseValues));
  FProblemsCompilerMerge.Choice := Max(0, IndexText(ASettings.ProblemsCompilerMerge, cCompilerMergeValues));
  FProblemsUpdate.Choice := Max(0, IndexText(ASettings.ProblemsUpdate, cProblemsUpdateValues));
  FProblemsTypingHoldSeverity.Choice := Max(0, IndexText(ASettings.ProblemsTypingHoldSeverity,
    TAtlasTypingHoldSetting.cValues));
  FIdeErrorsWasOn := ASettings.ProblemsIdeErrors;
end;

procedure TAtlasSettingsRulesPart.Save(var ASettings: TAtlasPluginSettings);
begin
  if (FProblemsWindowScope.Choice >= 0) and (FProblemsWindowScope.Choice <= High(cScopeValues)) then
  begin
    ASettings.ProblemsWindowScope := cScopeValues[FProblemsWindowScope.Choice];
  end;
  if (FProblemsWindowGroupBy.Choice >= 0) and (FProblemsWindowGroupBy.Choice <= High(cGroupByValues)) then
  begin
    ASettings.ProblemsWindowGroupBy := cGroupByValues[FProblemsWindowGroupBy.Choice];
  end;
  if (FProblemsWindowClosedUnits.Choice >= 0) and (FProblemsWindowClosedUnits.Choice <= High(cClosedUnitsValues)) then
  begin
    ASettings.ProblemsWindowClosedUnits := cClosedUnitsValues[FProblemsWindowClosedUnits.Choice];
  end;
  if (FProblemsNewCodeBase.Choice >= 0) and (FProblemsNewCodeBase.Choice <= High(cNewCodeBaseValues)) then
  begin
    ASettings.ProblemsNewCodeBase := cNewCodeBaseValues[FProblemsNewCodeBase.Choice];
  end;
  if (FProblemsCompilerMerge.Choice >= 0) and (FProblemsCompilerMerge.Choice <= High(cCompilerMergeValues)) then
  begin
    ASettings.ProblemsCompilerMerge := cCompilerMergeValues[FProblemsCompilerMerge.Choice];
  end;
  if (FProblemsUpdate.Choice >= 0) and (FProblemsUpdate.Choice <= High(cProblemsUpdateValues)) then
  begin
    ASettings.ProblemsUpdate := cProblemsUpdateValues[FProblemsUpdate.Choice];
  end;
  if (FProblemsTypingHoldSeverity.Choice >= 0) and
    (FProblemsTypingHoldSeverity.Choice <= Ord(High(TAtlasTypingHoldSeverity))) then
  begin
    ASettings.ProblemsTypingHoldSeverity := TAtlasTypingHoldSetting.cValues[
      TAtlasTypingHoldSeverity(FProblemsTypingHoldSeverity.Choice)];
  end;
  // Zu langsam gemerkte Delphi-Version (problems.ideErrorsSlowIn) vergessen, wenn Error Insight wieder an ist.
  ASettings.ProblemsIdeErrorsSlowIn := TAtlasIdeErrorPause.SlowInAfter(FIdeErrorsWasOn, FProblemsIdeErrors.Checked,
    ASettings.ProblemsIdeErrorsSlowIn);
end;

procedure TAtlasSettingsRulesPart.BindMarks;
begin
  FPage.Marks.Bind(FProblemsWindowScope, ['ProblemsWindowScope']);
  FPage.Marks.Bind(FProblemsWindowGroupBy, ['ProblemsWindowGroupBy']);
  FPage.Marks.Bind(FProblemsWindowClosedUnits, ['ProblemsWindowClosedUnits']);
  FPage.Marks.Bind(FProblemsNewCodeBase, ['ProblemsNewCodeBase']);
  FPage.Marks.Bind(FProblemsCompilerMerge, ['ProblemsCompilerMerge']);
  FPage.Marks.Bind(FProblemsUpdate, ['ProblemsUpdate']);
  FPage.Marks.Bind(FProblemsTypingHoldSeverity, ['ProblemsTypingHoldSeverity']);
end;

procedure TAtlasSettingsRulesPart.BuildNewCode;
begin
  // „Nur neuer Code“ (#2374): derselbe Wert wie der Schalter „Nur neu“ im Fenster.
  BindCheck('ProblemsNewCode',
    AddCheck(TAtlasFoundationStrings.Text(TAtlasFoundationTextId.SettingsProblemsNewCode)));
  // Basis für neuen Code (#2405), auch für „Geänderter Code ohne Test“.
  FProblemsNewCodeBase := AddChoice(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsProblemsNewCodeBase),
    [TAtlasSettingsStrings.Text(TAtlasSettingsTextId.NewCodeBaseBranch),
    TAtlasSettingsStrings.Text(TAtlasSettingsTextId.NewCodeBaseUncommitted),
    TAtlasSettingsStrings.Text(TAtlasSettingsTextId.NewCodeBaseDays)]);
  FProblemsNewCodeDays := BindText('ProblemsNewCodeDays',
    AddNumber(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsProblemsNewCodeDays)));
end;

procedure TAtlasSettingsRulesPart.Build;
begin
  // Prüfregeln (#909): das Fenster „Atlas-Prüfung“ und die laufende Prüfung. Den Weg zu den Regeln (sie stehen in
  // den Dialogen der Einstellungsdateien), Profile, Baseline und Unterdrückungen trägt das Modul bei (#1755).
  AddSheet(TAtlasSettingsTextId.SettingsTabRules);
  BindCheck('ProblemsWindow', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsProblemsWindow)));
  FProblemsWindowScope := AddChoice(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsProblemsWindowScope),
    [TAtlasStrings.Text(TAtlasTextId.ProblemsScopeFile), TAtlasStrings.Text(TAtlasTextId.ProblemsScopeProject),
    TAtlasStrings.Text(TAtlasTextId.ProblemsScopeGroup)]);
  // Einzelne Projekte der Gruppe in der Bereichsliste (#1843).
  BindCheck('ProblemsWindowScopeProjects', AddCheck(TAtlasProblemsScopeBox.Text(TAtlasScopeBoxText.Setting)));
  FProblemsWindowGroupBy := AddChoice(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsProblemsWindowGroupBy),
    [TAtlasStrings.Text(TAtlasTextId.ProblemsGroupNone), TAtlasStrings.Text(TAtlasTextId.ProblemsGroupFile),
    TAtlasStrings.Text(TAtlasTextId.ProblemsGroupRule), TAtlasStrings.Text(TAtlasTextId.ProblemsGroupCategory)]);
  BindCheck('ProblemsWindowCompiler',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsProblemsWindowCompiler)));
  BindCheck('ProblemsWindowFollowCursor',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsProblemsWindowFollowCursor)));
  BuildNewCode;
  // Offene Units zuerst (#1108); der Hauptschalter sperrt die beiden Zeilen darunter (x-parent).
  BindCheck('ProblemsWindowOpenFirst',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsProblemsWindowOpenFirst)));
  FProblemsWindowClosedUnits := AddChoice(TAtlasSettingsStrings.Text(
    TAtlasSettingsTextId.SettingsProblemsWindowClosedUnits),
    [TAtlasSettingsStrings.Text(TAtlasSettingsTextId.ProblemsClosedDimmed),
    TAtlasSettingsStrings.Text(TAtlasSettingsTextId.ProblemsClosedNormal),
    TAtlasSettingsStrings.Text(TAtlasSettingsTextId.ProblemsClosedHidden)]);
  BindCheck('ProblemsWindowShowCleanActive', AddCheck(
    TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsProblemsWindowShowCleanActive)));
  // Abgeblendete uses-Hinweise des Editors auch in der Liste.
  BindCheck('ProblemsWindowHints',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsProblemsWindowHints)));
  // Wann die offene Datei geprüft wird, und die Verzögerung der Live-Prüfung.
  FProblemsUpdate := AddChoice(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsProblemsUpdate),
    [TAtlasSettingsStrings.Text(TAtlasSettingsTextId.ProblemsUpdateLive),
    TAtlasSettingsStrings.Text(TAtlasSettingsTextId.ProblemsUpdateSave),
    TAtlasSettingsStrings.Text(TAtlasSettingsTextId.ProblemsUpdateManual)]);
  FProblemsLiveDelay := BindText('ProblemsLiveDelayMs',
    AddNumber(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsProblemsLiveDelay)));
  // Neue Hinweise und Warnungen in der getippten Routine zurückhalten (#2573).
  FProblemsTypingHoldMs := BindText('ProblemsTypingHoldMs',
    AddNumber(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsProblemsTypingHoldMs)));
  FProblemsTypingHoldSeverity := AddChoice(
    TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsProblemsTypingHoldSeverity),
    [TAtlasSettingsStrings.Text(TAtlasSettingsTextId.ProblemsTypingHoldHints),
    TAtlasSettingsStrings.Text(TAtlasSettingsTextId.ProblemsTypingHoldHintsAndWarnings)]);
  // Weg eines Datenflussbefunds (#2574).
  BindCheck('ProblemsFindingPath',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsProblemsFindingPath)));
  // Leiste mit den Befundzahlen je Unit oben im Editor (#2571).
  BindCheck('ProblemsUnitSummary',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsProblemsUnitSummary)));
  FProblemsUnitSummaryMin := BindText('ProblemsUnitSummaryMin',
    AddNumber(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsProblemsUnitSummaryMin)));
  // Liste „Atlas-Probleme“ im Meldungsfenster (#398), zusätzlich zum Fenster.
  BindCheck('ProblemsMessageList', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsProblemsList)));
  // Fehler der IDE (Error Insight) neben die Atlas-Befunde (#1819).
  FProblemsIdeErrors := AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsProblemsIdeErrors));
  BindCheck('ProblemsIdeErrors', FProblemsIdeErrors);
  // Gruppe „Compiler vorab“ (#1024): stehen über x-node im Knoten der Gruppe unter dem Regel-Editor.
  FProblemsCompilerMerge := AddChoice(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsProblemsCompilerMerge),
    [TAtlasSettingsStrings.Text(TAtlasSettingsTextId.ProblemsCompilerMergeMerge),
    TAtlasSettingsStrings.Text(TAtlasSettingsTextId.ProblemsCompilerMergeBoth)]);
  BindCheck('ProblemsShowCompilerCode',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsProblemsShowCompilerCode)));
end;

end.
