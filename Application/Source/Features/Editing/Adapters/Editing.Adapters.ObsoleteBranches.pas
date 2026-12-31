/// <summary>Befehl atlas.server.obsoleteBranches: alle veralteten Versionszweige eines Projekts auf einmal als ein
/// WorkspaceEdit.</summary>
/// <remarks>
/// Befehl atlas.server.obsoleteBranches (#574): alle veralteten Versionszweige eines Projekts auf einmal, als ein
/// WorkspaceEdit mit je einer Änderung je Zweig und Datei. Das Plugin zeigt ihn in der Vorschau (Datei, Zeile, vorher
/// und nachher) und übernimmt ihn mit einem Rückgängig-Schritt je Datei. Argument:
///   [{"project": Pfad oder URI der .dproj ('' = das aktive Projekt)}]
/// Antwort: {"project", "minimum": Name der ältesten unterstützten Version, "branches": Zahl, "files": [{"file", "uri",
/// "branches"}], "edit": WorkspaceEdit}; ohne Zweige fehlt "edit". Gelesen wird über die offenen Puffer des Servers,
/// sonst von der Platte; das Plugin schickt vorher den Stand der offenen Dateien (SyncOpenBuffers). Welche Zweige
/// veraltet sind, bestimmt TVersionBranches (Atlas.Common.Pascal.VersionBranches), die Einstellung versions.minimum
/// des Projekts (sonst minDelphiVersion, sonst Delphi 12) die Versionen.</remarks>
unit Editing.Adapters.ObsoleteBranches;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.JsonRpc.Contract.Commands,
  Atlas.Common.Pascal.IncludeFiles;

type
  /// <summary>versions.minimum des Projekts AProject ('' ohne Einstellung).</summary>
  TObsoleteBranchesMinimum = reference to function(const AProject: string): string;

  /// <summary>Was der Befehl von seinem Aufrufer braucht.</summary>
  TObsoleteBranchesSources = record
    /// <summary>Das aktive Projekt, wenn das Argument keines nennt; '' ohne.</summary>
    DefaultProject: string;
    Minimum: TObsoleteBranchesMinimum;
    FileExists: TIncludeFileExists;
    ReadText: TIncludeReadText;
  end;

  /// <summary>Quellen zum Zeitpunkt eines Aufrufs.</summary>
  TObsoleteBranchesSourcesFunc = reference to function: TObsoleteBranchesSources;

  /// <summary>Befehl atlas.server.obsoleteBranches; er liest nur und läuft nebenläufig.</summary>
  TObsoleteBranchesProtocol = class(TInterfacedObject, IServerCommandFeature)
  public const
    cCommand = 'atlas.server.obsoleteBranches';
  private
    FSources: TObsoleteBranchesSourcesFunc;
  public
    /// <summary>Befehl mit den Quellen ASources, je Aufruf neu gefragt.</summary>
    constructor Create(const ASources: TObsoleteBranchesSourcesFunc);
    /// <inheritdoc/>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
    /// <summary>Antwort wie im Kopf beschrieben; EJsonRpcError ohne Projekt oder bei einer unlesbaren Projektdatei.
    /// Der Aufrufer übernimmt das Objekt.</summary>
    class function Run(const AArguments: TJSONArray; const ASources: TObsoleteBranchesSources): TJSONObject; static;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONObject (H2443)
  Atlas.Text.Json,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.VersionBranches,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.ObsoleteBranches,
  Editing.Internals.WorkspaceChanges;

{$SCOPEDENUMS ON}

type
  TObsoleteBranchesText = (NoProject);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TObsoleteBranchesText] of TAtlasText = (
    (De: 'Es ist kein Projekt geladen.'; En: 'No project is loaded.'));

/// <summary>Die Änderung eines Zweigs: Der Block wird durch den gewählten Teil ersetzt.</summary>
function BranchEdits(const AFile: TObsoleteFile): TArray<TTextEdit>;
var
  mBranch: TObsoleteBranch;
begin
  Result := nil;
  for mBranch in AFile.Branches do
  begin
    Result := Result + [TTextEdit.Create(mBranch.Block, mBranch.Replacement)];
  end;
end;

/// <summary>Eintrag der Dateiliste: Datei, URI und Zahl der Zweige.</summary>
function FileJson(const AFile: TObsoleteFile): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('file', AFile.FileName);
  Result.AddPair('uri', TDocumentUris.FromPath(AFile.FileName));
  Result.AddPair('branches', TJSONNumber.Create(Length(AFile.Branches)));
end;

/// <summary>Projekt aus dem Argument, sonst das aktive; EJsonRpcError ohne.</summary>
function ProjectOf(const AArguments: TJSONArray; const ASources: TObsoleteBranchesSources): string;
var
  mOptions: TJSONObject;
begin
  mOptions := nil;
  if (AArguments <> nil) and (AArguments.Count > 0) then
  begin
    mOptions := TJsonRead.AsObject(AArguments.Items[0]);
  end;
  Result := Trim(TJsonRead.Text(mOptions, 'project'));
  if Result <> '' then
  begin
    Result := TDocumentUris.PathOrSelf(Result);
  end
  else
  begin
    Result := ASources.DefaultProject;
  end;
  if Result = '' then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TObsoleteBranchesText.NoProject].Text);
  end;
  Result := ChangeFileExt(Result, '.dproj');
end;

/// <summary>Antwort zu AScan; der WorkspaceEdit nur, wenn es Zweige gibt.</summary>
function AnswerOf(const AScan: TObsoleteScan): TJSONObject;
var
  mFiles: TJSONArray;
  mChanges: TWorkspaceChanges;
  mFile: TObsoleteFile;
begin
  Result := TJSONObject.Create;
  Result.AddPair('project', AScan.Project);
  Result.AddPair('minimum', AScan.Minimum);
  Result.AddPair('branches', TJSONNumber.Create(AScan.BranchCount));
  mFiles := TJSONArray.Create;
  Result.AddPair('files', mFiles);
  mChanges := TWorkspaceChanges.Create;
  try
    for mFile in AScan.Files do
    begin
      mFiles.AddElement(FileJson(mFile));
      mChanges.Add(mFile.FileName, BranchEdits(mFile));
    end;
    if mChanges.FileCount > 0 then
    begin
      Result.AddPair('edit', mChanges.ToJson);
    end;
  finally
    mChanges.Free;
  end;
end;

{ TObsoleteBranchesProtocol }

constructor TObsoleteBranchesProtocol.Create(const ASources: TObsoleteBranchesSourcesFunc);
begin
  inherited Create;
  FSources := ASources;
end;

procedure TObsoleteBranchesProtocol.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.RegisterConcurrent(cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := Run(AArguments, FSources());
    end);
end;

class function TObsoleteBranchesProtocol.Run(const AArguments: TJSONArray;
  const ASources: TObsoleteBranchesSources): TJSONObject;
var
  mProject, mMinimum: string;
begin
  mProject := ProjectOf(AArguments, ASources);
  mMinimum := '';
  if Assigned(ASources.Minimum) then
  begin
    mMinimum := ASources.Minimum(mProject);
  end;
  try
    Result := AnswerOf(TObsoleteBranchScan.Collect(mProject, mMinimum, ASources.FileExists, ASources.ReadText));
  except
    on E: EProjectError do
    begin
      Exception.RaiseOuterException(EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, E.Message));
    end;
  end;
end;

initialization
  TAtlasTextTables.Add('Editing.Adapters.ObsoleteBranches', cTexts);

end.
