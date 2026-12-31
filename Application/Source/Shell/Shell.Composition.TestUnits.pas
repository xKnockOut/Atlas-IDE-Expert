/// <summary>Testunit anlegen und wechseln.</summary>
/// <remarks>
/// Internals-Rolle Shell: Testunit anlegen und wechseln (#274, #189). Umfeld einer Datei für die Testunits
/// (Einstellungen und Wurzel des Ordners, Testprogramm), gemerktes Testprogramm je Wurzel, Code-Aktionen und
/// Befehl. Die Komposition reicht Dokumente, Index, Quelltext und die Arbeitsbereiche (unter ihrer Sperre) als
/// Dienste herein.</remarks>
unit Shell.Composition.TestUnits;

interface

uses
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.JsonRpc.Contract.Commands,
  Lsp.Adapters.Commands,
  Editing.TestUnits.Protocol,
  Editing.TestFromDebug.Protocol,
  Core.Workspace,
  Shell.Composition.Contract;

type
  TShellTestUnitReadText = TDocumentReadText;
  /// <summary>Arbeitsbereich zur Datei; nur unter der Sperre der Arbeitsbereiche aufzurufen.</summary>
  TShellTestUnitPickFunc = reference to function(const AFileName: string): TCoreWorkspace;

  /// <summary>Was die Testunits von der Komposition brauchen.</summary>
  TShellTestUnitServices = record
    Logger: ILogger;
    Documents: IDocumentStore;
    Index: ISymbolIndex;
    /// <summary>Geöffnete Dokumente vor der Platte.</summary>
    ReadText: TShellTestUnitReadText;
    VisitWorkspaces: TShellVisitWorkspacesProc;
    PickWorkspace: TShellTestUnitPickFunc;
  end;

  /// <summary>Testunits des Servers: Umfeld je Datei, Code-Aktionen und Befehl.</summary>
  TShellTestUnits = class
  private
    FServices: TShellTestUnitServices;
    FTestUnits: TTestUnitsProtocol;
    /// <summary>Test aus dem Debug-Halt (#1873) über FTestUnits.</summary>
    FFromDebug: TTestFromDebugProtocol;
    /// <summary>Gefundenes Testprogramm je Wurzel mit Zeitpunkt (#274); Sperre ist das Objekt selbst.</summary>
    FTestPrograms: TDictionary<string, TPair<string, UInt64>>;
    /// <summary>Befehle zu Testfällen, Zweigen und Mutanten.</summary>
    FCaseFeatures: TArray<IServerCommandFeature>;
    /// <summary>Umfeld des Arbeitsbereichs von AFileName in AContext, Testprogramme zur Wahl in ACandidates; False
    /// ohne.</summary>
    function Workspace(const AFileName: string; var AContext: TTestUnitContext;
      out ACandidates: TArray<string>): Boolean;
    /// <summary>Text von AFileName; '' ohne.</summary>
    function SourceTextOrEmpty(const AFileName: string): string;
    /// <summary>True, wenn AFileName auf der Platte oder als offenes Dokument existiert.</summary>
    function DocumentOrFileExists(const AFileName: string): Boolean;
    /// <summary>Datei der Projekt-Unit AUnitName; '' bei Bibliotheken und unbekannten Units.</summary>
    function ProjectUnitFile(const AUnitName: string): string;
    /// <summary>Gemerktes Testprogramm unter ARoot; False ohne oder wenn es veraltet ist.</summary>
    function CachedTestProgram(const ARoot: string; out AProgram: string): Boolean;
    /// <summary>Merkt das Testprogramm AProgram für ARoot.</summary>
    procedure StoreTestProgram(const ARoot, AProgram: string);
    /// <summary>.dpr-Dateien in ARoot und seinen Unterordnern.</summary>
    function DprFilesNear(const ARoot: string): TArray<string>;
  public
    /// <summary>Testunits mit den Diensten AServices.</summary>
    constructor Create(const AServices: TShellTestUnitServices);
    destructor Destroy; override;
    /// <summary>Umfeld der Testunits für AUri; False ohne Arbeitsbereich.</summary>
    function ContextFor(const AUri: string; out AContext: TTestUnitContext): Boolean;
    /// <summary>Code-Aktionen der Testunits in Zeile ALine.</summary>
    function Actions(const AUri: string; ALine: Integer): TArray<TJSONObject>;
    /// <summary>Befehle atlas.server.testUnit, atlas.server.testFromDebugStop und atlas.server.boundaryTests
    /// (#2173).</summary>
    procedure RegisterCommand(ACommands: TLspCommands);
    /// <summary>Befehle atlas.server.testCases (#1879), atlas.server.boundaryCases (#2173),
    /// atlas.server.propertyCase (#2629), atlas.server.mutants (#1460) und atlas.server.mutantCases (#2406); sie
    /// lesen über ReadText, geöffnete Dokumente vor der Platte.</summary>
    procedure RegisterCaseCommands(ACommands: TLspCommands);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Projects.Contract,
  Editing.TestUnits,
  Editing.BoundaryTests.Protocol,
  Lsp.Adapters.TestCases,
  Editing.BoundaryCases.Protocol,
  Editing.PropertyCases,
  Editing.MutantCases.Protocol,
  Lsp.Adapters.Mutants,
  Lsp.Adapters.Branches,
  Atlas.Text.LogMarks,
  Atlas.Text.PathKeys,
  Atlas.Common.Testing.TestUnits.Settings;

const
  /// <summary>Testprogramm höchstens so lange merken; ein neu angelegtes wird danach gefunden.</summary>
  cCacheMs = 10000;

/// <summary>AReadText über die URI statt des Pfads.</summary>
function UriReader(const AReadText: TShellTestUnitReadText): TDocumentReadText;
var
  mReadText: TShellTestUnitReadText;
begin
  mReadText := AReadText;
  // Closure: Free Pascal bricht ab, wenn eine Methode einer Klasse aus einer anderen Unit als Referenz geht.
  Result :=
    function(const AUri: string; out AText: string): Boolean
    begin
      Result := mReadText(TDocumentUris.ToPath(AUri), AText);
    end;
end;

{ TShellTestUnits }

constructor TShellTestUnits.Create(const AServices: TShellTestUnitServices);
var
  mReadUri: TDocumentReadText;
begin
  inherited Create;
  FServices := AServices;
  FTestPrograms := TDictionary<string, TPair<string, UInt64>>.Create;
  FTestUnits := TTestUnitsProtocol.Create(FServices.Documents, ContextFor);
  FFromDebug := TTestFromDebugProtocol.Create(FTestUnits);
  mReadUri := UriReader(FServices.ReadText);
  FCaseFeatures := TArray<IServerCommandFeature>.Create(TLspTestCases.Create(mReadUri), TLspMutants.Create(mReadUri),
    TLspBranches.Create(mReadUri));
end;

destructor TShellTestUnits.Destroy;
begin
  FreeAndNil(FFromDebug);
  FreeAndNil(FTestUnits);
  FreeAndNil(FTestPrograms);
  inherited Destroy;
end;

function TShellTestUnits.Workspace(const AFileName: string; var AContext: TTestUnitContext;
  out ACandidates: TArray<string>): Boolean;
var
  mFound: Boolean;
  mContext: TTestUnitContext;
  mCandidates: TArray<string>;
begin
  mFound := False;
  mContext := AContext;
  mCandidates := nil;
  FServices.VisitWorkspaces(
    procedure(const AWorkspaces: TArray<TCoreWorkspace>)
    var
      mWorkspace, mOther: TCoreWorkspace;
      mInfo: TProjectInfo;
    begin
      mWorkspace := FServices.PickWorkspace(AFileName);
      mFound := mWorkspace <> nil;
      if not mFound then
      begin
        Exit;
      end;
      mContext.Settings := TTestUnitSettings.From(mWorkspace.Configuration.Settings);
      mContext.Root := mWorkspace.Root;
      // Projekte der Gruppe zuerst, dann .dpr in der Wurzel und eine Ebene darunter.
      for mOther in AWorkspaces do
      begin
        if mOther.State.Project(mInfo) and (mInfo.MainSource <> '') then
        begin
          mCandidates := mCandidates + [mInfo.MainSource];
        end;
      end;
    end);
  AContext := mContext;
  ACandidates := mCandidates;
  Result := mFound;
end;

function TShellTestUnits.SourceTextOrEmpty(const AFileName: string): string;
begin
  Result := TDocumentReads.TextOrEmpty(FServices.ReadText, AFileName);
end;

function TShellTestUnits.DocumentOrFileExists(const AFileName: string): Boolean;
var
  mDocument: ITextDocument;
begin
  Result := FileExists(AFileName) or FServices.Documents.TryGet(TDocumentUris.FromPath(AFileName), mDocument);
end;

function TShellTestUnits.ProjectUnitFile(const AUnitName: string): string;
var
  mUnit: TUnitIndex;
begin
  if FServices.Index.FindUnit(AUnitName, mUnit) and not mUnit.Library_ then
  begin
    Result := mUnit.FileName;
  end
  else
  begin
    Result := '';
  end;
end;

function TShellTestUnits.CachedTestProgram(const ARoot: string; out AProgram: string): Boolean;
var
  mCached: TPair<string, UInt64>;
begin
  System.TMonitor.Enter(FTestPrograms);
  try
    Result := FTestPrograms.TryGetValue(TPathKeys.KeyOf(ARoot), mCached) and
      (TThread.GetTickCount64 - mCached.Value < cCacheMs);
  finally
    System.TMonitor.Exit(FTestPrograms);
  end;
  AProgram := '';
  if Result then
  begin
    AProgram := mCached.Key;
  end;
end;

procedure TShellTestUnits.StoreTestProgram(const ARoot, AProgram: string);
begin
  System.TMonitor.Enter(FTestPrograms);
  try
    FTestPrograms.AddOrSetValue(TPathKeys.KeyOf(ARoot), TPair<string, UInt64>.Create(AProgram, TThread.GetTickCount64));
  finally
    System.TMonitor.Exit(FTestPrograms);
  end;
end;

function TShellTestUnits.DprFilesNear(const ARoot: string): TArray<string>;
var
  mFolder: string;
begin
  Result := nil;
  try
    Result := TDirectory.GetFiles(ARoot, '*.dpr', TSearchOption.soTopDirectoryOnly);
    for mFolder in TDirectory.GetDirectories(ARoot) do
    begin
      if not ExtractFileName(mFolder).StartsWith('.') then
      begin
        Result := Result + TDirectory.GetFiles(mFolder, '*.dpr', TSearchOption.soTopDirectoryOnly);
      end;
    end;
  except
    on E: EInOutError do
      FServices.Logger.Debug('Testprojekt: Ordner nicht lesbar: ' + TLogMarks.Text(E.Message));
  end;
end;

function TShellTestUnits.ContextFor(const AUri: string; out AContext: TTestUnitContext): Boolean;
var
  mCandidates: TArray<string>;
  mFound: string;
begin
  AContext := Default(TTestUnitContext);
  if not Workspace(TDocumentUris.ToPath(AUri), AContext, mCandidates) then
  begin
    Result := False;
    Exit;
  end;
  AContext.ReadText := SourceTextOrEmpty;
  AContext.Exists := DocumentOrFileExists;
  // Nur der Index: Diese Abfrage läuft bei jeder Code-Aktion und soll nichts nachladen.
  AContext.FindUnit := ProjectUnitFile;
  AContext.Index := FServices.Index;
  Result := True;
  if AContext.Settings.Project <> '' then
  begin
    mFound := AContext.Settings.Project;
    if not TPath.IsPathRooted(mFound) then
    begin
      mFound := TPath.Combine(AContext.Root, mFound);
    end;
    AContext.TestProgram := ChangeFileExt(ExpandFileName(mFound), '.dpr');
  end
  else if not CachedTestProgram(AContext.Root, AContext.TestProgram) then
  begin
    AContext.TestProgram := TTestUnits.FindTestProgram(mCandidates + DprFilesNear(AContext.Root), AContext.ReadText);
    StoreTestProgram(AContext.Root, AContext.TestProgram);
  end;
end;

function TShellTestUnits.Actions(const AUri: string; ALine: Integer): TArray<TJSONObject>;
begin
  Result := FTestUnits.Actions(AUri, ALine);
end;

procedure TShellTestUnits.RegisterCommand(ACommands: TLspCommands);
begin
  // Closure: Free Pascal bricht ab, wenn eine Methode einer Klasse aus einer anderen Unit als Referenz geht.
  // Nebenläufig: derselbe Weg wie die Code-Aktionen (sonst bis 9 s in der Schlange).
  ACommands.RegisterConcurrent(TTestUnitsProtocol.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := FTestUnits.Execute(AArguments);
    end);
  ACommands.RegisterConcurrent(TTestFromDebugProtocol.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := FFromDebug.Execute(AArguments);
    end);
  ACommands.RegisterConcurrent(TBoundaryTestsProtocol.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := TBoundaryTestsProtocol.Execute(FTestUnits, AArguments);
    end);
end;

procedure TShellTestUnits.RegisterCaseCommands(ACommands: TLspCommands);
var
  mFeature: IServerCommandFeature;
  mReadUri: TDocumentReadText;
begin
  mReadUri := UriReader(FServices.ReadText);
  for mFeature in FCaseFeatures do
  begin
    mFeature.RegisterCommands(ACommands);
  end;
  ACommands.RegisterConcurrent(TBoundaryCasesProtocol.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := TBoundaryCasesProtocol.Execute(AArguments, mReadUri);
    end);
  ACommands.RegisterConcurrent(TPropertyCases.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := TPropertyCases.Execute(AArguments, mReadUri);
    end);
  ACommands.RegisterConcurrent(TMutantCasesProtocol.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := TMutantCasesProtocol.Execute(AArguments, mReadUri);
    end);
end;

end.
