/// <summary>Befehl atlas.server.buildFingerprint (#569): Fingerabdruck eines Builds aus Projektoptionen und
/// Inhalts-Hashes der Units, um zu entscheiden, ob und was neu übersetzt werden muss.</summary>
/// <remarks>
/// Befehl atlas.server.buildFingerprint (#569): Fingerabdruck eines Builds im LSP-Server. Der Server liest die Dateien
/// selbst (Inhalt als Hash, mit Zwischenspeicher je Zeitstempel und Größe), das Plugin schickt nur Projekt,
/// Konfiguration, Plattform und Compilerversion. Argument: [{"project": .dproj (Pfad oder URI), "config",
/// "platform", "compiler": "37.0", "mode": "check" (Vorgabe) | "store"}].
///   check: vergleicht den heutigen Stand mit dem gespeicherten und sagt, was neu zu übersetzen ist.
///   store: speichert den heutigen Stand (nach einem erfolgreichen Build).
/// Antwort: { project, config, platform, mode, pending, known, scope: "none" | "units" | "all", units: [Name],
///   changeCount, changes: [{ kind, name, before, after }] (die ersten cMaxChanges), files: Zahl der Dateien, ms,
///   sourceUnits: [Name] (nur bei scope "all") }.
///   sourceUnits (F-12, ab 2.5.0): alle Units mit Quelltext, die der Server kennt (jeder Knoten des Uses-Graphen,
///   also Projekt und Suchpfade, nicht nur die vom Projekt erreichten). Das Plugin löscht bei "all" nur deren .dcu;
///   .dcu ohne Quelltext (nur als DCU gelieferte Komponenten) bleiben. Fehlt das Feld (älterer Server), löscht das
///   Plugin nichts.
///   pending: Der Uses-Graph steht noch nicht; das Plugin fragt später noch einmal (der Befehl wartet nie auf den
///   Aufbau). known = False: noch kein gespeicherter Stand, dann scope none.
/// Dateien des Builds: die Units des Projekts (Knoten des Uses-Graphen, die die Hauptdatei erreicht, ohne
/// Bibliotheks-Units) und ihre Include-Dateien aus dem Index. Der Stand liegt unter
/// &lt;Cache&gt;\Fingerprint\&lt;Hash&gt;.json.
/// Die Logik liegt in Lsp.Internals.BuildFingerprint.</remarks>
unit Lsp.Providers.BuildFingerprint;

interface

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Text.TestSeam,
  Atlas.Common.Index.Contract,
  Atlas.Common.Architecture.UsesGraph,
  Atlas.Common.Architecture.UsesLocator,
  Atlas.Common.Architecture.UsesService,
  Atlas.Common.Projects.Contract,
  Lsp.Internals.BuildFingerprint,
  Atlas.Common.Architecture.Contract,
  Atlas.Common.JsonRpc.Contract.Commands,
  Lsp.Contract.Projects;

type
  /// <summary>Hash des Inhalts einer Datei; '' = fehlt oder nicht lesbar.</summary>
  TLspFingerprintHash = reference to function(const AFileName: string): string;
  /// <summary>Zeitstempel einer Datei in Millisekunden; False, wenn sie fehlt.</summary>
  TLspFingerprintStamp = reference to function(const AFileName: string; out AStamp: Int64): Boolean;

  TLspFingerprintRequest = record
    Project: string;
    Config: string;
    Platform: string;
    Compiler: string;
    Store: Boolean;
  end;

  /// <summary>Ergebnis einer Auswertung: der heutige Stand, der Plan und ob es einen gespeicherten Stand gab.
  /// </summary>
  TLspFingerprintAnswer = record
    Done: Boolean;
    Known: Boolean;
    State: TBuildFingerprint;
    Plan: TFingerprintPlan;
    /// <summary>Alle Units mit Quelltext im Uses-Graphen (Namen); nur im Modus check.</summary>
    SourceUnits: TArray<string>;
  end;

  TLspBuildFingerprint = class(TInterfacedObject, ILspBuildFingerprint)
  public const
    cCommand = 'atlas.server.buildFingerprint';
    cMaxChanges = 20;
  private type
    TStamped = record
      Stamp: Int64;
      Size: Int64;
      Hash: string;
    end;
    /// <summary>Liegt im DCU-Ausgabeordner überhaupt eine .dcu? Einmal je Anfrage geprüft (MakeSeesFor).</summary>
    TDcuFolderProbe = record
      Checked: Boolean;
      Found: Boolean;
    end;
  private
    FGraph: TUsesGraphService;
    FIndex: ISymbolIndex;
    FReader: TUsesTextReader;
    FOptionsFor: TLspUnitRelationsOptionsFunc;
    FRoot: string;
    FHashOf: TLspFingerprintHash;
    FStampOf: TLspFingerprintStamp;
    FLock: TObject;
    FHashes: TDictionary<string, TStamped>;
    /// <summary>Inhalts-Hash der Datei auf der Platte, zwischengespeichert nach Zeitstempel und Größe (unter FLock); ''
    /// für nicht lesbare Dateien.</summary>
    function DiskHash(const AFileName: string): string;
    /// <summary>Hash von AFileName: über den gesetzten Rückruf FHashOf (geöffnete Dokumente), sonst DiskHash.</summary>
    function HashOf(const AFileName: string): string;
    /// <summary>Projektinfo für AProject mit Konfiguration AConfig und Plattform APlatform aus der Projektdatei; False
    /// ohne Leser oder ohne passenden Eintrag.</summary>
    function InfoOf(const AProject, AConfig, APlatform: string; out AInfo: TProjectInfo): Boolean;
    /// <summary>Dateien des Fingerabdrucks: aktive Projekt-Units des Graphen AUses ab AMain samt ihrer Include-Dateien,
    /// jede nur einmal; Bibliotheks-Units zählen nicht.</summary>
    function Collect(AUses: TUsesGraph; const AMain: string): TArray<TFingerprintFile>;
    procedure FillHashes(var AFiles: TArray<TFingerprintFile>);
    function DependentsTable(const AOptions: TUsesGraphOptions; const ANames: TArray<string>;
      ATable: TDictionary<string, TArray<string>>): Boolean;
    /// <summary>Zeitstempel von AFileName in Millisekunden: über den gesetzten Rückruf FStampOf (in Tests), sonst von
    /// der Platte; False, wenn die Datei fehlt.</summary>
    function FileStamp(const AFileName: string; out AStamp: Int64): Boolean;
    function AnyDcuFound(const AOutput: string; const AFiles: TArray<TFingerprintFile>): Boolean;
    function DcuOlderThan(const AOutput: string; const AFiles: TArray<TFingerprintFile>;
      const AOwner: TFingerprintFile; AStamp: Int64; var AProbe: TDcuFolderProbe): Boolean;
    function ChangeSeen(const AOutput: string; const AFiles: TArray<TFingerprintFile>;
      const AChange: TFingerprintChange; var AProbe: TDcuFolderProbe): Boolean;
    /// <summary>Prüfung für PlanFor, ob der Make eine geänderte Datei aus AFiles ohnehin übersetzt; der
    /// DCU-Ausgabeordner kommt aus AInfo.</summary>
    function MakeSeesFor(const AInfo: TProjectInfo; const AFiles: TArray<TFingerprintFile>): TFingerprintMakeSees;
    function PlanOf(const AOptions: TUsesGraphOptions; const AStored, AState: TBuildFingerprint;
      const AMakeSees: TFingerprintMakeSees): TFingerprintPlan;
    /// <summary>Rechnet den aktuellen Fingerabdruck über den uses-Graphen und vergleicht ihn mit dem gespeicherten; bei
    /// ARequest.Store wird er stattdessen gespeichert. Ergebnis ist der Lesestatus des Graphen.</summary>
    function Evaluate(const AInfo: TProjectInfo; const ARequest: TLspFingerprintRequest;
      out AAnswer: TLspFingerprintAnswer): TUsesGraphRead;
    /// <summary>Anfrage aus dem ersten Argument (Objekt mit Projekt, Konfiguration, Plattform, Compiler, store);
    /// fehlende Felder bleiben leer.</summary>
    function RequestOf(const AArguments: TJSONArray): TLspFingerprintRequest;
    /// <summary>Liest den gespeicherten Fingerabdruck zu AKey aus dem Index-Cache; False, wenn keiner da ist oder die
    /// Datei nicht lesbar ist.</summary>
    function ReadState(const AKey: string; out AState: TBuildFingerprint): Boolean;
    /// <summary>Schreibt den Fingerabdruck zu AKey in den Index-Cache; Schreibfehler werden übergangen.</summary>
    procedure WriteState(const AKey: string; const AState: TBuildFingerprint);
    /// <summary>Schreibt den Plan (scope, betroffene Units, Änderungen) in AAnswer.</summary>
    procedure Describe(const APlan: TFingerprintPlan; AAnswer: TJSONObject);
  public
    /// <summary>AGraph gehört dem Aufrufer. ARoot ist die Wurzel des Caches ('' = die des Benutzers); AHashOf = nil
    /// liest die Dateien von der Platte.</summary>
    constructor Create(AGraph: TUsesGraphService; const AIndex: ISymbolIndex; const AReader: TUsesTextReader;
      const AOptionsFor: TLspUnitRelationsOptionsFunc; const ARoot: string; const AHashOf: TLspFingerprintHash);
    destructor Destroy; override;
    /// <summary>Meldet den Befehl nebenläufig an; er liest nur.</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
    /// <summary>Führt atlas.server.buildFingerprint aus: Antwort mit Plan, Zustand und Laufzeit; der Aufrufer übernimmt
    /// das Objekt.</summary>
    function Execute(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Dateien (Units und Include-Dateien) des Projekts mit ihrem Inhalts-Hash für AConfig und APlatform
    /// ('' = die erste Kombination); False, wenn das Projekt nicht lesbar ist oder der Uses-Graph noch nicht
    /// steht (APending). Wartet nie auf den Aufbau (#555).</summary>
    function CurrentFiles(const AProject, AConfig, APlatform: string; out AFiles: TArray<TFingerprintFile>;
      out APending: Boolean): Boolean;
    /// <summary>Zeitstempel der Dateien (Tests); nil = von der Platte.</summary>
    [TestSeam]
    property StampOf: TLspFingerprintStamp read FStampOf write FStampOf;
  end;

implementation

uses
  System.Diagnostics,
  System.IOUtils,
  Atlas.Text.Json,
  Atlas.Text.Locked,
  Atlas.Text.PathKeys,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.AtomicFile,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Index.CacheDirectory,
  Atlas.Common.Projects.Options,
  Atlas.Common.Projects.Paths,
  Atlas.Common.RuntimeFiles.Hashes,
  Atlas.Common.Localization.Texts,
  System.Generics.Defaults;

{$SCOPEDENUMS ON}

type
  TLspFingerprintText = (NoProject, NotReadable);

const
  cTexts: array[TLspFingerprintText] of TAtlasText = (
    (De: 'Es wurde kein Projekt angegeben.'; En: 'No project was given.'),
    (De: 'Das Projekt %s ist nicht lesbar.'; En: 'The project %s cannot be read.'));

{$SCOPEDENUMS OFF}

const
  cScopeNames: array[TFingerprintScope] of string = ('none', 'units', 'all');
  cKindNames: array[TFingerprintChangeKind] of string = ('compiler', 'defines', 'searchPaths', 'setting',
    'fileChanged', 'fileAdded', 'fileRemoved');
  cAllSections: TUsesSections = [TUsesSection.Interface_, TUsesSection.Implementation_];
  cDcuExtension = '.dcu';

/// <summary>Zeitstempel in Millisekunden und Größe von AFileName auf der Platte; False, wenn die Datei fehlt.</summary>
function DiskStampOf(const AFileName: string; out AStamp, ASize: Int64): Boolean;
var
  mFind: TSearchRec;
begin
  Result := FindFirst(AFileName, faAnyFile, mFind) = 0;
  if Result then
  begin
    AStamp := Round(mFind.TimeStamp * MSecsPerDay);
    ASize := mFind.Size;
    FindClose(mFind);
  end;
end;

function KeyOf(const AInfo: TProjectInfo): string;
begin
  Result := TPathKeys.KeyOf(AInfo.FileName) + '|' + LowerCase(AInfo.Config) + '|' + LowerCase(AInfo.Platform);
end;

procedure AddFile(AFiles: TList<TFingerprintFile>; AKnown: TDictionary<string, Integer>;
  const AFile: TFingerprintFile);
var
  mIndex: Integer;
  mFile: TFingerprintFile;
  mUser: string;
begin
  if not AKnown.TryGetValue(TPathKeys.KeyOf(AFile.Path), mIndex) then
  begin
    AKnown.Add(TPathKeys.KeyOf(AFile.Path), AFiles.Count);
    AFiles.Add(AFile);
    Exit;
  end;
  mFile := AFiles[mIndex];
  for mUser in AFile.UsedBy do
  begin
    mFile.UsedBy := mFile.UsedBy + [mUser];
  end;
  AFiles[mIndex] := mFile;
end;

/// <summary>Namen aller Units mit Quelltext im Graphen (auch die, die das Projekt nicht erreicht).
/// </summary>
function SourceUnitsOf(AGraph: TUsesGraph): TArray<string>;
var
  mNode: Integer;
  mName: string;
begin
  Result := nil;
  for mNode in AGraph.SortedNodes do
  begin
    mName := AGraph.Node(mNode).UnitName;
    if (mName <> '') and (AGraph.Node(mNode).FileName <> '') then
    begin
      Result := Result + [mName];
    end;
  end;
end;

function ProjectNodes(AGraph: TUsesGraph; const AMain: string): TArray<Integer>;
var
  mRoot, mNode: Integer;
begin
  Result := nil;
  mRoot := AGraph.IndexOfFile(AMain);
  if mRoot < 0 then
  begin
    for mNode in AGraph.SortedNodes do
    begin
      Result := Result + [mNode];
    end;
    Exit;
  end;
  Result := [mRoot] + AGraph.Dependencies(mRoot, cAllSections);
end;

{ TLspBuildFingerprint }

constructor TLspBuildFingerprint.Create(AGraph: TUsesGraphService; const AIndex: ISymbolIndex;
  const AReader: TUsesTextReader; const AOptionsFor: TLspUnitRelationsOptionsFunc; const ARoot: string;
  const AHashOf: TLspFingerprintHash);
begin
  inherited Create;
  FGraph := AGraph;
  FIndex := AIndex;
  FReader := AReader;
  FOptionsFor := AOptionsFor;
  FRoot := ARoot;
  if FRoot = '' then
  begin
    FRoot := TIndexCacheDirectory.DefaultRoot;
  end;
  FHashOf := AHashOf;
  FLock := TAtlasSharedLock.New;
  FHashes := TDictionary<string, TStamped>.Create(4096);
end;

destructor TLspBuildFingerprint.Destroy;
begin
  FHashes.Free;
  FLock.Free;
  inherited Destroy;
end;

procedure TLspBuildFingerprint.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.RegisterConcurrent(cCommand, Execute);
end;

function TLspBuildFingerprint.DiskHash(const AFileName: string): string;
var
  mStamp, mSize: Int64;
  mEntry: TStamped;
begin
  Result := '';
  if not DiskStampOf(AFileName, mStamp, mSize) then
  begin
    Exit;
  end;
  System.TMonitor.Enter(FLock);
  try
    if FHashes.TryGetValue(TPathKeys.KeyOf(AFileName), mEntry) and (mEntry.Stamp = mStamp) and
      (mEntry.Size = mSize) then
    begin
      Exit(mEntry.Hash);
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
  Result := TRuntimeHashes.Sha256OfFile(AFileName);
  if Result = '' then
  begin
    // Gerade nicht lesbar (gesperrt): nicht merken, sonst bleibt der leere Hash bis zur nächsten Änderung.
    Exit;
  end;
  mEntry.Stamp := mStamp;
  mEntry.Size := mSize;
  mEntry.Hash := Result;
  System.TMonitor.Enter(FLock);
  try
    FHashes.AddOrSetValue(TPathKeys.KeyOf(AFileName), mEntry);
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TLspBuildFingerprint.HashOf(const AFileName: string): string;
begin
  if Assigned(FHashOf) then
  begin
    Result := FHashOf(AFileName);
  end
  else
  begin
    Result := DiskHash(AFileName);
  end;
end;

function TLspBuildFingerprint.InfoOf(const AProject, AConfig, APlatform: string; out AInfo: TProjectInfo): Boolean;
var
  mText: string;
  mInfos: TArray<TProjectInfo>;
  mInfo: TProjectInfo;
begin
  Result := False;
  AInfo := Default(TProjectInfo);
  if not (Assigned(FReader) and FReader(AProject, mText)) then
  begin
    Exit;
  end;
  try
    mInfos := TProjectOptions.ReadAll(AProject, mText, False);
  except
    on EProjectError do
    begin
      Exit;
    end;
  end;
  for mInfo in mInfos do
  begin
    if ((AConfig = '') or SameText(mInfo.Config, AConfig)) and
      ((APlatform = '') or SameText(mInfo.Platform, APlatform)) then
    begin
      AInfo := mInfo;
      Exit(True);
    end;
  end;
end;

function FileLess(const A, B: TFingerprintFile): Integer;
begin
  Result := CompareText(A.Path, B.Path);
end;

function NewFile(const APath, AHash, AUnit: string; const AUsedBy: TArray<string>): TFingerprintFile;
begin
  Result := Default(TFingerprintFile);
  Result.Path := APath;
  Result.Hash := AHash;
  Result.UnitName := AUnit;
  Result.UsedBy := AUsedBy;
end;

function TLspBuildFingerprint.Collect(AUses: TUsesGraph; const AMain: string): TArray<TFingerprintFile>;
var
  mFiles: TList<TFingerprintFile>;
  mKnown: TDictionary<string, Integer>;
  mNode: Integer;
  mUnit: TUnitIndex;
  mPath, mName, mInclude: string;
begin
  mFiles := TList<TFingerprintFile>.Create;
  mKnown := TDictionary<string, Integer>.Create;
  try
    for mNode in ProjectNodes(AUses, AMain) do
    begin
      if AUses.Node(mNode).Library_ or not AUses.Node(mNode).Active then
      begin
        Continue;
      end;
      mPath := AUses.Node(mNode).FileName;
      mName := AUses.Node(mNode).UnitName;
      AddFile(mFiles, mKnown, NewFile(mPath, '', mName, nil));
      if (FIndex <> nil) and FIndex.FindFile(mPath, mUnit) then
      begin
        for mInclude in mUnit.Includes do
        begin
          AddFile(mFiles, mKnown, NewFile(mInclude, '', '', [mName]));
        end;
      end;
    end;
    mFiles.Sort(TComparer<TFingerprintFile>.Construct(FileLess));
    Result := mFiles.ToArray;
  finally
    mKnown.Free;
    mFiles.Free;
  end;
end;

/// <summary>Alle Dateien ohne Hash; die Hashes liest FillHashes außerhalb der Sperre des Graphen.</summary>
procedure TLspBuildFingerprint.FillHashes(var AFiles: TArray<TFingerprintFile>);
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(AFiles) do
  begin
    AFiles[mIndex].Hash := HashOf(AFiles[mIndex].Path);
  end;
end;

/// <summary>Abhängige (alle Ebenen) der Units ANames, aus dem Graphen gelesen; False, wenn er noch nicht steht.
/// </summary>
function TLspBuildFingerprint.DependentsTable(const AOptions: TUsesGraphOptions; const ANames: TArray<string>;
  ATable: TDictionary<string, TArray<string>>): Boolean;
var
  mDone: Boolean;
begin
  mDone := False;
  FGraph.TryRead(AOptions,
    procedure(const AUses: TUsesGraph)
    var
      mName: string;
      mNode, mDependent: Integer;
      mNames: TArray<string>;
    begin
      for mName in ANames do
      begin
        mNames := nil;
        mNode := AUses.IndexOf(mName);
        if mNode >= 0 then
        begin
          for mDependent in AUses.Dependents(mNode, cAllSections) do
          begin
            mNames := mNames + [AUses.Node(mDependent).UnitName];
          end;
        end;
        ATable.AddOrSetValue(LowerCase(mName), mNames);
      end;
      mDone := True;
    end);
  Result := mDone;
end;

function TLspBuildFingerprint.FileStamp(const AFileName: string; out AStamp: Int64): Boolean;
var
  mSize: Int64;
begin
  if Assigned(FStampOf) then
  begin
    Result := FStampOf(AFileName, AStamp);
  end
  else
  begin
    Result := DiskStampOf(AFileName, AStamp, mSize);
  end;
end;

/// <summary>Ort der .dcu von AOwner: im DCU-Ausgabeordner AOutput, ohne ihn neben der Unit.</summary>
function DcuPathOf(const AOutput: string; const AOwner: TFingerprintFile): string;
var
  mFolder: string;
begin
  mFolder := AOutput;
  if mFolder = '' then
  begin
    mFolder := Copy(AOwner.Path, 1, LastDelimiter('\/', AOwner.Path));
  end;
  Result := TProjectPaths.Combine(mFolder, AOwner.UnitName + cDcuExtension);
end;

/// <summary>Liegt die .dcu irgendeiner Unit aus AFiles am erwarteten Ort? Sonst ist der Ausgabeordner nicht
/// aufgelöst (etwa ein unbekanntes Makro): Ein gespeicherter Stand entsteht erst nach einem erfolgreichen Build.
/// </summary>
function TLspBuildFingerprint.AnyDcuFound(const AOutput: string; const AFiles: TArray<TFingerprintFile>): Boolean;
var
  mFile: TFingerprintFile;
  mStamp: Int64;
begin
  Result := False;
  for mFile in AFiles do
  begin
    if (mFile.UnitName <> '') and FileStamp(DcuPathOf(AOutput, mFile), mStamp) then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Ist die .dcu von AOwner älter als AStamp? Dann übersetzt der Make die Unit ohnehin. Fehlt sie, gilt die
/// Unit nur als neu, wenn andere Units aus AFiles ihre .dcu am erwarteten Ort haben (AProbe, einmal je Anfrage);
/// sonst ist der Ordner nicht aufgelöst, und die Änderung zählt (im Zweifel False, TFingerprintMakeSees).</summary>
function TLspBuildFingerprint.DcuOlderThan(const AOutput: string; const AFiles: TArray<TFingerprintFile>;
  const AOwner: TFingerprintFile; AStamp: Int64; var AProbe: TDcuFolderProbe): Boolean;
var
  mDcuStamp: Int64;
begin
  if FileStamp(DcuPathOf(AOutput, AOwner), mDcuStamp) then
  begin
    Exit(mDcuStamp < AStamp);
  end;
  if not AProbe.Checked then
  begin
    AProbe.Found := AnyDcuFound(AOutput, AFiles);
    AProbe.Checked := True;
  end;
  Result := AProbe.Found;
end;

/// <summary>Units, zu denen AFile gehört (die Unit selbst oder die, die die Include-Datei einbinden).</summary>
function OwnerFiles(const AFiles: TArray<TFingerprintFile>; const AFile: TFingerprintFile): TArray<TFingerprintFile>;
var
  mFile: TFingerprintFile;
  mName: string;
begin
  if AFile.UnitName <> '' then
  begin
    Result := [AFile];
    Exit;
  end;
  Result := nil;
  for mName in AFile.UsedBy do
  begin
    for mFile in AFiles do
    begin
      if SameText(mFile.UnitName, mName) then
      begin
        Result := Result + [mFile];
      end;
    end;
  end;
end;

/// <summary>Die Datei aus AFiles mit dem Pfad APath (ohne Groß-/Kleinschreibung); False und leer ohne
/// Treffer.</summary>
function FileByPath(const AFiles: TArray<TFingerprintFile>; const APath: string; out AFile: TFingerprintFile): Boolean;
var
  mFile: TFingerprintFile;
begin
  Result := False;
  AFile := Default(TFingerprintFile);
  for mFile in AFiles do
  begin
    if TPathKeys.Same(mFile.Path, APath) then
    begin
      AFile := mFile;
      Result := True;
      Break;
    end;
  end;
end;

/// <summary>Übersetzt der Make die geänderte Datei ohnehin (neuer als die .dcu jeder Unit, zu der sie gehört)?
/// Ohne Zeitstempel oder ohne Unit: nein.</summary>
function TLspBuildFingerprint.ChangeSeen(const AOutput: string; const AFiles: TArray<TFingerprintFile>;
  const AChange: TFingerprintChange; var AProbe: TDcuFolderProbe): Boolean;
var
  mFile, mOwner: TFingerprintFile;
  mOwners: TArray<TFingerprintFile>;
  mStamp: Int64;
begin
  mOwners := nil;
  if FileByPath(AFiles, AChange.Name, mFile) and FileStamp(mFile.Path, mStamp) then
  begin
    mOwners := OwnerFiles(AFiles, mFile);
  end;
  Result := Length(mOwners) > 0;
  for mOwner in mOwners do
  begin
    Result := Result and DcuOlderThan(AOutput, AFiles, mOwner, mStamp, AProbe);
  end;
end;

function TLspBuildFingerprint.MakeSeesFor(const AInfo: TProjectInfo;
  const AFiles: TArray<TFingerprintFile>): TFingerprintMakeSees;
var
  mOutput: string;
  mFiles: TArray<TFingerprintFile>;
  mProbe: TDcuFolderProbe;
begin
  mOutput := TProjectPaths.DcuOutputOf(AInfo);
  mFiles := AFiles;
  // Den Ordner erst bei der ersten fehlenden .dcu prüfen und dann nur einmal je Anfrage: Ein Projekt hat oft Tausende
  // Units. Ein Record statt einer zweiten Closure: Eine erfasste Closure hielte den gemeinsamen Rahmen selbst fest
  // (Referenzzyklus, Leck).
  mProbe := Default(TDcuFolderProbe);
  Result :=
    function(const AChange: TFingerprintChange): Boolean
    begin
      Result := ChangeSeen(mOutput, mFiles, AChange, mProbe);
    end;
end;

/// <summary>Plan mit den Abhängigen der geänderten Units; ohne Graphen nur die Units selbst. Änderungen, die der
/// Make ohnehin übersetzt (AMakeSees), zählen nicht.</summary>
function TLspBuildFingerprint.PlanOf(const AOptions: TUsesGraphOptions; const AStored,
  AState: TBuildFingerprint; const AMakeSees: TFingerprintMakeSees): TFingerprintPlan;
var
  mTable: TDictionary<string, TArray<string>>;
begin
  Result := TBuildFingerprints.PlanFor(AStored, AState, nil, AMakeSees);
  if Result.Scope <> TFingerprintScope.Units then
  begin
    Exit;
  end;
  mTable := TDictionary<string, TArray<string>>.Create;
  try
    if DependentsTable(AOptions, Result.Units, mTable) then
    begin
      Result := TBuildFingerprints.PlanFor(AStored, AState,
        function(const AUnit: string): TArray<string>
        begin
          if not mTable.TryGetValue(LowerCase(AUnit), Result) then
          begin
            Result := nil;
          end;
        end, AMakeSees);
    end;
  finally
    mTable.Free;
  end;
end;

function TLspBuildFingerprint.Evaluate(const AInfo: TProjectInfo; const ARequest: TLspFingerprintRequest;
  out AAnswer: TLspFingerprintAnswer): TUsesGraphRead;
var
  mAnswer: TLspFingerprintAnswer;
  mMain, mKey: string;
  mStored: TBuildFingerprint;
  mOptions: TUsesGraphOptions;
begin
  mAnswer := Default(TLspFingerprintAnswer);
  mAnswer.State := TBuildFingerprints.Header(AInfo, ARequest.Compiler);
  mMain := AInfo.MainSource;
  mKey := KeyOf(AInfo);
  mOptions := FOptionsFor(mMain);
  Result := FGraph.TryRead(mOptions,
    procedure(const AUses: TUsesGraph)
    begin
      mAnswer.State.Files := Collect(AUses, mMain);
      if not ARequest.Store then
      begin
        mAnswer.SourceUnits := SourceUnitsOf(AUses);
      end;
      mAnswer.Done := True;
    end);
  if mAnswer.Done then
  begin
    FillHashes(mAnswer.State.Files);
    if ARequest.Store then
    begin
      WriteState(mKey, mAnswer.State);
      mAnswer.Known := True;
    end
    else
    begin
      mAnswer.Known := ReadState(mKey, mStored);
      mAnswer.Plan := PlanOf(mOptions, mStored, mAnswer.State, MakeSeesFor(AInfo, mAnswer.State.Files));
    end;
  end;
  AAnswer := mAnswer;
end;

function TLspBuildFingerprint.ReadState(const AKey: string; out AState: TBuildFingerprint): Boolean;
var
  mFile: string;
begin
  AState := Default(TBuildFingerprint);
  mFile := TIndexCacheDirectory.FingerprintFileFor(FRoot, AKey);
  Result := False;
  try
    if TFile.Exists(mFile) then
    begin
      Result := TBuildFingerprints.FromJson(TFile.ReadAllText(mFile, TEncoding.UTF8), AState);
    end;
  except
    on EInOutError do
    begin
      Result := False;
    end;
  end;
end;

procedure TLspBuildFingerprint.WriteState(const AKey: string; const AState: TBuildFingerprint);
var
  mFile, mError: string;
begin
  mFile := TIndexCacheDirectory.FingerprintFileFor(FRoot, AKey);
  try
    TDirectory.CreateDirectory(ExtractFilePath(mFile));
  except
    on EInOutError do
    begin
      Exit;
    end;
  end;
  // Gemeinsamer atomarer Weg (#111): Die alte Datei fehlt nie zwischendurch, die Nachbardatei hat einen
  // eindeutigen Namen. Nicht schreibbar: Der nächste Vergleich kennt keinen Stand und greift nicht ein.
  TAtomicFile.TryWriteBytes(mFile, TEncoding.UTF8.GetBytes(TBuildFingerprints.ToJson(AState)), mError);
end;


procedure TLspBuildFingerprint.Describe(const APlan: TFingerprintPlan; AAnswer: TJSONObject);
var
  mUnits, mChanges: TJSONArray;
  mItem: TJSONObject;
  mName: string;
  mIndex: Integer;
begin
  AAnswer.AddPair('scope', cScopeNames[APlan.Scope]);
  mUnits := TJSONArray.Create;
  for mName in APlan.Units do
  begin
    mUnits.Add(mName);
  end;
  AAnswer.AddPair('units', mUnits);
  AAnswer.AddPair('changeCount', TJSONNumber.Create(Length(APlan.Changes)));
  mChanges := TJSONArray.Create;
  for mIndex := 0 to High(APlan.Changes) do
  begin
    if mIndex >= cMaxChanges then
    begin
      Break;
    end;
    mItem := TJSONObject.Create;
    mItem.AddPair('kind', cKindNames[APlan.Changes[mIndex].Kind]);
    mItem.AddPair('name', APlan.Changes[mIndex].Name);
    mItem.AddPair('before', APlan.Changes[mIndex].Before);
    mItem.AddPair('after', APlan.Changes[mIndex].After);
    mChanges.AddElement(mItem);
  end;
  AAnswer.AddPair('changes', mChanges);
end;

function TLspBuildFingerprint.RequestOf(const AArguments: TJSONArray): TLspFingerprintRequest;
var
  mArgs: TJSONObject;
begin
  mArgs := nil;
  if (AArguments <> nil) and (AArguments.Count > 0) then
  begin
    mArgs := TJsonRead.AsObject(AArguments.Items[0]);
  end;
  Result := Default(TLspFingerprintRequest);
  Result.Project := TDocumentUris.PathOrSelf(Trim(TJsonRead.Text(mArgs, 'project')));
  Result.Config := TJsonRead.Text(mArgs, 'config');
  Result.Platform := TJsonRead.Text(mArgs, 'platform');
  Result.Compiler := TJsonRead.Text(mArgs, 'compiler');
  Result.Store := SameText(TJsonRead.Text(mArgs, 'mode'), 'store');
  if Result.Project = '' then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TLspFingerprintText.NoProject].Text);
  end;
end;

function TLspBuildFingerprint.CurrentFiles(const AProject, AConfig, APlatform: string;
  out AFiles: TArray<TFingerprintFile>; out APending: Boolean): Boolean;
var
  mInfo: TProjectInfo;
  mFiles: TArray<TFingerprintFile>;
  mMain: string;
  mDone: Boolean;
begin
  AFiles := nil;
  APending := False;
  Result := InfoOf(AProject, AConfig, APlatform, mInfo);
  if not Result then
  begin
    Exit;
  end;
  mMain := mInfo.MainSource;
  mDone := False;
  mFiles := nil;
  FGraph.TryRead(FOptionsFor(mMain),
    procedure(const AUses: TUsesGraph)
    begin
      mFiles := Collect(AUses, mMain);
      mDone := True;
    end);
  APending := not mDone;
  if mDone then
  begin
    FillHashes(mFiles);
    AFiles := mFiles;
  end;
end;

function TLspBuildFingerprint.Execute(const AArguments: TJSONArray): TJSONValue;
var
  mRequest: TLspFingerprintRequest;
  mInfo: TProjectInfo;
  mAnswer: TLspFingerprintAnswer;
  mObject: TJSONObject;
  mWatch: TStopwatch;
begin
  mWatch := TStopwatch.StartNew;
  mRequest := RequestOf(AArguments);
  if not InfoOf(mRequest.Project, mRequest.Config, mRequest.Platform, mInfo) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
      cTexts[TLspFingerprintText.NotReadable].Fmt([mRequest.Project]));
  end;
  Evaluate(mInfo, mRequest, mAnswer);
  mObject := TJSONObject.Create;
  mObject.AddPair('project', mInfo.FileName);
  mObject.AddPair('config', mInfo.Config);
  mObject.AddPair('platform', mInfo.Platform);
  if mRequest.Store then
  begin
    mObject.AddPair('mode', 'store');
  end
  else
  begin
    mObject.AddPair('mode', 'check');
  end;
  mObject.AddPair('pending', TJSONBool.Create(not mAnswer.Done));
  mObject.AddPair('known', TJSONBool.Create(mAnswer.Known));
  Describe(mAnswer.Plan, mObject);
  if mAnswer.Plan.Scope = TFingerprintScope.All then
  begin
    mObject.AddPair('sourceUnits', TJsonBuild.Strings(mAnswer.SourceUnits));
  end;
  mObject.AddPair('files', TJSONNumber.Create(Length(mAnswer.State.Files)));
  mObject.AddPair('ms', TJSONNumber.Create(mWatch.ElapsedMilliseconds));
  Result := mObject;
end;

initialization
  TAtlasTextTables.Add('Lsp.Providers.BuildFingerprint', cTexts);

end.
