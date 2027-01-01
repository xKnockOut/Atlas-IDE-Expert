/// <summary>Fenster „Atlas-Tests“: Datentypen und Schnittstellen, die Ablauf und Fenster teilen.</summary>
/// <remarks>
/// Fenster „Atlas-Tests“ (#1776): Datentypen, die Ablauf und Fenster teilen (Filter, Zeilen, Stacktrace,
/// Aufteilung).</remarks>
unit Atlas.IDE.Tests.Testing.Contract.Explorer;

interface

uses
  System.SysUtils,
  Atlas.Plugin.ActivityBar.Contract,
  Atlas.IDE.Tests.Testing.Contract.Changes,
  Atlas.IDE.Tests.Testing.Contract.Lists;

{$SCOPEDENUMS ON}

type
  /// <summary>Farbe des Punkts: grün, rot, gelb (Teilstand), grau (nicht gelaufen bzw. veraltet), violett (hängt: Zeit
  /// überschritten, Testanwendung beendet, #2397).</summary>
  TAtlasTestNodeState = (NotRun, Passed, Failed, Partial, Stale, Hung);

  /// <summary>Filter des Fensters; ab NewRed die Einteilung nach dem letzten Lauf (#2404).</summary>
  TAtlasTestFilter = (Failed, NotRun, Stale, Slow, Flaky, NewRed, Fixed, StillRed, StillGreen, Changed);

  TAtlasTestFilters = set of TAtlasTestFilter;

  /// <summary>Welche Filter den Vergleich zum letzten Lauf zeigen (#2404).</summary>
  TAtlasTestFilterChange = record
    /// <summary>Einteilung, die AFilter auswählt; False bei den anderen Filtern.</summary>
    class function Change(AFilter: TAtlasTestFilter; out AChange: TAtlasTestChange): Boolean; static;
  end;

  /// <summary>Eine Zeile des Stacktraces; FileName '' ohne Fundstelle.</summary>
  TAtlasTestStackLine = record
    Text: string;
    FileName: string;
    Line: Integer;
  end;

  /// <summary>Sichtbare Zeile des Baums.</summary>
  TAtlasTestRow = record
    /// <summary>Index des Knotens.</summary>
    Node: Integer;
    /// <summary>Zeile des Elternknotens; -1 oben.</summary>
    Parent: Integer;
    /// <summary>„Name · 3/4 · 12 ms“.</summary>
    Text: string;
    State: TAtlasTestNodeState;
    /// <summary>Kopfzeile einer Ursache in der Ansicht „Nach Ursache“ (#2402): Auswahl steht für ihre Tests.</summary>
    Group: Boolean;
  end;

  /// <summary>Knotenkennungen der Kopfzeilen der Ansicht „Nach Ursache“ (#2402): negativ ab -2 (-1 heißt „kein
  /// Knoten“), damit sie nicht mit Knoten des Modells nach Unit verwechselt werden.</summary>
  TAtlasTestCauseNode = record
    /// <summary>Kennung der Ursache AIndex.</summary>
    class function ForCause(AIndex: Integer): Integer; static;
    /// <summary>Ist ANode die Kennung einer Ursache?</summary>
    class function IsCause(ANode: Integer): Boolean; static;
    /// <summary>Index der Ursache zu ANode; -1, wenn ANode keine Ursache ist.</summary>
    class function IndexOf(ANode: Integer): Integer; static;
  end;

  /// <summary>Ereignisse des Fensters; nil = keins.</summary>
  TAtlasTestsExplorerHandlers = record
    OnRunAll: TProc;
    OnRunSelected: TProc;
    OnDebugSelected: TProc;
    OnRefresh: TProc;
    /// <summary>Filter oder Suche geändert.</summary>
    OnFilter: TProc;
    /// <summary>Anderes Testprojekt gewählt (Index).</summary>
    OnProject: TProc<Integer>;
    /// <summary>Zum Knoten springen (Index des Modells).</summary>
    OnOpenNode: TProc<Integer>;
    /// <summary>Fokussierter Knoten geändert (-1 ohne).</summary>
    OnSelect: TProc<Integer>;
    /// <summary>Zeile des Stacktraces öffnen (Datei, Zeile 0-basiert).</summary>
    OnOpenLine: TProc<string, Integer>;
    /// <summary>Verkleinerten Fall einer Eigenschaftsprüfung als festen Test übernehmen (#2629).</summary>
    OnPinCase: TProc;
  end;

  /// <summary>Ereignisse des Kontextmenüs des Baums: Serien (#1782), der hängende Test (#2397) und „Zuletzt rote
  /// zuerst“ (#2401); nil = keins bzw. „nein“.</summary>
  TAtlasTestsSeriesHandlers = record
    OnRepeat: TProc;
    OnShuffle: TProc;
    OnShuffleAgain: TProc;
    /// <summary>Benchmark messen (#2622).</summary>
    OnBenchmark: TProc;
    /// <summary>Mit Spurensuche ausführen (#2625): je Fixture ein Lauf bzw. ein Lauf für die ganze Auswahl.</summary>
    OnTraces: TProc;
    OnTracesRun: TProc;
    OnCancel: TProc;
    /// <summary>Läuft eine Serie?</summary>
    Running: TFunc<Boolean>;
    /// <summary>Gehört zur Auswahl ein Benchmark (#2622)?</summary>
    CanBenchmark: TFunc<Boolean>;
    /// <summary>Gibt es eine Reihenfolge zum Wiederholen?</summary>
    CanShuffleAgain: TFunc<Boolean>;
    /// <summary>Alle Tests außer dem hängenden ausführen (#2397).</summary>
    OnRunRest: TProc;
    /// <summary>Den hängenden Test mit dem Debugger erneut ausführen und nach der Zeitgrenze anhalten (#2397).
    /// </summary>
    OnDebugHung: TProc;
    /// <summary>Hängt ein Test des gewählten Testprojekts (die beiden Einträge gelten)?</summary>
    HasHung: TFunc<Boolean>;
    /// <summary>Ist „Zuletzt rote zuerst“ (#2401, tests.failedFirst) an? Der Eintrag zeigt dann ein Häkchen.</summary>
    FailedFirst: TFunc<Boolean>;
    /// <summary>„Zuletzt rote zuerst“ umschalten (#2401).</summary>
    OnFailedFirst: TProc;
    /// <summary>Ist „Nach Ursache gruppieren“ (#2402, tests.groupByCause) an? Der Eintrag zeigt dann ein Häkchen.
    /// </summary>
    ByCause: TFunc<Boolean>;
    /// <summary>„Nach Ursache gruppieren“ umschalten und den Baum neu zeigen (#2402).</summary>
    OnByCause: TProc;
    /// <summary>Verursacher des gewählten roten Tests suchen (#2400).</summary>
    OnBisect: TProc;
    /// <summary>Ist die Suche nach dem Verursacher (tests.bisect) an? Sonst fehlt der Eintrag.</summary>
    Bisect: TFunc<Boolean>;
    /// <summary>Verursachenden Commit des gewählten roten Tests suchen (#3932).</summary>
    OnBreakingCommit: TProc;
    /// <summary>Ist die Suche nach dem Commit (tests.breakingCommit) an? Sonst fehlt der Eintrag.</summary>
    BreakingCommit: TFunc<Boolean>;
    /// <summary>Ursache des gewählten roten Tests unter den eigenen Änderungen suchen (#4003).</summary>
    OnBreakingChange: TProc;
    /// <summary>Ist die Suche unter den Änderungen (tests.breakingChange) an? Sonst fehlt der Eintrag.</summary>
    BreakingChange: TFunc<Boolean>;
    /// <summary>Den gewählten roten Test bis zum Fehlschlag debuggen (#2403).</summary>
    OnDebugFailure: TProc;
    /// <summary>Beschriftung des Eintrags „Debuggen bis zum Fehlschlag“ für die Auswahl; '' = der Eintrag fehlt
    /// (kein einzelner roter Test, Test debuggen aus).</summary>
    FailureCaption: TFunc<string>;
  end;

  /// <summary>Ein Reiter einer Liste.</summary>
  TAtlasTestsListTab = record
    Caption: string;
    /// <summary>Liste aus atlas.json des Projekts (mit Zeichen markiert).</summary>
    InProject: Boolean;
    /// <summary>Feste Liste (Tests über das Kontextmenü des Baums).</summary>
    Fixed: Boolean;
  end;

  /// <summary>Ereignisse der Testlisten; Listen über ihren Index, -1 = „Alle“ bzw. neue Liste; nil = keins.
  /// </summary>
  TAtlasTestsListHandlers = record
    OnTab: TProc<Integer>;
    OnNew: TProc;
    /// <summary>Umbenennen bzw. Regeln bearbeiten.</summary>
    OnEdit: TProc<Integer>;
    OnDuplicate: TProc<Integer>;
    OnDelete: TProc<Integer>;
    OnRun: TProc<Integer>;
    /// <summary>Gewählte Knoten zur Liste hinzufügen; -1 = neue feste Liste.</summary>
    OnAddTo: TProc<Integer>;
    /// <summary>Gewählte Knoten aus der Liste des Reiters entfernen.</summary>
    OnRemove: TProc;
  end;

  /// <summary>Inhalt des Fensters „Atlas-Tests“ (Baum, Leisten, Einzelheiten, Testlisten). Gehört dem Fenster und
  /// lebt nur, solange es offen ist: nicht über einen Aufruf hinaus halten.</summary>
  IAtlasTestsExplorerView = interface
    ['{A296DF7A-6DE7-4775-8598-ED9A0B5CD0B8}']
    /// <summary>Ereignisse setzen; Default(TAtlasTestsExplorerHandlers) löst alle.</summary>
    procedure SetHandlers(const AHandlers: TAtlasTestsExplorerHandlers);
    /// <summary>Einträge „N-mal ausführen …“ usw. im Kontextmenü des Baums; Default(…) entfernt sie.</summary>
    procedure SetSeriesHandlers(const AHandlers: TAtlasTestsSeriesHandlers);
    /// <summary>Ereignisse der Testlisten (Reiter und Menüs).</summary>
    procedure SetListHandlers(const AHandlers: TAtlasTestsListHandlers);
    /// <summary>Testprojekte (Anzeigenamen) und das gewählte; die Wahl steht nur bei mehreren da.</summary>
    procedure SetProjects(const ANames: TArray<string>; AIndex: Integer);
    /// <summary>Zeilen des Baums und Statuszeile; die Auswahl bleibt, wo die Knoten bleiben.</summary>
    procedure SetRows(const ARows: TArray<TAtlasTestRow>; const AStatus: string);
    /// <summary>Statuszeile allein (Lauf beginnt bzw. endet).</summary>
    procedure SetStatus(const AStatus: string);
    /// <summary>Einzelheiten zum gewählten Test.</summary>
    procedure SetDetails(const ALines: TArray<TAtlasTestStackLine>);
    /// <summary>Protokoll zum gewählten Test (#2168), ACount für den Reiter; AEnabled False = kein Reiter.</summary>
    procedure SetLog(const ALines: TArray<TAtlasTestStackLine>; ACount: Integer; AEnabled: Boolean);
    /// <summary>Knopf „Als [TestCase] übernehmen“ (#2629) zeigen: Der gewählte Test meldet einen neuen verkleinerten
    /// Fall.</summary>
    procedure SetPinCase(AOffered: Boolean);
    /// <summary>Knöpfe zum Ausführen sperren, solange ein Lauf im Gange ist.</summary>
    procedure SetBusy(ABusy: Boolean);
    /// <summary>Angekreuzte Filter.</summary>
    function Filters: TAtlasTestFilters;
    /// <summary>Genau die Filter AFilters ankreuzen; meldet OnFilter einmal.</summary>
    procedure SetFilters(AFilters: TAtlasTestFilters);
    /// <summary>Text im Suchfeld.</summary>
    function SearchText: string;
    /// <summary>Knoten (Indizes des Modells) der gewählten Zeilen.</summary>
    function SelectedNodes: TArray<Integer>;
    /// <summary>Knoten der fokussierten Zeile; -1 ohne.</summary>
    function FocusedNode: Integer;
    /// <summary>Reiter der Testlisten zeigen bzw. verstecken.</summary>
    procedure SetListsActive(AActive: Boolean);
    /// <summary>Reiter der Testlisten und der gewählte.</summary>
    procedure SetLists(const ALists: TArray<TAtlasTestsListTab>; ACurrent: Integer);
    /// <summary>Kopfzeile der gewählten Liste AList: AInList von ATotal Tests gehören dazu.</summary>
    procedure SetListHeader(const AList: TAtlasTestList; AInList, ATotal: Integer);
    /// <summary>Kopfzeile „Vergleich zum letzten Lauf“ (#2404): Anzahl je Einteilung auf den Filtern; AShown False
    /// blendet sie aus und nimmt ihre Filter zurück.</summary>
    procedure SetChanges(const ACounts: TAtlasTestChangeCounts; AShown: Boolean);
  end;

  /// <summary>Andockfenster „Atlas-Tests“; die Shell gibt es über TAtlasTestsHost.</summary>
  IAtlasTestsExplorerWindow = interface
    ['{B461D343-1B4D-4A68-9F72-A182606A0134}']
    /// <summary>Fenster anmelden (Desktop-Layout); vor Show und beim Start des Features.</summary>
    procedure Prepare;
    /// <summary>Fenster freigeben (Abmelden).</summary>
    procedure Release;
    /// <summary>Fenster zeigen und nach vorn holen; nil, wenn es sich nicht anlegen lässt.</summary>
    function Show: IAtlasTestsExplorerView;
    /// <summary>Inhalt des Fensters, wenn es angelegt ist; sonst nil.</summary>
    function View: IAtlasTestsExplorerView;
    /// <summary>Ist das Fenster zu sehen?</summary>
    function Visible: Boolean;
    /// <summary>Fenster ausblenden.</summary>
    procedure Hide;
    /// <summary>Fenster auf der Seite ASide einer Aktivitätsleiste andocken (#3055); nichts ohne Fenster.</summary>
    procedure DockTo(ASide: TAtlasActivitySide);
    /// <summary>Fenster an das aktuelle Thema der IDE anpassen.</summary>
    procedure ApplyTheme;
    /// <summary>AOnView bekommt jeden neu angelegten Inhalt (auch nach dem Laden des Desktops); nil = keiner.
    /// </summary>
    procedure SetOnView(const AOnView: TProc<IAtlasTestsExplorerView>);
  end;

  /// <summary>Aufteilung des Fensters zwischen Baum und Einzelheiten: Der Baum nimmt den freien Platz, die
  /// Einzelheiten behalten die gezogene Höhe, solange beide ihre Mindesthöhe behalten.</summary>
  TAtlasTestExplorerLayout = record
  public
    /// <summary>Höhe der Einzelheiten bei AAvailable Pixeln für Baum und Einzelheiten zusammen: AWanted (zuletzt
    /// gezogen), höchstens so viel, dass der Baum AMinTree behält, und mindestens AMinDetails. Reicht der Platz
    /// nicht für beide Mindesthöhen, teilen sie ihn im Verhältnis der Mindesthöhen; ohne Platz 0.</summary>
    class function DetailsHeight(AAvailable, AWanted, AMinTree, AMinDetails: Integer): Integer; static;
  end;

implementation

uses
  System.Math;

const
  /// <summary>Kennung der ersten Ursache (TAtlasTestCauseNode); -1 heißt „kein Knoten“.</summary>
  cFirstCauseNode = -2;

{ TAtlasTestFilterChange }

class function TAtlasTestFilterChange.Change(AFilter: TAtlasTestFilter; out AChange: TAtlasTestChange): Boolean;
begin
  AChange := TAtlasTestChange.Added;
  Result := True;
  case AFilter of
    TAtlasTestFilter.NewRed:
      AChange := TAtlasTestChange.NewRed;
    TAtlasTestFilter.Fixed:
      AChange := TAtlasTestChange.Fixed;
    TAtlasTestFilter.StillRed:
      AChange := TAtlasTestChange.StillRed;
    TAtlasTestFilter.StillGreen:
      AChange := TAtlasTestChange.StillGreen;
    TAtlasTestFilter.Changed:
      AChange := TAtlasTestChange.Changed;
  else
    Result := False;
  end;
end;

{ TAtlasTestCauseNode }

class function TAtlasTestCauseNode.ForCause(AIndex: Integer): Integer;
begin
  Result := cFirstCauseNode - AIndex;
end;

class function TAtlasTestCauseNode.IsCause(ANode: Integer): Boolean;
begin
  Result := ANode <= cFirstCauseNode;
end;

class function TAtlasTestCauseNode.IndexOf(ANode: Integer): Integer;
begin
  Result := -1;
  if IsCause(ANode) then
  begin
    Result := cFirstCauseNode - ANode;
  end;
end;

{ TAtlasTestExplorerLayout }

class function TAtlasTestExplorerLayout.DetailsHeight(AAvailable, AWanted, AMinTree, AMinDetails: Integer): Integer;
begin
  if AAvailable <= 0 then
  begin
    Result := 0;
  end
  else if AAvailable < AMinTree + AMinDetails then
  begin
    Result := Integer(Int64(AAvailable) * AMinDetails div (AMinTree + AMinDetails));
  end
  else
  begin
    Result := EnsureRange(AWanted, AMinDetails, AAvailable - AMinTree);
  end;
end;

end.
