/// <summary>Optionssuche in der IDE: setzt die Dienste aus Serverbefehl, Projekt, Projektoptionen, Zwischenablage und
/// Meldungen zusammen.</summary>
/// <remarks>
/// Optionssuche (#792) in der IDE: setzt die Dienste des Fensters „Optionen suchen“
/// (Atlas.IDE.Build.ProjectOptionSearch.Hosting.Service) mit allem zusammen, was nur die IDE kann: den Serverbefehl im
/// Hintergrund (nebenläufig zu anderen Befehlen, gebunden an den Scope des Moduls), das aktive Projekt, die
/// Projektoptionen der IDE auf der Seite des Treffers (Open Tools API plus inoffizielle Seitenwahl), die Zwischenablage
/// und die Meldungsansicht. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.ProjectOptionSearch;

interface

uses
  Atlas.Plugin.Commands.Contract,
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasBuildShellProjectOptionSearch = class
  public
    /// <summary>Dienste an den Teil anmelden; AScope bindet die Antworten des Servers an das Modul.</summary>
    class procedure Start(const AScope: IAtlasModuleScope); static;
    /// <summary>Dienste zurücknehmen; spätere Antworten erreichen nichts mehr.</summary>
    class procedure Stop; static;
    /// <summary>Sind die Dienste angemeldet?</summary>
    class function Started: Boolean; static;
    /// <summary>Befehl „Optionen suchen …“.</summary>
    class procedure Show; static;
    /// <summary>Zusatzquelle „option:“ der Befehlspalette; nil, solange der Teil nicht läuft.</summary>
    class function PaletteSource: IAtlasPaletteSource; static;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Clipbrd,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.Host,
  Atlas.ToolsApi.Files.Service,
  Atlas.ToolsApi.Files.ProjectOptionsPage,
  Atlas.IDE.Build.ProjectOptionSearch.Contract,
  Atlas.IDE.Build.ProjectOptionSearch.Providers.View,
  Atlas.IDE.Build.ProjectOptionSearch.Adapters.Palette,
  Atlas.IDE.Build.ProjectOptionSearch.Hosting.Texts,
  Atlas.IDE.Build.ProjectOptionSearch.Hosting.Service;

var
  GScope: IAtlasModuleScope;
  GStarted: Boolean;

/// <summary>Nebenläufig zu einem Hintergrundbefehl; startet den Server bei Bedarf.</summary>
function RunCommand(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean;
begin
  Result := (TAtlasIdeHost.ActiveSession <> nil) and
    TAtlasIdeHost.RunServerCommandAsync(GScope, TAtlasFeature.Build, ACommand, AArgumentsJson, ATimeoutMs, ADone);
end;

procedure HostMessage(AText: string);
begin
  TAtlasIdeHost.Message(AText);
end;

procedure CopyToClipboard(const AText: string);
begin
  Clipboard.AsText := AText;
end;

/// <summary>Projektoptionen von AProject öffnen und den Knoten wählen, den die Rechnung (Score) für die Seite
/// am besten bewertet.</summary>
function OpenPage(const AProject: string; const ALeaves, AGroups: TArray<string>): Boolean;
var
  mLogic: IAtlasOptionSearchLogic;
begin
  mLogic := TAtlasOptionSearchReader.Create;
  Result := TAtlasIdeOptionsPage.Open(AProject,
    function(const AText: string; const AAncestors: TArray<string>): Integer
    begin
      Result := mLogic.Score(ALeaves, AGroups, AText, AAncestors);
    end);
end;

{ TAtlasBuildShellProjectOptionSearch }

class procedure TAtlasBuildShellProjectOptionSearch.Start(const AScope: IAtlasModuleScope);
var
  mServices: TAtlasOptionSearchServices;
begin
  GScope := AScope;
  mServices := Default(TAtlasOptionSearchServices);
  mServices.Logic := TAtlasOptionSearchReader.Create;
  mServices.Run := RunCommand;
  mServices.Project :=
    function: string
    begin
      Result := TAtlasIdeFiles.ActiveProjectFile;
    end;
  mServices.OpenPage := OpenPage;
  mServices.Copy := CopyToClipboard;
  mServices.Message := HostMessage;
  TAtlasIdeOptionSearch.Install(mServices);
  GStarted := True;
end;

class procedure TAtlasBuildShellProjectOptionSearch.Stop;
begin
  TAtlasIdeOptionSearch.Uninstall;
  GScope := nil;
  GStarted := False;
end;

class function TAtlasBuildShellProjectOptionSearch.Started: Boolean;
begin
  Result := GStarted;
end;

class procedure TAtlasBuildShellProjectOptionSearch.Show;
begin
  TAtlasIdeOptionSearch.Execute('');
end;

class function TAtlasBuildShellProjectOptionSearch.PaletteSource: IAtlasPaletteSource;
var
  mTexts: TAtlasOptionSearchPaletteTexts;
begin
  Result := nil;
  if not GStarted then
  begin
    Exit;
  end;
  mTexts := Default(TAtlasOptionSearchPaletteTexts);
  mTexts.Title := TAtlasOptionSearchStrings.Text(TAtlasOptionSearchTextId.PaletteTitle);
  mTexts.Status := TAtlasOptionSearchStrings.Text(TAtlasOptionSearchTextId.PaletteStatus);
  mTexts.Empty := TAtlasOptionSearchStrings.Text(TAtlasOptionSearchTextId.PaletteEmpty);
  mTexts.NoHits := TAtlasOptionSearchStrings.Text(TAtlasOptionSearchTextId.PaletteNoHits);
  mTexts.Searching := TAtlasOptionSearchStrings.Text(TAtlasOptionSearchTextId.Reading);
  mTexts.NoServer := TAtlasOptionSearchStrings.Text(TAtlasOptionSearchTextId.NoServer);
  mTexts.Value := TAtlasOptionSearchStrings.ValueSummary;
  Result := TAtlasOptionSearchPaletteSource.Create(mTexts, TAtlasIdeOptionSearch.Query, TAtlasIdeOptionSearch.OpenHit,
    TAtlasIdeOptionSearch.CopyHit);
end;

end.
