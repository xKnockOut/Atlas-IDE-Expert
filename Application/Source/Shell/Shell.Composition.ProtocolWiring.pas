/// <summary>Verdrahtung von Protokoll und Dokumenten mit Verteiler, Watchdog, Lebenszyklus und
/// Dokumentspeicher.</summary>
/// <remarks>
/// Verdrahtung von Protokoll und Dokumenten: Teilwurzel Protokoll mit Verteiler, Watchdog und
/// Lebenszyklus; Dokumentspeicher, Synchronisation, Absturzfälle, Compilerläufe und die Teilwurzel Diagnosen.
/// Closures fragen die Teile erst beim Aufruf, weil Kern, Index und Sitzung später entstehen.</remarks>
unit Shell.Composition.ProtocolWiring;

interface

uses
  Shell.Composition.DiagnosticsArea,
  Shell.Composition.Parts;

type
  /// <summary>Legt Protokoll, Dokumente, Compilerläufe und Diagnosen in den Teilen an.</summary>
  TShellProtocolWiring = class abstract
  private
    /// <summary>Teil von Documents (#1355): Absturzfälle und Sicherheitsnetz mit Dokumenten, Einstellungen
    /// und Benachrichtigung an den Client.</summary>
    class procedure CrashCases(AParts: TShellParts); static;
    /// <summary>Teil von Documents: Compilerläufe (#40, #261) mit dem Kommandozeilen-Compiler.</summary>
    class procedure Compile(AParts: TShellParts); static;
    /// <summary>Teil von Diagnostics: was die Diagnosen aus Kern und Index brauchen.</summary>
    class procedure CoreSources(AParts: TShellParts; var AServices: TShellDiagnosticsAreaServices); static;
    /// <summary>Teil von Documents: Syntax- und Pull-Diagnosen, Compilerergebnisse.</summary>
    class procedure Diagnostics(AParts: TShellParts); static;
  public
    /// <summary>Teilwurzel Protokoll mit Verteiler, Watchdog und Lebenszyklus.</summary>
    class procedure Protocol(AParts: TShellParts); static;
    /// <summary>Dokumentspeicher, Synchronisation, Absturzfälle, Compilerläufe und Diagnosen.</summary>
    class procedure Documents(AParts: TShellParts); static;
  end;

implementation

uses
  Atlas.Common.Pascal.Contract,
  System.SysUtils,
  System.StrUtils,
  System.JSON,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Common.Documents.Uris,
  Lsp.Adapters.TextDocumentSync,
  Atlas.Common.Index.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Compiler.Contract,
  Atlas.Common.Compiler.Results,
  Atlas.Common.Configuration.Files,
  Framework.Server,
  Shell.Composition.Platform,
  Adapters.Checks.ProjectFindings,
  Core.Workspace,
  Shell.Composition.Core,
  Core.Workspace.Registry,
  Shell.Composition.Capabilities,
  Shell.Composition.Protocol,
  Shell.Composition.CompileSetup,
  Atlas.Common.Semantics.Contract,
  Atlas.Common.Documents.FileEncoding;

/// <summary>Kanonischer Pfad für den Dokumentspeicher.</summary>
function CanonicalPath(const APath: string): string;
begin
  Result := TServerPlatform.CanonicalizePath(APath);
end;

{ TShellProtocolWiring }

class procedure TShellProtocolWiring.CrashCases(AParts: TShellParts);
begin
  AParts.Protocol.CreateCrashCases(AParts.Documents, AParts.Encodings,
    function(const AUri: string): TArray<string>
    var
      mCore: TShellCore;
      mWorkspace: TCoreWorkspace;
    begin
      Result := nil;
      mCore := AParts.Core;
      if (mCore <> nil) and (mCore.Configuration.GlobalSettingsFile <> '') then
      begin
        Result := Result + [mCore.Configuration.GlobalSettingsFile];
      end;
      if not StartsText('file:', AUri) or (mCore = nil) then
      begin
        Exit;
      end;
      System.TMonitor.Enter(mCore.Workspaces.Lock);
      try
        mWorkspace := mCore.Workspaces.WorkspaceOf(TDocumentUris.ToPath(AUri));
        if mWorkspace <> nil then
        begin
          Result := Result + [ExistingOrLegacyFile(mWorkspace.Root, cConfigurationFileName,
            cLegacyConfigurationFileName)];
        end;
      finally
        System.TMonitor.Exit(mCore.Workspaces.Lock);
      end;
    end,
    procedure(const AMethod: string; AParams: TJSONObject)
    begin
      AParts.NotifyClient(AMethod, AParams);
    end);
end;

class procedure TShellProtocolWiring.Compile(AParts: TShellParts);
var
  mServices: TShellCompileSetupServices;
begin
  AParts.CompilerProcess := TProcessRunner.Create;
  mServices := Default(TShellCompileSetupServices);
  mServices.Logger := AParts.Channel.Logger;
  mServices.Transport := AParts.Channel.Transport;
  mServices.Process := AParts.CompilerProcess;
  mServices.Workspaces :=
    function: TCoreWorkspaceRegistry
    begin
      Result := AParts.Core.Workspaces;
    end;
  mServices.Publish :=
    procedure(const AFiles: TArray<string>)
    begin
      AParts.DiagnosticsArea.Syntax.RefreshFiles(AFiles);
    end;
  AParts.Compile := TShellCompileSetup.NewHost(mServices);
end;

class procedure TShellProtocolWiring.CoreSources(AParts: TShellParts; var AServices: TShellDiagnosticsAreaServices);
begin
  // Closures: Kern und Index entstehen erst nach den Diagnosen (CoreWiring).
  AServices.Core :=
    function: TShellCore
    begin
      Result := AParts.Core;
    end;
  AServices.SourceOf :=
    function(const AFileName: string): TPascalSource
    begin
      Result := TShellCore.SourceIn(AParts.Core, AFileName);
    end;
  AServices.Index :=
    function: ISymbolIndex
    begin
      Result := AParts.Index;
    end;
  AServices.Findings :=
    function: IProjectFindingsCache
    begin
      Result := nil;
      if AParts.Core <> nil then
      begin
        Result := AParts.Core.Findings;
      end;
    end;
  AServices.SettingsKey :=
    function: string
    begin
      Result := '';
      if AParts.Core <> nil then
      begin
        Result := AParts.Core.Workspaces.SettingsKey;
      end;
    end;
end;

class procedure TShellProtocolWiring.Diagnostics(AParts: TShellParts);
var
  mServices: TShellDiagnosticsAreaServices;
begin
  mServices := Default(TShellDiagnosticsAreaServices);
  mServices.Logger := AParts.Channel.Logger;
  mServices.Transport := AParts.Channel.Transport;
  mServices.Dispatcher := AParts.Protocol.Dispatcher;
  mServices.Documents := AParts.Documents;
  mServices.Encodings := AParts.Encodings;
  CoreSources(AParts, mServices);
  AParts.RuntimeReports := TCompilerResults.Create;
  mServices.CompilerMessages :=
    function(const AFileName: string): TArray<TCompilerMessage>
    begin
      Result := AParts.Compile.Results.MessagesFor(AFileName) + AParts.RuntimeReports.MessagesFor(AFileName);
    end;
  mServices.UsesContext :=
    function(const AUri: string; out AContext: TUsesContext): Boolean
    begin
      Result := AParts.UsesContextFor(AUri, AContext);
    end;
  // Das Diagnoselog entsteht erst mit der Sitzung; bis dahin heißt jede Datei 'unit' (#1094).
  mServices.FileLabel :=
    function(const AFileName: string): string
    begin
      Result := 'unit';
      if AParts.Session <> nil then
      begin
        Result := AParts.Session.FileLabel(AFileName);
      end;
    end;
  mServices.RequestTimeout :=
    function: Cardinal
    begin
      Result := AParts.CurrentRequestTimeout;
    end;
  AParts.DiagnosticsArea := TShellDiagnosticsArea.Create(mServices);
end;

class procedure TShellProtocolWiring.Protocol(AParts: TShellParts);
var
  mServices: TShellProtocolServices;
begin
  mServices.Logger := AParts.Channel.Logger;
  mServices.TimeoutMs := TShellParts.cRequestTimeoutMs;
  mServices.Capabilities :=
    function: TJSONObject
    begin
      Result := TShellCapabilities.Build;
      // Pull-Diagnosen nur für Clients, die sie können; sonst bleibt es bei publishDiagnostics (#82).
      AParts.DiagnosticsArea.ApplyClientCapabilities(AParts.Protocol.Lifecycle.InitializeParams, Result);
    end;
  AParts.Protocol := TShellProtocol.Create(mServices);
end;

class procedure TShellProtocolWiring.Documents(AParts: TShellParts);
begin
  AParts.Documents := TDocumentStore.Create(CanonicalPath);
  AParts.Encodings := TFileEncodingDefaults.Create;
  AParts.TextDocumentSync := TLspTextDocumentSync.Create(AParts.Documents);
  AParts.TextDocumentSync.Attach(AParts.Protocol.Dispatcher);
  CrashCases(AParts);
  Compile(AParts);
  Diagnostics(AParts);
end;

end.
