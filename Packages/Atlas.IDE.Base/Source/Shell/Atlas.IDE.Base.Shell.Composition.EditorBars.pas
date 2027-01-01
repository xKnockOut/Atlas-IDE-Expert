/// <summary>Teil der Kompositionswurzel für Leisten und Fenster am Editor, die Base gehören (#504, #590,
/// #1155).</summary>
/// <remarks>
/// Leisten und Fenster am Editor, die Base gehören: Navigationsverlauf (#504), Maustasten (#1889), Einblenden (#505)
/// und Gegenstück (#2564), gemeinsamer Stand der Gliederung, Brotkrumen (#590), Atlas-Statusleiste (#1155) und Schnell
/// öffnen (#503), als Teil „Commands“ der Feature-Tabelle in seiner Start- und Abbaureihenfolge. Editorbefehle,
/// Gliederungsfenster, Editorleiste, mitlaufender Kopf, Bearbeitungshilfen, Übersichtsleiste und Minimap melden die
/// Editor-Funktionen als Teil „EditorTools“ an (Atlas.IDE.Editor.Shell.Composition.EditorTools, #2935).
/// Einblenden, Gegenstück, Brotkrumen und Schnell öffnen gehören dieser Unit; Menü, Palette, Verträge und Aussehen
/// erreichen sie über die Routinen hier, die ohne das laufende Teil nichts tun.</remarks>
unit Atlas.IDE.Base.Shell.Composition.EditorBars;

interface

uses
  Atlas.Plugin.Commands.Palette;

/// <summary>Teil „Commands“ anmelden: Verlauf, Leisten und Schnell öffnen in Startreihenfolge.
/// </summary>
procedure StartCommands;
/// <summary>Teil „Commands“ in umgekehrter Reihenfolge abmelden.</summary>
procedure StopCommands;
/// <summary>Ist der Teil „Commands“ angemeldet (zwischen StartCommands und StopCommands)?</summary>
function CommandsStarted: Boolean;
/// <summary>Fenster „Schnell öffnen“ (#503) zeigen.</summary>
procedure ShowQuickOpen;
/// <summary>Höchstens AMax zuletzt geöffnete Dateien, neueste zuerst (#2288).</summary>
function RecentFiles(AMax: Integer): TArray<TAtlasHistoryItem>;
/// <summary>AFileName aus dem Verlauf nehmen (#2288).</summary>
procedure ForgetRecentFile(const AFileName: string);
/// <summary>Definition am Cursor einblenden (#505).</summary>
procedure PeekDefinition;
/// <summary>Referenzen am Cursor einblenden (#505).</summary>
procedure PeekReferences;
/// <summary>Fokus auf das letzte Glied der Brotkrumen (#590).</summary>
procedure FocusBreadcrumbs;
/// <summary>Gegenstück im vordersten Editorfenster (#2564) ein- bzw. ausschalten.</summary>
procedure ToggleCounterpart;
/// <summary>Steht im vordersten Editorfenster ein Gegenstück?</summary>
function CounterpartShown: Boolean;
/// <summary>Farben des IDE-Themas in Brotkrumen und Gegenstück übernehmen.</summary>
procedure EditorBarsThemeChanged;
/// <summary>Einstellungen in Brotkrumen und Gegenstück übernehmen.</summary>
procedure ApplyEditorBarSettings;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Metrics.Values,
  Atlas.Plugin.Lsp.Session,
  Atlas.ToolsApi.Editor.NavHistory,
  Atlas.ToolsApi.Editor.MouseButtons,
  Atlas.IDE.Base.Core.MouseHistory,
  Atlas.IDE.Base.Peek.Hosting.Commands,
  Atlas.IDE.Base.Peek.Hosting.CounterpartBars,
  Atlas.ToolsApi.Outline.Cache,
  Atlas.IDE.Base.Outline.Hosting.Breadcrumbs,
  Atlas.IDE.Base.Outline.Hosting.CrumbMenu,
  Atlas.ToolsApi.Results.Commands,
  Atlas.ToolsApi.CodeEdits.WorkspaceEdit,
  Atlas.ToolsApi.StatusBar.Service,
  Atlas.ToolsApi.EditorLines.MetricsSource,
  Atlas.IDE.Base.Commands.Hosting.QuickOpen,
  Atlas.IDE.Base.Shell.Composition.Session,
  Atlas.IDE.Base.Shell.Composition.Status,
  Atlas.IDE.Base.Shell.Composition.Tools,
  Atlas.IDE.Base.Core.Host;

var
  // Verlauf, Leisten und Schnell öffnen angemeldet.
  CommandsInstalled: Boolean;
  // Definition und Referenzen einblenden (#505).
  Peek: TAtlasIdePeek;
  // Gegenstück neben dem Editor (#2564).
  Counterpart: TAtlasIdeCounterpart;
  // Brotkrumen (#590).
  Breadcrumbs: TAtlasIdeBreadcrumbs;
  // Schnell öffnen (#503).
  QuickOpen: TAtlasIdeQuickOpen;

/// <summary>Klick auf die Live-Prüfung (#1231); startet keinen Server.</summary>
procedure Recheck;
const
  cRecheckTimeoutMs = 10000;
begin
  if Manager <> nil then
  begin
    Manager.RunServerCommandAsync('atlas.server.recheck', '[]', cRecheckTimeoutMs, nil);
  end;
end;

const
  /// <summary>Kennung der Statusleiste beim Abruf der Metriken.</summary>
  cStatusBarClient = 'atlas.statusBar';

/// <summary>Bedarf der Statusleiste beim Abruf der Metriken: lesen oder keiner.</summary>
procedure WantStatusMetrics(AOn: Boolean);
begin
  if AOn then
  begin
    TAtlasEditorMetricsSource.Want(cStatusBarClient, TAtlasMetricsDemand.Read);
  end
  else
  begin
    TAtlasEditorMetricsSource.Want(cStatusBarClient, TAtlasMetricsDemand.None);
  end;
end;

/// <summary>Atlas-Statusleiste (#1155): Atlas-Feld, Metriken aus dem Abruf von Base (#66) und Meldungen über Hooks.
/// Zeigt die Leiste das Element status, öffnet das Feld Statusfenster und Schnellschalter an der Leiste.</summary>
procedure StartStatusBar;
var
  mHooks: TAtlasIdeStatusBar.THooks;
begin
  mHooks := Default(TAtlasIdeStatusBar.THooks);
  mHooks.Field := StatusField;
  mHooks.Metrics :=
    function(const AFileName: string; out AMetrics: TAtlasFileMetrics): Boolean
    begin
      Result := TAtlasEditorMetricsSource.Latest(AFileName, AMetrics);
    end;
  mHooks.WantMetrics :=
    WantStatusMetrics;
  mHooks.Message := TAtlasIdeHost.Messages();
  mHooks.Recheck := Recheck;
  TAtlasIdeStatusBar.Install(mHooks);
  RequestStatusRefresh;
end;

/// <summary>Haken des Kontextmenüs der Brotkrumen (#1786): Umbenennen, Verwendungen, Formulartext.</summary>
function CrumbMenuHooks: TAtlasCrumbMenuHooks;
begin
  Result := Default(TAtlasCrumbMenuHooks);
  Result.Rename := RenameSymbol;
  Result.References :=
    procedure(const AFileName: string; ALine, ACharacter: Integer; const AName: string)
    begin
      TAtlasIdeResults.ShowReferences(AFileName, ALine, ACharacter, AName, nil);
    end;
  Result.CurrentText :=
    function(AFileName: string): string
    begin
      Result := TAtlasIdeWorkspaceEdit.CurrentText(AFileName);
    end;
end;

const
  /// <summary>Kennung der Brotkrumen beim Abruf der Metriken (Kennzahlen-Karte, #1787).</summary>
  cBreadcrumbsClient = 'atlas.breadcrumbs';

/// <summary>Kennzahlen-Karte der Brotkrumen (#1787): dieselben Metriken wie Statusleiste und Metrik-Linse.</summary>
function CrumbCardHooks: TAtlasCrumbCardHooks;
begin
  Result := Default(TAtlasCrumbCardHooks);
  Result.Metrics :=
    function(const AFileName: string; out AMetrics: TAtlasFileMetrics): Boolean
    begin
      Result := TAtlasEditorMetricsSource.Latest(AFileName, AMetrics);
    end;
  Result.WantMetrics :=
    procedure(AOn: Boolean)
    begin
      if AOn then
      begin
        TAtlasEditorMetricsSource.Want(cBreadcrumbsClient, TAtlasMetricsDemand.Read);
      end
      else
      begin
        TAtlasEditorMetricsSource.Want(cBreadcrumbsClient, TAtlasMetricsDemand.None);
      end;
    end;
end;

/// <summary>Dienste von Base für „Definition und Referenzen einblenden“ (#505).</summary>
function PeekServices: TAtlasPeekServices;
begin
  Result.SymbolAt :=
    function(out AFileName: string; out ALine, ACharacter: Integer; out AName: string): Boolean
    begin
      Result := TAtlasIdeResults.AtCursor(AFileName, ALine, ACharacter, AName);
    end;
  Result.Session :=
    function: TLspSession
    begin
      Result := TAtlasIdeResults.Session;
    end;
  Result.Say :=
    procedure(AText: string)
    begin
      TAtlasIdeResults.Say(AText);
    end;
  Result.CurrentText :=
    function(AFileName: string): string
    begin
      Result := TAtlasIdeWorkspaceEdit.CurrentText(AFileName);
    end;
end;

/// <summary>Verlauf, Einblenden, Stand der Gliederung, Brotkrumen und Statusleiste.</summary>
procedure InstallBars;
begin
  // Navigationsverlauf (#504): Sprünge und Bearbeitungsstellen der Sitzung.
  TAtlasIdeNavHistory.Install;
  // Zurück-/Vor-Taste der Maus durch denselben Verlauf (#1889).
  TAtlasIdeMouseButtons.Install(
    function(AWindow: THandle; AForward: Boolean): Boolean
    begin
      Result := TAtlasMouseHistory.Route(AWindow, AForward);
    end);
  // Definition und Referenzen einblenden (#505).
  Peek := TAtlasIdePeek.Create(PeekServices);
  // Gegenstück neben dem Editor (#2564), Leisten auf Abruf je Editorfenster.
  Counterpart := TAtlasIdeCounterpart.Create;
  // Gemeinsamer Stand der Gliederung für Gliederungsfenster (#537), Brotkrumenleiste (#590) und Minimap.
  TAtlasIdeOutlineCache.Install(ActiveSession,
    function: Boolean
    begin
      Result := (Breadcrumbs <> nil) and Breadcrumbs.WantsInterfaces;
    end);
  Breadcrumbs := TAtlasIdeBreadcrumbs.Create(CrumbMenuHooks, CrumbCardHooks);
  StartStatusBar;
end;

procedure StartCommands;
begin
  CommandsInstalled := True;
  InstallBars;
  // Schnell öffnen (#503): Dateiliste im Hintergrund, zuletzt geöffnete Dateien zählen.
  QuickOpen := TAtlasIdeQuickOpen.Create(ActiveSession);
end;

procedure StopCommands;
begin
  FreeAndNil(QuickOpen);
  FreeAndNil(Counterpart);
  FreeAndNil(Peek);
  TAtlasIdeStatusBar.Uninstall;
  FreeAndNil(Breadcrumbs);
  TAtlasIdeOutlineCache.Uninstall;
  TAtlasIdeMouseButtons.Uninstall;
  TAtlasIdeNavHistory.Uninstall;
  CommandsInstalled := False;
end;

function CommandsStarted: Boolean;
begin
  Result := CommandsInstalled;
end;

procedure ShowQuickOpen;
begin
  if QuickOpen <> nil then
  begin
    QuickOpen.Show;
  end;
end;

function RecentFiles(AMax: Integer): TArray<TAtlasHistoryItem>;
begin
  Result := nil;
  if QuickOpen <> nil then
  begin
    Result := QuickOpen.RecentFiles(AMax);
  end;
end;

procedure ForgetRecentFile(const AFileName: string);
begin
  if QuickOpen <> nil then
  begin
    QuickOpen.ForgetRecent(AFileName);
  end;
end;

procedure PeekDefinition;
begin
  if Peek <> nil then
  begin
    Peek.PeekDefinition;
  end;
end;

procedure PeekReferences;
begin
  if Peek <> nil then
  begin
    Peek.PeekReferences;
  end;
end;

procedure FocusBreadcrumbs;
begin
  if Breadcrumbs <> nil then
  begin
    Breadcrumbs.Focus;
  end;
end;

procedure ToggleCounterpart;
begin
  if Counterpart <> nil then
  begin
    Counterpart.Toggle;
  end;
end;

function CounterpartShown: Boolean;
begin
  Result := (Counterpart <> nil) and Counterpart.Shown;
end;

procedure EditorBarsThemeChanged;
begin
  if Breadcrumbs <> nil then
  begin
    Breadcrumbs.ThemeChanged;
  end;
  if Counterpart <> nil then
  begin
    Counterpart.ThemeChanged;
  end;
end;

procedure ApplyEditorBarSettings;
begin
  if Breadcrumbs <> nil then
  begin
    Breadcrumbs.ApplySettings;
  end;
  if Counterpart <> nil then
  begin
    Counterpart.ApplySettings;
  end;
end;

end.
