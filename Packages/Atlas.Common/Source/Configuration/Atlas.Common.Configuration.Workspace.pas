/// <summary>Konfigurationsdatei atlas.json im Arbeitsbereich: laden, beobachten, Fehler melden und die gültigen
/// Einstellungen liefern.</summary>
/// <remarks>
/// - LoadWorkspace liest die Datei aus dem Wurzelordner (nach initialized).
///   Fehlt sie, gilt die frühere delphi-lsp.json (#403).
/// - Ist eine atlas.json im Editor geöffnet, gehen ihre Fehler an den Melder
///   (TConfigurationIssuesPublisher, bei LSP publishDiagnostics), schon beim Tippen.
/// - Ändert sich die Datei des Arbeitsbereichs im Editor, gelten die neuen
///   Einstellungen sofort; nach dem Schließen gilt wieder der Stand auf der
///   Platte. Änderungen außerhalb des Editors meldet FileChanged (Dateibeobachter
///   des Servers bzw. didChangeWatchedFiles, #227).
/// - Jeder Schlüssel hat genau einen Ort (TConfigurationScopes): atlas.json
///   gilt nur für Projekt-Schlüssel, die globale Benutzerdatei
///   (%APPDATA%\Atlas\settings.json, #227, über SetGlobalSettings) nur für
///   globale. Ein Schlüssel am falschen Ort wirkt nicht und wird in atlas.json
///   als Warnung gemeldet.
/// - Einstellungen aus dem Editor (bei LSP workspace/didChangeConfiguration und
///   initializationOptions, Abschnitt "atlas") kommen
///   über SetEditorSettings und zählen wie global. Reihenfolge: global &lt; Editor &lt;
///   atlas.json (TConfigurationScopes.Effective).
/// - Meldungen, die den Index brauchen (unbekannte Klasse oder Property einer
///   Eigenschaftsregel, #309), liefert ExtraIssues; nach dem Indexaufbau sendet
///   Revalidate die Meldungen der Datei neu.</remarks>
unit Atlas.Common.Configuration.Workspace;

interface

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract;

type
  /// <summary>Liest eine Datei; False, wenn sie nicht existiert.</summary>
  TConfigurationFileReader = reference to function(const AFileName: string; out AText: string): Boolean;
  /// <summary>Weitere Meldungen zu den Einstellungen einer atlas.json, z. B. über den Index (#309).</summary>
  TConfigurationExtraIssues = reference to function(const ASettings: TServerSettings): TArray<TConfigurationIssue>;
  /// <summary>Meldet die Fehler AIssues einer Konfigurationsdatei AUri (AVersion = Stand im Editor, -1 von der
  /// Platte; leere Liste = keine Fehler mehr).</summary>
  TConfigurationIssuesPublisher = reference to procedure(const AUri: string; AVersion: Integer;
    const AIssues: TArray<TConfigurationIssue>);

  /// <summary>Konfigurationsdateien eines Arbeitsbereichs.</summary>
  TConfigurationFiles = record
    /// <summary>Gelesene Datei: atlas.json oder die frühere; ohne beide Primary.</summary>
    Read: string;
    /// <summary>atlas.json und die frühere Datei, auch wenn es sie nicht gibt; für den Dateibeobachter (#227).
    /// </summary>
    Primary: string;
    Legacy: string;
  end;

  /// <summary>Texte, aus denen die Einstellungen entstehen (unterste Ebene zuerst); nur im Thread der
  /// Nachrichtenschleife.</summary>
  TConfigurationTexts = record
    /// <summary>Globale Benutzerdatei (#227).</summary>
    Global: string;
    /// <summary>Abschnitt der Editor-Einstellungen.</summary>
    Editor: string;
    /// <summary>atlas.json des Arbeitsbereichs.</summary>
    Workspace: string;
  end;

  TWorkspaceConfiguration = class
  private
    FStore: IDocumentStore;
    FPublish: TConfigurationIssuesPublisher;
    FReadFile: TConfigurationFileReader;
    FLock: TObject;
    FSettings: TServerSettings;
    FSettingsKey: string;
    FRootPath: string;
    FConfigRoot: string;
    FFiles: TConfigurationFiles;
    /// <summary>Datei der Einstellungen, zu der zuletzt Meldungen veröffentlicht wurden; '' ohne.</summary>
    FReported: string;
    FOnChanged: TConfigurationChangedEvent;
    FExtraIssues: TConfigurationExtraIssues;
    // Nur im Thread der Nachrichtenschleife benutzt.
    FTexts: TConfigurationTexts;
    /// <summary>Setzt die Einstellungen aus den drei Ebenen (global, Editor, atlas.json) neu zusammen und übernimmt
    /// sie; die Meldungen zur Datei sind schon veröffentlicht.</summary>
    procedure Recompute;
    /// <summary>Reagiert auf eine geöffnete, geänderte oder geschlossene Konfigurationsdatei: Meldungen veröffentlichen
    /// und, wenn es die Datei dieses Arbeitsbereichs ist, ihren Text übernehmen; beim Schließen wieder von der Platte
    /// lesen. Andere Dateien bleiben unbeachtet.</summary>
    procedure HandleDocumentEvent(AKind: TDocumentEventKind; const ADocument: ITextDocument);
    /// <summary>Übernimmt ASettings mit dem Schlüssel AKey unter der Sperre und meldet sie an OnChanged (außerhalb der
    /// Sperre).</summary>
    procedure Apply(const ASettings: TServerSettings; const AKey: string);
    /// <summary>Reicht die Meldungen zu AUri an den Melder weiter; ohne Melder geschieht nichts. AVersion -1 für eine
    /// Datei, die nicht im Editor offen ist.</summary>
    procedure Publish(const AUri: string; AVersion: Integer; const AIssues: TArray<TConfigurationIssue>);
    /// <summary>Liest atlas.json des Arbeitsbereichs (ersatzweise die frühere delphi-lsp.json), veröffentlicht ihre
    /// Meldungen und rechnet neu; ohne Datei gelten die Vorgaben.</summary>
    procedure LoadFromDisk;
    /// <summary>Meldungen zu atlas.json: Parser, Schlüssel, die nicht ins Projekt gehören, und ExtraIssues.</summary>
    function FileIssues(const AText: string): TArray<TConfigurationIssue>;
    /// <summary>True, wenn AUri die gelesene Konfigurationsdatei dieses Arbeitsbereichs ist (Pfadvergleich ohne
    /// Groß-/Kleinschreibung).</summary>
    function IsWorkspaceFile(const AUri: string): Boolean;
    /// <summary>Kopie der aktuellen Einstellungen unter der Sperre.</summary>
    function GetSettings: TServerSettings;
    /// <summary>SettingsKey unter der Sperre.</summary>
    function GetSettingsKey: string;
  public
    /// <summary>APublish darf nil sein: Dann bleiben Fehler ungemeldet.</summary>
    constructor Create(const AStore: IDocumentStore; const APublish: TConfigurationIssuesPublisher;
      const AReadFile: TConfigurationFileReader);
    destructor Destroy; override;
    /// <summary>Meldet sich am Dokumentspeicher an. Bei mehreren Arbeitsbereichsordnern verteilt die Komposition
    /// die Ereignisse selbst (DocumentEvent, SetEditorSettings) und ruft Attach nicht auf.</summary>
    procedure Attach;
    /// <summary>Verarbeitet ein Dokumentereignis wie nach Attach.</summary>
    procedure DocumentEvent(AKind: TDocumentEventKind; const ADocument: ITextDocument);
    /// <summary>Übernimmt Editor-Einstellungen (JSON des Abschnitts, '' = keine).</summary>
    procedure SetEditorSettings(const AText: string);
    /// <summary>Übernimmt die globale Benutzerdatei (#227, Text im Format von atlas.json, '' = keine) als
    /// unterste Ebene.</summary>
    procedure SetGlobalSettings(const AText: string);
    /// <summary>Eine Datei hat sich außerhalb des Editors geändert: Ist es die Konfigurationsdatei dieses
    /// Arbeitsbereichs und nicht im Editor geöffnet, wird sie neu gelesen (True).</summary>
    function FileChanged(const AFileName: string): Boolean;
    /// <summary>Sendet die Meldungen der gelesenen Datei neu, etwa wenn der Index fertig ist (#309). Nur im
    /// Thread der Nachrichtenschleife.</summary>
    procedure Revalidate;
    /// <summary>Liest atlas.json aus ARootPath; ohne Datei gelten die Vorgaben.</summary>
    procedure LoadWorkspace(const ARootPath: string); overload;
    /// <summary>Wie LoadWorkspace(ARootPath), setzt vorher die globale Datei AGlobalText ohne eigene
    /// Neuberechnung; OnChanged kommt so nur einmal (MCP-Modus).</summary>
    procedure LoadWorkspace(const ARootPath, AGlobalText: string); overload;
    /// <summary>Aktuelle Einstellungen (Kopie, threadsicher).</summary>
    property Settings: TServerSettings read GetSettings;
    /// <summary>Hash über die Texte, aus denen Settings entstand (threadsicher): Gleicher Schlüssel heißt gleiche
    /// Einstellungen (Laufschlüssel des Befund-Caches, #3957).</summary>
    property SettingsKey: string read GetSettingsKey;
    /// <summary>Wurzelordner des Arbeitsbereichs aus dem letzten LoadWorkspace; '' davor.</summary>
    property RootPath: string read FRootPath;
    /// <summary>Ordner der atlas.json, sonst die Wurzel: Basis der Pfade aus "exclude". Projekte einer Gruppe haben
    /// ihren Ordner als Wurzel, die Datei liegt oft darüber.</summary>
    property ConfigRoot: string read FConfigRoot;
    /// <summary>Gelesene Datei sowie atlas.json und die frühere des Arbeitsbereichs; für den Fehlerbericht (#108)
    /// und den Dateibeobachter (#227).</summary>
    property Files: TConfigurationFiles read FFiles;
    /// <summary>Texte, aus denen Settings entsteht; nur im Thread der Nachrichtenschleife lesen.</summary>
    property Texts: TConfigurationTexts read FTexts;
    /// <summary>Weitere Meldungen in atlas.json; ohne Zuweisung keine.</summary>
    property ExtraIssues: TConfigurationExtraIssues read FExtraIssues write FExtraIssues;
    /// <summary>Wird nach jeder Übernahme neuer Einstellungen aufgerufen.</summary>
    property OnChanged: TConfigurationChangedEvent read FOnChanged write FOnChanged;
  end;

implementation

uses
  System.Hash,
  Atlas.Text.PathKeys,
  Atlas.Common.Configuration.Files,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Configuration.Parser,
  Atlas.Common.Configuration.Scopes;

function IsConfigurationUri(const AUri: string): Boolean;
var
  mPath: string;
begin
  mPath := StringReplace(TDocumentUris.ToPath(AUri), '\', '/', [rfReplaceAll]);
  Result := IsConfigurationFileName(Copy(mPath, LastDelimiter('/', mPath) + 1, MaxInt));
end;

{ TWorkspaceConfiguration }

constructor TWorkspaceConfiguration.Create(const AStore: IDocumentStore; const APublish: TConfigurationIssuesPublisher;
  const AReadFile: TConfigurationFileReader);
begin
  inherited Create;
  FStore := AStore;
  FPublish := APublish;
  FReadFile := AReadFile;
  FLock := TObject.Create;
  FSettings := TServerSettings.Default;
end;

destructor TWorkspaceConfiguration.Destroy;
begin
  FLock.Free;
  inherited;
end;

function TWorkspaceConfiguration.GetSettings: TServerSettings;
begin
  TMonitor.Enter(FLock);
  try
    Result := FSettings;
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TWorkspaceConfiguration.GetSettingsKey: string;
begin
  TMonitor.Enter(FLock);
  try
    Result := FSettingsKey;
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TWorkspaceConfiguration.Recompute;
var
  mIgnored: TArray<TConfigurationIssue>;
begin
  // Die Meldungen zur Datei sind schon veröffentlicht. #0 trennt die Texte eindeutig.
  Apply(TConfigurationScopes.Settings(FTexts.Global, FTexts.Editor, FTexts.Workspace, mIgnored),
    THashSHA2.GetHashString(FTexts.Global + #0 + FTexts.Editor + #0 + FTexts.Workspace));
end;

procedure TWorkspaceConfiguration.HandleDocumentEvent(AKind: TDocumentEventKind; const ADocument: ITextDocument);
var
  mIssues: TArray<TConfigurationIssue>;
begin
  if not IsConfigurationUri(ADocument.Uri) then
  begin
    Exit;
  end;
  case AKind of
    TDocumentEventKind.Opened, TDocumentEventKind.Changed:
      begin
        mIssues := FileIssues(ADocument.Text);
        Publish(ADocument.Uri, ADocument.Version, mIssues);
        if IsWorkspaceFile(ADocument.Uri) then
        begin
          FReported := FFiles.Read;
          FTexts.Workspace := ADocument.Text;
          Recompute;
        end;
      end;
    TDocumentEventKind.Closed:
      if IsWorkspaceFile(ADocument.Uri) then
      begin
        LoadFromDisk;
      end
      else
      begin
        Publish(ADocument.Uri, -1, nil);
      end;
  else
    // Übrige Werte bewusst ohne Wirkung.
  end;
end;

procedure TWorkspaceConfiguration.Apply(const ASettings: TServerSettings; const AKey: string);
begin
  TMonitor.Enter(FLock);
  try
    FSettings := ASettings;
    FSettingsKey := AKey;
  finally
    TMonitor.Exit(FLock);
  end;
  if Assigned(FOnChanged) then
  begin
    FOnChanged(ASettings);
  end;
end;

procedure TWorkspaceConfiguration.LoadFromDisk;
var
  mText: string;
  mIssues: TArray<TConfigurationIssue>;
  mPrevious: string;
  mFound: Boolean;
begin
  mPrevious := FReported;
  FFiles.Read := FFiles.Primary;
  mFound := (FFiles.Read <> '') and FReadFile(FFiles.Read, mText);
  if not mFound and (FFiles.Legacy <> '') and FReadFile(FFiles.Legacy, mText) then
  begin
    FFiles.Read := FFiles.Legacy;
    mFound := True;
  end;
  FReported := '';
  if mFound then
  begin
    FReported := FFiles.Read;
  end;
  if (mPrevious <> '') and not TPathKeys.Same(mPrevious, FReported) then
  begin
    // Diese Datei gilt nicht mehr: ihre Meldungen verschwinden.
    Publish(TDocumentUris.FromPath(mPrevious), -1, nil);
  end;
  if mFound then
  begin
    mIssues := FileIssues(mText);
    Publish(TDocumentUris.FromPath(FFiles.Read), -1, mIssues);
    FTexts.Workspace := mText;
  end
  else
  begin
    FTexts.Workspace := '';
  end;
  Recompute;
end;

function TWorkspaceConfiguration.FileIssues(const AText: string): TArray<TConfigurationIssue>;
var
  mMisplaced: TArray<TConfigurationIssue>;
  mSettings: TServerSettings;
begin
  mSettings := TConfigurationParser.Parse(AText, Result);
  TConfigurationScopes.Filter(AText, TConfigurationScope.Project, mMisplaced);
  Result := Result + mMisplaced;
  if Assigned(FExtraIssues) then
  begin
    Result := Result + FExtraIssues(mSettings);
  end;
end;

function TWorkspaceConfiguration.IsWorkspaceFile(const AUri: string): Boolean;
begin
  Result := (FFiles.Read <> '') and TPathKeys.Same(TDocumentUris.ToPath(AUri), FFiles.Read);
end;

procedure TWorkspaceConfiguration.Attach;
begin
  FStore.Subscribe(HandleDocumentEvent);
end;

procedure TWorkspaceConfiguration.DocumentEvent(AKind: TDocumentEventKind; const ADocument: ITextDocument);
begin
  HandleDocumentEvent(AKind, ADocument);
end;

procedure TWorkspaceConfiguration.SetEditorSettings(const AText: string);
begin
  if AText = FTexts.Editor then
  begin
    Exit;
  end;
  FTexts.Editor := AText;
  Recompute;
end;

procedure TWorkspaceConfiguration.SetGlobalSettings(const AText: string);
begin
  if AText = FTexts.Global then
  begin
    Exit;
  end;
  FTexts.Global := AText;
  Recompute;
end;

function TWorkspaceConfiguration.FileChanged(const AFileName: string): Boolean;
var
  mDocument: ITextDocument;
begin
  Result := (AFileName <> '') and
    (TPathKeys.Same(AFileName, FFiles.Primary) or TPathKeys.Same(AFileName, FFiles.Legacy));
  if not Result then
  begin
    Exit;
  end;
  // Im Editor geöffnet: Dort gilt der Text des Editors, bis er schließt.
  if (FFiles.Read <> '') and FStore.TryGet(TDocumentUris.FromPath(FFiles.Read), mDocument) then
  begin
    Exit(False);
  end;
  LoadFromDisk;
end;

procedure TWorkspaceConfiguration.Publish(const AUri: string; AVersion: Integer;
  const AIssues: TArray<TConfigurationIssue>);
begin
  if Assigned(FPublish) then
  begin
    FPublish(AUri, AVersion, AIssues);
  end;
end;

procedure TWorkspaceConfiguration.Revalidate;
var
  mUri: string;
  mDocument: ITextDocument;
begin
  if FFiles.Read = '' then
  begin
    Exit;
  end;
  mUri := TDocumentUris.FromPath(FFiles.Read);
  if (FStore <> nil) and FStore.TryGet(mUri, mDocument) then
  begin
    Publish(mUri, mDocument.Version, FileIssues(mDocument.Text));
  end
  else if FTexts.Workspace <> '' then
  begin
    Publish(mUri, -1, FileIssues(FTexts.Workspace));
  end;
end;

procedure TWorkspaceConfiguration.LoadWorkspace(const ARootPath, AGlobalText: string);
begin
  FTexts.Global := AGlobalText;
  LoadWorkspace(ARootPath);
end;

/// <summary>ARootPath mit Trennzeichen am Ende, \ oder / wie im Pfad.</summary>
function DirOf(const ARootPath: string): string;
var
  mSeparator: string;
begin
  mSeparator := '/';
  if Pos('\', ARootPath) > 0 then
  begin
    mSeparator := '\';
  end;
  Result := ARootPath;
  if ARootPath[Length(ARootPath)] <> mSeparator then
  begin
    Result := ARootPath + mSeparator;
  end;
end;

/// <summary>Gibt es in ADir atlas.json oder die frühere Datei?</summary>
function HasConfiguration(const AReadFile: TConfigurationFileReader; const ADir: string): Boolean;
var
  mText: string;
begin
  Result := AReadFile(ADir + cConfigurationFileName, mText) or AReadFile(ADir + cLegacyConfigurationFileName, mText);
end;

/// <summary>Ordner mit atlas.json ab ADir nach oben, bis zum Stamm des Repositorys (.git/.svn) bzw. des Laufwerks;
/// '' ohne Fund.</summary>
function ConfigurationDir(const AReadFile: TConfigurationFileReader; const ADir: string): string;
var
  mParent: string;
begin
  Result := ADir;
  while not HasConfiguration(AReadFile, Result) do
  begin
    mParent := ExtractFilePath(ExcludeTrailingPathDelimiter(Result));
    // Am Laufwerksstamm (C:\) wäre der „Elternordner“ C: ohne Trennzeichen; C:atlas.json läge dann relativ zum
    // aktuellen Verzeichnis des Laufwerks (dort z. B. die atlas.json eines Repositorys).
    if DirectoryExists(Result + '.git') or DirectoryExists(Result + '.svn') or FileExists(Result + '.git') or
      (mParent = '') or TPathKeys.Same(mParent, Result) or
      SameText(ExcludeTrailingPathDelimiter(Result), ExtractFileDrive(Result)) then
    begin
      Exit('');
    end;
    Result := mParent;
  end;
end;

procedure TWorkspaceConfiguration.LoadWorkspace(const ARootPath: string);
var
  mDir, mFound: string;
begin
  FRootPath := ARootPath;
  FConfigRoot := ARootPath;
  FFiles.Primary := '';
  FFiles.Legacy := '';
  if ARootPath <> '' then
  begin
    // Projekte einer Gruppe liegen oft in Unterordnern (Packages\X\X.dproj), atlas.json im Stamm: nach oben
    // suchen. Ohne Fund gilt die Wurzel selbst (dort legt "atlas.json anlegen" die Datei an).
    mDir := DirOf(ARootPath);
    mFound := ConfigurationDir(FReadFile, mDir);
    if mFound <> '' then
    begin
      mDir := mFound;
      FConfigRoot := mFound;
    end;
    FFiles.Primary := mDir + cConfigurationFileName;
    FFiles.Legacy := mDir + cLegacyConfigurationFileName;
  end;
  LoadFromDisk;
end;

end.
