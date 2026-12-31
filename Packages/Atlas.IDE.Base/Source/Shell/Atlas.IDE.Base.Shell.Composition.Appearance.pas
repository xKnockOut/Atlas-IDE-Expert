/// <summary>Teil der Kompositionswurzel für Thema und Einstellungen von Fenstern und Leisten (#751, #1455).</summary>
/// <remarks>
/// Thema und Einstellungen der Fenster und Leisten: Wechsel des IDE-Themas an Menü, Statusfeld, Fenster, Leisten
/// und Module (#751, #1455) und geänderte Einstellungen an Fenster und Leisten am Editor. Fenster und Leisten der
/// Editor-Funktionen folgen über IAtlasFollowsTheme und IAtlasAppliesSettings (Composition.EditorAppearance).</remarks>
unit Atlas.IDE.Base.Shell.Composition.Appearance;

interface

/// <summary>Thema der IDE gewechselt: Bilder, Farben und Fenster aller Teile und Module nachziehen.</summary>
procedure ThemeChanged;
/// <summary>Themendienst der Atlas-Fenster (#2061) an das IDE-Thema binden: Farben aus TAtlasIdeStyle, Anwenden
/// über TAtlasIdeDockWindow.ApplyIdeTheme, Fehler der Abonnenten ins Protokoll.</summary>
procedure InstallUiTheme;
/// <summary>Themendienst beim Entladen wieder lösen.</summary>
procedure UninstallUiTheme;
/// <summary>Geänderte Einstellungen an Fenster und Leisten: Prüfung (#909), Aufrufdiagramm (#1122), Server
/// (#1356), Brotkrumen (#590), Gegenstück (#2564), Statusleiste (#1155) und angepasste Fensterleisten
/// (#3546).</summary>
procedure ApplyWindowSettings;

implementation

uses
  Vcl.Controls,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Style.Palette,
  Atlas.Vcl.Theme.Service,
  Atlas.Vcl.Controls.BarCustomizer,
  Atlas.ToolsApi.Windows.DockWindow,
  Atlas.ToolsApi.Theme.Style,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.ToolsApi.Results.Window,
  Atlas.ToolsApi.Status.ServerWindow,
  Atlas.ToolsApi.Problems.Service,
  Atlas.IDE.Base.Outline.Hosting.Breadcrumbs,
  Atlas.IDE.Base.Peek.Hosting.CounterpartBars,
  Atlas.ToolsApi.StatusBar.Service,
  Atlas.IDE.Base.Shell.Composition.Status,
  Atlas.IDE.Base.Shell.Composition.Tools;

/// <summary>Thema an die angemeldeten Module weitergeben (#1455); Fehler eines Moduls ins Protokoll.</summary>
procedure ModulesThemeChanged;
var
  mFailure: string;
begin
  for mFailure in TAtlasModuleContributions.ThemeChanged(AtlasModuleRegistry) do
  begin
    TAtlasGuard.Log('Thema im Modul nicht übernommen: ' + mFailure);
  end;
end;

/// <summary>Thema an die Teile mit eigenem Fenster: Diagnose und Tipps (Tastenbelegung und Einrichtung folgen dem
/// Thema selbst über TAtlasDialog).</summary>
procedure PartsThemeChanged;
begin
  if DiagnosticMode <> nil then
  begin
    DiagnosticMode.ThemeChanged;
  end;
  if ShortcutTips <> nil then
  begin
    ShortcutTips.ThemeChanged;
  end;
end;

procedure InstallUiTheme;
begin
  TAtlasUiTheme.Install(
    function: TAtlasColors
    begin
      Result := TAtlasIdeStyle.Colors;
    end,
    procedure(AControl: TWinControl)
    begin
      TAtlasIdeDockWindow.ApplyIdeTheme(AControl);
    end,
    procedure(AFailure: string)
    begin
      TAtlasGuard.Log('Thema im Atlas-Fenster nicht übernommen: ' + AFailure); // german-ok: Protokollzeile
    end);
end;

procedure UninstallUiTheme;
begin
  TAtlasUiTheme.Uninstall;
end;

procedure ThemeChanged;
begin
  if MainMenu <> nil then
  begin
    MainMenu.UpdateImage;
  end;
  RequestStatusRefresh;
  TAtlasIdeResultsWindow.ApplyTheme;
  TAtlasIdeServerWindow.ApplyTheme;
  PartsThemeChanged;
  TAtlasIdeProblems.ThemeChanged;
  TAtlasIdeBreadcrumbs.ThemeChanged;
  TAtlasIdeCounterpart.ThemeChanged;
  TAtlasIdeStatusBar.ThemeChanged;
  // Dialoge und Steuerelemente auf TAtlasDialog/TAtlasUiTheme (#2061), auch die der Module.
  TAtlasUiTheme.Changed;
  // Fenster der Module (#1455) und der Editor-Funktionen (Composition.EditorAppearance, #2935).
  ModulesThemeChanged;
end;

procedure ApplyWindowSettings;
begin
  TAtlasIdeProblems.ApplySettings;
  TAtlasIdeResultsWindow.ApplySettings;
  TAtlasIdeServerWindow.ApplySettings;
  TAtlasIdeBreadcrumbs.ApplySettings;
  TAtlasIdeCounterpart.ApplySettings;
  // editor.statusBar* (#1155); das Atlas-Feld zieht um oder zurück (RequestRefresh am Ende).
  TAtlasIdeStatusBar.ApplySettings;
  // ui.windowBars.hiddenControls: Leisten aller offenen Andockfenster neu lesen (#3546).
  TAtlasBarCustomizer.ApplyAll;
  // editor.gitGutter, editor.gitBlame (#507): übernimmt das Modul Versionsverwaltung (#1905).
end;

end.
