/// <summary>Dateiänderungen von Client und eigenem Beobachter: Einstellungen, Projekte und Index nachziehen.</summary>
/// <remarks>
/// Host-Rolle Shell: verbindet die Meldungen des Clients und des eigenen Beobachters (workspace/
/// didChangeWatchedFiles) mit ihrer Verarbeitung in Core.Workspace.FileChanges (#500, #264). Ungespeicherte Stände
/// gehen nach der Tipp-Pause in den Index (#492), geänderte uses prüfen offene Units neu (#896).</remarks>
unit Shell.Composition.FileChanges;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Logging.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.Dispatcher,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Lsp.Adapters.WatchedFiles,
  Lsp.Contract.Editor,
  Core.Workspace.FileChanges,
  Core.Workspace.Registry,
  Shell.Composition.Configuration;

type

  /// <summary>Was die Dateiänderungen von der Komposition brauchen.</summary>
  TShellFileChangesServices = record
    Logger: ILogger;
    Workspaces: TCoreWorkspaceRegistry;
    Transport: IJsonRpcTransport;
    Configuration: TShellConfiguration;
    /// <summary>Offene Dateien gebündelt neu prüfen.</summary>
    RefreshLater: TCoreFileChangesProc;
    /// <summary>Im Editor getippt: Die Projektprüfung macht Platz (#1247).</summary>
    Typed: TCoreFileChangesProc;
    /// <summary>Gespeichert oder von außen geändert: die Dateien und ihre Nutzer neu prüfen (#1247).</summary>
    Affected: TCoreFileChangesFilesProc;
  end;

  /// <summary>Dateiänderungen von außen und aus dem Editor für Index, Ordner und Einstellungen.</summary>
  TShellFileChanges = class
  private
    FServices: TShellFileChangesServices;
    FChanges: TCoreFileChanges;
    FWatchedFiles: TLspWatchedFiles;
    FIndexRefresh: ILspIndexRefresh;
    FUsesChanges: ILspUsesChanges;
    /// <summary>Nach der Tipp-Pause: ungespeicherten Stand in alle Ordner, die die Datei kennen.</summary>
    procedure ApplyTypedText(const AFileName, AText: string);
    /// <summary>Dienste der Verarbeitung in Core.</summary>
    function ChangeServices: TCoreFileChangesServices;
    /// <summary>Schreibt einen Fehler beim Auffrischen des Index nach der Tipp-Pause ins Log.</summary>
    procedure RefreshFailed(E: Exception);
  public
    /// <summary>Dateiänderungen mit den Diensten AServices.</summary>
    constructor Create(const AServices: TShellFileChangesServices);
    destructor Destroy; override;
    /// <summary>Meldet didChangeWatchedFiles am Dispatcher an.</summary>
    procedure Attach(ADispatcher: TJsonRpcDispatcher);
    /// <summary>Meldet die Beobachtung beim Client an, sofern er sie kann.</summary>
    procedure RegisterWatchers(const AInitializeParams: TJSONObject);
    /// <summary>Beendet die Tipp-Pause; zuerst beim Beenden, weil eine laufende Übernahme die Ordner nutzt.
    /// </summary>
    procedure StopRefresh;
    /// <summary>Dateiänderungen von außen: Projektdateien laden neu, Quelltexte aktualisieren den Index.</summary>
    procedure Handle(const AChanges: TArray<TFileChange>);
    /// <summary>Dokument im Editor geändert oder geschlossen: Tipp-Pause bzw. Stand der Platte (#492).</summary>
    procedure DocumentEvent(AKind: TDocumentEventKind; const AFileName, AText: string);
  end;

implementation

uses
  Atlas.Text.LogMarks,
  Lsp.Providers.IndexRefresh;

{ TShellFileChanges }

constructor TShellFileChanges.Create(const AServices: TShellFileChangesServices);
var
  mRefresh: TLspIndexRefresh;
begin
  inherited Create;
  FServices := AServices;
  FChanges := TCoreFileChanges.Create(ChangeServices);
  FWatchedFiles := TLspWatchedFiles.Create(FServices.Transport);
  FWatchedFiles.OnChanged := Handle;
  FUsesChanges := TLspUsesChanges.Create;
  mRefresh := TLspIndexRefresh.Create(TLspIndexRefresh.cDefaultDelayMs, ApplyTypedText);
  mRefresh.OnError := RefreshFailed;
  FIndexRefresh := mRefresh;
end;

destructor TShellFileChanges.Destroy;
begin
  StopRefresh;
  FreeAndNil(FWatchedFiles);
  FreeAndNil(FChanges);
  inherited Destroy;
end;

function TShellFileChanges.ChangeServices: TCoreFileChangesServices;
var
  mConfiguration: TShellConfiguration;
begin
  mConfiguration := FServices.Configuration;
  Result := Default(TCoreFileChangesServices);
  Result.Logger := FServices.Logger;
  Result.Workspaces := FServices.Workspaces;
  Result.RefreshLater := FServices.RefreshLater;
  Result.Affected := FServices.Affected;
  // Closures: Free Pascal bricht ab, wenn eine Methode eines fremden Objekts als Referenz geht.
  Result.IsGlobalSettingsFile :=
    function(const AFileName: string): Boolean
    begin
      Result := mConfiguration.IsGlobalSettingsFile(AFileName);
    end;
  Result.LoadGlobalSettings :=
    procedure
    begin
      mConfiguration.LoadGlobalSettings;
    end;
  Result.ConfigurationChanged :=
    procedure(const AFileName: string)
    begin
      mConfiguration.FileChanged(AFileName);
    end;
  Result.IsProjectFile :=
    function(const AFileName: string): Boolean
    begin
      Result := TLspWatchedFiles.IsProjectFile(AFileName);
    end;
end;

procedure TShellFileChanges.ApplyTypedText(const AFileName, AText: string);
begin
  // Geänderte uses (#896): Ein Unit-Zyklus anderer offener Units kann über diese Unit laufen; der Graph
  // folgt dem Index, die Neuprüfung ist gebündelt.
  if FChanges.ApplyTypedText(AFileName, AText) and FUsesChanges.Changed(AFileName, AText) then
  begin
    FServices.RefreshLater();
  end;
end;

procedure TShellFileChanges.RefreshFailed(E: Exception);
begin
  FServices.Logger.Warning('Index nach Tipp-Pause: ' + TLogMarks.Text(E.Message));
end;

procedure TShellFileChanges.Attach(ADispatcher: TJsonRpcDispatcher);
begin
  FWatchedFiles.Attach(ADispatcher);
end;

procedure TShellFileChanges.RegisterWatchers(const AInitializeParams: TJSONObject);
begin
  FWatchedFiles.RegisterWatchers(AInitializeParams);
end;

procedure TShellFileChanges.StopRefresh;
begin
  // Die letzte Referenz: verwirft Geplantes und wartet auf eine laufende Übernahme.
  FIndexRefresh := nil;
  FUsesChanges := nil;
end;

procedure TShellFileChanges.Handle(const AChanges: TArray<TFileChange>);
begin
  FChanges.Handle(AChanges);
end;

procedure TShellFileChanges.DocumentEvent(AKind: TDocumentEventKind; const AFileName, AText: string);
begin
  if FIndexRefresh = nil then
  begin
    Exit;
  end;
  case AKind of
    TDocumentEventKind.Changed:
      begin
        FIndexRefresh.Changed(AFileName, AText);
        FServices.Typed();
      end;
    TDocumentEventKind.Closed:
      if TLspIndexRefresh.Applies(AFileName) then
      begin
        FIndexRefresh.Closed(AFileName);
        FUsesChanges.Forget(AFileName);
        Handle(TArray<TFileChange>.Create(TFileChange.Create(AFileName, TFileChangeKind.Changed)));
      end;
  else
    // Übrige Werte bewusst ohne Wirkung.
  end;
end;

end.
