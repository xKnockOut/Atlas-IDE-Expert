/// <summary>Umfeld einer Datei für die Testunits: Einstellungen, Wurzel und Testprogramm des Arbeitsbereichs.</summary>
/// <remarks>Das gefundene Testprogramm bleibt je Wurzel kurz gemerkt, weil die Code-Aktionen bei jeder Bewegung des
/// Cursors fragen.</remarks>
unit Editing.Internals.TestUnits.Contexts;

interface

uses
  System.Generics.Collections,
  Editing.Contract.TestUnits,
  Editing.Internals.TestUnits.Protocol;

type
  /// <summary>Umfeld je Datei, threadsicher.</summary>
  TTestUnitContexts = class
  private
    FServices: TEditingTestUnitServices;
    /// <summary>Gefundenes Testprogramm je Wurzel mit Zeitpunkt (#274); Sperre ist das Objekt selbst.</summary>
    FTestPrograms: TDictionary<string, TPair<string, UInt64>>;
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
    /// <summary>.dpr-Dateien direkt in ARoot und in seinen direkten Unterordnern.</summary>
    function DprFilesNear(const ARoot: string): TArray<string>;
  public
    /// <summary>Umfeld aus den Diensten AServices.</summary>
    constructor Create(const AServices: TEditingTestUnitServices);
    destructor Destroy; override;
    /// <summary>Umfeld der Testunits für AUri; False ohne Arbeitsbereich.</summary>
    function ContextFor(const AUri: string; out AContext: TTestUnitContext): Boolean;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.Reads,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Index.Contract,
  Atlas.Common.Testing.TestUnits.Settings,
  Atlas.Text.LogMarks,
  Atlas.Text.PathKeys,
  Editing.Internals.TestUnits;

const
  /// <summary>Testprogramm höchstens so lange merken; ein neu angelegtes wird danach gefunden.</summary>
  cCacheMs = 10000;

{ TTestUnitContexts }

constructor TTestUnitContexts.Create(const AServices: TEditingTestUnitServices);
begin
  inherited Create;
  FServices := AServices;
  FTestPrograms := TDictionary<string, TPair<string, UInt64>>.Create;
end;

destructor TTestUnitContexts.Destroy;
begin
  FreeAndNil(FTestPrograms);
  inherited;
end;

function TTestUnitContexts.SourceTextOrEmpty(const AFileName: string): string;
begin
  Result := TDocumentReads.TextOrEmpty(FServices.ReadText, AFileName);
end;

function TTestUnitContexts.DocumentOrFileExists(const AFileName: string): Boolean;
var
  mDocument: ITextDocument;
begin
  Result := FileExists(AFileName) or FServices.Documents.TryGet(TDocumentUris.FromPath(AFileName), mDocument);
end;

function TTestUnitContexts.ProjectUnitFile(const AUnitName: string): string;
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

function TTestUnitContexts.CachedTestProgram(const ARoot: string; out AProgram: string): Boolean;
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

procedure TTestUnitContexts.StoreTestProgram(const ARoot, AProgram: string);
begin
  System.TMonitor.Enter(FTestPrograms);
  try
    FTestPrograms.AddOrSetValue(TPathKeys.KeyOf(ARoot), TPair<string, UInt64>.Create(AProgram, TThread.GetTickCount64));
  finally
    System.TMonitor.Exit(FTestPrograms);
  end;
end;

function TTestUnitContexts.DprFilesNear(const ARoot: string): TArray<string>;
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

function TTestUnitContexts.ContextFor(const AUri: string; out AContext: TTestUnitContext): Boolean;
var
  mWorkspace: TEditingTestWorkspace;
  mFound: string;
begin
  AContext := Default(TTestUnitContext);
  if not FServices.WorkspaceOf(TDocumentUris.ToPath(AUri), mWorkspace) then
  begin
    Result := False;
    Exit;
  end;
  AContext.Settings := TTestUnitSettings.From(mWorkspace.Settings);
  AContext.Root := mWorkspace.Root;
  AContext.ReadText := SourceTextOrEmpty;
  AContext.SourceOf := FServices.SourceOf;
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
    // Projekte der Gruppe zuerst, dann .dpr in der Wurzel und eine Ebene darunter.
    AContext.TestProgram := TTestUnits.FindTestProgram(mWorkspace.MainSources + DprFilesNear(AContext.Root), AContext.ReadText);
    StoreTestProgram(AContext.Root, AContext.TestProgram);
  end;
end;

end.
