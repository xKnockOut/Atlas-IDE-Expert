/// <summary>Einrichtung mit Prüfliste ohne VCL und Open Tools API: acht Prüfungen mit Ampel, Knopf und
/// Bericht.</summary>
/// <remarks>
/// Einrichtung mit Prüfliste (#625), Teil ohne VCL und Open Tools API:
/// Acht Prüfungen bewerten einen Zustand, den die IDE-Schicht sammelt
/// (TAtlasSetupInput), und liefern je Prüfung Befund, Ampel (grün, gelb, rot),
/// den Knopf, der das Problem behebt oder erklärt, und ob der Befund noch im
/// Gange ist (Server startet, Index wird aufgebaut):
/// - Server: gefunden, gestartet und Version passend zum Plugin. Kommt ein
///   unpassender Server aus dem eingestellten Pfad und liegt der mitgelieferte
///   anderswo, setzt der Knopf auf ihn zurück: Ein Update ersetzt nur den
///   mitgelieferten, ein fester Pfad hielte das Plugin beim alten (#3164).
/// - Delphi: Version der IDE und Plattform des aktiven Projekts erkannt.
/// - Index: alle Projekte der Gruppe indiziert, Fortschritt je Projekt (#619)
///   mit Prozent, Stufe und Warten (#2142): Stufe und Warten aus
///   atlas.server.status, Prozent live über das $/progress-Token des Projekts.
/// - Bibliotheks-Cache (#492): von mindestens einem Arbeitsbereich angelegt.
/// - Error Insight (#407): genau eine Fehleranzeige (IDE oder Atlas-Probleme);
///   beide an heißt doppelte Meldungen.
/// - Tastenkürzel (#494, #520): keine Atlas-Taste, die einer anderen Belegung
///   überlassen ist.
/// - Andere Erweiterungen (#3380): geladene Erweiterungen, die dasselbe zeichnen
///   wie Atlas (CnPack, MMX, Castalia …). Nur Hinweis mit „Warum?“, immer grün:
///   Atlas weiß nicht, ob die Funktion der anderen Erweiterung an ist.
/// - Index-Lücken (#2993): Units, die Projekt-Units einbinden und im Index fehlen (nicht auf den Suchpfaden, nur als
///   .dcu da, ausgeschlossen, mit Parserfehler); Prüfregeln, die davon abhängen, prüfen dort nur teilweise. Nur
///   Hinweis mit „Warum?“, immer grün: Eine Lücke in Fremdcode behebt nicht der Knopf, sondern der Suchpfad.
/// Texte macht die Oberfläche aus Befund und Args (Sprache der IDE). Der
/// Bericht für „Bericht kopieren“ (#108) setzt die fertigen Zeilen zusammen und
/// ersetzt Benutzer- und Rechnernamen. TAtlasSetupController führt die Knöpfe
/// über IAtlasSetupEnvironment aus und prüft danach neu; StartAction entscheidet,
/// ob die Prüfliste beim IDE-Start von selbst aufgeht (ui.setupChecklist).
/// </remarks>
unit Atlas.Plugin.Setup.Checklist;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Status.Contract,
  Atlas.Plugin.Status.Lines,
  Atlas.Plugin.Commands.KeyConflicts,
  Atlas.Plugin.Setup.Contract,
  Atlas.Plugin.Setup.Extensions;

type
{$SCOPEDENUMS ON}
  TAtlasSetupCheck = (Server, Delphi, Index, LibraryCache, ErrorInsight, Keys, Extensions, IndexGaps);
  /// <summary>Befund einer Prüfung; die Oberfläche macht daraus Text und Erklärung.</summary>
  TAtlasSetupFinding = (ServerReady, ServerMissing, ServerNotStarted, ServerStarting, ServerStopped, ServerFailed,
    ServerVersionUnknown, ServerVersionMismatch, ServerVersionCustom,
    DelphiReady, DelphiNoProject, DelphiUnknown,
    IndexReady, IndexBuilding, IndexIncomplete, IndexNoServer, IndexNoProjects,
    LibraryReady, LibraryMissing, LibraryPending, LibraryUnknown,
    ErrorInsightAtlas, ErrorInsightIde, ErrorInsightDuplicate, ErrorInsightNone, ErrorInsightRestart,
    KeysReady, KeysConflict, ExtensionsNone, ExtensionsOverlap, IndexGapsReady, IndexGapsSome, IndexGapsUnknown);
  /// <summary>Knopf eines gelben oder roten Punkts: beheben oder (Explain) erklären.</summary>
  TAtlasSetupFix = (None, Explain, ChooseServerPath, UseBundledServer, StartServer, RestartServer, RebuildIndex,
    BuildLibraryCache, DisableErrorInsight, EnableErrorInsight, OpenKeyConflicts, ShowIndexGaps);
  TAtlasSetupProjectState = (Done, Building, Missing);
  /// <summary>Stufe des Aufbaus eines Projekts (#2142); Unknown bei älterem Server.</summary>
  TAtlasSetupIndexStage = (Unknown, ProjectFiles, SearchPaths, Library_);
  /// <summary>Wait: Ergebnis steht noch nicht fest; Open: Prüfliste zeigen; Skip: nicht von selbst zeigen.</summary>
  TAtlasSetupStartAction = (Wait, Open, Skip);
{$SCOPEDENUMS OFF}

  /// <summary>Laufender Aufbau eines Projekts (#2142).</summary>
  TAtlasSetupIndexing = record
    Active: Boolean;
    /// <summary>-1 = unbekannt.</summary>
    Percent: Integer;
    Stage: TAtlasSetupIndexStage;
    /// <summary>Wartet, bis andere Projekte der Gruppe ihre Stufe fertig haben.</summary>
    Waiting: Boolean;
    /// <summary>Gleich, wenn sich für die Anzeige nichts geändert hat.</summary>
    function Key: string;
  end;

  /// <summary>Fortschritt des $/progress-Vorgangs AToken; False, wenn er nicht läuft (#2142).</summary>
  TAtlasSetupTokenIndexingFunc = reference to function(const AToken: string; out APercent: Integer): Boolean;

  /// <summary>Ein Projekt der Gruppe mit seinem Stand im Index (#619).</summary>
  TAtlasSetupProject = record
    Name: string;
    State: TAtlasSetupProjectState;
    /// <summary>Nur bei Building: Prozent, Stufe und Warten (#2142).</summary>
    Indexing: TAtlasSetupIndexing;
    /// <summary>Projekt AName mit dem Stand AState im Index.</summary>
    class function Create(const AName: string; AState: TAtlasSetupProjectState): TAtlasSetupProject; static;
  end;

  TAtlasSetupResult = record
    Check: TAtlasSetupCheck;
    Finding: TAtlasSetupFinding;
    State: TAtlasStatusState;
    Fix: TAtlasSetupFix;
    /// <summary>Noch im Gange (Server startet, Index wird aufgebaut, noch kein Projekt): zählt nicht als
    /// erledigt, öffnet die Prüfliste beim Start aber nicht von selbst.</summary>
    Pending: Boolean;
    /// <summary>Werte für den Text, je Befund fest: ServerReady [Version]; ServerFailed [Grund];
    /// ServerVersionMismatch und ServerVersionCustom [Server, Plugin]; DelphiReady [Produkt, Plattform];
    /// DelphiNoProject [Produkt]; IndexReady [Projekte, Units oder ''], IndexBuilding [fertig, gesamt,
    /// Prozent oder '']; IndexIncomplete [fehlend, gesamt, Namen]; LibraryReady [Byte]; KeysReady [mit Vorrang];
    /// KeysConflict [Anzahl, Taste, Belegung]; ExtensionsOverlap [Anzahl, dann je Überschneidung
    /// Ord(TAtlasExtensionOverlap)]; IndexGapsSome [Anzahl, dann je Lücke Unit, Grund, Nutzer]; sonst leer.</summary>
    Args: TArray<string>;
    /// <summary>Nur beim Index: Stand je Projekt der Gruppe.</summary>
    Projects: TArray<TAtlasSetupProject>;
    /// <summary>Gleich, wenn sich für die Anzeige nichts geändert hat.</summary>
    function Key: string;
  end;

  /// <summary>Arbeitsbereich aus atlas.server.status (Name = Projektdatei ohne Endung).</summary>
  TAtlasSetupWorkspace = record
    Name: string;
    /// <summary>Erster Indexlauf fertig (lastIndexMs ≥ 0).</summary>
    Done: Boolean;
    LibraryCacheBytes: Int64;
    /// <summary>Token der $/progress-Meldungen ('' bei älterem Server, #2142).</summary>
    ProgressToken: string;
    Indexing: TAtlasSetupIndexing;
  end;

  /// <summary>Eine Lücke im Index aus atlas.server.status (#2993).</summary>
  TAtlasSetupGap = record
    UnitName: string;
    /// <summary>Grund wie im JSON von get_index_coverage (notOnPaths, compiledOnly, excluded, parseError, building).
    /// </summary>
    Reason: string;
    /// <summary>Projekt-Units, die sie einbinden.</summary>
    Users: Integer;
    /// <summary>Lücke AUnitName mit dem Grund AReason, eingebunden von AUsers Projekt-Units.</summary>
    class function Create(const AUnitName, AReason: string; AUsers: Integer): TAtlasSetupGap; static;
  end;

  /// <summary>Auflösungsgüte der Projekt-Units aus atlas.server.status (#3958).</summary>
  TAtlasSetupResolution = record
    /// <summary>Gezählte Verwendungen; 0 = nicht gemeldet oder keine.</summary>
    Usages: Int64;
    /// <summary>Unsichere und unaufgelöste davon.</summary>
    Open: Int64;
    /// <summary>Anteil eindeutig aufgelöster Verwendungen in Prozent, abgerundet: 100 nur, wenn nichts offen
    /// ist.</summary>
    Percent: Integer;
    /// <summary>Gibt es etwas zu zeigen (gezählt und nicht alles eindeutig)?</summary>
    function HasOpen: Boolean;
  end;

  TAtlasSetupServerStatus = record
    /// <summary>False, solange keine Antwort von atlas.server.status vorliegt.</summary>
    Known: Boolean;
    /// <summary>Units im Index; -1 = unbekannt.</summary>
    Units: Integer;
    Workspaces: TArray<TAtlasSetupWorkspace>;
    /// <summary>Der Server meldet Index-Lücken (#2993); False bei älterem Server, abgeschaltetem index.coverage
    /// oder noch fehlendem Index.</summary>
    GapsKnown: Boolean;
    /// <summary>Zahl der fehlenden Units, die Projekt-Units einbinden.</summary>
    GapCount: Integer;
    /// <summary>Die häufigsten davon (der Server nennt höchstens fünf).</summary>
    Gaps: TArray<TAtlasSetupGap>;
    /// <summary>Auflösungsgüte (#3958); leer bei älterem Server, abgeschaltetem index.coverage oder vor der ersten
    /// Zählung.</summary>
    Resolution: TAtlasSetupResolution;
    /// <summary>Antwort von atlas.server.status (#28, #492); Known = False bei leerem oder ungültigem Text.</summary>
    class function Parse(const AJson: string): TAtlasSetupServerStatus; static;
    /// <summary>Kopie mit dem Prozent der laufenden $/progress-Vorgänge je Token (#2142): Der Status ist bis
    /// zu 5 s alt, die Meldungen nicht. Ein Token, das nicht läuft, hat keinen Aufbau mehr.</summary>
    function WithLiveProgress(const AIndexingOf: TAtlasSetupTokenIndexingFunc): TAtlasSetupServerStatus;
  end;

  /// <summary>Eine Atlas-Taste mit Text und fremder Belegung ('' = frei).</summary>
  TAtlasSetupKey = record
    Entry: TAtlasKeyEntry;
    KeyText: string;
    Owner: string;
    /// <summary>Taste AEntry mit dem Text AKeyText und der fremden Belegung AOwner ('' = frei).</summary>
    class function Create(const AEntry: TAtlasKeyEntry; const AKeyText, AOwner: string): TAtlasSetupKey; static;
  end;

  /// <summary>Was die IDE-Schicht für die Prüfungen sammelt (Hauptthread).</summary>
  TAtlasSetupInput = record
    /// <summary>AtlasServer.exe am eingestellten bzw. vorgegebenen Pfad vorhanden.</summary>
    ServerFound: Boolean;
    /// <summary>Der Server kommt aus dem eingestellten Pfad (ServerPath), und der mitgelieferte AtlasServer.exe
    /// liegt an anderer Stelle (#3164).</summary>
    BundledServerElsewhere: Boolean;
    Server: TAtlasServerInfo;
    PluginVersion: string;
    /// <summary>Version der laufenden IDE aus ihrem Registry-Schlüssel, z. B. "37.0"; '' = unbekannt.</summary>
    BdsVersion: string;
    /// <summary>Plattform des aktiven Projekts, z. B. "Win64"; '' ohne Projekt.</summary>
    Platform: string;
    /// <summary>Projekte der Gruppe als Name der .dproj ohne Endung, aktives zuerst.</summary>
    Projects: TArray<string>;
    /// <summary>Fortschrittsmeldung des Servers ($/progress) läuft; Prozent -1 = unbekannt.</summary>
    Indexing: Boolean;
    IndexPercent: Integer;
    Status: TAtlasSetupServerStatus;
    /// <summary>Error Insight der IDE an (Registry; ohne Wert gilt die Vorgabe der IDE: an).</summary>
    ErrorInsight: Boolean;
    /// <summary>Atlas zeigt Probleme im Editor (Hauptschalter und Probleme, #398).</summary>
    AtlasProblems: Boolean;
    /// <summary>Atlas hat Error Insight in dieser Sitzung umgeschaltet; wirkt erst nach dem Neustart der IDE.</summary>
    ErrorInsightRestart: Boolean;
    Keys: TArray<TAtlasSetupKey>;
    /// <summary>Geladene Erweiterungen, die dasselbe zeichnen wie Atlas (#3380).</summary>
    Overlaps: TArray<TAtlasExtensionOverlap>;
  end;

  TAtlasSetupReportLine = record
    State: TAtlasStatusState;
    Text: string;
    /// <summary>Unterzeile (Projekt beim Index).</summary>
    Indent: Boolean;
    /// <summary>Zeile mit Zustand AState und Text AText, eingerückt nach AIndent.</summary>
    class function Create(AState: TAtlasStatusState; const AText: string; AIndent: Boolean): TAtlasSetupReportLine;
      static;
  end;

  /// <summary>Bausteine von „Bericht kopieren“; Texte schon in der Sprache der Oberfläche.</summary>
  TAtlasSetupReportInput = record
    Title: string;
    /// <summary>z. B. „5 von 6 erledigt“.</summary>
    Summary: string;
    AtlasVersion: string;
    IdeVersion: string;
    Platform: string;
    Created: TDateTime;
    /// <summary>Benutzer-, Rechner- und Domänenname; werden zu &lt;benutzer&gt;.</summary>
    Identity: TArray<string>;
    Lines: TArray<TAtlasSetupReportLine>;
  end;

  TAtlasSetupChecklist = class
  public const
    /// <summary>Zeile im Atlas-Statusfeld (#591), auch Quelle der Zustandskachel (#754).</summary>
    cStatusId = TAtlasStatusLines.cSetupId;
    cStatusOrder = 4;
    /// <summary>Plakette „Index: N Units fehlen“ (#2993): eigene Zeile direkt hinter der Einrichtung.</summary>
    cGapsStatusId = 'atlas.indexGaps';
    cGapsStatusOrder = 5;
    /// <summary>Zeile „Auflösung: 96 %“ (#3958) direkt hinter den Index-Lücken.</summary>
    cResolutionStatusId = 'atlas.resolution';
    cResolutionStatusOrder = 6;
    /// <summary>Befehl der Palette und des Menüs Atlas › Einrichtung prüfen.</summary>
    cCommandId = 'Atlas.SetupChecklist';
    /// <summary>Höchstens so lange wartet der Start auf Befunde, die noch im Gange sind.</summary>
    cStartWaitMs = 120000;
    cRebuildCommand = 'atlas.server.rebuildIndex';
    /// <summary>Bericht aller Index-Lücken für „Ganze Liste“ (#2993); Antwort {"markdown": ...}.</summary>
    cIndexCoverageCommand = 'atlas.server.indexCoverage';
    /// <summary>Argumente von cIndexCoverageCommand für die Auflösung je Unit (#3958) statt der Lücken.</summary>
    cResolutionArguments = '[{"section":"resolution"}]';
    cIdentityMark = '<benutzer>';
  public
    /// <summary>Prüfung „Server“: gefunden, gestartet und Version passend zum Plugin.</summary>
    class function CheckServer(const AInput: TAtlasSetupInput): TAtlasSetupResult; static;
    /// <summary>Prüfung „Delphi“: Version der IDE und Plattform des aktiven Projekts erkannt.</summary>
    class function CheckDelphi(const AInput: TAtlasSetupInput): TAtlasSetupResult; static;
    /// <summary>Prüfung „Index“: alle Projekte der Gruppe indiziert, mit Fortschritt je Projekt.</summary>
    class function CheckIndex(const AInput: TAtlasSetupInput): TAtlasSetupResult; static;
    /// <summary>Prüfung „Bibliotheks-Cache“: von mindestens einem Arbeitsbereich angelegt.</summary>
    class function CheckLibraryCache(const AInput: TAtlasSetupInput): TAtlasSetupResult; static;
    /// <summary>Prüfung „Error Insight“: genau eine Fehleranzeige, IDE oder Atlas-Probleme.</summary>
    class function CheckErrorInsight(const AInput: TAtlasSetupInput): TAtlasSetupResult; static;
    /// <summary>Prüfung „Tastenkürzel“: keine Atlas-Taste einer anderen Belegung überlassen.</summary>
    class function CheckKeys(const AInput: TAtlasSetupInput): TAtlasSetupResult; static;
    /// <summary>Prüfung „Andere Erweiterungen“: Hinweis auf Erweiterungen, die dasselbe zeichnen; immer grün.</summary>
    class function CheckExtensions(const AInput: TAtlasSetupInput): TAtlasSetupResult; static;
    /// <summary>Prüfung „Index-Lücken“: Units, die Projekt-Units einbinden und im Index fehlen; immer grün.</summary>
    class function CheckIndexGaps(const AInput: TAtlasSetupInput): TAtlasSetupResult; static;
    /// <summary>Bericht aus der Antwort von cIndexCoverageCommand; '' bei leerer oder unlesbarer Antwort.</summary>
    class function IndexCoverageMarkdown(const AAnswer: string): string; static;
    /// <summary>Alle Prüfungen in der Reihenfolge von TAtlasSetupCheck.</summary>
    class function Evaluate(const AInput: TAtlasSetupInput): TArray<TAtlasSetupResult>; static;
    /// <summary>ADone = grüne Punkte, ATotal = alle.</summary>
    class procedure Progress(const AResults: TArray<TAtlasSetupResult>; out ADone, ATotal: Integer); static;
    /// <summary>Alles grün (und mindestens eine Prüfung).</summary>
    class function Complete(const AResults: TArray<TAtlasSetupResult>): Boolean; static;
    /// <summary>Soll die Prüfliste beim IDE-Start von selbst aufgehen? Aus: nie. Erster Start: sofort.
    /// Sonst, sobald ein Punkt fest gelb oder rot ist; alles grün oder nach AWaitMs nur noch Punkte im Gange:
    /// nicht.</summary>
    class function StartAction(AEnabled, AFirstStart: Boolean; const AResults: TArray<TAtlasSetupResult>;
      AElapsedMs, AWaitMs: Int64): TAtlasSetupStartAction; static;
    /// <summary>Gleiche Version ohne Build-Angabe (+…) und ohne führendes „v“.</summary>
    class function VersionsMatch(const AServer, APlugin: string): Boolean; static;
    /// <summary>Name eines Projekts wie der Server seinen Arbeitsbereich nennt: Datei ohne Ordner und Endung.</summary>
    class function ProjectName(const AProjectFile: string): string; static;
    /// <summary>Text für „Bericht kopieren“.</summary>
    class function Report(const AInput: TAtlasSetupReportInput): string; static;
    /// <summary>Kennung eines Zustands im Bericht: [ok], [!] bzw. [x].</summary>
    class function StateMark(AState: TAtlasStatusState): string; static;
  end;

  /// <summary>Woher der Server kommt (#3164): eingestellter Pfad oder der mitgelieferte, den das Update ersetzt.
  /// </summary>
  TAtlasSetupServerSource = class
  public
    /// <summary>Gleiche Datei (Groß-/Kleinschreibung und / bzw. \ egal).</summary>
    class function SamePath(const A, B: string): Boolean; static;
    /// <summary>Ein Pfad ist eingestellt (ASetting), der gestartete Server (AUsed) ist nicht der mitgelieferte
    /// (ABundled), und den gibt es.</summary>
    class function BundledElsewhere(const ASetting, AUsed, ABundled: string; ABundledExists: Boolean): Boolean;
      static;
    /// <summary>Wert für ServerPath nach der Wahl AChosen: '' (Vorgabe), wenn es der mitgelieferte ist.</summary>
    class function PathToStore(const AChosen, ABundled: string): string; static;
  end;

  /// <summary>Zustand für die Prüfungen sammeln (Hauptthread, schnell; die Serverabfrage läuft im
  /// Hintergrund).</summary>
  TAtlasSetupSnapshot = reference to function: TAtlasSetupInput;

  TAtlasSetupController = class
  private
    FEnvironment: IAtlasSetupEnvironment;
    FSnapshot: TAtlasSetupSnapshot;
    FResults: TArray<TAtlasSetupResult>;
    FKey: string;
    FVersion: Integer;
    FResolution: TAtlasSetupResolution;
  public
    /// <summary>Steuerung, die Knöpfe über AEnvironment ausführt und den Zustand über ASnapshot sammelt.</summary>
    constructor Create(const AEnvironment: IAtlasSetupEnvironment; const ASnapshot: TAtlasSetupSnapshot);
    /// <summary>Neu prüfen; Version steigt nur, wenn sich ein Punkt geändert hat.</summary>
    function Refresh: TArray<TAtlasSetupResult>;
    /// <summary>Knopf ausführen und neu prüfen; False, wenn nichts zu tun war (None, Explain, Abbruch).</summary>
    function Apply(AFix: TAtlasSetupFix): Boolean;
    /// <summary>Ergebnisse der letzten Prüfung.</summary>
    function Results: TArray<TAtlasSetupResult>;
    /// <summary>ADone = grüne Punkte der letzten Prüfung, ATotal = alle.</summary>
    procedure Progress(out ADone, ATotal: Integer);
    /// <summary>Ist in der letzten Prüfung alles grün?</summary>
    function Complete: Boolean;
    /// <summary>Bericht zur Auflösung je Unit im Editor öffnen (#3958); False ohne Server.</summary>
    function ShowResolution: Boolean;
    /// <summary>Auflösungsgüte aus der letzten Prüfung (#3958); kein eigener Punkt der Prüfliste.</summary>
    property Resolution: TAtlasSetupResolution read FResolution;
    /// <summary>Zählt Änderungen der Ergebnisse.</summary>
    property Version: Integer read FVersion;
  end;

implementation

uses
  System.Generics.Collections,
  System.JSON,
  Atlas.Plugin.Settings.Choices,
  Atlas.Text.Json,
  Atlas.Text.Names;

function Make(ACheck: TAtlasSetupCheck; AFinding: TAtlasSetupFinding; AState: TAtlasStatusState;
  AFix: TAtlasSetupFix; APending: Boolean; const AArgs: TArray<string>): TAtlasSetupResult;
begin
  Result := Default(TAtlasSetupResult);
  Result.Check := ACheck;
  Result.Finding := AFinding;
  Result.State := AState;
  Result.Fix := AFix;
  Result.Pending := APending;
  Result.Args := AArgs;
end;

function SameName(const A, B: string): Boolean;
begin
  Result := SameText(Trim(A), Trim(B));
end;

{ TAtlasSetupProject }

class function TAtlasSetupProject.Create(const AName: string; AState: TAtlasSetupProjectState): TAtlasSetupProject;
begin
  Result.Name := AName;
  Result.State := AState;
  Result.Indexing := Default(TAtlasSetupIndexing);
  Result.Indexing.Percent := -1;
end;

{ TAtlasSetupGap }

class function TAtlasSetupGap.Create(const AUnitName, AReason: string; AUsers: Integer): TAtlasSetupGap;
begin
  Result.UnitName := AUnitName;
  Result.Reason := AReason;
  Result.Users := AUsers;
end;

{ TAtlasSetupIndexing }

function TAtlasSetupIndexing.Key: string;
begin
  Result := Format('%d/%d/%d/%d', [Ord(Active), Percent, Ord(Stage), Ord(Waiting)]);
end;

{ TAtlasSetupResult }

function TAtlasSetupResult.Key: string;
var
  mArg: string;
  mProject: TAtlasSetupProject;
begin
  Result := Format('%d|%d|%d|%d|%d', [Ord(Check), Ord(Finding), Ord(State), Ord(Fix), Ord(Pending)]);
  for mArg in Args do
  begin
    Result := Result + '|' + mArg;
  end;
  for mProject in Projects do
  begin
    Result := Result + '|' + mProject.Name + '=' + IntToStr(Ord(mProject.State)) + '/' + mProject.Indexing.Key;
  end;
end;

{ TAtlasSetupServerStatus }

/// <summary>Stufe aus dem Namen des Servers; Unknown bei unbekanntem.</summary>
function ParseStage(const AName: string): TAtlasSetupIndexStage;
begin
  Result := TAtlasSetupIndexStage.Unknown;
  if AName = 'projectFiles' then
  begin
    Result := TAtlasSetupIndexStage.ProjectFiles;
  end
  else if AName = 'searchPaths' then
  begin
    Result := TAtlasSetupIndexStage.SearchPaths;
  end
  else if AName = 'library' then
  begin
    Result := TAtlasSetupIndexStage.Library_;
  end;
end;

/// <summary>"indexing" eines Arbeitsbereichs (#2142); nicht aktiv ohne.</summary>
function ParseIndexing(AValue: TJSONValue): TAtlasSetupIndexing;
var
  mObject: TJSONObject;
begin
  Result := Default(TAtlasSetupIndexing);
  Result.Percent := -1;
  if not (AValue is TJSONObject) then
  begin
    Exit;
  end;
  mObject := TJSONObject(AValue);
  Result.Active := True;
  Result.Percent := Integer(TJsonRead.Int64Or(mObject, 'percent', -1));
  Result.Stage := ParseStage(TJsonRead.Text(mObject, 'stage'));
  Result.Waiting := TJsonRead.Flag(mObject, 'waiting');
end;

/// <summary>"indexGaps" (#2993) in AStatus eintragen; ohne den Schlüssel bleibt GapsKnown aus.</summary>
procedure ParseIndexGaps(AValue: TJSONValue; var AStatus: TAtlasSetupServerStatus);
var
  mObject: TJSONObject;
  mItem: TJSONValue;
  mGap: TAtlasSetupGap;
begin
  if not (AValue is TJSONObject) then
  begin
    Exit;
  end;
  mObject := TJSONObject(AValue);
  AStatus.GapsKnown := True;
  AStatus.GapCount := Integer(TJsonRead.Int64Or(mObject, 'missing', 0));
  if mObject.GetValue('items') is TJSONArray then
  begin
    for mItem in TJSONArray(mObject.GetValue('items')) do
    begin
      if mItem is TJSONObject then
      begin
        mGap := TAtlasSetupGap.Create(TJsonRead.Text(TJSONObject(mItem), 'unit'),
          TJsonRead.Text(TJSONObject(mItem), 'reason'), Integer(TJsonRead.Int64Or(TJSONObject(mItem), 'users', 0)));
        AStatus.Gaps := AStatus.Gaps + [mGap];
      end;
    end;
  end;
end;

/// <summary>"indexResolution" (#3958); ohne den Schlüssel leer.</summary>
function ResolutionOf(AObject: TJSONObject): TAtlasSetupResolution;
const
  cPermillePerPercent = 10;
begin
  Result := Default(TAtlasSetupResolution);
  Result.Usages := TJsonRead.Int64Or(AObject, 'usages', 0);
  Result.Open := TJsonRead.Int64Or(AObject, 'uncertain', 0) + TJsonRead.Int64Or(AObject, 'unresolved', 0);
  Result.Percent := TJsonRead.IntOr(AObject, 'sharePermille', 0) div cPermillePerPercent;
end;

{ TAtlasSetupResolution }

function TAtlasSetupResolution.HasOpen: Boolean;
begin
  Result := (Usages > 0) and (Open > 0);
end;

{ TAtlasSetupServerStatus }

class function TAtlasSetupServerStatus.Parse(const AJson: string): TAtlasSetupServerStatus;
var
  mValue, mItem: TJSONValue;
  mRoot: TJSONObject;
  mWorkspace: TAtlasSetupWorkspace;
begin
  Result := Default(TAtlasSetupServerStatus);
  Result.Units := -1;
  if Trim(AJson) = '' then
  begin
    Exit;
  end;
  mValue := TJsonRead.Parse(AJson);
  try
    if not (mValue is TJSONObject) then
    begin
      Exit;
    end;
    mRoot := TJSONObject(mValue);
    Result.Known := True;
    Result.Units := Integer(TJsonRead.Int64Or(mRoot, 'units', -1));
    if mRoot.GetValue('workspaces') is TJSONArray then
    begin
      for mItem in TJSONArray(mRoot.GetValue('workspaces')) do
      begin
        if mItem is TJSONObject then
        begin
          mWorkspace.Name := TJsonRead.Text(TJSONObject(mItem), 'name');
          mWorkspace.Done := TJsonRead.Int64Or(TJSONObject(mItem), 'lastIndexMs', -1) >= 0;
          mWorkspace.LibraryCacheBytes := TJsonRead.Int64Or(TJSONObject(mItem), 'libraryCacheBytes', 0);
          mWorkspace.ProgressToken := TJsonRead.Text(TJSONObject(mItem), 'progressToken');
          mWorkspace.Indexing := ParseIndexing(TJSONObject(mItem).GetValue('indexing'));
          Result.Workspaces := Result.Workspaces + [mWorkspace];
        end;
      end;
    end;
    ParseIndexGaps(mRoot.GetValue('indexGaps'), Result);
    Result.Resolution := ResolutionOf(TJsonRead.Obj(mRoot, 'indexResolution'));
  finally
    mValue.Free;
  end;
end;

function TAtlasSetupServerStatus.WithLiveProgress(
  const AIndexingOf: TAtlasSetupTokenIndexingFunc): TAtlasSetupServerStatus;
var
  mIndex, mPercent: Integer;
begin
  Result := Self;
  Result.Workspaces := Copy(Workspaces);
  if not Assigned(AIndexingOf) then
  begin
    Exit;
  end;
  for mIndex := 0 to High(Result.Workspaces) do
  begin
    if Result.Workspaces[mIndex].ProgressToken = '' then
    begin
      Continue;
    end;
    if AIndexingOf(Result.Workspaces[mIndex].ProgressToken, mPercent) then
    begin
      Result.Workspaces[mIndex].Indexing.Active := True;
      Result.Workspaces[mIndex].Indexing.Percent := mPercent;
    end
    else
    begin
      Result.Workspaces[mIndex].Indexing := Default(TAtlasSetupIndexing);
      Result.Workspaces[mIndex].Indexing.Percent := -1;
    end;
  end;
end;

{ TAtlasSetupKey }

class function TAtlasSetupKey.Create(const AEntry: TAtlasKeyEntry; const AKeyText, AOwner: string): TAtlasSetupKey;
begin
  Result.Entry := AEntry;
  Result.KeyText := AKeyText;
  Result.Owner := AOwner;
end;

{ TAtlasSetupReportLine }

class function TAtlasSetupReportLine.Create(AState: TAtlasStatusState; const AText: string;
  AIndent: Boolean): TAtlasSetupReportLine;
begin
  Result.State := AState;
  Result.Text := AText;
  Result.Indent := AIndent;
end;

{ TAtlasSetupChecklist }

class function TAtlasSetupChecklist.CheckServer(const AInput: TAtlasSetupInput): TAtlasSetupResult;
const
  cC = TAtlasSetupCheck.Server;
begin
  if not AInput.ServerFound then
  begin
    Exit(Make(cC, TAtlasSetupFinding.ServerMissing, TAtlasStatusState.Red, TAtlasSetupFix.ChooseServerPath, False,
      nil));
  end;
  case AInput.Server.Phase of
    TAtlasServerPhase.Starting:
      Result := Make(cC, TAtlasSetupFinding.ServerStarting, TAtlasStatusState.Yellow, TAtlasSetupFix.Explain, True,
        nil);
    TAtlasServerPhase.Stopped:
      Result := Make(cC, TAtlasSetupFinding.ServerStopped, TAtlasStatusState.Red, TAtlasSetupFix.RestartServer, False,
        nil);
    TAtlasServerPhase.Failed:
      Result := Make(cC, TAtlasSetupFinding.ServerFailed, TAtlasStatusState.Red, TAtlasSetupFix.RestartServer, False,
        [AInput.Server.Error]);
    TAtlasServerPhase.Running:
      if Trim(AInput.Server.Version) = '' then
      begin
        Result := Make(cC, TAtlasSetupFinding.ServerVersionUnknown, TAtlasStatusState.Yellow, TAtlasSetupFix.Explain,
          True, nil);
      end
      else if not VersionsMatch(AInput.Server.Version, AInput.PluginVersion) and AInput.BundledServerElsewhere then
      begin
        // Fester Pfad auf einen anderen Server (z. B. aus einem entpackten Paket): Das Update hat nur den
        // mitgelieferten ersetzt (#3164).
        Result := Make(cC, TAtlasSetupFinding.ServerVersionCustom, TAtlasStatusState.Red,
          TAtlasSetupFix.UseBundledServer, False, [Trim(AInput.Server.Version), AInput.PluginVersion]);
      end
      else if not VersionsMatch(AInput.Server.Version, AInput.PluginVersion) then
      begin
        // Ein anderer Server (z. B. alter Pfad aus einer früheren Installation): richtigen wählen.
        Result := Make(cC, TAtlasSetupFinding.ServerVersionMismatch, TAtlasStatusState.Red,
          TAtlasSetupFix.ChooseServerPath, False, [Trim(AInput.Server.Version), AInput.PluginVersion]);
      end
      else
      begin
        Result := Make(cC, TAtlasSetupFinding.ServerReady, TAtlasStatusState.Green, TAtlasSetupFix.None, False,
          [Trim(AInput.Server.Version)]);
      end;
  else
    // Gefunden, aber noch nicht gebraucht: Atlas startet ihn beim ersten Zugriff.
    Result := Make(cC, TAtlasSetupFinding.ServerNotStarted, TAtlasStatusState.Yellow, TAtlasSetupFix.StartServer,
      True, nil);
  end;
end;

class function TAtlasSetupChecklist.CheckDelphi(const AInput: TAtlasSetupInput): TAtlasSetupResult;
const
  cC = TAtlasSetupCheck.Delphi;
var
  mCaption: string;
begin
  if Trim(AInput.BdsVersion) = '' then
  begin
    Exit(Make(cC, TAtlasSetupFinding.DelphiUnknown, TAtlasStatusState.Red, TAtlasSetupFix.Explain, False, nil));
  end;
  mCaption := TAtlasSettingChoices.DelphiCaption(Trim(AInput.BdsVersion));
  if Trim(AInput.Platform) = '' then
  begin
    Result := Make(cC, TAtlasSetupFinding.DelphiNoProject, TAtlasStatusState.Yellow, TAtlasSetupFix.Explain, True,
      [mCaption]);
  end
  else
  begin
    Result := Make(cC, TAtlasSetupFinding.DelphiReady, TAtlasStatusState.Green, TAtlasSetupFix.None, False,
      [mCaption, Trim(AInput.Platform)]);
  end;
end;

class function TAtlasSetupChecklist.CheckLibraryCache(const AInput: TAtlasSetupInput): TAtlasSetupResult;
const
  cC = TAtlasSetupCheck.LibraryCache;
var
  mWorkspace: TAtlasSetupWorkspace;
  mBytes: Int64;
  mBuilding: Boolean;
begin
  if (AInput.Server.Phase <> TAtlasServerPhase.Running) or not AInput.Status.Known then
  begin
    Exit(Make(cC, TAtlasSetupFinding.LibraryUnknown, TAtlasStatusState.Yellow, TAtlasSetupFix.StartServer, True, nil));
  end;
  mBytes := 0;
  mBuilding := AInput.Indexing;
  for mWorkspace in AInput.Status.Workspaces do
  begin
    if mWorkspace.LibraryCacheBytes > mBytes then
    begin
      mBytes := mWorkspace.LibraryCacheBytes;
    end;
    if not mWorkspace.Done then
    begin
      mBuilding := True;
    end;
  end;
  if mBytes > 0 then
  begin
    Result := Make(cC, TAtlasSetupFinding.LibraryReady, TAtlasStatusState.Green, TAtlasSetupFix.None, False,
      [IntToStr(mBytes)]);
  end
  else if mBuilding or (Length(AInput.Status.Workspaces) = 0) then
  begin
    // Der Cache entsteht am Ende des ersten Indexlaufs.
    Result := Make(cC, TAtlasSetupFinding.LibraryPending, TAtlasStatusState.Yellow, TAtlasSetupFix.Explain, True, nil);
  end
  else
  begin
    Result := Make(cC, TAtlasSetupFinding.LibraryMissing, TAtlasStatusState.Yellow, TAtlasSetupFix.BuildLibraryCache,
      False, nil);
  end;
end;

class function TAtlasSetupChecklist.CheckErrorInsight(const AInput: TAtlasSetupInput): TAtlasSetupResult;
const
  cC = TAtlasSetupCheck.ErrorInsight;
begin
  if AInput.ErrorInsightRestart then
  begin
    Result := Make(cC, TAtlasSetupFinding.ErrorInsightRestart, TAtlasStatusState.Yellow, TAtlasSetupFix.Explain, False,
      nil);
  end
  else if AInput.ErrorInsight and AInput.AtlasProblems then
  begin
    Result := Make(cC, TAtlasSetupFinding.ErrorInsightDuplicate, TAtlasStatusState.Yellow,
      TAtlasSetupFix.DisableErrorInsight, False, nil);
  end
  else if AInput.ErrorInsight then
  begin
    Result := Make(cC, TAtlasSetupFinding.ErrorInsightIde, TAtlasStatusState.Green, TAtlasSetupFix.None, False, nil);
  end
  else if AInput.AtlasProblems then
  begin
    Result := Make(cC, TAtlasSetupFinding.ErrorInsightAtlas, TAtlasStatusState.Green, TAtlasSetupFix.None, False, nil);
  end
  else
  begin
    // Weder die IDE noch Atlas zeigen Fehler im Editor.
    Result := Make(cC, TAtlasSetupFinding.ErrorInsightNone, TAtlasStatusState.Yellow,
      TAtlasSetupFix.EnableErrorInsight, False, nil);
  end;
end;

function WorkspaceState(const AWorkspace: TAtlasSetupWorkspace): TAtlasSetupProjectState;
begin
  // Ein neuer Aufbau (Rebuild, geänderte Units) läuft auch nach dem ersten fertigen Lauf (#2142).
  if AWorkspace.Done and not AWorkspace.Indexing.Active then
  begin
    Result := TAtlasSetupProjectState.Done;
  end
  else
  begin
    Result := TAtlasSetupProjectState.Building;
  end;
end;

/// <summary>Projekt AName nach der Antwort des Servers: Zustand und laufender Aufbau.</summary>
function ProjectOf(const AStatus: TAtlasSetupServerStatus; const AName: string): TAtlasSetupProject;
var
  mWorkspace: TAtlasSetupWorkspace;
begin
  // Vor der ersten Antwort des Servers gilt jedes Projekt als „wird aufgebaut“.
  Result := TAtlasSetupProject.Create(AName, TAtlasSetupProjectState.Missing);
  if not AStatus.Known then
  begin
    Result.State := TAtlasSetupProjectState.Building;
  end;
  for mWorkspace in AStatus.Workspaces do
  begin
    if SameName(mWorkspace.Name, AName) then
    begin
      Result.State := WorkspaceState(mWorkspace);
      Result.Indexing := mWorkspace.Indexing;
    end;
  end;
end;

/// <summary>Projekt aus einem Arbeitsbereich ohne Projektgruppe.</summary>
function WorkspaceProject(const AWorkspace: TAtlasSetupWorkspace): TAtlasSetupProject;
begin
  Result := TAtlasSetupProject.Create(AWorkspace.Name, WorkspaceState(AWorkspace));
  Result.Indexing := AWorkspace.Indexing;
end;

type
  /// <summary>Zählung von CheckIndex: Projekte mit Zustand, fertige und fehlende.</summary>
  TIndexTally = record
    Projects: TArray<TAtlasSetupProject>;
    DoneCount: Integer;
    MissingCount: Integer;
    Missing: string;
    Building: Boolean;
    procedure Add(const AProject: TAtlasSetupProject);
    function Verdict(const AInput: TAtlasSetupInput): TAtlasSetupResult;
  end;

{ TIndexTally }

procedure TIndexTally.Add(const AProject: TAtlasSetupProject);
begin
  case AProject.State of
    TAtlasSetupProjectState.Done:
      Inc(DoneCount);
    TAtlasSetupProjectState.Building:
      Building := True;
  else
    begin
      Inc(MissingCount);
      if Missing <> '' then
      begin
        Missing := Missing + ', ';
      end;
      Missing := Missing + AProject.Name;
    end;
  end;
  Projects := Projects + [AProject];
end;

function TIndexTally.Verdict(const AInput: TAtlasSetupInput): TAtlasSetupResult;
const
  cC = TAtlasSetupCheck.Index;
var
  mTotal: Integer;
  mText: string;
begin
  mTotal := Length(Projects);
  if Building then
  begin
    mText := '';
    if AInput.Indexing and (AInput.IndexPercent >= 0) then
    begin
      mText := IntToStr(AInput.IndexPercent);
    end;
    Result := Make(cC, TAtlasSetupFinding.IndexBuilding, TAtlasStatusState.Yellow, TAtlasSetupFix.Explain, True,
      [IntToStr(DoneCount), IntToStr(mTotal), mText]);
  end
  else if mTotal = 0 then
  begin
    Result := Make(cC, TAtlasSetupFinding.IndexNoProjects, TAtlasStatusState.Yellow, TAtlasSetupFix.Explain, True, nil);
  end
  else if MissingCount > 0 then
  begin
    Result := Make(cC, TAtlasSetupFinding.IndexIncomplete, TAtlasStatusState.Yellow, TAtlasSetupFix.RebuildIndex,
      False, [IntToStr(MissingCount), IntToStr(mTotal), Missing]);
  end
  else
  begin
    mText := '';
    if AInput.Status.Units >= 0 then
    begin
      mText := IntToStr(AInput.Status.Units);
    end;
    Result := Make(cC, TAtlasSetupFinding.IndexReady, TAtlasStatusState.Green, TAtlasSetupFix.None, False,
      [IntToStr(mTotal), mText]);
  end;
end;
class function TAtlasSetupChecklist.CheckIndex(const AInput: TAtlasSetupInput): TAtlasSetupResult;
var
  mTally: TIndexTally;
  mName: string;
  mWorkspace: TAtlasSetupWorkspace;
begin
  if AInput.Server.Phase <> TAtlasServerPhase.Running then
  begin
    Exit(Make(TAtlasSetupCheck.Index, TAtlasSetupFinding.IndexNoServer, TAtlasStatusState.Yellow,
      TAtlasSetupFix.StartServer, True, nil));
  end;
  mTally := Default(TIndexTally);
  mTally.Building := AInput.Indexing or not AInput.Status.Known;
  for mName in AInput.Projects do
  begin
    mTally.Add(ProjectOf(AInput.Status, mName));
  end;
  // Ohne Projektgruppe: die Arbeitsbereiche, die der Server aus geöffneten Dateien abgeleitet hat.
  if Length(AInput.Projects) = 0 then
  begin
    for mWorkspace in AInput.Status.Workspaces do
    begin
      mTally.Add(WorkspaceProject(mWorkspace));
    end;
  end;
  Result := mTally.Verdict(AInput);
  Result.Projects := mTally.Projects;
end;

class function TAtlasSetupChecklist.CheckKeys(const AInput: TAtlasSetupInput): TAtlasSetupResult;
const
  cC = TAtlasSetupCheck.Keys;
var
  mKey: TAtlasSetupKey;
  mConflicts, mWins: Integer;
  mFirst: TAtlasSetupKey;
begin
  mConflicts := 0;
  mWins := 0;
  mFirst := Default(TAtlasSetupKey);
  for mKey in AInput.Keys do
    case mKey.Entry.Status(mKey.Owner) of
      // Atlas überlässt die Taste der anderen Belegung: Die Atlas-Funktion hat keine Taste.
      TAtlasKeyStatus.Left:
        begin
          if mConflicts = 0 then
          begin
            mFirst := mKey;
          end;
          Inc(mConflicts);
        end;
      // Bewusst entschieden („Atlas verwenden“): kein offener Konflikt.
      TAtlasKeyStatus.AtlasWins:
        Inc(mWins);
    end;
  if mConflicts > 0 then
  begin
    Result := Make(cC, TAtlasSetupFinding.KeysConflict, TAtlasStatusState.Yellow, TAtlasSetupFix.OpenKeyConflicts,
      False, [IntToStr(mConflicts), mFirst.KeyText, mFirst.Owner]);
  end
  else
  begin
    Result := Make(cC, TAtlasSetupFinding.KeysReady, TAtlasStatusState.Green, TAtlasSetupFix.None, False,
      [IntToStr(mWins)]);
  end;
end;

class function TAtlasSetupChecklist.CheckExtensions(const AInput: TAtlasSetupInput): TAtlasSetupResult;
const
  cC = TAtlasSetupCheck.Extensions;
var
  mArgs: TArray<string>;
  mOverlap: TAtlasExtensionOverlap;
begin
  if Length(AInput.Overlaps) = 0 then
  begin
    Exit(Make(cC, TAtlasSetupFinding.ExtensionsNone, TAtlasStatusState.Green, TAtlasSetupFix.None, False, nil));
  end;
  mArgs := [IntToStr(Length(AInput.Overlaps))];
  for mOverlap in AInput.Overlaps do
  begin
    mArgs := mArgs + [IntToStr(Ord(mOverlap))];
  end;
  // Grün mit Erklärung: Ob die Funktion der anderen Erweiterung an ist, weiß Atlas nicht; ein Punkt, den nur das
  // Deinstallieren grün machte, öffnete die Prüfliste bei jedem Start.
  Result := Make(cC, TAtlasSetupFinding.ExtensionsOverlap, TAtlasStatusState.Green, TAtlasSetupFix.Explain, False,
    mArgs);
end;

class function TAtlasSetupChecklist.CheckIndexGaps(const AInput: TAtlasSetupInput): TAtlasSetupResult;
const
  cC = TAtlasSetupCheck.IndexGaps;
var
  mArgs: TArray<string>;
  mGap: TAtlasSetupGap;
begin
  if not (AInput.Status.Known and AInput.Status.GapsKnown) then
  begin
    Exit(Make(cC, TAtlasSetupFinding.IndexGapsUnknown, TAtlasStatusState.Green, TAtlasSetupFix.None, False, nil));
  end;
  if AInput.Status.GapCount <= 0 then
  begin
    Exit(Make(cC, TAtlasSetupFinding.IndexGapsReady, TAtlasStatusState.Green, TAtlasSetupFix.None, False, nil));
  end;
  mArgs := [IntToStr(AInput.Status.GapCount)];
  for mGap in AInput.Status.Gaps do
  begin
    mArgs := mArgs + [mGap.UnitName, mGap.Reason, IntToStr(mGap.Users)];
  end;
  // Grün mit Erklärung: Fehlt eine Fremd-Unit, hilft kein Knopf, sondern der Suchpfad im Projekt; ein Punkt, den nur
  // das Projekt grün machte, öffnete die Prüfliste bei jedem Start. Der Knopf „Ganze Liste“ erklärt und öffnet den
  // Bericht aller Lücken.
  Result := Make(cC, TAtlasSetupFinding.IndexGapsSome, TAtlasStatusState.Green, TAtlasSetupFix.ShowIndexGaps, False,
    mArgs);
end;

class function TAtlasSetupChecklist.IndexCoverageMarkdown(const AAnswer: string): string;
var
  mValue: TJSONValue;
begin
  Result := '';
  if Trim(AAnswer) = '' then
  begin
    Exit;
  end;
  mValue := TJsonRead.Parse(AAnswer);
  try
    if mValue is TJSONObject then
    begin
      Result := TJsonRead.Text(TJSONObject(mValue), 'markdown');
    end;
  finally
    mValue.Free;
  end;
end;

class function TAtlasSetupChecklist.Evaluate(const AInput: TAtlasSetupInput): TArray<TAtlasSetupResult>;
begin
  Result := [CheckServer(AInput), CheckDelphi(AInput), CheckIndex(AInput), CheckLibraryCache(AInput),
    CheckErrorInsight(AInput), CheckKeys(AInput), CheckExtensions(AInput), CheckIndexGaps(AInput)];
end;

class procedure TAtlasSetupChecklist.Progress(const AResults: TArray<TAtlasSetupResult>; out ADone,
  ATotal: Integer);
var
  mItem: TAtlasSetupResult;
begin
  ADone := 0;
  ATotal := Length(AResults);
  for mItem in AResults do
  begin
    if mItem.State = TAtlasStatusState.Green then
    begin
      Inc(ADone);
    end;
  end;
end;

class function TAtlasSetupChecklist.Complete(const AResults: TArray<TAtlasSetupResult>): Boolean;
var
  mDone, mTotal: Integer;
begin
  Progress(AResults, mDone, mTotal);
  Result := (mTotal > 0) and (mDone = mTotal);
end;

class function TAtlasSetupChecklist.StartAction(AEnabled, AFirstStart: Boolean;
  const AResults: TArray<TAtlasSetupResult>; AElapsedMs, AWaitMs: Int64): TAtlasSetupStartAction;
var
  mItem: TAtlasSetupResult;
  mWaiting: Boolean;
begin
  if not AEnabled then
  begin
    Exit(TAtlasSetupStartAction.Skip);
  end;
  if AFirstStart then
  begin
    Exit(TAtlasSetupStartAction.Open);
  end;
  mWaiting := False;
  for mItem in AResults do
  begin
    if mItem.State <> TAtlasStatusState.Green then
    begin
      if not mItem.Pending then
      begin
        Exit(TAtlasSetupStartAction.Open);
      end;
      mWaiting := True;
    end;
  end;
  if (Length(AResults) = 0) or (mWaiting and (AElapsedMs < AWaitMs)) then
  begin
    Result := TAtlasSetupStartAction.Wait;
  end
  else
  begin
    Result := TAtlasSetupStartAction.Skip;
  end;
end;

class function TAtlasSetupChecklist.VersionsMatch(const AServer, APlugin: string): Boolean;

  function Core(const AValue: string): string;
  var
    mPlus: Integer;
  begin
    Result := Trim(AValue);
    if (Result <> '') and CharInSet(Result[1], ['v', 'V']) then
    begin
      Delete(Result, 1, 1);
    end;
    mPlus := Pos('+', Result);
    if mPlus > 0 then
    begin
      Result := Copy(Result, 1, mPlus - 1);
    end;
  end;

begin
  Result := (Core(AServer) <> '') and SameText(Core(AServer), Core(APlugin));
end;

class function TAtlasSetupChecklist.ProjectName(const AProjectFile: string): string;
begin
  Result := ChangeFileExt(ExtractFileName(AProjectFile), '');
end;

class function TAtlasSetupChecklist.StateMark(AState: TAtlasStatusState): string;
begin
  case AState of
    TAtlasStatusState.Green:
      Result := '[ok]';
    TAtlasStatusState.Yellow:
      Result := '[!] ';
    TAtlasStatusState.Red:
      Result := '[x] ';
  else
    Result := '[-] ';
  end;
end;

/// <summary>Namen ab zwei Zeichen, längere zuerst: Sonst bliebe vom Rechnernamen „WS-MARCO“ nach dem Benutzer
/// „marco“ ein Rest stehen.</summary>
function LongestFirst(const AIdentity: TArray<string>): TArray<string>;
var
  mIdentity, mSwap: string;
  mIndex, mOther: Integer;
begin
  Result := nil;
  for mIdentity in AIdentity do
  begin
    if Length(Trim(mIdentity)) >= 2 then
    begin
      Result := Result + [Trim(mIdentity)];
    end;
  end;
  for mIndex := 0 to High(Result) - 1 do
  begin
    for mOther := mIndex + 1 to High(Result) do
    begin
      if Length(Result[mOther]) > Length(Result[mIndex]) then
      begin
        mSwap := Result[mIndex];
        Result[mIndex] := Result[mOther];
        Result[mOther] := mSwap;
      end;
    end;
  end;
end;
class function TAtlasSetupChecklist.Report(const AInput: TAtlasSetupReportInput): string;
const
  cIdePrefix = ', IDE ';
var
  mBuilder: TStringBuilder;
  mLine: TAtlasSetupReportLine;
  mIdentity, mVersions: string;
begin
  mBuilder := TStringBuilder.Create;
  try
    mBuilder.Append(AInput.Title).Append(sLineBreak);
    mVersions := 'Atlas ' + AInput.AtlasVersion;
    if AInput.IdeVersion <> '' then
    begin
      mVersions := mVersions + cIdePrefix + AInput.IdeVersion;
    end;
    if AInput.Platform <> '' then
    begin
      mVersions := mVersions + ', ' + AInput.Platform;
    end;
    mBuilder.Append(mVersions).Append(sLineBreak);
    mBuilder.Append(FormatDateTime('yyyy-mm-dd hh":"nn', AInput.Created)).Append(sLineBreak);
    mBuilder.Append(AInput.Summary).Append(sLineBreak).Append(sLineBreak);
    for mLine in AInput.Lines do
    begin
      if mLine.Indent then
      begin
        mBuilder.Append('       - ').Append(mLine.Text).Append(sLineBreak);
      end
      else
      begin
        mBuilder.Append(StateMark(mLine.State)).Append(' ').Append(mLine.Text).Append(sLineBreak);
      end;
    end;
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
  // Keine Namen von Benutzer, Rechner oder Domäne (#108); Pfade enthalten die Zeilen nicht.
  for mIdentity in LongestFirst(AInput.Identity) do
  begin
    Result := StringReplace(Result, mIdentity, cIdentityMark, [rfReplaceAll, rfIgnoreCase]);
  end;
end;

{ TAtlasSetupServerSource }

class function TAtlasSetupServerSource.SamePath(const A, B: string): Boolean;
begin
  Result := TTextNames.FolderKey(Trim(A)) = TTextNames.FolderKey(Trim(B));
end;

class function TAtlasSetupServerSource.BundledElsewhere(const ASetting, AUsed, ABundled: string;
  ABundledExists: Boolean): Boolean;
begin
  Result := (Trim(ASetting) <> '') and ABundledExists and (Trim(ABundled) <> '') and not SamePath(AUsed, ABundled);
end;

class function TAtlasSetupServerSource.PathToStore(const AChosen, ABundled: string): string;
begin
  Result := Trim(AChosen);
  if (Trim(ABundled) <> '') and SamePath(Result, ABundled) then
  begin
    Result := '';
  end;
end;

{ TAtlasSetupController }

constructor TAtlasSetupController.Create(const AEnvironment: IAtlasSetupEnvironment;
  const ASnapshot: TAtlasSetupSnapshot);
begin
  inherited Create;
  FEnvironment := AEnvironment;
  FSnapshot := ASnapshot;
end;

function TAtlasSetupController.Refresh: TArray<TAtlasSetupResult>;
var
  mItem: TAtlasSetupResult;
  mKeys: TStringBuilder;
  mKey: string;
  mInput: TAtlasSetupInput;
begin
  mInput := FSnapshot();
  FResolution := mInput.Status.Resolution;
  FResults := TAtlasSetupChecklist.Evaluate(mInput);
  mKeys := TStringBuilder.Create;
  try
    for mItem in FResults do
    begin
      mKeys.Append(mItem.Key).Append(#10);
    end;
    mKey := mKeys.ToString;
  finally
    mKeys.Free;
  end;
  if mKey <> FKey then
  begin
    FKey := mKey;
    Inc(FVersion);
  end;
  Result := FResults;
end;

function TAtlasSetupController.Apply(AFix: TAtlasSetupFix): Boolean;
var
  mPath: string;
begin
  case AFix of
    TAtlasSetupFix.ChooseServerPath:
      begin
        Result := FEnvironment.ChooseServerPath(mPath) and (Trim(mPath) <> '');
        if Result then
        begin
          FEnvironment.SaveServerPath(Trim(mPath));
          // Mit dem neuen Pfad starten, damit die Prüfung gleich den neuen Server sieht.
          FEnvironment.StartServer(True);
        end;
      end;
    TAtlasSetupFix.UseBundledServer:
      begin
        // Leer = Vorgabe: der mitgelieferte Server, den auch das nächste Update ersetzt.
        FEnvironment.SaveServerPath('');
        Result := FEnvironment.StartServer(True);
      end;
    TAtlasSetupFix.StartServer:
      Result := FEnvironment.StartServer(False);
    TAtlasSetupFix.RestartServer:
      Result := FEnvironment.StartServer(True);
    TAtlasSetupFix.RebuildIndex, TAtlasSetupFix.BuildLibraryCache:
      Result := FEnvironment.RebuildIndex;
    TAtlasSetupFix.DisableErrorInsight:
      Result := FEnvironment.SetErrorInsight(False);
    TAtlasSetupFix.EnableErrorInsight:
      Result := FEnvironment.SetErrorInsight(True);
    TAtlasSetupFix.OpenKeyConflicts:
      begin
        FEnvironment.OpenKeyConflicts;
        Result := True;
      end;
    TAtlasSetupFix.ShowIndexGaps:
      Result := FEnvironment.ShowIndexGaps;
  else
    Result := False;
  end;
  Refresh;
end;

function TAtlasSetupController.ShowResolution: Boolean;
begin
  Result := FEnvironment.ShowResolution;
end;

function TAtlasSetupController.Results: TArray<TAtlasSetupResult>;
begin
  Result := FResults;
end;

procedure TAtlasSetupController.Progress(out ADone, ATotal: Integer);
begin
  TAtlasSetupChecklist.Progress(FResults, ADone, ATotal);
end;

function TAtlasSetupController.Complete: Boolean;
begin
  Result := TAtlasSetupChecklist.Complete(FResults);
end;

end.
