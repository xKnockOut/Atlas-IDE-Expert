/// <summary>Bereich „Hilfe und Rückmeldung“ in der IDE: Quelle des Bereichs und Bereich atlas.help.</summary>
/// <remarks>
/// Bereich „Hilfe und Rückmeldung“ in der IDE (#766): Quelle des Bereichs
/// (IAtlasHelpSource) und Bereich atlas.help der Willkommensseite.
/// - „Atlas-Doku“ öffnet Doku\index.html aus dem Installationsordner im
///   Browser, ohne Installation die Doku-Seite des Repositorys.
/// - „Tastenkürzel“ öffnet die Übersicht aus #520 (alle Kürzel); ausgegraut
///   mit keys.overview aus.
/// - „Problem melden …“ zeigt den Dialog mit dem Diagnosepaket: Logs von
///   Plugin (atlas.log) und Server (Diagnoselogs der letzten 7 Tage, #647),
///   Versionen, Einstellungen ohne Pfade und optional die letzten
///   Diagnosedaten (#479). Ziel der ZIP ist welcomePage.help.reportFolder
///   (leer: Desktop), Ziel der Issue-Seite welcomePage.help.reportUrl.
///   Explorer, Zwischenablage und Browser öffnet nur ein Klick des Nutzers;
///   Atlas selbst greift nicht aufs Netz zu und sendet nichts. „Auswerten …“
///   zeigt die Hänger des Pakets nach Ursache (#3636, diagnostics.hangAnalysis).
/// - welcomePage.help aus: kein Bereich.
/// Protokoll anonym: nur, dass der Dialog geöffnet wurde.</remarks>
unit Atlas.IDE.Welcome.Shell.Help;

interface

uses
  System.SysUtils,
  Atlas.IDE.Welcome.Page.Contract.Sources,
  Atlas.IDE.Welcome.Page.Contract;

type
  TAtlasIdeHelp = class(TInterfacedObject, IAtlasHelpSource)
  public const
    /// <summary>Reihenfolge außerhalb des Atlas-Layouts: zuletzt in der rechten Spalte.</summary>
    cOrder = 90;
  private
    FShowKeys: TProc;
    FStarted: Boolean;
    FTitle: string;
    FActive: Boolean;
  public
    /// <summary>AShowKeys: Tastenkürzel-Übersicht (#520) zeigen; nil = ohne.</summary>
    constructor Create(const AShowKeys: TProc);
    /// <summary>Bereich und Fabrik anmelden.</summary>
    procedure Start;
    /// <summary>Bereich und Fabrik abmelden (beim Entladen).</summary>
    procedure Stop;
    /// <summary>Nach geänderten Einstellungen: Sichtbarkeit und Knöpfe neu.</summary>
    procedure Refresh;
    /// <summary>Anmeldung des Bereichs „Hilfe und Rückmeldung“ mit Titel, Spalte und Schalter.</summary>
    function Section: TAtlasWelcomeSection;
    /// <summary>welcomePage.enabled und welcomePage.help an?</summary>
    class function Active: Boolean; static;
    /// <summary>Doku\index.html neben dem Plugin oder die Doku-Seite des Repositorys.</summary>
    class function DocsTarget: string; static;
    /// <summary>Ordner für die ZIP: welcomePage.help.reportFolder, sonst der Desktop.</summary>
    class function ReportFolder: string; static;
    { IAtlasHelpSource }
    /// <inheritdoc/>
    function KeysAvailable: Boolean;
    /// <inheritdoc/>
    procedure OpenDocs;
    /// <inheritdoc/>
    procedure ShowKeys;
    /// <inheritdoc/>
    procedure ReportProblem;
    /// <inheritdoc/>
    procedure Donate;
  end;

implementation

uses
  Winapi.Windows,
  Winapi.ShellAPI,
  Winapi.ShlObj,
  System.Classes,
  System.IOUtils,
  Vcl.Clipbrd,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.Package,
  Atlas.IDE.Welcome.Page.Hosting.Frame,
  Atlas.Vcl.Diagnostics.ReportDialog,
  Atlas.ToolsApi.Diagnostics.PackageInput,
  Atlas.Plugin.Hangs.Analysis,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Welcome.Page.Hosting.Help,
  Atlas.IDE.Welcome.Shell.Settings,
  Atlas.IDE.Welcome.Foundation.Ids,
  Atlas.IDE.Welcome.Page.Contract.PageRules,
  Atlas.IDE.Welcome.Shell.PageAccess;

/// <summary>Datei oder Webadresse mit dem zuständigen Programm öffnen (Browser).</summary>
procedure OpenTarget(const ATarget: string);
begin
  ShellExecute(0, 'open', PChar(ATarget), nil, nil, SW_SHOWNORMAL);
end;

function DesktopFolder: string;
var
  mBuffer: array[0..MAX_PATH] of Char;
begin
  Result := '';
  if SHGetFolderPath(0, CSIDL_DESKTOPDIRECTORY, 0, 0, @mBuffer[0]) = S_OK then
  begin
    Result := mBuffer;
  end;
  if Result = '' then
  begin
    Result := TPath.GetDocumentsPath;
  end;
end;

{ TAtlasIdeHelp }

constructor TAtlasIdeHelp.Create(const AShowKeys: TProc);
begin
  inherited Create;
  FShowKeys := AShowKeys;
end;

procedure TAtlasIdeHelp.Start;
begin
  FStarted := True;
  TAtlasWelcomeViews.Register(TAtlasWelcomeIds.cHelp,
    function(AOwner: TComponent): TAtlasWelcomeSectionFrame
    var
      Frame: TAtlasWelcomeHelpFrame;
    begin
      Frame := TAtlasWelcomeHelpFrame.Create(AOwner);
      Frame.Source := Self;
      Result := Frame;
    end);
  FTitle := '';
  Refresh;
end;

procedure TAtlasIdeHelp.Stop;
begin
  FStarted := False;
  TAtlasWelcomeViews.Unregister(TAtlasWelcomeIds.cHelp);
  TAtlasWelcomeSections.Default.Remove(TAtlasWelcomeIds.cHelp);
end;

procedure TAtlasIdeHelp.Refresh;
var
  mNext: TAtlasWelcomeSection;
begin
  if not FStarted then
  begin
    Exit;
  end;
  mNext := Section;
  // Nur beim ersten Mal (oder nach einem Sprachwechsel) anmelden: Add meldet allen Beobachtern.
  if mNext.Title <> FTitle then
  begin
    FTitle := mNext.Title;
    FActive := Active;
    TAtlasWelcomeSections.Default.Add(mNext);
    Exit;
  end;
  // welcomePage.help umgeschaltet: Auswahl neu; sonst nur die Knöpfe (keys.overview).
  if FActive <> Active then
  begin
    FActive := Active;
    TAtlasWelcomeSections.Default.Changed;
  end;
  TAtlasWelcomeSections.Default.Changed(TAtlasWelcomeIds.cHelp);
end;

function TAtlasIdeHelp.Section: TAtlasWelcomeSection;
begin
  Result := TAtlasWelcomeSection.Create(TAtlasWelcomeIds.cHelp, TAtlasWelcomeHelpFrame.TitleText, cOrder,
    TAtlasWelcomeColumn.Right,
    function: Boolean
    begin
      Result := Active;
    end);
end;

class function TAtlasIdeHelp.Active: Boolean;
begin
  Result := TAtlasSettings.Current.WelcomePage and TAtlasWelcomeSettings.Current.WelcomePageHelp;
end;

class function TAtlasIdeHelp.DocsTarget: string;
begin
  Result := TAtlasPageRules.Cards.DocsTarget(TAtlasIdeHost.InstallFolder,
    function(AFileName: string): Boolean
    begin
      Result := FileExists(AFileName);
    end);
end;

class function TAtlasIdeHelp.ReportFolder: string;
begin
  Result := TAtlasWelcomeSettings.Current.WelcomePageHelpReportFolder;
  if Result = '' then
  begin
    Result := DesktopFolder;
  end;
end;

function TAtlasIdeHelp.KeysAvailable: Boolean;
begin
  Result := Assigned(FShowKeys) and TAtlasSettings.Current.KeyOverview;
end;

procedure TAtlasIdeHelp.OpenDocs;
begin
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    begin
      if not Active then
      begin
        Exit;
      end;
      OpenTarget(DocsTarget);
    end);
end;

procedure TAtlasIdeHelp.ShowKeys;
begin
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    begin
      if Active and KeysAvailable then
      begin
        FShowKeys();
      end;
    end);
end;

procedure TAtlasIdeHelp.ReportProblem;
begin
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    var
      Actions: TAtlasReportActions;
    begin
      if not Active then
      begin
        Exit;
      end;
      Actions := Default(TAtlasReportActions);
      Actions.ShowFile :=
        procedure(AFileName: string)
        begin
          // Ordner im Explorer, die neue ZIP markiert.
          ShellExecute(0, nil, 'explorer.exe', PChar('/select,"' + AFileName + '"'), nil, SW_SHOWNORMAL);
        end;
      Actions.CopyText :=
        procedure(AText: string)
        begin
          Clipboard.AsText := AText;
        end;
      Actions.OpenUrl :=
        procedure(AUrl: string)
        begin
          // Nur Webadressen; der Dialog hat sie schon geprüft.
          if TAtlasDiagnosticPackage.IsWebUrl(AUrl) then
          begin
            OpenTarget(AUrl);
          end;
        end;
      // „Auswerten“ (#3636): bekannte Ursachen neben dem Plugin, Knopf nach diagnostics.hangAnalysis.
      Actions.HangAnalysis.Enabled := TAtlasSettings.Current.DiagnosticsHangAnalysis;
      Actions.HangAnalysis.KnownFile := TAtlasIdeHangAnalysis.KnownFile(TAtlasIdeHost.InstallFolder);
      TAtlasGuard.Log('Problem melden (#766): Dialog geöffnet');
      TAtlasReportDialog.Execute(TAtlasIdePackageInput.Current, ReportFolder,
        TAtlasSettings.Current.WelcomePageHelpReportUrl, Actions);
    end);
end;

procedure TAtlasIdeHelp.Donate;
begin
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    begin
      if Active then
      begin
        OpenTarget(cAtlasDonateUrl);
      end;
    end);
end;

end.
