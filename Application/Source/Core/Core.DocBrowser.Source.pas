/// <summary>Quelle des Doku-Browsers: Doku-Modell und Projekte aus den Arbeitsbereichen des Servers.</summary>
/// <remarks>
/// Host-Rolle Core: gemeinsame Grundlage der Anfragen, des Baums (Core.DocBrowser.Tree) und der Webseiten
/// (Core.DocBrowser.Server) des Doku-Browsers (#2429, #2430). textDocument einer Anfrage wählt die Einstellungen
/// (hints.xmlDocAtBody); ohne gelten die Vorgaben. "visibility": "all" zeigt auch private Mitglieder.</remarks>
unit Core.DocBrowser.Source;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.DocBrowser.Model,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.Contract.DocumentCommands,
  Atlas.Common.Semantics.References,
  Core.DocBrowser.Projects,
  Core.Workspace.Registry,
  Core.Workspace.Settings;

type
  /// <summary>Woraus der Doku-Browser liest.</summary>
  TCoreDocSource = record
    /// <summary>Arbeitsbereiche; nil = ohne Projekte.</summary>
    Workspaces: TCoreWorkspaceRegistry;
    Settings: TCoreWorkspaceSettings;
    Index: ISymbolIndex;
    /// <summary>Dateien der Projekte; nil = ohne.</summary>
    ProjectFiles: TDocumentNamesFunc;
    /// <summary>Text mit ungespeicherten Puffern des Editors.</summary>
    ReadText: TReferenceReadText;
    /// <summary>Doku-Modell der Projektdateien nach den Parametern AParams (nil = Vorgaben); ACancelled (darf nil sein)
    /// bricht das Lesen ab. Der Aufrufer gibt es frei.</summary>
    function Browser(const AParams: TJSONValue; const ACancelled: TFunc<Boolean>): TDocBrowser;
    /// <summary>Zählt die Doku am Rumpf (hints.xmlDocAtBody) nach den Parametern AParams?</summary>
    function BodyDocs(const AParams: TJSONValue): Boolean;
    /// <summary>Projekte der Arbeitsbereiche mit ihren Dateien; Ordner ohne Projekt fallen weg.</summary>
    function ProjectList: TArray<TDocTreeProject>;
    /// <summary>Text AName aus AParams; '' ohne.</summary>
    class function Field(const AParams: TJSONValue; const AName: string): string; static;
  end;

implementation

uses
  Atlas.Common.Projects.Contract,
  Atlas.Common.Semantics.Hints.Settings,
  Core.Workspace;

{ TCoreDocSource }

class function TCoreDocSource.Field(const AParams: TJSONValue; const AName: string): string;
begin
  if not ((AParams is TJSONObject) and TJSONObject(AParams).TryGetValue<string>(AName, Result)) then
  begin
    Result := '';
  end;
end;

function TCoreDocSource.BodyDocs(const AParams: TJSONValue): Boolean;
begin
  Result := THintSettings.From(Settings.SettingsFor(Field(AParams, 'textDocument.uri'))).XmlDocAtBody;
end;

function TCoreDocSource.Browser(const AParams: TJSONValue; const ACancelled: TFunc<Boolean>): TDocBrowser;
var
  mInput: TDocBrowserInput;
begin
  mInput := Default(TDocBrowserInput);
  mInput.Index := Index;
  if Assigned(ProjectFiles) then
  begin
    mInput.Files := ProjectFiles();
  end;
  mInput.ReadText := ReadText;
  mInput.BodyDocs := BodyDocs(AParams);
  mInput.ShowPrivate := SameText(Field(AParams, 'visibility'), 'all');
  mInput.Cancelled := ACancelled;
  Result := TDocBrowser.Create(mInput);
end;

function TCoreDocSource.ProjectList: TArray<TDocTreeProject>;
var
  mWorkspace: TCoreWorkspace;
  mInfo: TProjectInfo;
  mProject: TDocTreeProject;
begin
  Result := nil;
  if Workspaces = nil then
  begin
    Exit;
  end;
  System.TMonitor.Enter(Workspaces.Lock);
  try
    for mWorkspace in Workspaces.Items do
    begin
      mProject := Default(TDocTreeProject);
      mProject.FileName := mWorkspace.Setup.ProjectFile;
      if (mProject.FileName = '') and mWorkspace.State.Project(mInfo) then
      begin
        mProject.FileName := mInfo.FileName;
      end;
      if mProject.FileName = '' then
      begin
        Continue;
      end;
      mProject.Name := ChangeFileExt(ExtractFileName(mProject.FileName), '');
      mProject.Files := mWorkspace.State.ProjectFiles;
      Result := Result + [mProject];
    end;
  finally
    System.TMonitor.Exit(Workspaces.Lock);
  end;
end;

end.
