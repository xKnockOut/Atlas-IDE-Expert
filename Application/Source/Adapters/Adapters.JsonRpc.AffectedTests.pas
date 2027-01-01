/// <summary>Anfrage atlas/affectedTests: betroffene Tests einer Änderung über git bzw. svn.</summary>
/// <remarks>
/// Host-Adapter der Anfrage atlas/affectedTests (IJsonRpcFeature): Arbeitsordner und Vergleichsbasis aus der Anfrage,
/// Projektdateien, Testprogramme und Optionen wie atlas/impact, Analyse über git bzw. svn.</remarks>
unit Adapters.JsonRpc.AffectedTests;

interface

uses
  Atlas.Common.Pascal.Contract,
  System.SysUtils,
  System.JSON,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Semantics.Impact,
  Editing.Contract.TestUnits,
  Atlas.Common.Testing.AffectedTests.Types,
  Core.AffectedTests,
  Core.VersionControlChanges,
  Core.Workspace.Registry,
  Core.Workspace.Settings,
  Atlas.Common.Semantics.References,
  Atlas.Common.Semantics.Contract.DocumentCommands,
  Lsp.Contract;

type
  TAffectedImpactFunc = reference to function(const AUri: string): TImpactOptions;

  /// <summary>Was atlas/affectedTests von der Komposition braucht.</summary>
  TAffectedTestsServices = record
    Workspaces: TCoreWorkspaceRegistry;
    Settings: TCoreWorkspaceSettings;
    Index: ISymbolIndex;
    EnsureUnit: TEnsureUnitFunc;
    /// <summary>Namensräume der Projekte für die Namensauflösung.</summary>
    Namespaces: TDocumentNamesFunc;
    /// <summary>Text mit ungespeicherten Puffern des Editors.</summary>
    ReadText: TReferenceReadText;
    /// <summary>Symbole, Includes und Declared je Datei aus ihrem Projekt; nil = Vordefinitionen.</summary>
    SourceOf: TPascalSourceFunc;
    /// <summary>Offene Dokumente (atlas/changedLines mit openDocuments).</summary>
    Documents: IDocumentStore;
    ProjectFiles: TDocumentNamesFunc;
    TestProgramOf: TEditingTestProgramFunc;
    /// <summary>Treffersicherheit und Zeitlimit wie atlas/impact.</summary>
    ImpactOptions: TAffectedImpactFunc;
    /// <summary>Vor rechenintensiven Hintergrundanfragen (atlas/coveredBy): erst die offene Datei prüfen lassen;
    /// nil = nicht warten.</summary>
    AwaitBackground: TLspAwaitBackground;
    /// <summary>Zugriff auf git bzw. svn für eine Anfrage; je Aufruf ein eigener Prozessstarter.</summary>
    VcsAccess: TFunc<TCoreVcsAccess>;
  end;

  /// <summary>Beantwortet atlas/affectedTests.</summary>
  TAffectedTestsRequest = class(TInterfacedObject, IJsonRpcFeature)
  private
    FServices: TAffectedTestsServices;
  public
    /// <summary>Anfrage mit den Diensten AServices.</summary>
    constructor Create(const AServices: TAffectedTestsServices);
    /// <summary>Meldet die Anfrage nebenläufig an; der Handler hält die Dienste, nicht dieses Objekt.</summary>
    procedure Attach(const ARegistrar: IJsonRpcRegistrar);
    /// <summary>Beantwortet atlas/affectedTests mit den Parametern AParams; ACancellation bricht ab.</summary>
    class function Handle(const AServices: TAffectedTestsServices; const AParams: TJSONValue;
      const ACancellation: IJsonRpcCancellationToken): TJSONValue; static;
    /// <summary>Arbeitsordner des Arbeitsbereichs zu AUri und Vergleichsbasis, Ungespeichertes und Tiefe aus der
    /// Anfrage; ohne Arbeitsbereich ein Fehler der Anfrage.</summary>
    class function QueryFor(const AServices: TAffectedTestsServices; AParams: TJSONObject;
      const AUri: string): TCoreAffectedQuery; static;
    /// <summary>Projektdateien, Testprogramme (auch das der Testunit zu AUri) und Optionen samt Testunits.</summary>
    class function RequestFor(const AServices: TAffectedTestsServices; const AUri: string;
      const ASettings: TServerSettings): TAffectedRequest; static;
  end;

implementation

uses
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Semantics.NameResolver,
  Core.Bootstrap,
  Core.Workspace,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Json,
  Atlas.Common.Testing.TestUnits.Settings,
  Atlas.Common.Testing.AffectedTests,
  Atlas.Common.Testing.AffectedTests.Report;

type
{$SCOPEDENUMS ON}
  TAffectedRequestText = (UriMissing, NoWorkspace);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TAffectedRequestText] of TAtlasText = (
    (De: 'Feld "textDocument.uri" fehlt in %s'; En: 'Field "textDocument.uri" is missing in %s'),
    (De: 'Kein Arbeitsbereich zu %s'; En: 'No workspace for %s'));

/// <summary>Text auf der Platte, ohne ungespeicherte Puffer des Editors.</summary>
function DiskSourceText(const AFileName: string; out AText: string): Boolean;
begin
  Result := TCoreBootstrap.ReadSourceText(AFileName, AText);
end;

/// <summary>Pfade aus dem Feld files (URIs) der Anfrage; leer ohne.</summary>
function FilesOf(AParams: TJSONObject): TArray<string>;
var
  mFile: string;
begin
  Result := nil;
  for mFile in TJsonRead.Strings(AParams, 'files') do
  begin
    Result := Result + [TDocumentUris.ToPath(mFile)];
  end;
end;

{ TAffectedTestsRequest }

constructor TAffectedTestsRequest.Create(const AServices: TAffectedTestsServices);
begin
  inherited Create;
  FServices := AServices;
end;

procedure TAffectedTestsRequest.Attach(const ARegistrar: IJsonRpcRegistrar);
var
  mServices: TAffectedTestsServices;
begin
  mServices := FServices;
  ARegistrar.RegisterConcurrentRequest(TAffectedTests.cMethod,
    function(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue
    begin
      Result := Handle(mServices, AParams, ACancellation);
    end);
end;

class function TAffectedTestsRequest.Handle(const AServices: TAffectedTestsServices;
  const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
var
  mUri: string;
  mSettings: TServerSettings;
  mQuery: TCoreAffectedQuery;
  mRequest: TAffectedRequest;
  mResolver: TNameResolver;
  mAccess: TCoreVcsAccess;
  mFound: TAffectedResult;
begin
  if not ((AParams is TJSONObject) and TJSONObject(AParams).TryGetValue<string>('textDocument.uri', mUri)) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
      cTexts[TAffectedRequestText.UriMissing].Fmt([TAffectedTests.cMethod]));
  end;
  mSettings := AServices.Settings.SettingsFor(mUri);
  mQuery := QueryFor(AServices, TJSONObject(AParams), mUri);
  mRequest := RequestFor(AServices, mUri, mSettings);
  mResolver := TNameResolver.Create(AServices.Index, AServices.EnsureUnit);
  try
    mResolver.Namespaces := AServices.Namespaces();
    try
      // Eigener Prozessstarter: git/svn laufen neben einem Compilerlauf. Über eine Variable: nie ein frisches
      // Objekt an einen const-Interface-Parameter.
      mAccess := AServices.VcsAccess();
      // git bzw. svn vergleichen die gespeicherten Dateien: Die geänderten Zeilen passen nur zum Text auf der
      // Platte, nicht zu einem ungespeicherten Puffer im Editor.
      mFound := TCoreAffectedTests.Run(mAccess, mSettings, mQuery,
        TCoreAffectedSources.New(mResolver, AServices.Index, DiskSourceText, AServices.SourceOf), mRequest,
        ACancellation);
    except
      on E: EAffectedTestsOff do
        Exception.RaiseOuterException(EJsonRpcError.Create(TJsonRpcErrorCode.cRequestFailed, E.Message));
      on E: EVcsChanges do
        Exception.RaiseOuterException(EJsonRpcError.Create(TJsonRpcErrorCode.cRequestFailed, E.Message));
    end;
  finally
    mResolver.Free;
  end;
  Result := TAffectedReport.ToJson(mFound);
end;

class function TAffectedTestsRequest.QueryFor(const AServices: TAffectedTestsServices;
  AParams: TJSONObject; const AUri: string): TCoreAffectedQuery;
var
  mWorkspace: TCoreWorkspace;
begin
  Result := Default(TCoreAffectedQuery);
  System.TMonitor.Enter(AServices.Workspaces.Lock);
  try
    mWorkspace := AServices.Workspaces.Pick(TDocumentUris.ToPath(AUri));
    if mWorkspace = nil then
    begin
      raise EJsonRpcError.Create(TJsonRpcErrorCode.cRequestFailed,
        cTexts[TAffectedRequestText.NoWorkspace].Fmt([AUri]));
    end;
    Result.WorkingDir := mWorkspace.Root;
  finally
    System.TMonitor.Exit(AServices.Workspaces.Lock);
  end;
  if not AParams.TryGetValue<string>('base', Result.Base) then
  begin
    Result.Base := '';
  end;
  if not AParams.TryGetValue<Boolean>('includeUncommitted', Result.IncludeUncommitted) then
  begin
    Result.IncludeUncommitted := True;
  end;
  if not AParams.TryGetValue<Integer>('depth', Result.Depth) then
  begin
    Result.Depth := 0;
  end;
  // Tests beim Speichern (#1775): nur die gespeicherten Dateien, verglichen mit dem letzten Commit.
  if not AParams.TryGetValue<Boolean>('sinceCommit', Result.SinceCommit) then
  begin
    Result.SinceCommit := False;
  end;
  Result.Files := FilesOf(AParams);
end;

class function TAffectedTestsRequest.RequestFor(const AServices: TAffectedTestsServices;
  const AUri: string; const ASettings: TServerSettings): TAffectedRequest;
var
  mProgram: TEditingTestProgram;
begin
  Result := Default(TAffectedRequest);
  Result.Files := AServices.ProjectFiles();
  Result.TestPrograms := TCoreAffectedTests.TestPrograms(Result.Files, AServices.ReadText);
  if AServices.TestProgramOf(AUri, mProgram) and (mProgram.FileName <> '') and
    (IndexText(mProgram.FileName, Result.TestPrograms) < 0) then
  begin
    Result.TestPrograms := Result.TestPrograms + [mProgram.FileName];
  end;
  // Treffersicherheit und Zeitlimit wie atlas/impact; Testunits aus allen Testprogrammen.
  Result.Options := AServices.ImpactOptions(AUri);
  Result.Options.Tests := TCoreAffectedTests.TestScope(TTestUnitSettings.From(ASettings).Pattern, Result.TestPrograms,
    AServices.ReadText);
end;

initialization
  TAtlasTextTables.Add('Adapters.JsonRpc.AffectedTests', cTexts);

end.
