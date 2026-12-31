/// <summary>Vertrag des Fensters „Unit-Beziehungen“ und der Kosten einer interface-Änderung, mit
/// IAtlasUnitRelationsRules.</summary>
/// <remarks>
/// Vertrag des Fensters „Unit-Beziehungen“ (#593) und der Kosten einer interface-Änderung (#554, #3093): die Daten
/// der Antworten von atlas.unitRelations und atlas.interfaceCost, der Schritt des Takts und
/// IAtlasUnitRelationsRules, das Argumente baut, Antworten liest und entscheidet (Takt, Kosten, Sprungziel). Das
/// Fenster sieht nur diese Unit; IAtlasUnitRelationsRules stellt die Shell bereit
/// (Atlas.IDE.Analysis.UnitRelations.Providers.Rules).</remarks>
unit Atlas.IDE.Analysis.UnitRelations.Contract;

{$SCOPEDENUMS ON}

interface

const
  /// <summary>Befehl des Servers: Beziehungen einer Unit.</summary>
  cAtlasUnitRelationsCommand = 'atlas.unitRelations';
  /// <summary>Befehl des Servers: uses-Eintrag verschieben.</summary>
  cAtlasUnitRelationsMoveCommand = 'atlas.server.moveUses';
  /// <summary>Befehl des Servers: uses-Eintrag entfernen.</summary>
  cAtlasUnitRelationsRemoveCommand = 'atlas.server.removeUses';
  /// <summary>Befehl des Servers: Kosten einer interface-Änderung.</summary>
  cAtlasInterfaceCostCommand = 'atlas.interfaceCost';
  /// <summary>Kosten nachfragen, solange die Einfügemarke im interface steht (#554).</summary>
  cAtlasInterfaceCostRefreshMs = 5000;

type
  TAtlasUnitRelation = record
    Name: string;
    /// <summary>Datei der Unit; '' bei Units, die der Index nicht kennt.</summary>
    FileName: string;
    /// <summary>Eintrag im interface-uses (bei „Wird verwendet von“: in der verwendenden Unit).</summary>
    InInterface: Boolean;
    Library_: Boolean;
    /// <summary>Teil eines Zyklus über interface-uses (Compilerfehler F2047).</summary>
    Cycle: Boolean;
    CyclePath: string;
    Unused: Boolean;
    /// <summary>Steht im interface-uses, gebraucht wird die Unit nur im implementation-Teil (#554).</summary>
    OnlyImplementation: Boolean;
    /// <summary>Steht im Baum schon weiter oben und wird hier nicht aufgeklappt.</summary>
    Repeated: Boolean;
    /// <summary>Fundstelle des uses-Eintrags; Line = -1 ohne.</summary>
    LocationFile: string;
    Line: Integer;
    Character: Integer;
    Children: TArray<TAtlasUnitRelation>;
  end;

  TAtlasUnitRelationList = TArray<TAtlasUnitRelation>;

  TAtlasUnitRelations = record
    /// <summary>Die Unit steht im Index (sonst nur „Verwendet“ aus dem Text).</summary>
    Found: Boolean;
    UnitName: string;
    FileName: string;
    RecompileCount: Integer;
    DependencyCount: Integer;
    DependentCount: Integer;
    InCycle: Boolean;
    CyclePath: string;
    Uses_: TAtlasUnitRelationList;
    UsedBy: TAtlasUnitRelationList;
    Generation: Int64;
    /// <summary>1 = direkt, 0 = alle Ebenen.</summary>
    Depth: Integer;
  end;

  TAtlasInterfaceCost = record
    Found: Boolean;
    UnitName: string;
    FileName: string;
    /// <summary>Units, die nach einer Änderung im interface neu übersetzt werden.</summary>
    RecompileCount: Integer;
    /// <summary>Die ersten davon nach Name.</summary>
    Units: TArray<string>;
    Generation: Int64;
    /// <summary>Der Server rechnet noch (Uses-Graph im Aufbau, #3075); die übrigen Felder sind leer.</summary>
    Pending: Boolean;
  end;


  /// <summary>Was das Fenster beim Takt tut.</summary>
  TAtlasUnitRelationsStep = (
    /// <summary>Nichts (Antwort unterwegs oder Wartezeit läuft).</summary>
    Idle,
    /// <summary>Keine Unit im Editor: Meldung zeigen.</summary>
    NoFile,
    /// <summary>Andere Unit: gemerkten Stand zeigen und fragen.</summary>
    NewFile,
    /// <summary>Gleiche Unit: wieder nachfragen.</summary>
    Refresh);


  /// <summary>Letzte Antworten je Datei und Tiefe.</summary>
  IAtlasUnitRelationsCache = interface
    /// <summary>Merkt die Antwort AJson zu Datei und Tiefe; die älteste fällt bei vollem Speicher weg.</summary>
    ['{0B7E4C21-5A3D-4F96-9C1E-8D2A6B3F7E40}']
    procedure Put(const AFileName: string; AAllLevels: Boolean; const AJson: string);
    /// <summary>Gemerkte Antwort zu Datei und Tiefe; False ohne.</summary>
    function TryGet(const AFileName: string; AAllLevels: Boolean; out AJson: string): Boolean;
    /// <summary>Vergisst alle Antworten.</summary>
    procedure Clear;
    /// <summary>Anzahl der gemerkten Antworten.</summary>
    function Count: Integer;
  end;

  /// <summary>Argumente, Antworten und Entscheidungen des Fensters und der Kosten.</summary>
  IAtlasUnitRelationsRules = interface
    ['{4F2A9D63-1C8B-4E07-A5D2-7B6E3C90F1A8}']
    /// <summary>Antwort von atlas.unitRelations; False bei leerer oder unlesbarer Antwort.</summary>
    function Parse(const AJson: string; out ARelations: TAtlasUnitRelations): Boolean;
    /// <summary>[uri, {"depth": 1 | 0}] für atlas.unitRelations.</summary>
    function Arguments(const AUri: string; AAllLevels: Boolean): string;
    /// <summary>[uri, Unit, "interface" | "implementation"] für atlas.server.moveUses.</summary>
    function MoveArguments(const AUri, AUnit: string; AToInterface: Boolean): string;
    /// <summary>[uri, Unit] für atlas.server.removeUses.</summary>
    function RemoveArguments(const AUri, AUnit: string): string;
    /// <summary>[uri] für atlas.interfaceCost.</summary>
    function CostArguments(const AUri: string): string;
    /// <summary>Antwort von atlas.interfaceCost; False bei leerer oder unlesbarer Antwort.</summary>
    function ParseCost(const AJson: string; out ACost: TAtlasInterfaceCost): Boolean;
    /// <summary>Steht die Stelle im interface-Teil? AIsUnit: Quelltext ist eine Unit; APastInterface: Stelle liegt
    /// hinter dem Beginn des interface-Teils, APastImplementation hinter dem des implementation-Teils.</summary>
    function InInterfacePart(AIsUnit, APastInterface, APastImplementation: Boolean): Boolean;
    /// <summary>Feld in der Statusleiste zeigen?</summary>
    function CostVisible(AEnabled, AInInterface: Boolean; const ACost: TAtlasInterfaceCost): Boolean;
    /// <summary>Die Namen aus ACost.Units mit Komma; AMore = wie viele darüber hinaus neu übersetzt werden.</summary>
    function CostUnitList(const ACost: TAtlasInterfaceCost; out AMore: Integer): string;
    /// <summary>Zeigt das Fenster Beziehungen für AFileName (.pas, .dpr, .dpk)?</summary>
    function IsPascalFile(const AFileName: string): Boolean;
    /// <summary>Hat AFileName einen interface-Teil (nur .pas)?</summary>
    function HasInterfaceCost(const AFileName: string): Boolean;
    /// <summary>Gilt die gewählte Unit APinned noch? Nur, solange der Editor APinnedEditor zeigt (AEditor).</summary>
    function PinHolds(const APinned, AEditor, APinnedEditor: string): Boolean;
    /// <summary>Takt: ATarget die zu zeigende Datei ('' ohne), ACurrent die gezeigte, AShownMessage zeigt schon
    /// die Meldung, APending wartet auf eine Antwort, zuletzt gefragt vor ASinceMs.</summary>
    function Step(const ATarget, ACurrent: string; AShownMessage, APending: Boolean;
      ASinceMs: UInt64): TAtlasUnitRelationsStep;
    /// <summary>Zeitpunkt der letzten Frage nach einer Änderung aus dem Fenster.</summary>
    function AskedAfterChange(ANowMs: UInt64): UInt64;
    /// <summary>Zeitpunkt der letzten Kostenfrage nach einer Antwort „rechnet noch“.</summary>
    function CostAskedWhilePending(ANowMs: UInt64): UInt64;
    /// <summary>Kosten jetzt nachfragen?</summary>
    function CostDue(AInInterface, APending: Boolean; ASinceMs: UInt64; AInFront: Boolean): Boolean;
    /// <summary>Sprungziel eines Verwenders; False ohne Datei.</summary>
    function DependentTarget(const ARelation: TAtlasUnitRelation; out AFileName: string; out ALine,
      ACharacter: Integer): Boolean;
    /// <summary>Neuer, leerer Speicher der letzten Antworten.</summary>
    function NewCache: IAtlasUnitRelationsCache;
  end;

implementation

end.
