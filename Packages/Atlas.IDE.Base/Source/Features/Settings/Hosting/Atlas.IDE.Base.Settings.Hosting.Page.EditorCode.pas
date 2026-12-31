/// <summary>Reiter „Editor“, zweiter Teil von Base: Austrittspunkte, Fehlertext am Zeilenende, Kennzahlen und
/// Aufgaben.</summary>
/// <remarks>
/// Reiter „Editor“, zweiter Teil von Base: Austrittspunkte (#698), Fehlertext am Zeilenende (#509), Marken folgen der
/// Zeile (#1818), Kennzahlen und Aufgabenliste. Diese Einstellungen liest Base selbst; was nur die Editor-Funktionen
/// lesen (neu zugewiesene Variablen, Methodenreihenfolge, Übersichtsleiste, Kommentare, Anweisungen, Einfügemarken,
/// Code Lens), bringt das Modul Atlas.IDE.Editor als Abschnitt mit (#1455).</remarks>
unit Atlas.IDE.Base.Settings.Hosting.Page.EditorCode;

interface

uses
  Atlas.Text.TestSeam,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.IDE.Base.Settings.Hosting.Page.Host;

type
  /// <summary>Reiter „Editor“, zweiter Teil von Base: Austrittspunkte, Fehlertext am Zeilenende, Marken,
  /// Kennzahlen und Aufgabenliste.</summary>
  TAtlasSettingsEditorCodePart = class(TAtlasSettingsPagePart)
  private
    /// <summary>Fehlertext am Zeilenende (#509): aus, nur Fehler, Fehler und Warnungen, alle.</summary>
    FInlineDiagnostics: TAtlasChoiceBox;
  public
    /// <summary>Baut den Teil des Reiters.</summary>
    procedure Build;
    procedure Load(const ASettings: TAtlasPluginSettings); override;
    procedure Save(var ASettings: TAtlasPluginSettings); override;
    procedure BindMarks; override;
    /// <summary>Auswahl für den Fehlertext am Zeilenende (#509, für Tests).</summary>
    [TestSeam]
    property InlineDiagnostics: TAtlasChoiceBox read FInlineDiagnostics;
  end;

implementation

uses
  System.Math,
  Atlas.IDE.Base.Settings.Hosting.Texts,
  Atlas.Plugin.Problems.InlineHints;

{ TAtlasSettingsEditorCodePart }

procedure TAtlasSettingsEditorCodePart.Load(const ASettings: TAtlasPluginSettings);
begin
  FInlineDiagnostics.Choice := Ord(TAtlasInlineDiagnostics.ModeOf(ASettings.InlineDiagnostics));
end;

procedure TAtlasSettingsEditorCodePart.Save(var ASettings: TAtlasPluginSettings);
begin
  ASettings.InlineDiagnostics := TAtlasInlineDiagnostics.ModeName(
    TAtlasInlineDiagnosticsMode(EnsureRange(FInlineDiagnostics.Choice, 0, Ord(High(TAtlasInlineDiagnosticsMode)))));
end;

procedure TAtlasSettingsEditorCodePart.BindMarks;
begin
  FPage.Bind('InlineDiagnostics', FInlineDiagnostics);
  FPage.Marks.Bind(FInlineDiagnostics, ['InlineDiagnostics']);
end;

procedure TAtlasSettingsEditorCodePart.Build;
begin
  // Austrittspunkte hervorheben (#698).
  BindCheck('ExitPoints', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsExitPoints)));
  BindCheck('ExitPointsExceptions',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsExitPointsExceptions)));
  BindCheck('ExitPointsLoops', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsExitPointsLoops)));
  BindCheck('ExitPointsBadge', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsExitPointsBadge)));
  // Fehlertext am Zeilenende (#509); die Reihenfolge folgt TAtlasInlineDiagnosticsMode.
  FInlineDiagnostics := AddChoice(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsInlineDiagnostics),
    [TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsInlineDiagnosticsOff),
    TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsInlineDiagnosticsErrors),
    TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsInlineDiagnosticsWarnings),
    TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsInlineDiagnosticsAll)]);
  // Marken folgen ihrer Zeile sofort (#1818).
  BindCheck('TrackLines', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsTrackLines)));
  BindCheck('Metrics', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsMetricsAll)));
  BindCheck('TodoList', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsTodoList)));
  BindCheck('MetricsReport', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsMetricsReport)));
end;

end.
