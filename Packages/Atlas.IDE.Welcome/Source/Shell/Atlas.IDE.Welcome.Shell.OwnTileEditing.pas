/// <summary>„Kachel bearbeiten“ in der IDE: Dialog mit Tracker, Palette und Projekt, Kacheln der .atlas.</summary>
/// <remarks>
/// Eigene Kacheln der Willkommensseite (#3807), IDE-Teil: Die Optionsseite und das Kontextmenü einer Kachel öffnen
/// hierüber denselben Dialog. Den Tracker liefert die Registry von Base bei jedem Zugriff neu (Modulregel 2).</remarks>
unit Atlas.IDE.Welcome.Shell.OwnTileEditing;

interface

uses
  Atlas.IDE.Welcome.Page.Contract.OwnTiles,
  Atlas.Plugin.OwnTiles.Contract;

type
  /// <summary>Verbindet den Dialog der eigenen Kacheln mit der IDE.</summary>
  TAtlasIdeOwnTileEditing = class
  public
    /// <summary>Kacheln aus der .atlas des aktiven Projekts als JSON-Text; '' ohne.</summary>
    class function TeamTiles: string; static;
    /// <summary>Neue Auswahlquellen für einen Dialog.</summary>
    class function Choices: IAtlasOwnTileChoices; static;
    /// <summary>ATile im Dialog bearbeiten lassen; False bei Abbruch oder Fehler. Passt auf TAtlasOwnTileEdit.
    /// </summary>
    class function Edit(var ATile: TAtlasOwnTile): Boolean; static;
    /// <summary>Hinweis AText zeigen, z. B. zur Höchstzahl; wie die Tafel bei einem vergebenen Layoutnamen.</summary>
    class procedure ShowNotice(const AText: string); static;
  end;

implementation

uses
  System.UITypes,
  Vcl.Dialogs,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Foundation.IssueQueries,
  Atlas.ToolsApi.Projects.TeamFile,
  Atlas.IDE.Welcome.Page.Hosting.OwnTileDialog,
  Atlas.IDE.Welcome.Adapters.OwnTileChoices,
  Atlas.Plugin.Commands.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Welcome.Shell.PageAccess;

{ TAtlasIdeOwnTileEditing }

class function TAtlasIdeOwnTileEditing.TeamTiles: string;
begin
  Result := TAtlasIdeTeamFile.Current.WelcomeTiles;
end;

class function TAtlasIdeOwnTileEditing.Choices: IAtlasOwnTileChoices;
var
  mSources: TAtlasOwnTileChoiceSources;
begin
  mSources := Default(TAtlasOwnTileChoiceSources);
  mSources.Tracker :=
    function: IAtlasIssueQueries
    var
      mTracker: IAtlasIssueQueries;
    begin
      // Ohne Tracker setzt First nil.
      TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasIssueQueries, mTracker);
      Result := mTracker;
    end;
  mSources.Commands :=
    function: TArray<TAtlasCommand>
    begin
      Result := TAtlasIdeHost.PaletteCommands;
    end;
  mSources.Project :=
    function: string
    begin
      Result := TAtlasIdeFiles.ActiveProjectFile;
    end;
  Result := TAtlasOwnTileChoices.Create(mSources);
end;

class procedure TAtlasIdeOwnTileEditing.ShowNotice(const AText: string);
begin
  MessageDlg(AText, mtInformation, [mbOK], 0);
end;

class function TAtlasIdeOwnTileEditing.Edit(var ATile: TAtlasOwnTile): Boolean;
var
  mTile: TAtlasOwnTile;
  mDone: Boolean;
begin
  mTile := ATile;
  mDone := False;
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    begin
      mDone := TAtlasOwnTileDialog.Execute(mTile, Choices, TAtlasPageRules.Views.OwnTiles);
    end);
  if mDone then
  begin
    ATile := mTile;
  end;
  Result := mDone;
end;

end.
