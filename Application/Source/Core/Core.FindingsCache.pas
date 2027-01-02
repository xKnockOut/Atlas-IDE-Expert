/// <summary>Befund-Cache für einen Prüflauf: Laufschlüssel und Stand des Projekts bilden, Treffer beurteilen, betroffene
/// Regeln neu rechnen und Ergebnisse ablegen; gemeinsam für --check und die Projektprüfung des Servers.</summary>
/// <remarks>
/// Host-Rolle Core: Ablauf des Befund-Caches (#3957). Ablage in Atlas.Common.Checks.FindingsCache, Regeln für Treffer in
/// Atlas.Common.Checks.FindingsReuse, Schlüssel je Datei in Core.Linter.FindingsKeys, Stand der Dateien nach ihrem
/// Inhalt in Core.FindingsCache.Stamps, der Bibliotheken in Core.FindingsCache.Libraries.
///
/// Laufschlüssel (ändert er sich, gilt der ganze Cache als leer):
/// - Server: Version, Größe und Zeitstempel des Programms (ein neuer Bau mit gleicher Version zählt als anderer
///   Server), Sprache der Meldungen;
/// - je Arbeitsbereich (AddWorkspace) seine Einstellungen, Projektdatei und Hauptdatei, wo immer sie liegen, und was
///   die Auswertung des Projekts ergab (Defines, Namespaces, Suchpfade, Eigenschaften);
/// - was der Aufrufer sonst dazugibt (AddRunLine);
/// - Inhalt der Projektdateien in den Ordnern (AddFolder: .dpr, .dpk, .dproj, .groupproj, .optset, atlas.json,
///   .editorconfig): Sie bestimmen Defines, Auto-Create-Formulare und Package-Zugehörigkeit.
/// Stand je Datei (TFindingsCacheState): Schlüssel der Datei (Text, Formular- und Include-Dateien, sichtbarer Teil der
/// uses-Hülle, erreichte Bibliotheks-Units), Stand des Projekts (Inhalt aller Projekt-Units und aller .pas, .inc, .dfm
/// und .fmx in den Ordnern, Lizenzdateien, Git-Stand und Map-Dateien der Stücklisten) und Stand der Deklarationen
/// (dasselbe ohne die Rümpfe der Projekt-Units).
/// Zeitstempel zählen nur beim Programm des Servers und bei Map-Dateien: Ein frischer Checkout mit gleichem Inhalt
/// übernimmt alles, wenn er im selben Ordner liegt. In einem anderen Ordner übernimmt er nichts (#4338): Schon die
/// Index-Caches, neben denen der Befund-Cache liegt, heißen nach dem vollen Pfad des Projekts, und die Befunde selbst
/// nennen Dateien mit vollem Pfad (verwandte Stellen, Korrekturen, Meldungstexte). Ein CI-Läufer mit wechselndem
/// Arbeitsordner prüft deshalb über einen festen Verweis auf den Checkout.
///
/// Complete übernimmt alle Befunde, UnitOnly und BodiesOnly lassen die Regeln neu rechnen, die mehr als die Hülle bzw.
/// fremde Rümpfe lesen (Rules.Internals.Scopes). Gleichen ihre Befunde denen im Cache, bleibt der ganze Eintrag; sonst prüft der
/// Aufrufer die Datei ganz, ebenso eine Datei mit Unterdrückungen (lsp-ignore, /ignore): Ob eine Unterdrückung etwas
/// bewirkt, hängt auch von den projektweiten Regeln ab (unused-suppression).
///
/// Nie abgelegt wird ein Ergebnis mit rule-failed: Die Befunde der gescheiterten Regel fehlen darin, und ein Fehler, der
/// vorübergeht, überlebte im Cache sogar den Neustart.
///
/// Nie im Cache (Covers): die Programme (.dpr), solange sbom.vulnerabilities an ist. Was component-known-vulnerability
/// (#3616) dort meldet, hängt von OSV.dev und vom Datum ab und nicht vom Quelltext; ein Lauf ohne Netz hielte sonst
/// „keine Schwachstellen“ fest, bis sich das Projekt ändert. Die Antworten merkt der Zwischenspeicher des Abgleichs.
/// </remarks>
unit Core.FindingsCache;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  Atlas.Common.Index.Contract,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.Contract.UnitLookup,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Contract.Scopes,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Checks.FindingsCache,
  Atlas.Common.Diagnostics.CheckCache,
  Core.FindingsCache.Libraries,
  Core.FindingsCache.Stamps,
  Core.Linter.FindingsKeys,
  Core.Workspace;

type
  /// <summary>Stand von Server, Einstellungen und Projekt zu einem Zeitpunkt; ändert sich nicht mehr. Threadsicher.
  /// </summary>
  ICoreFindingsState = interface
    ['{B2F06D31-7C48-4E95-9A13-D5E8407F1B6C}']
    /// <summary>Laufschlüssel: Nur mit demselben gelten die Einträge der Cache-Datei.</summary>
    function RunKey: string;
    /// <summary>Stand der Datei AFileName (absolut) mit dem Inhalt AText.</summary>
    function StateOf(const AFileName, AText: string): TFindingsCacheState;
    /// <summary>False, wenn der Index die Datei AFileName mit einem anderen Inhalt als AText kennt oder ihre Befunde auch
    /// vom Netz abhängen (Programm mit Abgleich der Komponenten); sie gehören dann zu keinem Stand.</summary>
    function Covers(const AFileName, AText: string): Boolean;
  end;

  /// <summary>Was ein Arbeitsbereich zum Laufschlüssel und zum Stand des Projekts beiträgt.</summary>
  TCoreFindingsWorkspace = record
    /// <summary>Ordner des Arbeitsbereichs.</summary>
    Root: string;
    /// <summary>Projektdatei; '' ohne Projekt.</summary>
    ProjectFile: string;
    /// <summary>Namensräume für uses-Namen ohne Präfix.</summary>
    Namespaces: TArray<string>;
    /// <summary>Einstellungen und ausgewertetes Projekt als „Name|Wert“.</summary>
    Lines: TArray<string>;
    /// <summary>Projekt; Default ohne.</summary>
    Project: TProjectInfo;
    /// <summary>Unit-Suche des Compilers; nil ohne.</summary>
    Lookup: IUnitLookup;
    /// <summary>Such-, Bibliotheks- und Browsing-Pfade: Dort liegen die Bibliotheken der Stückliste.</summary>
    LibraryFolders: TArray<string>;
    /// <summary>Variablen für die Auswertung der Projekte ohne eigenen Arbeitsbereich.</summary>
    Variables: TArray<TPair<string, string>>;
    /// <summary>True, wenn er seine Komponenten mit OSV.dev abgleicht.</summary>
    ComparesComponents: Boolean;
    /// <summary>Angaben von AWorkspace. Liest nichts von der Platte: Der Server ruft unter der Sperre seiner
    /// Arbeitsbereiche.</summary>
    class function OfWorkspace(AWorkspace: TCoreWorkspace): TCoreFindingsWorkspace; static;
  end;

  /// <summary>Sammelt, wovon die Befunde eines Laufs abhängen, und bildet daraus den Stand.</summary>
  TCoreFindingsInputs = class
  private
    FKeys: TLinterFindingsKeys;
    /// <summary>Zeilen des Laufschlüssels: Server, Einstellungen, Projektdateien.</summary>
    FRun: TStringList;
    /// <summary>Zeilen für den Stand des Projekts: Inhalt aller Units und Stand aller Quelldateien.</summary>
    FProject: TStringList;
    /// <summary>Zeilen für den Stand der Deklarationen: wie FProject, ohne die Rümpfe der Projekt-Units.</summary>
    FDeclarations: TStringList;
    /// <summary>Liest die Units und die Hauptdateien der Packages.</summary>
    FReader: TLinterTextReader;
    /// <summary>Stand der Dateien nach ihrem Inhalt.</summary>
    FStamps: ICoreContentStamps;
    FLibraries: TCoreFindingsLibraries;
    FCheckpoint: TProc;
    FComparesComponents: Boolean;
    /// <summary>requires der Hauptdatei AMainSource, wenn sie ein Package ist; sonst leer.</summary>
    function RequiresOf(const AMainSource: string): TArray<string>;
    /// <summary>Stand der Delphi-Dateien unter AFolder, Namen relativ zu ARoot. Folgt Verknüpfungen auf Ordner nicht:
    /// Sie können im Kreis führen.</summary>
    procedure AddFiles(const AFolder, ARoot: string);
    /// <summary>Stand der Datei AFileName, wenn sie eine Projekt- oder Quelldatei ist; ihr Name relativ zu ARoot.
    /// </summary>
    procedure AddFile(const AFileName, ARoot: string);
  public
    /// <summary>Mit den Schlüsseln der Units AUnits des Index; ANamespaces für uses-Namen ohne Präfix, AReader liest
    /// die Units, AStamps den Stand der übrigen Dateien. Der Laufschlüssel enthält schon den Server.</summary>
    constructor Create(const AUnits: TArray<TUnitIndex>; const ANamespaces: TArray<string>;
      const AReader: TLinterTextReader; const AStamps: ICoreContentStamps);
    destructor Destroy; override;
    /// <summary>Nimmt AValue unter dem Namen AName in den Laufschlüssel auf.</summary>
    procedure AddRunLine(const AName, AValue: string);
    /// <summary>Nimmt den Inhalt der Datei AFileName in den Laufschlüssel auf (Projektdatei außerhalb der Ordner).
    /// </summary>
    procedure AddRunFile(const AFileName: string);
    /// <summary>Nimmt den Arbeitsbereich AWorkspace auf: Angaben und Projektdateien in den Laufschlüssel, was seine
    /// Unit-Suche findet (AddUnitSearch) und der Stand seiner Bibliotheken in den Stand des Projekts.</summary>
    procedure AddWorkspace(const AWorkspace: TCoreFindingsWorkspace);
    /// <summary>Stand der Delphi-Dateien unter AFolder, ohne versteckte Ordner (.git, .svn), ohne __history und ohne
    /// Verknüpfungen auf Ordner:
    /// Projektdateien in den Laufschlüssel, Quelldateien in den Stand des Projekts und der Deklarationen. Die Rümpfe
    /// der Units des Index zählen nicht zu den Deklarationen. Ohne Ordner geschieht nichts.</summary>
    procedure AddFolder(const AFolder: string);
    /// <summary>Was die Unit-Suche ALookup des Projekts AProject (Default ohne Projekt) findet, in den Stand des Projekts
    /// und der Deklarationen: Namen aller Units, auch übersetzter (.dcu) aus den Such- und Bibliothekspfaden, welche
    /// Packages aus requires und welche Suchpfade es gibt. Davon hängen Regeln wie uses-unit-not-found ab. nil =
    /// ohne Suche.</summary>
    procedure AddUnitSearch(const AProject: TProjectInfo; const ALookup: IUnitLookup);
    /// <summary>Wird vor jedem Ordner aus AddFolder und jeder Unit-Suche gerufen und darf mit EAbort abbrechen; nil =
    /// nie.</summary>
    property Checkpoint: TProc read FCheckpoint write FCheckpoint;
    /// <summary>True, wenn ein Projekt seine Komponenten mit OSV.dev abgleicht (sbom.vulnerabilities): Programme
    /// (.dpr) bleiben dann außerhalb des Caches.</summary>
    property ComparesComponents: Boolean read FComparesComponents write FComparesComponents;
    /// <summary>Der gesammelte Stand samt dem der Bibliotheken; danach nimmt das Objekt nichts mehr auf.</summary>
    function State: ICoreFindingsState;
  end;

  /// <summary>Was der Cache zu einer Datei weiß.</summary>
  TCoreFindingsLookup = record
    /// <summary>Voller Name der Datei.</summary>
    FileName: string;
    /// <summary>Stand der Datei bei der Abfrage. Unter ihm wird auch das Ergebnis der folgenden Prüfung abgelegt:
    /// Ändert sich die Formulardatei währenddessen, gilt der Eintrag beim nächsten Mal nicht.</summary>
    State: TFindingsCacheState;
    /// <summary>Was der Eintrag zum jetzigen Stand taugt.</summary>
    Hit: TFindingsCacheHit;
    /// <summary>Befunde des Eintrags; ohne Treffer leer.</summary>
    Findings: TArray<TRuleFinding>;
    /// <summary>Bereiche für die Baseline zu Findings.</summary>
    Scopes: TFindingScopes;
    /// <summary>Warum es bei None keinen Treffer gibt: neu, geändert oder Hülle geändert.</summary>
    Miss: TCheckCacheResult;
  end;

  /// <summary>Einträge eines Laufs mit der Datei, aus der sie kommen. Threadsicher.</summary>
  ICoreFindingsCache = interface
    ['{64A9C7E2-0F5B-4D18-8E36-2B71F9D0A5C4}']
    /// <summary>Was der Cache zum Stand AState über die Datei AFileName (absolut) mit dem Inhalt AText weiß; APath: ihr
    /// Name im Cache.</summary>
    function Lookup(const AState: ICoreFindingsState; const APath, AFileName, AText: string): TCoreFindingsLookup;
    /// <summary>True, wenn die Befunde aus ALookup noch gelten: sofort oder nachdem ARun die betroffenen Regeln neu
    /// gerechnet hat (nil = ganz prüfen). False: Der Aufrufer prüft die Datei ganz. AResult nennt, was geschah.
    /// </summary>
    function Reuses(const ALookup: TCoreFindingsLookup; const AText: string; const ARun: TFindingsRun;
      out AResult: TCheckCacheResult): Boolean;
    /// <summary>Nimmt das Ergebnis der Datei APath zum Stand aus ALookup auf (vor der Prüfung abgefragt). Ist darin eine
    /// Regel gescheitert (rule-failed), bleibt der bisherige Eintrag.</summary>
    procedure Store(const APath: string; const ALookup: TCoreFindingsLookup; const AFindings: TArray<TRuleFinding>;
      const AScopes: TFindingScopes);
    /// <summary>Verwirft alle Einträge.</summary>
    procedure Clear;
    /// <summary>Entfernt die Einträge gelöschter und umbenannter Dateien und schreibt die übrigen zurück, wenn sich
    /// etwas geändert hat; False, wenn das scheitert.</summary>
    function Save: Boolean;
  end;

  /// <summary>Einträge aus einer Cache-Datei zu einem Laufschlüssel.</summary>
  TCoreFindingsCache = class(TInterfacedObject, ICoreFindingsCache)
  private
    FCache: TFindingsCache;
    FFileName: string;
    FReachOf: TRuleReachOf;
  public
    /// <summary>Liest AFileName; bei einem anderen Laufschlüssel als ARunKey beginnt der Cache leer. AReachOf nil =
    /// jede Regel liest fremde Rümpfe.</summary>
    constructor Create(const AFileName, ARunKey: string; const AReachOf: TRuleReachOf);
    destructor Destroy; override;
    /// <inheritdoc/>
    function Lookup(const AState: ICoreFindingsState; const APath, AFileName, AText: string): TCoreFindingsLookup;
    /// <inheritdoc/>
    function Reuses(const ALookup: TCoreFindingsLookup; const AText: string; const ARun: TFindingsRun;
      out AResult: TCheckCacheResult): Boolean;
    /// <inheritdoc/>
    procedure Store(const APath: string; const ALookup: TCoreFindingsLookup; const AFindings: TArray<TRuleFinding>;
      const AScopes: TFindingScopes);
    /// <inheritdoc/>
    procedure Clear;
    /// <inheritdoc/>
    function Save: Boolean;
  end;

implementation

uses
  System.IOUtils,
  System.Hash,
  System.StrUtils,
  Atlas.Text.Files,
  Atlas.Text.Product.Version,
  Atlas.Common.Index.IdeProject,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Projects.PackageReader,
  Atlas.Common.Projects.Paths,
  Atlas.Common.Checks.FindingsReuse,
  Atlas.Common.Sbom.Contract,
  Atlas.Common.Sbom.Settings;

const
  /// <summary>Endung der Programme, an denen component-known-vulnerability meldet.</summary>
  cProgramExtension = '.dpr';
  /// <summary>Endungen der Projektdateien in den Ordnern, deren Stand im Laufschlüssel steht.</summary>
  cProjectExtensions: array[0..4] of string = ('.dpr', '.dpk', '.dproj', '.groupproj', '.optset');
  /// <summary>Dateinamen in den Ordnern, deren Stand im Laufschlüssel steht.</summary>
  cStampedNames: array[0..1] of string = ('atlas.json', '.editorconfig');
  /// <summary>Endungen der Quelldateien in den Ordnern, deren Stand im Stand des Projekts steht.</summary>
  cSourceExtensions: array[0..3] of string = ('.pas', '.inc', '.dfm', '.fmx');

type
  /// <summary>Fertiger Stand; besitzt die Schlüssel der Dateien.</summary>
  TFindingsState = class(TInterfacedObject, ICoreFindingsState)
  private
    FKeys: TLinterFindingsKeys;
    FRunKey: string;
    /// <summary>Stand von Projekt und Deklarationen; der Schlüssel kommt je Datei dazu.</summary>
    FState: TFindingsCacheState;
    FComparesComponents: Boolean;
  public
    /// <summary>Übernimmt AKeys. AComparesComponents wie TCoreFindingsInputs.ComparesComponents.</summary>
    constructor Create(AKeys: TLinterFindingsKeys; const ARunKey: string; const AState: TFindingsCacheState;
      AComparesComponents: Boolean);
    destructor Destroy; override;
    /// <inheritdoc/>
    function RunKey: string;
    /// <inheritdoc/>
    function StateOf(const AFileName, AText: string): TFindingsCacheState;
    /// <inheritdoc/>
    function Covers(const AFileName, AText: string): Boolean;
  end;

constructor TFindingsState.Create(AKeys: TLinterFindingsKeys; const ARunKey: string;
  const AState: TFindingsCacheState; AComparesComponents: Boolean);
begin
  inherited Create;
  FKeys := AKeys;
  FRunKey := ARunKey;
  FState := AState;
  FComparesComponents := AComparesComponents;
end;

destructor TFindingsState.Destroy;
begin
  FKeys.Free;
  inherited Destroy;
end;

function TFindingsState.RunKey: string;
begin
  Result := FRunKey;
end;

function TFindingsState.StateOf(const AFileName, AText: string): TFindingsCacheState;
begin
  Result := FState;
  Result.Key := FKeys.UnitKey(AFileName, AText);
end;

function TFindingsState.Covers(const AFileName, AText: string): Boolean;
begin
  Result := FKeys.Covers(AFileName, AText) and
    not (FComparesComponents and SameText(ExtractFileExt(AFileName), cProgramExtension));
end;

/// <summary>Paare als „Name=Wert“ mit Zeilenumbruch.</summary>
function PairsText(const APairs: TArray<TPair<string, string>>): string;
var
  mPair: TPair<string, string>;
begin
  Result := '';
  for mPair in APairs do
  begin
    Result := Result + mPair.Key + '=' + mPair.Value + #10;
  end;
end;

{ TCoreFindingsWorkspace }

class function TCoreFindingsWorkspace.OfWorkspace(AWorkspace: TCoreWorkspace): TCoreFindingsWorkspace;
var
  mContext: TIdeProjectContext;
  mDefines: TArray<string>;
begin
  Result := Default(TCoreFindingsWorkspace);
  Result.Root := AWorkspace.Root;
  Result.ProjectFile := AWorkspace.State.ProjectFileName;
  Result.Namespaces := AWorkspace.State.Namespaces;
  AWorkspace.State.Defines(mDefines);
  Result.Lines := TArray<string>.Create('root|' + AWorkspace.Root, 'project|' + Result.ProjectFile,
    'settings|' + AWorkspace.Configuration.SettingsKey,
    'delphi|' + AWorkspace.State.DelphiVersion + '|' + AWorkspace.State.BdsRoot,
    'defines|' + string.Join(';', mDefines), 'namespaces|' + string.Join(';', Result.Namespaces),
    'includes|' + string.Join(';', AWorkspace.State.IncludePaths));
  Result.Lookup := AWorkspace.State.UnitLookup;
  Result.LibraryFolders := AWorkspace.State.IncludePaths + AWorkspace.State.Install.BrowsingPaths;
  Result.Variables := AWorkspace.State.Install.Variables;
  Result.ComparesComponents := TSbomSettings.From(AWorkspace.Configuration.Settings).Vulnerabilities <>
    TSbomVulnerabilitySource.Off;
  if AWorkspace.State.Project(Result.Project) then
  begin
    Result.Lines := Result.Lines + ['properties|' + Result.Project.MainSource + '|' + Result.Project.Config + '|' +
      Result.Project.Platform + '|' + PairsText(Result.Project.Properties)];
  end;
  if AWorkspace.Setup.IdeContext(Result.ProjectFile, mContext) then
  begin
    Result.Lines := Result.Lines + ['ide|' + mContext.Key + '|' + mContext.NamingKey];
  end;
end;

{ TCoreFindingsInputs }

constructor TCoreFindingsInputs.Create(const AUnits: TArray<TUnitIndex>; const ANamespaces: TArray<string>;
  const AReader: TLinterTextReader; const AStamps: ICoreContentStamps);
var
  mUnit: TUnitIndex;
begin
  inherited Create;
  FRun := TStringList.Create;
  FProject := TStringList.Create;
  FDeclarations := TStringList.Create;
  FReader := AReader;
  FStamps := AStamps;
  FLibraries := TCoreFindingsLibraries.Create(AStamps);
  FKeys := TLinterFindingsKeys.Create(AUnits, ANamespaces, AReader, TCoreContentStamps.FilesOf(AStamps));
  FProject.Add('units|' + FKeys.ProjectKey);
  FDeclarations.Add('units|' + FKeys.DeclarationsKey);
  AddRunLine('format', IntToStr(TFindingsCache.cFormatVersion));
  AddRunLine('version', TAtlasVersion.cVersion + '|' + TLinterFindingsKeys.DiskStamp(ParamStr(0)));
  AddRunLine('language', TAtlasLocale.Code(TAtlasLocale.Language));
  for mUnit in AUnits do
  begin
    // Bibliotheks-Units zählen nur für das Alter der Map-Dateien: Der Server lädt einen Teil davon erst während der
    // Prüfung. Ihre Ordner nennt TCoreFindingsWorkspace.LibraryFolders.
    FLibraries.AddSource(mUnit.FileName);
    if not mUnit.Library_ then
    begin
      FLibraries.AddFolder(TProjectPaths.DirectoryOf(mUnit.FileName));
    end;
  end;
end;

destructor TCoreFindingsInputs.Destroy;
begin
  FKeys.Free;
  FLibraries.Free;
  FDeclarations.Free;
  FProject.Free;
  FRun.Free;
  inherited Destroy;
end;

procedure TCoreFindingsInputs.AddRunLine(const AName, AValue: string);
begin
  FRun.Add(AName + '|' + AValue);
end;

procedure TCoreFindingsInputs.AddRunFile(const AFileName: string);
begin
  AddRunLine('file', AFileName + '|' + FStamps.StampOf(AFileName));
end;

procedure TCoreFindingsInputs.AddWorkspace(const AWorkspace: TCoreFindingsWorkspace);
var
  mLine, mFolder: string;
begin
  for mLine in AWorkspace.Lines do
  begin
    // Mit dem Projekt davor: Der Laufschlüssel sortiert seine Zeilen.
    AddRunLine('workspace|' + AWorkspace.Root + '|' + AWorkspace.ProjectFile, mLine);
  end;
  AddRunFile(AWorkspace.ProjectFile);
  AddRunFile(AWorkspace.Project.MainSource);
  AddUnitSearch(AWorkspace.Project, AWorkspace.Lookup);
  FLibraries.AddOwnFolder(TProjectPaths.DirectoryOf(AWorkspace.ProjectFile));
  for mFolder in AWorkspace.LibraryFolders do
  begin
    FLibraries.AddFolder(mFolder);
  end;
  FLibraries.AddProject(AWorkspace.ProjectFile);
  FLibraries.AddVariables(AWorkspace.Variables);
  FComparesComponents := FComparesComponents or AWorkspace.ComparesComponents;
end;

procedure TCoreFindingsInputs.AddFolder(const AFolder: string);
begin
  if (AFolder <> '') and TDirectory.Exists(AFolder) then
  begin
    FLibraries.AddOwnFolder(ExcludeTrailingPathDelimiter(AFolder));
    AddFiles(ExcludeTrailingPathDelimiter(AFolder), IncludeTrailingPathDelimiter(AFolder));
  end;
end;

procedure TCoreFindingsInputs.AddFile(const AFileName, ARoot: string);
var
  mName: string;
begin
  // Erst der Name, dann der Stand: Er kostet Zugriffe auf die Platte, und daneben liegen oft viele fremde Dateien.
  if MatchText(ExtractFileExt(AFileName), cProjectExtensions) or
    MatchText(ExtractFileName(AFileName), cStampedNames) then
  begin
    FRun.Add(ExtractRelativePath(ARoot, AFileName) + '|' + FStamps.StampOf(AFileName));
    if SameText(ExtractFileExt(AFileName), '.dproj') then
    begin
      // Auch Programme ohne eigenen Arbeitsbereich haben Bibliotheken; deren Suchpfade kennt sonst niemand.
      FLibraries.AddProject(AFileName);
    end;
  end
  else if MatchText(ExtractFileExt(AFileName), cSourceExtensions) then
  begin
    mName := ExtractRelativePath(ARoot, AFileName);
    FProject.Add(mName + '|' + FStamps.StampOf(AFileName));
    FLibraries.AddSource(AFileName);
    if FKeys.Knows(AFileName) then
    begin
      FDeclarations.Add(mName);
    end
    else
    begin
      FDeclarations.Add(FProject[FProject.Count - 1]);
    end;
  end;
end;

procedure TCoreFindingsInputs.AddFiles(const AFolder, ARoot: string);
var
  mSearch: TSearchRec;
  mPrefix: string;
begin
  if Assigned(FCheckpoint) then
  begin
    FCheckpoint();
  end;
  // Eine Bibliothek kann im geprüften Ordner liegen.
  FLibraries.AddFolder(AFolder);
  mPrefix := IncludeTrailingPathDelimiter(AFolder);
  if FindFirst(mPrefix + '*', TTextFiles.cAnyEntry, mSearch) <> 0 then
  begin
    Exit;
  end;
  try
    repeat
      if (mSearch.Attr and faDirectory) = 0 then
      begin
        AddFile(mPrefix + mSearch.Name, ARoot);
      end
      else if not StartsStr('.', mSearch.Name) and not StartsText('__', mSearch.Name) and
        not TTextFiles.IsLink(mSearch) then
      begin
        AddFiles(mPrefix + mSearch.Name, ARoot);
      end;
    until FindNext(mSearch) <> 0;
  finally
    FindClose(mSearch);
  end;
end;

/// <summary>Hash über ALines; die Reihenfolge der Ordnerliste ist nicht zugesichert, deshalb sortiert.</summary>
function HashOf(ALines: TStringList): string;
begin
  ALines.Sort;
  Result := THashSHA2.GetHashString(ALines.Text);
end;

function TCoreFindingsInputs.RequiresOf(const AMainSource: string): TArray<string>;
var
  mText: string;
  mEntry: TPackageEntry;
  mNames: TList<string>;
begin
  Result := nil;
  if not SameText(ExtractFileExt(AMainSource), '.dpk') or not FReader(AMainSource, mText) then
  begin
    Exit;
  end;
  mNames := TList<string>.Create;
  try
    for mEntry in TPackageReader.Read(mText).Requires do
    begin
      mNames.Add(mEntry.Name);
    end;
    Result := mNames.ToArray;
  finally
    mNames.Free;
  end;
end;

procedure TCoreFindingsInputs.AddUnitSearch(const AProject: TProjectInfo; const ALookup: IUnitLookup);
var
  mFound: TStringList;
  mName, mLine: string;
begin
  if ALookup = nil then
  begin
    Exit;
  end;
  if Assigned(FCheckpoint) then
  begin
    FCheckpoint();
  end;
  mFound := TStringList.Create;
  try
    for mName in ALookup.KnownUnits([TUnitSource.Project]) do
    begin
      mFound.Add('unit|' + mName);
    end;
    for mName in RequiresOf(AProject.MainSource) do
    begin
      mFound.Add('requires|' + mName + '|' + IntToStr(Ord(ALookup.FindPackage(mName))));
    end;
    for mName in AProject.SearchPaths do
    begin
      mFound.Add('path|' + mName + '|' + BoolToStr(TDirectory.Exists(mName), True));
    end;
    mLine := 'search|' + AProject.FileName + '|' + HashOf(mFound);
    FProject.Add(mLine);
    FDeclarations.Add(mLine);
  finally
    mFound.Free;
  end;
end;

function TCoreFindingsInputs.State: ICoreFindingsState;
var
  mState: TFindingsCacheState;
  mKeys: TLinterFindingsKeys;
  mLine: string;
begin
  FLibraries.Checkpoint := FCheckpoint;
  for mLine in FLibraries.Lines do
  begin
    FProject.Add('library|' + mLine);
    FDeclarations.Add('library|' + mLine);
  end;
  mState := Default(TFindingsCacheState);
  mState.Project := HashOf(FProject);
  mState.Declarations := HashOf(FDeclarations);
  mKeys := FKeys;
  FKeys := nil;
  Result := TFindingsState.Create(mKeys, HashOf(FRun), mState, FComparesComponents);
end;

{ TCoreFindingsCache }

constructor TCoreFindingsCache.Create(const AFileName, ARunKey: string; const AReachOf: TRuleReachOf);
begin
  inherited Create;
  FCache := TFindingsCache.Create(ARunKey);
  FFileName := AFileName;
  FReachOf := AReachOf;
  FCache.Load(FFileName);
end;

destructor TCoreFindingsCache.Destroy;
begin
  FCache.Free;
  inherited Destroy;
end;

/// <summary>Warum ein Eintrag mit dem Schlüssel AOld ('' = keiner) für den Schlüssel ANew nicht gilt.</summary>
function MissOf(const AOld, ANew: string): TCheckCacheResult;
begin
  Result := TCheckCacheResult.UsedUnitChanged;
  if AOld = '' then
  begin
    Result := TCheckCacheResult.NewFile;
  end
  else if TLinterFindingsKeys.OwnPart(AOld) <> TLinterFindingsKeys.OwnPart(ANew) then
  begin
    Result := TCheckCacheResult.FileChanged;
  end;
end;

function TCoreFindingsCache.Lookup(const AState: ICoreFindingsState; const APath, AFileName, AText: string):
  TCoreFindingsLookup;
var
  mEntry: TFindingsCacheEntry;
begin
  Result := Default(TCoreFindingsLookup);
  Result.FileName := AFileName;
  Result.State := AState.StateOf(AFileName, AText);
  // Ohne Eintrag ist er leer: Dann passt auch der Schlüssel nicht.
  FCache.TryGet(APath, mEntry);
  Result.Hit := TFindingsReuse.HitOf(AFileName, mEntry, Result.State, FReachOf);
  Result.Miss := MissOf(mEntry.State.Key, Result.State.Key);
  Result.Scopes := mEntry.Scopes;
  if Result.Hit <> TFindingsCacheHit.None then
  begin
    Result.Findings := mEntry.Findings;
  end;
end;

function TCoreFindingsCache.Reuses(const ALookup: TCoreFindingsLookup; const AText: string; const ARun: TFindingsRun;
  out AResult: TCheckCacheResult): Boolean;
begin
  Result := False;
  case ALookup.Hit of
    TFindingsCacheHit.None:
      begin
        AResult := ALookup.Miss;
        Exit;
      end;
    TFindingsCacheHit.Complete:
      begin
        AResult := TCheckCacheResult.Reused;
        Exit(True);
      end;
    TFindingsCacheHit.BodiesOnly:
      AResult := TCheckCacheResult.BodyRules;
  else
    AResult := TCheckCacheResult.ProjectRules;
  end;
  if not TFindingsReuse.RechecksAlone(AText) then
  begin
    AResult := TCheckCacheResult.Suppressions;
    Exit;
  end;
  Result := Assigned(ARun) and TFindingsReuse.SameRechecked(ALookup.Findings, ARun(ALookup.Hit), ALookup.Hit,
    FReachOf);
  if not Result then
  begin
    AResult := TCheckCacheResult.ProjectFindings;
  end;
end;

/// <summary>True, wenn AFindings eine gescheiterte Regel nennt.</summary>
function HasFailedRule(const AFindings: TArray<TRuleFinding>): Boolean;
var
  mFinding: TRuleFinding;
begin
  Result := False;
  for mFinding in AFindings do
  begin
    Result := Result or SameText(mFinding.RuleId, cRuleFailedRuleId);
  end;
end;

procedure TCoreFindingsCache.Store(const APath: string; const ALookup: TCoreFindingsLookup;
  const AFindings: TArray<TRuleFinding>; const AScopes: TFindingScopes);
var
  mEntry: TFindingsCacheEntry;
begin
  if HasFailedRule(AFindings) then
  begin
    Exit;
  end;
  mEntry := Default(TFindingsCacheEntry);
  mEntry.State := ALookup.State;
  mEntry.FileName := ALookup.FileName;
  mEntry.Findings := AFindings;
  mEntry.Scopes := AScopes;
  FCache.Put(APath, mEntry);
end;

procedure TCoreFindingsCache.Clear;
begin
  FCache.Clear;
end;

function TCoreFindingsCache.Save: Boolean;
begin
  FCache.RemoveMissing;
  Result := FCache.Save(FFileName);
end;

end.
