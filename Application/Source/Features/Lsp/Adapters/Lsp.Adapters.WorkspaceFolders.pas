/// <summary>Mehrere Projektordner in einem Editorfenster (Multi-Root-Workspaces): Ordner aus initialize und
/// didChangeWorkspaceFolders, dazu das Projekt je Ordner.</summary>
/// <remarks>Die Ordner kommen aus workspaceFolders in initialize (sonst rootUri bzw.
/// rootPath als einziger Ordner) und ändern sich über
/// workspace/didChangeWorkspaceFolders. Den Ordner selbst und die Wahl zu
/// einer Datei beschreibt Framework.WorkspaceFolders.
///
/// Projektgruppen (#648): Das Atlas-Plugin meldet die Projekte der Gruppe als
/// Einträge, deren uri auf die .dproj (oder .groupproj) zeigt. Path ist dann
/// der Ordner der Datei, ProjectFile die Datei selbst.</remarks>
unit Lsp.Adapters.WorkspaceFolders;

interface

uses
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Framework.WorkspaceFolders;

type
  TWorkspaceFoldersChangedEvent = reference to procedure(const AAdded, ARemoved: TArray<TWorkspaceFolder>);
  TLspWorkspaceFolders = class(TNoRefCountObject, IJsonRpcFeature)
  public const
    cDidChangeMethod = 'workspace/didChangeWorkspaceFolders';
  private
    FOnChanged: TWorkspaceFoldersChangedEvent;
    /// <summary>didChangeWorkspaceFolders: meldet hinzugefügte und entfernte Ordner an OnChanged, wenn sich etwas
    /// ändert.</summary>
    procedure HandleDidChange(const AParams: TJSONValue);
  public
    /// <summary>Registriert workspace/didChangeWorkspaceFolders am Dispatcher.</summary>
    procedure Attach(const ARegistrar: IJsonRpcRegistrar);
    /// <summary>Ordner aus den initialize-Parametern; leer ohne Arbeitsbereich.</summary>
    class function FromInitialize(const AParams: TJSONObject): TArray<TWorkspaceFolder>; static;
    /// <summary>Hinzugefügte und entfernte Ordner aus didChangeWorkspaceFolders.</summary>
    class procedure ParseChange(const AParams: TJSONValue; out AAdded, ARemoved: TArray<TWorkspaceFolder>); static;
    /// <summary>Capability workspace.workspaceFolders. Der Aufrufer übernimmt das Objekt.</summary>
    class function Capability: TJSONObject; static;
    /// <summary>Wird mit den hinzugefügten und entfernten Ordnern aufgerufen (Thread des Dispatchers).</summary>
    property OnChanged: TWorkspaceFoldersChangedEvent read FOnChanged write FOnChanged;
  end;

implementation

uses
  System.Generics.Collections,
  System.SysUtils,
  Atlas.Common.Documents.Uris;

function ReadFolders(const AValue: TJSONValue): TArray<TWorkspaceFolder>;
var
  mItem: TJSONValue;
  mUri, mName, mPath, mProjectFile: string;
begin
  Result := nil;
  if not (AValue is TJSONArray) then
  begin
    Exit;
  end;
  for mItem in TJSONArray(AValue) do
  begin
    if not mItem.TryGetValue<string>('uri', mUri) then
    begin
      Continue;
    end;
    mPath := TDocumentUris.ToPath(mUri);
    mProjectFile := '';
    if TWorkspaceFolderPaths.IsProjectFile(mPath) then
    begin
      mProjectFile := mPath;
      mPath := ExtractFileDir(mProjectFile);
    end;
    if not TWorkspaceFolderPaths.IsUsableRoot(mPath) then
    begin
      Continue;
    end;
    if not mItem.TryGetValue<string>('name', mName) then
    begin
      if mProjectFile <> '' then
      begin
        mName := ChangeFileExt(ExtractFileName(mProjectFile), '');
      end
      else
      begin
        mName := ExtractFileName(ExcludeTrailingPathDelimiter(mPath));
      end;
    end;
    Result := Result + [TWorkspaceFolder.Create(mPath, mName, mProjectFile)];
  end;
end;

{ TLspWorkspaceFolders }

procedure TLspWorkspaceFolders.HandleDidChange(const AParams: TJSONValue);
var
  mAdded, mRemoved: TArray<TWorkspaceFolder>;
begin
  ParseChange(AParams, mAdded, mRemoved);
  if ((Length(mAdded) > 0) or (Length(mRemoved) > 0)) and Assigned(FOnChanged) then
  begin
    FOnChanged(mAdded, mRemoved);
  end;
end;

procedure TLspWorkspaceFolders.Attach(const ARegistrar: IJsonRpcRegistrar);
begin
  ARegistrar.RegisterNotification(cDidChangeMethod, HandleDidChange);
end;

class function TLspWorkspaceFolders.FromInitialize(const AParams: TJSONObject): TArray<TWorkspaceFolder>;
var
  mValue: TJSONValue;
  mPath: string;
begin
  Result := nil;
  if AParams = nil then
  begin
    Exit;
  end;
  Result := ReadFolders(AParams.GetValue('workspaceFolders'));
  if Length(Result) > 0 then
  begin
    Exit;
  end;
  // Ältere Clients: nur ein Wurzelordner.
  mPath := '';
  mValue := AParams.GetValue('rootUri');
  if (mValue is TJSONString) and (mValue.Value <> '') then
  begin
    mPath := TDocumentUris.ToPath(mValue.Value);
  end
  else
  begin
    mValue := AParams.GetValue('rootPath');
    if mValue is TJSONString then
    begin
      mPath := mValue.Value;
    end;
  end;
  if TWorkspaceFolderPaths.IsUsableRoot(mPath) then
  begin
    Result := [TWorkspaceFolder.Create(mPath, ExtractFileName(ExcludeTrailingPathDelimiter(mPath)))];
  end;
end;

class procedure TLspWorkspaceFolders.ParseChange(const AParams: TJSONValue;
  out AAdded, ARemoved: TArray<TWorkspaceFolder>);
var
  mEvent: TJSONValue;
begin
  AAdded := nil;
  ARemoved := nil;
  if not (AParams is TJSONObject) then
  begin
    Exit;
  end;
  mEvent := TJSONObject(AParams).GetValue('event');
  if not (mEvent is TJSONObject) then
  begin
    Exit;
  end;
  AAdded := ReadFolders(TJSONObject(mEvent).GetValue('added'));
  ARemoved := ReadFolders(TJSONObject(mEvent).GetValue('removed'));
end;

class function TLspWorkspaceFolders.Capability: TJSONObject;
var
  mFolders: TJSONObject;
begin
  mFolders := TJSONObject.Create;
  mFolders.AddPair('supported', TJSONBool.Create(True));
  mFolders.AddPair('changeNotifications', TJSONBool.Create(True));
  Result := TJSONObject.Create;
  Result.AddPair('workspaceFolders', mFolders);
end;

end.
