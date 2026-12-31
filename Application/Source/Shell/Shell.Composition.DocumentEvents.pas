/// <summary>Ereignisse des Dokumentspeichers: Absturzfälle, Tipp-Pause, Arbeitsbereiche, Index und Compiler nach dem
/// Speichern.</summary>
/// <remarks>
/// Ereignisse des Dokumentspeichers: Absturzfälle (#1355), Tipp-Pause im Index (#492), abgeleitete und
/// zurückgestellte Arbeitsbereiche (#175, #648), Index und Compiler nach dem Speichern (#500, #40) und Änderungen an
/// atlas.json. Ohne eigenen Zustand: Attach meldet einen Hörer an, der die Dienste festhält.</remarks>
unit Shell.Composition.DocumentEvents;

interface

uses
  Atlas.Common.Documents.Contract,
  Core.Workspace,
  Core.CrashCases,
  Shell.Composition.Core,
  Shell.Composition.Compile,
  Shell.Composition.FileChanges;

type
  /// <summary>Der Kern; besteht, sobald Ereignisse kommen.</summary>
  TShellDocumentCoreFunc = reference to function: TShellCore;
  /// <summary>Absturzfälle; nil nach dem Freigeben.</summary>
  TShellDocumentCrashCasesFunc = reference to function: TCoreCrashCases;
  /// <summary>Compilerläufe (#40).</summary>
  TShellDocumentCompileFunc = reference to function: TShellCompileHost;
  /// <summary>Dateiänderungen und Tipp-Pause; nil, solange sie noch nicht bestehen.</summary>
  TShellDocumentFileChangesFunc = reference to function: TShellFileChanges;
  /// <summary>Ordner aus geöffneten Dateien ableiten (RAD Studio, #175)?</summary>
  TShellDocumentDeriveFunc = reference to function: Boolean;

  /// <summary>Was die Ereignisse der Dokumente brauchen; die Funktionen fragen erst beim Ereignis.</summary>
  TShellDocumentEventServices = record
    Core: TShellDocumentCoreFunc;
    CrashCases: TShellDocumentCrashCasesFunc;
    Compile: TShellDocumentCompileFunc;
    FileChanges: TShellDocumentFileChangesFunc;
    DeriveWorkspaces: TShellDocumentDeriveFunc;
  end;

  /// <summary>Verteilt die Ereignisse des Dokumentspeichers.</summary>
  TShellDocumentEvents = class
  private
    /// <summary>Übernimmt das Ereignis AKind zu AFileName mit Text AText in Index und Arbeitsbereiche.</summary>
    class procedure IndexEvent(const AServices: TShellDocumentEventServices; AKind: TDocumentEventKind;
      const AFileName, AText: string); static;
    /// <summary>Nach dem Speichern von AFileName: Index auffrischen und je nach Einstellung kompilieren.</summary>
    class procedure SourceSaved(const AServices: TShellDocumentEventServices; const AFileName: string); static;
    /// <summary>Arbeitsbereich zu AFileName unter der Sperre der Arbeitsbereiche.</summary>
    class function LockedWorkspaceOf(ACore: TShellCore; const AFileName: string): TCoreWorkspace; static;
  public
    /// <summary>Meldet am Dokumentspeicher einen Hörer an, der AServices festhält.</summary>
    class procedure Attach(const ADocuments: IDocumentStore; const AServices: TShellDocumentEventServices); static;
    /// <summary>Ein Ereignis an ADocument verteilen.</summary>
    class procedure Handle(const AServices: TShellDocumentEventServices; AKind: TDocumentEventKind;
      const ADocument: ITextDocument); static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Compiler.Backend,
  Atlas.Common.Compiler.Settings,
  Atlas.Common.Configuration.Files;

{ TShellDocumentEvents }

class procedure TShellDocumentEvents.IndexEvent(const AServices: TShellDocumentEventServices;
  AKind: TDocumentEventKind; const AFileName, AText: string);
var
  mFileChanges: TShellFileChanges;
  mWorkspace: TCoreWorkspace;
begin
  // Tipp-Pause (#492): ungespeicherten Stand in den Index; beim Schließen wieder den der Platte.
  mFileChanges := AServices.FileChanges();
  if mFileChanges <> nil then
  begin
    mFileChanges.DocumentEvent(AKind, AFileName, AText);
  end;
  if AKind <> TDocumentEventKind.Opened then
  begin
    Exit;
  end;
  if AServices.DeriveWorkspaces() then
  begin
    AServices.Core().Folders.Derive(AFileName);
  end;
  // Zurückgestelltes Projekt der Gruppe (index.projectGroup = false): jetzt indizieren (#648).
  mWorkspace := LockedWorkspaceOf(AServices.Core(), AFileName);
  // Nur der Thread der Nachrichtenschleife entfernt Arbeitsbereiche; mWorkspace bleibt gültig.
  if (mWorkspace <> nil) and mWorkspace.Setup.Deferred then
  begin
    mWorkspace.Activate;
  end;
end;

class procedure TShellDocumentEvents.SourceSaved(const AServices: TShellDocumentEventServices;
  const AFileName: string);
var
  mCore: TShellCore;
  mWorkspace: TCoreWorkspace;
  mOnSave: Boolean;
  mChoice: TCompilerBackendChoice;
begin
  mCore := AServices.Core();
  // Index nachziehen (#500): Clients ohne Dateiüberwachung (IDE-Plugin) melden nur das Speichern;
  // bei einer .inc liest der Index die einbindenden Units neu ein.
  if not SameText(ExtractFileExt(AFileName), '.dpk') then
  begin
    AServices.FileChanges().Handle([TFileChange.Create(AFileName, TFileChangeKind.Changed)]);
  end;
  System.TMonitor.Enter(mCore.Workspaces.Lock);
  try
    mWorkspace := mCore.Workspaces.WorkspaceOf(AFileName);
    mOnSave := (mWorkspace <> nil) and TCompilerSettings.From(mWorkspace.Configuration.Settings).OnSave;
  finally
    System.TMonitor.Exit(mCore.Workspaces.Lock);
  end;
  if mOnSave then
  begin
    AServices.Compile().Start(AFileName, False, mChoice);
  end;
end;

class function TShellDocumentEvents.LockedWorkspaceOf(ACore: TShellCore; const AFileName: string): TCoreWorkspace;
begin
  System.TMonitor.Enter(ACore.Workspaces.Lock);
  try
    Result := ACore.Workspaces.WorkspaceOf(AFileName);
  finally
    System.TMonitor.Exit(ACore.Workspaces.Lock);
  end;
end;

class procedure TShellDocumentEvents.Attach(const ADocuments: IDocumentStore;
  const AServices: TShellDocumentEventServices);
var
  mServices: TShellDocumentEventServices;
begin
  mServices := AServices;
  ADocuments.Subscribe(
    procedure(AKind: TDocumentEventKind; const ADocument: ITextDocument)
    begin
      Handle(mServices, AKind, ADocument);
    end);
end;

class procedure TShellDocumentEvents.Handle(const AServices: TShellDocumentEventServices; AKind: TDocumentEventKind;
  const ADocument: ITextDocument);
var
  mCrashCases: TCoreCrashCases;
  mFileName: string;
begin
  // Sicherheitsnetz (#1355): Ein geänderter Inhalt beendet das Überspringen für diese Datei.
  mCrashCases := AServices.CrashCases();
  if (mCrashCases <> nil) and (AKind = TDocumentEventKind.Changed) then
  begin
    mCrashCases.DocumentChanged(ADocument.Uri, ADocument.Text);
  end;
  mFileName := TDocumentUris.ToPath(ADocument.Uri);
  if StartsText('file:', ADocument.Uri) then
  begin
    IndexEvent(AServices, AKind, mFileName, ADocument.Text);
  end;
  // Nach dem Speichern einer Quelldatei kompilieren (#40), abschaltbar über compiler.onSave.
  if (AKind = TDocumentEventKind.Saved) and MatchText(ExtractFileExt(mFileName), ['.pas', '.dpr', '.dpk', '.inc']) then
  begin
    SourceSaved(AServices, mFileName);
  end
  else if IsConfigurationFileName(ExtractFileName(mFileName)) then
  begin
    AServices.Core().Configuration.DocumentEvent(AKind, ADocument);
  end;
end;

end.
