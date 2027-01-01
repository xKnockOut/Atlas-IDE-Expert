/// <summary>Befehl atlas.server.buildSnapshots (#555): hält je Projekt, Konfiguration und Plattform die Inhalte der
/// Units erfolgreicher Builds, vergleicht mit dem letzten Stand und liefert alte Inhalte.</summary>
/// <remarks>
/// Befehl atlas.server.buildSnapshots (#555): Schnappschüsse erfolgreicher Builds. Der Server hält je Projekt,
/// Konfiguration und Plattform die Inhalte der Units und Include-Dateien des letzten erfolgreichen Builds (nur Dateien
/// mit neuem Inhalt, unter dem Hash abgelegt) und die Verzeichnisse der letzten "keep" Builds. Argument:
/// [{"project": .dproj (Pfad oder URI), "config", "platform", "mode": "store" | "changes" | "file", "keep": Zahl
/// (store, Vorgabe 5), "file": Pfad (file)}].
///   store:   speichert den heutigen Stand als neuen Schnappschuss und räumt die älteren auf.
///   changes: vergleicht den heutigen Stand mit dem letzten Schnappschuss.
///   file:    liefert den Text der Datei im letzten Schnappschuss.
/// Antwort: { project, mode, pending (Uses-Graph noch nicht fertig, dann nichts getan), known (es gibt einen
///   Schnappschuss), number, time, changes: [{kind: "changed" | "added" | "removed", file}] (changes),
///   text, found (file), stored: Zahl gespeicherter Dateien, kept: Zahl der Schnappschüsse (store) }.
/// Die Rechnung liegt in Atlas.Common.Projects.BuildSnapshots, der Speicher in &lt;Cache&gt;\Snapshots\&lt;Hash&gt;\
/// (m-&lt;Nummer&gt;.json je Schnappschuss, &lt;Hash&gt;.txt je Inhalt). Die Inhalte liegen unkomprimiert.</remarks>
unit Lsp.Adapters.BuildSnapshots;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Projects.BuildSnapshots,
  Atlas.Common.JsonRpc.Contract.Commands;

type
  /// <summary>Dateien des Projekts mit Inhalts-Hash (wie TLspBuildFingerprint.CurrentFiles).</summary>
  TLspSnapshotFiles = reference to function(const AProject, AConfig, APlatform: string;
    out AFiles: TArray<TSnapshotFile>; out APending: Boolean): Boolean;

  TLspBuildSnapshots = class(TInterfacedObject, IServerCommandFeature)
  public const
    cCommand = 'atlas.server.buildSnapshots';
    cDefaultKeep = 5;
  private
    FFiles: TLspSnapshotFiles;
    FRoot: string;
    /// <summary>Ablageordner der Schnappschüsse für Projekt, Konfiguration und Plattform (ohne Rücksicht auf
    /// Groß-/Kleinschreibung) im Index-Cache.</summary>
    function Folder(const AProject, AConfig, APlatform: string): string;
    /// <summary>Neuester Schnappschuss in AFolder (höchste Nummer); False, wenn es keinen gibt.</summary>
    function Latest(const AFolder: string; out ASnapshot: TBuildSnapshot): Boolean;
    /// <summary>Alle lesbaren Schnappschüsse (Manifeste) in AFolder; leer, wenn der Ordner fehlt.</summary>
    function ReadAll(const AFolder: string): TArray<TBuildSnapshot>;
    /// <summary>Legt einen neuen Schnappschuss aus AFiles an (nur neue Inhalte werden geschrieben), behält höchstens
    /// AKeep Stände und schreibt Änderungen und Zähler in AAnswer.</summary>
    procedure Store(const AFolder: string; const AFiles: TArray<TSnapshotFile>; AKeep: Integer; AAnswer: TJSONObject);
    /// <summary>known und changes: der Stand AFiles gegen den jüngsten Schnappschuss; ASnapshot ist dieser.</summary>
    procedure AddDelta(const AFolder: string; const AFiles: TArray<TSnapshotFile>; AAnswer: TJSONObject;
      out ASnapshot: TBuildSnapshot);
    /// <summary>Löscht Stände über AKeep und Inhalte ohne Verweis; liefert die Zahl der übrigen Stände.</summary>
    function Prune(const AFolder: string; AKeep: Integer): Integer;
    /// <summary>Schreibt in AAnswer, was sich an AFiles gegenüber dem neuesten Schnappschuss geändert hat, ohne etwas
    /// zu speichern.</summary>
    procedure Compare(const AFolder: string; const AFiles: TArray<TSnapshotFile>; AAnswer: TJSONObject);
    /// <summary>Schreibt den Inhalt von AFile aus dem neuesten Schnappschuss als text in AAnswer, dazu found (False,
    /// wenn die Datei dort fehlt).</summary>
    procedure Content(const AFolder, AFile: string; AAnswer: TJSONObject);
  public
    /// <summary>ARoot ist die Wurzel des Caches ('' = die des Benutzers).</summary>
    constructor Create(const AFiles: TLspSnapshotFiles; const ARoot: string);
    /// <summary>Meldet den Befehl nebenläufig an; nur store schreibt, in den Ordner der Schnappschüsse.</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
    /// <summary>Antwort wie im Kopf beschrieben; EJsonRpcError bei fehlendem oder unlesbarem Projekt.</summary>
    function Execute(const AArguments: TJSONArray): TJSONValue;
  end;

implementation

uses
  System.Generics.Collections,
  System.IOUtils,
  System.DateUtils,
  Atlas.Text.Json,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.AtomicFile,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Index.CacheDirectory,
  Atlas.Common.Projects.Paths,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  TLspSnapshotsText = (NoProject, NotReadable);

const
  cTexts: array[TLspSnapshotsText] of TAtlasText = (
    (De: 'Es wurde kein Projekt angegeben.'; En: 'No project was given.'),
    (De: 'Das Projekt %s ist nicht lesbar.'; En: 'The project %s cannot be read.'));

{$SCOPEDENUMS OFF}

const
  cManifestPrefix = 'm-';
  cManifestPattern = 'm-*.json';
  cBlobExtension = '.txt';
  cNumberWidth = 12;
  cKindNames: array[TSnapshotChangeKind] of string = ('changed', 'added', 'removed');

function ManifestFile(const AFolder: string; ANumber: Int64): string;
begin
  Result := TPath.Combine(AFolder, cManifestPrefix + Format('%.*d', [cNumberWidth, ANumber]) + '.json');
end;

function BlobFile(const AFolder, AHash: string): string;
begin
  Result := TPath.Combine(AFolder, AHash + cBlobExtension);
end;

/// <summary>Inhalt der Datei als Bytes; False, wenn sie fehlt oder nicht lesbar ist.</summary>
function ReadBytes(const AFileName: string; out ABytes: TBytes): Boolean;
begin
  ABytes := nil;
  Result := False;
  try
    if TFile.Exists(AFileName) then
    begin
      ABytes := TFile.ReadAllBytes(AFileName);
      Result := True;
    end;
  except
    on EInOutError do
    begin
      Result := False;
    end;
  end;
end;

/// <summary>Über den gemeinsamen atomaren Weg (#111); False, wenn Ordner oder Datei nicht geschrieben wurden.
/// </summary>
function SafeWrite(const AFileName: string; const ABytes: TBytes): Boolean;
var
  mError: string;
begin
  try
    TDirectory.CreateDirectory(ExtractFilePath(AFileName));
  except
    on EInOutError do
    begin
      Exit(False);
    end;
  end;
  Result := TAtomicFile.TryWriteBytes(AFileName, ABytes, mError);
end;

{ TLspBuildSnapshots }

constructor TLspBuildSnapshots.Create(const AFiles: TLspSnapshotFiles; const ARoot: string);
begin
  inherited Create;
  FFiles := AFiles;
  FRoot := ARoot;
  if FRoot = '' then
  begin
    FRoot := TIndexCacheDirectory.DefaultRoot;
  end;
end;

procedure TLspBuildSnapshots.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.RegisterConcurrent(cCommand, Execute);
end;

function TLspBuildSnapshots.Folder(const AProject, AConfig, APlatform: string): string;
begin
  Result := TIndexCacheDirectory.SnapshotsFolderFor(FRoot, LowerCase(AProject) + '|' + LowerCase(AConfig) + '|' +
    LowerCase(APlatform));
end;

function TLspBuildSnapshots.ReadAll(const AFolder: string): TArray<TBuildSnapshot>;
var
  mFile: string;
  mSnapshot: TBuildSnapshot;
begin
  Result := nil;
  if not TDirectory.Exists(AFolder) then
  begin
    Exit;
  end;
  for mFile in TDirectory.GetFiles(AFolder, cManifestPattern) do
  begin
    try
      if TBuildSnapshots.FromJson(TFile.ReadAllText(mFile, TEncoding.UTF8), mSnapshot) then
      begin
        Result := Result + [mSnapshot];
      end;
    except
      on EInOutError do
      begin
        // Nicht lesbar: dieser Schnappschuss zählt nicht.
      end;
    end;
  end;
end;

function TLspBuildSnapshots.Latest(const AFolder: string; out ASnapshot: TBuildSnapshot): Boolean;
var
  mSnapshot: TBuildSnapshot;
begin
  ASnapshot := Default(TBuildSnapshot);
  Result := False;
  for mSnapshot in ReadAll(AFolder) do
  begin
    if (not Result) or (mSnapshot.Number > ASnapshot.Number) then
    begin
      ASnapshot := mSnapshot;
      Result := True;
    end;
  end;
end;

procedure TLspBuildSnapshots.Store(const AFolder: string; const AFiles: TArray<TSnapshotFile>; AKeep: Integer;
  AAnswer: TJSONObject);
var
  mSnapshot, mOld: TBuildSnapshot;
  mFile: TSnapshotFile;
  mBytes: TBytes;
  mStored, mKept: Integer;
begin
  mSnapshot := Default(TBuildSnapshot);
  mStored := 0;
  // Was sich seit dem vorigen Stand geändert hat (#570: Ursache einer langsamen Compile-Zeit), vor dem Schreiben.
  AddDelta(AFolder, AFiles, AAnswer, mOld);
  for mFile in AFiles do
  begin
    // Nur Dateien mit neuem Inhalt: ein Inhalt mit demselben Hash liegt schon da.
    if (not TFile.Exists(BlobFile(AFolder, mFile.Hash))) and ReadBytes(mFile.Path, mBytes) and
      SafeWrite(BlobFile(AFolder, mFile.Hash), mBytes) then
    begin
      Inc(mStored);
    end;
    if TFile.Exists(BlobFile(AFolder, mFile.Hash)) then
    begin
      mSnapshot.Files := mSnapshot.Files + [mFile];
    end;
  end;
  mSnapshot.Number := 1;
  if Latest(AFolder, mOld) then
  begin
    mSnapshot.Number := mOld.Number + 1;
  end;
  mSnapshot.Time := DateToISO8601(Now, False);
  // Ohne Manifest gibt es den Stand nicht: dann auch nichts aufräumen und keinen Stand melden (#111).
  if not SafeWrite(ManifestFile(AFolder, mSnapshot.Number),
    TEncoding.UTF8.GetBytes(TBuildSnapshots.ToJson(mSnapshot))) then
  begin
    AAnswer.AddPair('stored', TJSONNumber.Create(mStored));
    AAnswer.AddPair('written', TJSONBool.Create(False));
    Exit;
  end;
  mKept := Prune(AFolder, AKeep);
  AAnswer.AddPair('number', TJSONNumber.Create(mSnapshot.Number));
  AAnswer.AddPair('stored', TJSONNumber.Create(mStored));
  AAnswer.AddPair('kept', TJSONNumber.Create(mKept));
end;

function TLspBuildSnapshots.Prune(const AFolder: string; AKeep: Integer): Integer;
var
  mAll: TArray<TBuildSnapshot>;
  mOld: TBuildSnapshot;
  mNumbers: TArray<Int64>;
  mNumber: Int64;
  mContents: TArray<string>;
  mPath: string;
begin
  mAll := ReadAll(AFolder);
  mNumbers := nil;
  for mOld in mAll do
  begin
    mNumbers := mNumbers + [mOld.Number];
  end;
  for mNumber in TBuildSnapshots.Expired(mNumbers, AKeep) do
  begin
    TFile.Delete(ManifestFile(AFolder, mNumber));
  end;
  mAll := ReadAll(AFolder);
  Result := Length(mAll);
  mContents := nil;
  for mPath in TDirectory.GetFiles(AFolder, '*' + cBlobExtension) do
  begin
    mContents := mContents + [ChangeFileExt(ExtractFileName(mPath), '')];
  end;
  for mPath in TBuildSnapshots.Unreferenced(mAll, mContents) do
  begin
    TFile.Delete(BlobFile(AFolder, mPath));
  end;
end;

procedure TLspBuildSnapshots.AddDelta(const AFolder: string; const AFiles: TArray<TSnapshotFile>;
  AAnswer: TJSONObject; out ASnapshot: TBuildSnapshot);
var
  mChange: TSnapshotChange;
  mList: TJSONArray;
  mItem: TJSONObject;
begin
  mList := TJSONArray.Create;
  AAnswer.AddPair('changes', mList);
  AAnswer.AddPair('known', TJSONBool.Create(Latest(AFolder, ASnapshot)));
  if Length(ASnapshot.Files) = 0 then
  begin
    Exit;
  end;
  for mChange in TBuildSnapshots.Changes(ASnapshot, AFiles) do
  begin
    mItem := TJSONObject.Create;
    mItem.AddPair('kind', cKindNames[mChange.Kind]);
    mItem.AddPair('file', mChange.Path);
    mList.AddElement(mItem);
  end;
end;

procedure TLspBuildSnapshots.Compare(const AFolder: string; const AFiles: TArray<TSnapshotFile>;
  AAnswer: TJSONObject);
var
  mSnapshot: TBuildSnapshot;
begin
  AddDelta(AFolder, AFiles, AAnswer, mSnapshot);
  if Length(mSnapshot.Files) > 0 then
  begin
    AAnswer.AddPair('number', TJSONNumber.Create(mSnapshot.Number));
    AAnswer.AddPair('time', mSnapshot.Time);
  end;
end;

procedure TLspBuildSnapshots.Content(const AFolder, AFile: string; AAnswer: TJSONObject);
var
  mSnapshot: TBuildSnapshot;
  mFile: TSnapshotFile;
  mFound: Boolean;
begin
  mFound := False;
  if Latest(AFolder, mSnapshot) then
  begin
    for mFile in mSnapshot.Files do
    begin
      if TProjectPaths.Same(mFile.Path, AFile) and
        TFile.Exists(BlobFile(AFolder, mFile.Hash)) then
      begin
        // Die Ablage liegt außerhalb der Arbeitsbereiche, ihre Codepages gelten dort nicht.
        AAnswer.AddPair('text', TFileEncoding.LoadText(BlobFile(AFolder, mFile.Hash), nil));
        mFound := True;
      end;
    end;
  end;
  AAnswer.AddPair('found', TJSONBool.Create(mFound));
end;

function TLspBuildSnapshots.Execute(const AArguments: TJSONArray): TJSONValue;
var
  mAnswer: TJSONObject;
  mOptions: TJSONObject;
  mProject, mConfig, mPlatform, mMode, mFolder: string;
  mFiles: TArray<TSnapshotFile>;
  mPending: Boolean;
begin
  mOptions := nil;
  if (AArguments <> nil) and (AArguments.Count > 0) then
  begin
    mOptions := TJsonRead.AsObject(AArguments.Items[0]);
  end;
  mProject := TDocumentUris.PathOrSelf(Trim(TJsonRead.Text(mOptions, 'project')));
  if mProject = '' then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TLspSnapshotsText.NoProject].Text);
  end;
  mConfig := TJsonRead.Text(mOptions, 'config');
  mPlatform := TJsonRead.Text(mOptions, 'platform');
  mMode := LowerCase(TJsonRead.Text(mOptions, 'mode'));
  mFolder := Folder(mProject, mConfig, mPlatform);
  mAnswer := TJSONObject.Create;
  Result := mAnswer;
  mAnswer.AddPair('project', mProject);
  mAnswer.AddPair('mode', mMode);
  if mMode = 'file' then
  begin
    Content(mFolder, TJsonRead.Text(mOptions, 'file'), mAnswer);
    Exit;
  end;
  if not FFiles(mProject, mConfig, mPlatform, mFiles, mPending) then
  begin
    mAnswer.Free;
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TLspSnapshotsText.NotReadable].Fmt([mProject]));
  end;
  mAnswer.AddPair('pending', TJSONBool.Create(mPending));
  if mPending then
  begin
    Exit;
  end;
  if mMode = 'store' then
  begin
    Store(mFolder, mFiles, TJsonRead.IntOr(mOptions, 'keep', cDefaultKeep), mAnswer);
  end
  else
  begin
    Compare(mFolder, mFiles, mAnswer);
  end;
end;

initialization
  TAtlasTextTables.Add('Lsp.Adapters.BuildSnapshots', cTexts);

end.
