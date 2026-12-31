/// <summary>Projektdatei .atlas: Teameinstellungen des Plugins finden, lesen, prüfen und vor die persönlichen
/// setzen.</summary>
/// <remarks>
/// Projektdatei .atlas (#486): Einstellungen des Plugins für alle im Team, im
/// Repository eingecheckt. Persönliche Einstellungen (Registry) bleiben davon
/// getrennt; die Einstellungen des Servers stehen in atlas.json (#403). Teil
/// ohne VCL und Open Tools API: Datei finden, lesen, prüfen und den Vorrang vor
/// den persönlichen Einstellungen bestimmen.
/// - Ort: der nächste Ordner mit .atlas ab dem Ordner der .dproj aufwärts bis
///   zur Wurzel des Repositorys (nächster Ordner mit .git oder .svn); ohne
///   Repository bis zum Ordner der geöffneten .groupproj, wenn sie darüber
///   liegt, sonst nur der Ordner der .dproj. Danach der Ordner der .groupproj
///   (etwa eine Gruppe außerhalb des Repositorys). Relative Pfade gelten ab
///   dem Ordner der Datei.
/// - Format: JSON mit Kommentaren (// und /* */) und Schema-Version:
///     {"version": 1,
///      "naming": {"field": "F", "parameter": "A", "local": "L",         #452
///                 "constant": "c"},                                   #1111
///      "snippets": "Vorlagen\\Snippets",                               #51
///      "formatFunctions": [{"name": "Log", "formatIndex": 0}],         #451
///      "sqlTargets": ["TMyQuery.SQL"],                                  #462
///      "fileMethods": ["TDateien.Laden"],                               #478
///      "mainThreadExceptions": ["TLogger.Write"],                       #484
///      "startProfiles": [{"name": "Demo", "parameters": "-demo",        #575
///        "workingDir": "Bin", "host": "", "environment": {"MODUS": "demo"},
///        "before": "Testdaten laden", "after": "Protokolle einsammeln",     #2300
///        "logFiles": ["Logs\\App.log"]}],                                  #4002
///      "ci": {"provider": "jenkins", "url": "https://ci.firma.de",      #763
///             "job": "kasse", "multibranch": true},                      #1435: auch github, gitlab, teamcity
///      "tracker": {"provider": "youtrack",                              #765
///                  "url": "https://firma.youtrack.cloud", "project": "ATL",
///                  "templateFields": {"version": "{version}"}},           #2137
///      "vcs": {"provider": "svn", "mainBranch": "trunk"},              #1286
///      "hidden": [{"setting": "BlockEndLabels", "file": "Source/Kunde.pas", #628
///                  "anchor": "TKunde.Speichern"}],
///      "launchGroups": [{"name": "Server + Client", "items": [          #867
///        {"project": "Server\\Server.dproj", "wait": "port", "value": 8080}]}],
///      "exceptionRules": [{"class": "EConvertError",                    #838
///        "location": "Bericht.Druck.*", "action": "continue"}],
///      "debugDisplayRules": {                                            #854
///        "FireDAC.Comp.Client.TFDConnection": "{ConnectionName} ({DriverName})",
///        "TKunde": {"template": "{Name}, {Ort}", "children": ["Name", "Ort"]}},
///      "welcomeTiles": [{"id": "shop-links", "title": "Links", "type": "links",  #3807
///        "links": [{"caption": "Wiki", "url": "https://wiki.example.com"}]}]}
/// - Verboten und beim Lesen ignoriert (mit Meldung, Atlas.Text.Checkin):
///   Zugangsdaten (Schlüssel wie token oder password auf jeder Ebene, Adressen
///   mit Benutzer oder Token, Umgebungsvariablen wie DB_PASSWORD), absolute
///   Pfade und relative Pfade, die aus der Wurzel herausführen. Ein Startprofil
///   mit solchem Inhalt entfällt ganz. Benutzer und Token für CI und Tracker
///   gehören in den Anmeldespeicher von Windows.
/// - Fehlerhafte Datei (kein JSON oder kein Objekt): Valid ist False, es gelten
///   nur die persönlichen Einstellungen. Unbekannte Schlüssel und falsche Typen
///   werden gemeldet und übergangen; der Rest gilt.
/// - Vorrang: ein Wert aus .atlas schlägt die persönliche Einstellung (Präfixe,
///   Format-Index und Startprofil gleichen Namens); Listen ergänzen sich, die
///   Einträge der Projektdatei zuerst.
/// </remarks>
unit Atlas.Plugin.Settings.TeamFile;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Settings.HiddenPlaces;

type
{$SCOPEDENUMS ON}
  /// <summary>Präfix-Arten der Benennung (#452); Constant nur für die Prüfregel naming-prefix (#1111).</summary>
  TAtlasNamingKind = (Field, Parameter, Local, Constant);

  /// <summary>Art einer Meldung zur Projektdatei.</summary>
  TAtlasTeamIssueKind = (
    /// <summary>Kein JSON oder kein Objekt; die Datei gilt nicht.</summary>
    Syntax,
    /// <summary>"version" fehlt oder ist neuer als CurrentVersion.</summary>
    Version,
    UnknownKey,
    WrongType,
    InvalidValue,
    Credential,
    AbsolutePath,
    OutsidePath);
{$SCOPEDENUMS OFF}

  /// <summary>Meldung zur Projektdatei; den Text bildet die Oberfläche aus Kind und Path.</summary>
  TAtlasTeamIssue = record
    Kind: TAtlasTeamIssueKind;
    /// <summary>Betroffene Einstellung, z. B. "naming.field" oder "startProfiles[Demo].host"; '' für die Datei.
    /// </summary>
    Path: string;
    /// <summary>Bei Syntax: Zeile und Spalte (ab 1) der ersten fehlerhaften Stelle; 0, wenn unbekannt.</summary>
    Line: Integer;
    Column: Integer;
    /// <summary>Meldung der Art AKind am JSON-Pfad APath.</summary>
    class function Create(AKind: TAtlasTeamIssueKind; const APath: string): TAtlasTeamIssue; static;
  end;

  /// <summary>Format-artige Funktion mit dem Index ihres Formatparameters (ab 0, #451).</summary>
  TAtlasFormatFunction = record
    Name: string;
    FormatIndex: Integer;
    /// <summary>Formatfunktion AName mit Formatindex AFormatIndex.</summary>
    class function Create(const AName: string; AFormatIndex: Integer): TAtlasFormatFunction; static;
  end;

  TAtlasTeamVariable = record
    Name: string;
    Value: string;
  end;

  /// <summary>Gemeinsames Startprofil (#575, Schnellaktion „Startprofil“ #764).</summary>
  TAtlasStartProfile = record
    Name: string;
    Parameters: string;
    /// <summary>Arbeitsordner relativ zur Projektdatei; '' = Vorgabe der IDE.</summary>
    WorkingDir: string;
    /// <summary>Host-Anwendung relativ zur Projektdatei oder mit Makro ($(BDS)…); '' = keine.</summary>
    Host: string;
    Environment: TArray<TAtlasTeamVariable>;
    /// <summary>Name einer Projektaufgabe, die vor dem Start läuft (#2300); das Programm startet nur bei Exit-Code
    /// 0. '' = keine.</summary>
    Before: string;
    /// <summary>Name einer Projektaufgabe, die nach dem Ende des Programms läuft (#2300); '' = keine.</summary>
    After: string;
    /// <summary>Logdateien des Programms, die das Ereignisprotokoll beim Debuggen mitliest (#4002), relativ zur
    /// Projektdatei oder mit Makro ($(OUTPUTDIR)…).</summary>
    LogFiles: TArray<string>;
  end;

  /// <summary>Build-Server des Projekts (#763); Benutzer und Token im Anmeldespeicher von Windows.</summary>
  TAtlasTeamCi = record
    /// <summary>Kennung aus TAtlasCiJob.cProviders; '' ohne Angabe: Es gilt welcomePage.tests.ci.provider.</summary>
    Provider: string;
    /// <summary>Adresse des Servers; '' bei GitHub und GitLab: aus der Versionsverwaltung (#1435).</summary>
    Url: string;
    /// <summary>Job bzw. Repository, bei GitHub mit Workflow; '' wie Url.</summary>
    Job: string;
    /// <summary>Multibranch-Job: es gilt der Job des aktuellen Branches.</summary>
    Multibranch: Boolean;
    /// <summary>Ist ein Build-Server eingetragen?</summary>
    function Configured: Boolean;
  end;

  /// <summary>Issue-Tracker des Projekts (#765); das Token im Anmeldespeicher von Windows.</summary>
  TAtlasTeamTracker = record
    /// <summary>"github" oder "youtrack".</summary>
    Provider: string;
    Url: string;
    /// <summary>Projektkürzel (YouTrack "ATL") bzw. "owner/repo" (GitHub).</summary>
    Project: string;
    /// <summary>Vorbelegung der Felder von GitHub-Issue-Vorlagen (#2137): Feld-Id → Text mit Platzhaltern; geht
    /// vor issues.github.templateFields.</summary>
    TemplateFields: TArray<TAtlasTeamVariable>;
    /// <summary>Ist ein Issue-Tracker eingetragen?</summary>
    function Configured: Boolean;
  end;

  /// <summary>Versionsverwaltung des Projekts (#1286): Art und Hauptbranch für alle im Team; Vorrang vor der
  /// persönlichen Zeile in vcs.projects.</summary>
  TAtlasTeamVcs = record
    /// <summary>"auto", "git", "svn" oder "off"; '' = nicht gesetzt.</summary>
    Provider: string;
    /// <summary>Hauptbranch, z. B. "develop" bzw. SVN "trunk"; '' = nicht gesetzt.</summary>
    MainBranch: string;
    /// <summary>Ist für die Versionsverwaltung etwas eingetragen?</summary>
    function Configured: Boolean;
  end;

  /// <summary>Wertdarstellung beim Debuggen für einen Typ (#854, debug.displayRules.project), etwa für fremde
  /// Klassen wie TFDConnection.</summary>
  TAtlasTeamDisplayRule = record
    /// <summary>Typname mit oder ohne Unit.</summary>
    TypeName: string;
    /// <summary>Vorlage wie in // atlas-debug: ('' = nur children).</summary>
    Template: string;
    Children: TArray<string>;
  end;

  /// <summary>Eine Zeile der Anzeige „aus .atlas“.</summary>
  TAtlasTeamValue = record
    Key: string;
    Value: string;
  end;

  /// <summary>Inhalt der Projektdatei nach dem Lesen; nur erlaubte Werte.</summary>
  TAtlasTeamSettings = record
    /// <summary>.dproj, für die der Stand gilt; '' ohne Projekt (setzt die IDE-Schicht).</summary>
    Project: string;
    /// <summary>Vollständiger Pfad der Datei; '' ohne Projektdatei.</summary>
    FileName: string;
    /// <summary>Ordner der Datei; Basis relativer Pfade.</summary>
    Folder: string;
    /// <summary>Wurzel, die kein Pfad verlassen darf (Repository, sonst Folder).</summary>
    Root: string;
    /// <summary>Datei ist JSON mit einem Objekt; sonst gelten nur die persönlichen Einstellungen.</summary>
    Valid: Boolean;
    Version: Integer;
    Naming: array[TAtlasNamingKind] of string;
    HasNaming: array[TAtlasNamingKind] of Boolean;
    /// <summary>Ordner der Projekt-Snippets, wie in der Datei (relativ); '' = keiner.</summary>
    Snippets: string;
    FormatFunctions: TArray<TAtlasFormatFunction>;
    SqlTargets: TArray<string>;
    FileMethods: TArray<string>;
    MainThreadExceptions: TArray<string>;
    StartProfiles: TArray<TAtlasStartProfile>;
    Ci: TAtlasTeamCi;
    Tracker: TAtlasTeamTracker;
    Vcs: TAtlasTeamVcs;
    /// <summary>An einer Stelle oder in einer Datei ausgeblendete Elemente (#628).</summary>
    Hidden: TArray<TAtlasHiddenPlace>;
    /// <summary>Wertdarstellungen beim Debuggen (#854).</summary>
    DisplayRules: TArray<TAtlasTeamDisplayRule>;
    /// <summary>Startverbünde (#867) als JSON-Text des Arrays "launchGroups"; das Modul Debugger liest ihn.
    /// '' = keine (oder mit Zugangsdaten verworfen).</summary>
    LaunchGroups: string;
    /// <summary>Exception-Regeln des Projekts (#838) als JSON-Text des Arrays "exceptionRules"; das Modul
    /// Debugger liest ihn. '' = keine.</summary>
    ExceptionRules: string;
    /// <summary>Eigene Kacheln der Willkommensseite (#3807) als JSON-Text des Arrays "welcomeTiles";
    /// Atlas.Plugin.OwnTiles.Store liest ihn. '' = keine (oder mit Zugangsdaten verworfen).</summary>
    WelcomeTiles: string;
    Issues: TArray<TAtlasTeamIssue>;
    /// <summary>Es gibt eine Projektdatei (gültig oder nicht).</summary>
    function Exists: Boolean;
    /// <summary>Vollständiger Ordner der Projekt-Snippets; '' ohne.</summary>
    function SnippetFolder: string;
    /// <summary>Die Datei setzt mindestens einen Wert.</summary>
    function HasValues: Boolean;
    /// <summary>Index des Startprofils AName; -1 ohne.</summary>
    function IndexOfProfile(const AName: string): Integer;
  end;

  /// <summary>Gibt es die Datei bzw. den Ordner (.git darf beides sein)?</summary>
  TAtlasTeamFileExists = reference to function(const APath: string): Boolean;

const
  /// <summary>Schlüssel der Präfixe unter "naming".</summary>
  cNamingKeys: array[TAtlasNamingKind] of string = ('field', 'parameter', 'local', 'constant');

type

  TAtlasTeamFile = class
  public const
    cFileName = '.atlas';
    cDisplayRulesKey = 'debugDisplayRules';
    cLaunchGroupsKey = 'launchGroups';
    cExceptionRulesKey = 'exceptionRules';
    cWelcomeTilesKey = 'welcomeTiles';
    cCurrentVersion = 1;
  public
    /// <summary>Projektdatei zum Ordner einer .dproj ohne Projektgruppe (siehe Kopf); '' ohne.</summary>
    class function Locate(const AProjectFolder: string; const AExists: TAtlasTeamFileExists): string; overload;
      static;
    /// <summary>Projektdatei zum Ordner einer .dproj und dem Ordner der geöffneten .groupproj ('' ohne Gruppe):
    /// nächster Ordner mit .atlas aufwärts bis zur Wurzel, dann der Ordner der Gruppe (siehe Kopf); '' ohne.
    /// </summary>
    class function Locate(const AProjectFolder, AGroupFolder: string; const AExists: TAtlasTeamFileExists): string;
      overload; static;
    /// <summary>Nächster Ordner mit .git oder .svn ab AFolder aufwärts, sonst AFolder.</summary>
    class function RootOf(const AFolder: string; const AExists: TAtlasTeamFileExists): string; static;
    /// <summary>Ohne Projektdatei.</summary>
    class function Empty: TAtlasTeamSettings; static;
    /// <summary>Inhalt einer neuen Projektdatei mit Version und Beispielen als Kommentar.</summary>
    class function Skeleton: string; static;
    /// <summary>Präfix aus der Projektdatei, sonst APersonal.</summary>
    class function Prefix(const ATeam: TAtlasTeamSettings; AKind: TAtlasNamingKind;
      const APersonal: string): string; static;
    /// <summary>Einträge von ATeam, dann die von APersonal, die dort fehlen (ohne Groß-/Kleinschreibung).</summary>
    class function MergeNames(const ATeam, APersonal: TArray<string>): TArray<string>; static;
    /// <summary>Wie MergeNames; bei gleichem Namen gilt der Index aus ATeam.</summary>
    class function MergeFormatFunctions(const ATeam,
      APersonal: TArray<TAtlasFormatFunction>): TArray<TAtlasFormatFunction>; static;
    /// <summary>Wie MergeNames; bei gleichem Namen gilt das Profil aus ATeam.</summary>
    class function MergeStartProfiles(const ATeam,
      APersonal: TArray<TAtlasStartProfile>): TArray<TAtlasStartProfile>; static;
    /// <summary>Gesetzte Werte zur Anzeige „aus .atlas“, in der Reihenfolge des Formats.</summary>
    class function Values(const ATeam: TAtlasTeamSettings): TArray<TAtlasTeamValue>; static;
    /// <summary>ARelative an AFolder gehängt, „.“ und „..“ aufgelöst, Trenner „\“.</summary>
    class function Combine(const AFolder, ARelative: string): string; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.StrUtils,
  Atlas.Text.PathKeys,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Localization.Language;

function IsSeparator(ACh: Char): Boolean;
begin
  Result := (ACh = '\') or (ACh = '/');
end;

function WithoutTrailing(const APath: string): string;
begin
  Result := APath;
  while (Length(Result) > 1) and IsSeparator(Result[Length(Result)]) do
  begin
    Delete(Result, Length(Result), 1);
  end;
end;

function JoinPath(const AFolder, AName: string): string;
begin
  Result := WithoutTrailing(AFolder) + '\' + AName;
end;

/// <summary>Übergeordneter Ordner; '' oberhalb von Laufwerk oder Server.</summary>
function ParentOf(const AFolder: string): string;
var
  mPath: string;
  mIndex: Integer;
begin
  Result := '';
  mPath := WithoutTrailing(AFolder);
  for mIndex := Length(mPath) downto 1 do
  begin
    if IsSeparator(mPath[mIndex]) then
    begin
      Result := Copy(mPath, 1, mIndex - 1);
      Break;
    end;
  end;
  if (Result <> '') and IsSeparator(Result[Length(Result)]) then
  begin
    Result := '';
  end;
end;

/// <summary>Nächster Ordner mit .git (Ordner oder Datei bei Worktrees) oder .svn ab AFolder aufwärts; '' ohne.
/// </summary>
function RepositoryRoot(const AFolder: string; const AExists: TAtlasTeamFileExists): string;
var
  mFolder: string;
begin
  mFolder := WithoutTrailing(AFolder);
  while mFolder <> '' do
  begin
    if AExists(JoinPath(mFolder, '.git')) or AExists(JoinPath(mFolder, '.svn')) then
    begin
      Exit(mFolder);
    end;
    mFolder := ParentOf(mFolder);
  end;
  Result := '';
end;

/// <summary>Ist AFolder derselbe Ordner wie AChild oder liegt AChild darunter?</summary>
function FolderContains(const AFolder, AChild: string): Boolean;
var
  mFolder, mChild: string;
begin
  mFolder := WithoutTrailing(AFolder);
  mChild := WithoutTrailing(AChild);
  Result := (mFolder <> '') and (TPathKeys.Same(mFolder, mChild) or
    TPathKeys.IsInside(mChild, mFolder));
end;

{ TAtlasTeamIssue }

class function TAtlasTeamIssue.Create(AKind: TAtlasTeamIssueKind; const APath: string): TAtlasTeamIssue;
begin
  Result.Kind := AKind;
  Result.Path := APath;
  Result.Line := 0;
  Result.Column := 0;
end;

{ TAtlasFormatFunction }

class function TAtlasFormatFunction.Create(const AName: string; AFormatIndex: Integer): TAtlasFormatFunction;
begin
  Result.Name := AName;
  Result.FormatIndex := AFormatIndex;
end;

{ TAtlasTeamCi }

function TAtlasTeamCi.Configured: Boolean;
begin
  Result := (Url <> '') and (Job <> '');
end;

{ TAtlasTeamTracker }

function TAtlasTeamTracker.Configured: Boolean;
begin
  Result := (Provider <> '') and (Url <> '');
end;

{ TAtlasTeamVcs }

function TAtlasTeamVcs.Configured: Boolean;
begin
  Result := (Provider <> '') or (MainBranch <> '');
end;

{ TAtlasTeamSettings }

function TAtlasTeamSettings.Exists: Boolean;
begin
  Result := FileName <> '';
end;

function TAtlasTeamSettings.SnippetFolder: string;
begin
  Result := '';
  if Snippets <> '' then
  begin
    Result := TAtlasTeamFile.Combine(Folder, Snippets);
  end;
end;

function TAtlasTeamSettings.HasValues: Boolean;
begin
  Result := Length(TAtlasTeamFile.Values(Self)) > 0;
end;

function TAtlasTeamSettings.IndexOfProfile(const AName: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(StartProfiles) do
  begin
    if SameText(StartProfiles[mIndex].Name, AName) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;


{ TAtlasTeamFile }

class function TAtlasTeamFile.Locate(const AProjectFolder: string; const AExists: TAtlasTeamFileExists): string;
begin
  Result := Locate(AProjectFolder, '', AExists);
end;

class function TAtlasTeamFile.Locate(const AProjectFolder, AGroupFolder: string;
  const AExists: TAtlasTeamFileExists): string;
var
  mFolder, mLimit, mGroup: string;
begin
  Result := '';
  mFolder := WithoutTrailing(AProjectFolder);
  mGroup := WithoutTrailing(AGroupFolder);
  if mFolder = '' then
  begin
    Exit;
  end;
  // Grenze der Suche aufwärts: Wurzel des Repositorys, ohne Repository die Gruppe darüber, sonst nur der Ordner.
  mLimit := RepositoryRoot(mFolder, AExists);
  if (mLimit = '') and FolderContains(mGroup, mFolder) then
  begin
    mLimit := mGroup;
  end;
  if mLimit = '' then
  begin
    mLimit := mFolder;
  end;
  while mFolder <> '' do
  begin
    if AExists(JoinPath(mFolder, cFileName)) then
    begin
      Exit(JoinPath(mFolder, cFileName));
    end;
    if TPathKeys.Same(mFolder, mLimit) then
    begin
      Break;
    end;
    mFolder := ParentOf(mFolder);
  end;
  // Die Gruppe kann außerhalb des Repositorys liegen (darüber oder daneben).
  if (mGroup <> '') and AExists(JoinPath(mGroup, cFileName)) then
  begin
    Result := JoinPath(mGroup, cFileName);
  end;
end;

class function TAtlasTeamFile.RootOf(const AFolder: string; const AExists: TAtlasTeamFileExists): string;
begin
  Result := RepositoryRoot(AFolder, AExists);
  if Result = '' then
  begin
    Result := WithoutTrailing(AFolder);
  end;
end;

class function TAtlasTeamFile.Empty: TAtlasTeamSettings;
begin
  Result := Default(TAtlasTeamSettings);
  Result.Version := cCurrentVersion;
end;

const
  /// <summary>Gerüst der Teamdatei (TAtlasTeamFile.Skeleton) je Sprache.</summary>
  cSkeletonLines: array[TAtlasLanguage, 0..36] of string = (
    ('{',
     '  // Projekteinstellungen von Atlas für alle im Team (eingecheckt). Persönliche',
     '  // Einstellungen stehen unter Tools > Optionen > Atlas; ein Wert aus dieser',
     '  // Datei hat Vorrang. Keine Zugangsdaten und keine absoluten Pfade: Atlas',
     '  // ignoriert solche Einträge. Pfade relativ zu dieser Datei.',
     '  "version": 1,',
     '  "naming": {',
     '    // "field": "F", "parameter": "A", "local": "L", "constant": "c"',
     '  },',
     '  // Ordner mit Code-Vorlagen des Projekts (*.atlas-snippet wie unter %APPDATA%\Atlas\Snippets):',
     '  // "snippets": "Vorlagen\\Snippets",',
     '  "formatFunctions": [',
     '    // {"name": "Log", "formatIndex": 0}',
     '  ],',
     '  "sqlTargets": [',
     '    // "TMyQuery.SQL"',
     '  ],',
     '  "fileMethods": [',
     '    // "TDateien.Laden"',
     '  ],',
     '  "mainThreadExceptions": [',
     '    // "TLogger.Write"',
     '  ],',
     '  "startProfiles": [',
     '    // {"name": "Demo", "parameters": "-demo", "workingDir": "Bin", "environment": {"MODUS": "demo"}}',
     '  ],',
     '  // Build-Server (auch github, gitlab, teamcity), Issue-Tracker; Zugang im Anmeldespeicher von Windows:',
     '  // "ci": {"provider": "jenkins", "url": "https://ci.example.com", "job": "projekt", "multibranch": false},',
     '  // "tracker": {"provider": "youtrack", "url": "https://example.youtrack.cloud", "project": "ATL"},',
     '  // Im Editor ausgeblendete Elemente („Nur hier“ bzw. „In dieser Datei ausblenden“, #628):',
     '  // "hidden": [{"setting": "BlockEndLabels", "file": "Source/Kunde.pas", "anchor": "TKunde.Speichern"}],',
     '  // Wertdarstellung beim Debuggen für fremde Klassen (eigene: // atlas-debug: über dem Typ, #854):',
     '  // "debugDisplayRules": {"FireDAC.Comp.Client.TFDConnection": "{ConnectionName} ({DriverName})"},',
     '  // Kacheln der Willkommensseite (query, note, links, numbers; Links nur http(s) und Atlas-Befehle, #3807):',
     '  // "welcomeTiles": [{"id": "shop-links", "title": "Team", "type": "links",',
     '  //   "links": [{"caption": "Wiki", "url": "https://wiki.example.com"}]}],',
     '}'),
    ('{',
     '  // Atlas project settings for the whole team (checked in). Personal',
     '  // settings are under Tools > Options > Atlas; a value from this',
     '  // file takes precedence. No credentials and no absolute paths: Atlas',
     '  // ignores such entries. Paths are relative to this file.',
     '  "version": 1,',
     '  "naming": {',
     '    // "field": "F", "parameter": "A", "local": "L", "constant": "c"',
     '  },',
     '  // Folder with the project''s code snippets (*.atlas-snippet as under %APPDATA%\Atlas\Snippets):',
     '  // "snippets": "Templates\\Snippets",',
     '  "formatFunctions": [',
     '    // {"name": "Log", "formatIndex": 0}',
     '  ],',
     '  "sqlTargets": [',
     '    // "TMyQuery.SQL"',
     '  ],',
     '  "fileMethods": [',
     '    // "TFiles.Load"',
     '  ],',
     '  "mainThreadExceptions": [',
     '    // "TLogger.Write"',
     '  ],',
     '  "startProfiles": [',
     '    // {"name": "Demo", "parameters": "-demo", "workingDir": "Bin", "environment": {"MODE": "demo"}}',
     '  ],',
     '  // Build server (also github, gitlab, teamcity), issue tracker; access in the Windows credential store:',
     '  // "ci": {"provider": "jenkins", "url": "https://ci.example.com", "job": "project", "multibranch": false},',
     '  // "tracker": {"provider": "youtrack", "url": "https://example.youtrack.cloud", "project": "ATL"},',
     '  // Elements hidden in the editor ("Only here" or "Hide in this file", #628):',
     '  // "hidden": [{"setting": "BlockEndLabels", "file": "Source/Customer.pas", "anchor": "TCustomer.Save"}],',
     '  // Value display while debugging for foreign classes (own ones: // atlas-debug: above the type, #854):',
     '  // "debugDisplayRules": {"FireDAC.Comp.Client.TFDConnection": "{ConnectionName} ({DriverName})"},',
     '  // Tiles of the welcome page (query, note, links, numbers; links only http(s) and Atlas commands, #3807):',
     '  // "welcomeTiles": [{"id": "shop-links", "title": "Team", "type": "links",',
     '  //   "links": [{"caption": "Wiki", "url": "https://wiki.example.com"}]}],',
     '}'));

class function TAtlasTeamFile.Skeleton: string;
begin
  Result := string.Join(#13#10, cSkeletonLines[TAtlasTextLanguage.Current]) + #13#10;
end;

class function TAtlasTeamFile.Prefix(const ATeam: TAtlasTeamSettings; AKind: TAtlasNamingKind;
  const APersonal: string): string;
begin
  Result := APersonal;
  if ATeam.Valid and ATeam.HasNaming[AKind] then
  begin
    Result := ATeam.Naming[AKind];
  end;
end;

class function TAtlasTeamFile.MergeNames(const ATeam, APersonal: TArray<string>): TArray<string>;
var
  mItem, mKnown: string;
  mFound: Boolean;
begin
  Result := nil;
  for mItem in ATeam + APersonal do
  begin
    mFound := False;
    for mKnown in Result do
    begin
      if SameText(mKnown, mItem) then
      begin
        mFound := True;
        Break;
      end;
    end;
    if not mFound then
    begin
      Result := Result + [mItem];
    end;
  end;
end;

class function TAtlasTeamFile.MergeFormatFunctions(const ATeam,
  APersonal: TArray<TAtlasFormatFunction>): TArray<TAtlasFormatFunction>;
var
  mItem, mKnown: TAtlasFormatFunction;
  mFound: Boolean;
begin
  Result := nil;
  for mItem in ATeam + APersonal do
  begin
    mFound := False;
    for mKnown in Result do
    begin
      if SameText(mKnown.Name, mItem.Name) then
      begin
        mFound := True;
        Break;
      end;
    end;
    if not mFound then
    begin
      Result := Result + [mItem];
    end;
  end;
end;

class function TAtlasTeamFile.MergeStartProfiles(const ATeam,
  APersonal: TArray<TAtlasStartProfile>): TArray<TAtlasStartProfile>;
var
  mItem, mKnown: TAtlasStartProfile;
  mFound: Boolean;
begin
  Result := nil;
  for mItem in ATeam + APersonal do
  begin
    mFound := False;
    for mKnown in Result do
    begin
      if SameText(mKnown.Name, mItem.Name) then
      begin
        mFound := True;
        Break;
      end;
    end;
    if not mFound then
    begin
      Result := Result + [mItem];
    end;
  end;
end;

procedure AddValue(var AValues: TArray<TAtlasTeamValue>; const AKey, AValue: string);
var
  mValue: TAtlasTeamValue;
begin
  mValue.Key := AKey;
  mValue.Value := AValue;
  AValues := AValues + [mValue];
end;

/// <summary>AKey mit den Einträgen durch Komma getrennt; ohne Einträge nichts.</summary>
procedure AddList(var AValues: TArray<TAtlasTeamValue>; const AKey: string; const AItems: TArray<string>);
begin
  if Length(AItems) > 0 then
  begin
    AddValue(AValues, AKey, string.Join(', ', AItems));
  end;
end;

function FormatFunctionItems(const AFunctions: TArray<TAtlasFormatFunction>): TArray<string>;
var
  mItem: TAtlasFormatFunction;
begin
  Result := nil;
  for mItem in AFunctions do
  begin
    Result := Result + [Format('%s (%d)', [mItem.Name, mItem.FormatIndex])];
  end;
end;

function ProfileItems(const AProfiles: TArray<TAtlasStartProfile>): TArray<string>;
var
  mProfile: TAtlasStartProfile;
begin
  Result := nil;
  for mProfile in AProfiles do
  begin
    Result := Result + [mProfile.Name];
  end;
end;

function HiddenItems(const APlaces: TArray<TAtlasHiddenPlace>): TArray<string>;
var
  mPlace: TAtlasHiddenPlace;
  mText: string;
begin
  Result := nil;
  for mPlace in APlaces do
  begin
    mText := mPlace.Setting + ' ' + mPlace.FileName;
    if mPlace.Anchor <> '' then
    begin
      mText := mText + ' (' + mPlace.Anchor + ')';
    end;
    Result := Result + [mText];
  end;
end;

function RuleItems(const ARules: TArray<TAtlasTeamDisplayRule>): TArray<string>;
var
  mRule: TAtlasTeamDisplayRule;
begin
  Result := nil;
  for mRule in ARules do
  begin
    Result := Result + [mRule.TypeName];
  end;
end;

/// <summary>"id=Text" je Eintrag.</summary>
function VariableItems(const AVariables: TArray<TAtlasTeamVariable>): TArray<string>;
var
  mVariable: TAtlasTeamVariable;
begin
  Result := nil;
  for mVariable in AVariables do
  begin
    Result := Result + [mVariable.Name + '=' + mVariable.Value];
  end;
end;

function TrackerText(const ATracker: TAtlasTeamTracker): string;
begin
  Result := ATracker.Provider + ', ' + ATracker.Url;
  if ATracker.Project <> '' then
  begin
    Result := Result + ', ' + ATracker.Project;
  end;
end;

/// <summary>Anbieter, Adresse und Job, soweit eingetragen.</summary>
function CiText(const ACi: TAtlasTeamCi): string;
var
  mPart: string;
  mParts: TArray<string>;
begin
  mParts := nil;
  for mPart in TArray<string>.Create(ACi.Provider, ACi.Url, ACi.Job) do
  begin
    if mPart <> '' then
    begin
      mParts := mParts + [mPart];
    end;
  end;
  Result := string.Join(', ', mParts);
end;

function VcsText(const AVcs: TAtlasTeamVcs): string;
begin
  Result := AVcs.Provider;
  if (Result <> '') and (AVcs.MainBranch <> '') then
  begin
    Result := Result + ', ';
  end;
  Result := Result + AVcs.MainBranch;
end;

class function TAtlasTeamFile.Values(const ATeam: TAtlasTeamSettings): TArray<TAtlasTeamValue>;
var
  mKind: TAtlasNamingKind;
begin
  Result := nil;
  if not ATeam.Valid then
  begin
    Exit;
  end;
  for mKind := Low(TAtlasNamingKind) to High(TAtlasNamingKind) do
  begin
    if ATeam.HasNaming[mKind] then
    begin
      AddValue(Result, 'naming.' + cNamingKeys[mKind], '"' + ATeam.Naming[mKind] + '"');
    end;
  end;
  if ATeam.Snippets <> '' then
  begin
    AddValue(Result, 'snippets', ATeam.Snippets);
  end;
  AddList(Result, 'formatFunctions', FormatFunctionItems(ATeam.FormatFunctions));
  AddList(Result, 'sqlTargets', ATeam.SqlTargets);
  AddList(Result, 'fileMethods', ATeam.FileMethods);
  AddList(Result, 'mainThreadExceptions', ATeam.MainThreadExceptions);
  AddList(Result, 'startProfiles', ProfileItems(ATeam.StartProfiles));
  if ATeam.Ci.Configured or TAtlasCiJob.KnowsRepository(ATeam.Ci.Provider) or
    (ATeam.Ci.Provider = '') and (ATeam.Ci.Job <> '') then
  begin
    AddValue(Result, 'ci', CiText(ATeam.Ci));
  end;
  if ATeam.Tracker.Configured then
  begin
    AddValue(Result, 'tracker', TrackerText(ATeam.Tracker));
  end;
  AddList(Result, 'tracker.templateFields', VariableItems(ATeam.Tracker.TemplateFields));
  if ATeam.Vcs.Configured then
  begin
    AddValue(Result, 'vcs', VcsText(ATeam.Vcs));
  end;
  AddList(Result, TAtlasHiddenPlaces.cKey, HiddenItems(ATeam.Hidden));
  AddList(Result, cDisplayRulesKey, RuleItems(ATeam.DisplayRules));
  if ATeam.LaunchGroups <> '' then
  begin
    AddValue(Result, cLaunchGroupsKey, ATeam.LaunchGroups);
  end;
  if ATeam.ExceptionRules <> '' then
  begin
    AddValue(Result, cExceptionRulesKey, ATeam.ExceptionRules);
  end;
  if ATeam.WelcomeTiles <> '' then
  begin
    AddValue(Result, cWelcomeTilesKey, ATeam.WelcomeTiles);
  end;
end;

/// <summary>Teil eines Pfads anhängen: '' und '.' entfallen, '..' nimmt den letzten Teil weg (nie den ersten).
/// </summary>
procedure AddPathPart(var AParts: TArray<string>; const APart: string);
begin
  if (APart = '') or (APart = '.') then
  begin
    Exit;
  end;
  if APart <> '..' then
  begin
    AParts := AParts + [APart];
  end
  else if Length(AParts) > 1 then
  begin
    SetLength(AParts, Length(AParts) - 1);
  end;
end;

/// <summary>'\\' vor einem UNC-Pfad, '\' vor einem Pfad ab der Wurzel, sonst ''.</summary>
function PathLead(const AFolder: string): string;
begin
  Result := '';
  if (Length(AFolder) >= 2) and IsSeparator(AFolder[1]) and IsSeparator(AFolder[2]) then
  begin
    Result := '\\';
  end
  else if (AFolder <> '') and IsSeparator(AFolder[1]) then
  begin
    Result := '\';
  end;
end;

class function TAtlasTeamFile.Combine(const AFolder, ARelative: string): string;
var
  mPath: string;
  mParts: TArray<string>;
  mStart, mIndex: Integer;
begin
  mPath := AFolder + '\' + ARelative;
  mParts := nil;
  mStart := 1;
  for mIndex := 1 to Length(mPath) + 1 do
  begin
    if (mIndex > Length(mPath)) or IsSeparator(mPath[mIndex]) then
    begin
      AddPathPart(mParts, Copy(mPath, mStart, mIndex - mStart));
      mStart := mIndex + 1;
    end;
  end;
  Result := PathLead(AFolder) + string.Join('\', mParts);
end;

end.
