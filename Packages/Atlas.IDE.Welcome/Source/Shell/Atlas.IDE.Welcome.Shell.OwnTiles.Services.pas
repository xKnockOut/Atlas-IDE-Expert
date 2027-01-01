/// <summary>Fragen der eigenen Kacheln an die laufende IDE: Tracker, Seite, Zahlen, Browser.</summary>
/// <remarks>
/// Einzelne Zugänge für die Anbindung der eigenen Kacheln (#3807, Atlas.IDE.Welcome.Shell.OwnTiles.Host), ohne eigenen
/// Zustand. Ein Programm startet nur OpenWeb, und nur für Adressen, die TWebAddress annimmt. Hauptthread.</remarks>
unit Atlas.IDE.Welcome.Shell.OwnTiles.Services;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.IssueQueries,
  Atlas.IDE.Base.Foundation.WelcomeTiles,
  Atlas.IDE.Welcome.Page.Contract.OwnTileStates;

type
  TAtlasIdeOwnTileServices = class
  public
    /// <summary>Jetzt (UTC).</summary>
    class function UtcNow: TDateTime; static;
    /// <summary>Der Tracker, wenn sein Modul läuft; sonst nil.</summary>
    class function Tracker: IAtlasIssueQueries; static;
    /// <summary>Die Willkommensseite; nil, solange sie nichts bereitstellt.</summary>
    class function Board: IAtlasWelcomeBoard; static;
    /// <summary>Zahlen des Projekts AProject aus Problemliste und Zusammenfassungen; ATestProject ist sein
    /// Testprojekt, '' ohne.</summary>
    class function NumbersOf(const AProject, ATestProject: string): TAtlasOwnTileNumbers; static;
    /// <summary>Stand der Problemliste; 0 ohne.</summary>
    class function FindingsVersion: Integer; static;
    /// <summary>AUrl im Browser öffnen. Die einzige Stelle der eigenen Kacheln, die ein Programm startet: nichts als
    /// http und https kommt durch, auch wenn jemand die Einstellungen von Hand geändert hat.</summary>
    class procedure OpenWeb(const AUrl: string); static;
    /// <summary>Adresse des Issues AKey beim angemeldeten Tracker (#1123); '' ohne.</summary>
    class function IssueUrl(const AKey: string): string; static;
    /// <summary>AAction über die Nachrichtenschleife ausführen.</summary>
    class procedure Later(const AAction: TProc); static;
  end;

implementation

uses
  Winapi.Windows,
  Winapi.ShellAPI,
  System.DateUtils,
  Atlas.IDE.Base.Core.IssueLinks,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Projects.Summaries,
  Atlas.ToolsApi.Problems.Controller,
  Atlas.IDE.Welcome.Page.Providers.OwnTileNumbers,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Problems.Store,
  Atlas.Plugin.Projects.Summary,
  Atlas.Text.WebAddress,
  Atlas.IDE.Welcome.Page.Contract.OwnTileQueries;

/// <summary>Zusammenfassung des Projekts AProject; leer ohne.</summary>
function SummaryOf(const AProject: string): TAtlasProjectSummary;
var
  mSummary: TAtlasProjectSummary;
begin
  Result := Default(TAtlasProjectSummary);
  if (AProject <> '') and TAtlasProjectSummaries.Load(TAtlasIdeProjectSummaries.Folder, AProject, mSummary) then
  begin
    Result := mSummary;
  end;
end;

{ TAtlasIdeOwnTileServices }

class function TAtlasIdeOwnTileServices.UtcNow: TDateTime;
begin
  Result := TTimeZone.Local.ToUniversalTime(Now);
end;

class function TAtlasIdeOwnTileServices.Tracker: IAtlasIssueQueries;
var
  mTracker: IAtlasIssueQueries;
begin
  // Ohne Tracker setzt First nil.
  TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasIssueQueries, mTracker);
  Result := mTracker;
end;

class function TAtlasIdeOwnTileServices.Board: IAtlasWelcomeBoard;
var
  mItem: IInterface;
begin
  // Nicht über TAtlasModuleContributions: Beim Aufbau gilt das eigene Modul noch nicht als aktiv.
  Result := nil;
  for mItem in AtlasModuleRegistry.FindAll(IAtlasWelcomeBoard) do
  begin
    if Result = nil then
    begin
      Supports(mItem, IAtlasWelcomeBoard, Result);
    end;
  end;
end;

class function TAtlasIdeOwnTileServices.NumbersOf(const AProject, ATestProject: string): TAtlasOwnTileNumbers;
var
  mCounts: IAtlasOwnTileCounts;
begin
  Result := Default(TAtlasOwnTileNumbers);
  mCounts := TAtlasOwnTileCounts.Create(TAtlasProblemsController.Current);
  mCounts.CountFindings(ExtractFileDir(AProject), Result);
  mCounts.TakeSummaries(SummaryOf(AProject), SummaryOf(ATestProject),
    SummaryOf(TAtlasIdeProjectSummaries.GroupOf(AProject)), Result);
end;

class function TAtlasIdeOwnTileServices.FindingsVersion: Integer;
var
  mStore: TAtlasProblemStore;
begin
  Result := 0;
  mStore := TAtlasProblemsController.Current;
  if mStore <> nil then
  begin
    Result := mStore.Version;
  end;
end;

class function TAtlasIdeOwnTileServices.IssueUrl(const AKey: string): string;
begin
  Result := TAtlasIssueLinks.Url(AtlasModuleRegistry, AKey);
end;

class procedure TAtlasIdeOwnTileServices.OpenWeb(const AUrl: string);
begin
  if TWebAddress.IsValid(AUrl) then
  begin
    ShellExecute(0, 'open', PChar(AUrl), nil, nil, SW_SHOWNORMAL);
  end;
end;

class procedure TAtlasIdeOwnTileServices.Later(const AAction: TProc);
var
  mAction: TProc;
begin
  mAction := AAction;
  TAtlasMainThread.ForceQueue(TAtlasFeature.WelcomePage,
    procedure
    begin
      mAction();
    end);
end;

end.
