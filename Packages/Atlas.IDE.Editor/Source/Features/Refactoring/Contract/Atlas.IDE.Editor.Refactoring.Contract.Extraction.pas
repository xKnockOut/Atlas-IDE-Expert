/// <summary>Vertrag der Eingabemaske „Mitglieder herauslösen“: Kandidaten, Ziele, Angaben aus prepare und das
/// Modell.</summary>
/// <remarks>
/// Vertrag der Eingabemaske „Mitglieder herauslösen“ (#664, #713, #675, #2151): Kandidaten, Ziele, Angaben aus prepare,
/// Fehlerarten und das Modell als Interface. Der Dialog (Hosting) arbeitet nur über IAtlasClassExtractionModel; die
/// Umsetzung ohne VCL ist TAtlasClassExtractionModel (Root).</remarks>
unit Atlas.IDE.Editor.Refactoring.Contract.Extraction;

interface

type
  {$SCOPEDENUMS ON}
  /// <summary>Erster Fehler der Eingabe.</summary>
  TAtlasExtractionProblem = (None, BadName, SameName, NoMembers, BadUnit, MissingDependency, NoTarget, BadField);
  {$SCOPEDENUMS OFF}

  TAtlasExtractionMember = record
    /// <summary>Kennung für den Server (Stelle des Mitglieds in der Klasse).</summary>
    Id: Integer;
    Name: string;
    /// <summary>'field', 'method' oder 'property'.</summary>
    Kind: string;
    /// <summary>Deklaration zur Anzeige.</summary>
    Display: string;
    Visibility: string;
    Checked: Boolean;
    Enabled: Boolean;
    /// <summary>Warum gesperrt bzw. was beim Herauslösen geschieht; '' ohne.</summary>
    Reason: string;
    /// <summary>Darf als abstrakte Methode nach oben (#713).</summary>
    CanAbstract: Boolean;
    /// <summary>Nur die Deklaration wandert als abstrakt nach oben, der Rumpf bleibt.</summary>
    Abstract: Boolean;
    /// <summary>Kennungen der Mitglieder, die dieses benutzt (#713).</summary>
    Needs: TArray<Integer>;
    /// <summary>Warum ein wählbares Mitglied nicht vorgewählt ist („nutzt auch FName“, #2151); '' sonst.</summary>
    Note: string;
  end;

  /// <summary>Ziel von „Mitglied verschieben“: Klasse und ihre Unit.</summary>
  TAtlasExtractionTarget = record
    Name: string;
    UnitName: string;
    Checked: Boolean;
  end;

  /// <summary>Was prepare über die Klasse und den Aufruf meldet; ändert sich in der Maske nicht.</summary>
  TAtlasExtractionSource = record
    SourceClass: string;
    /// <summary>Unit der Klasse.</summary>
    OwnUnit: string;
    /// <summary>Units des Projekts für die Auswahl.</summary>
    Units: TArray<string>;
    Notes: TArray<string>;
    /// <summary>Mitglied an der Stelle der Code-Aktion (#675); '' sonst.</summary>
    MemberName: string;
    /// <summary>'up' oder 'down' (#675); '' sonst.</summary>
    Direction: string;
    /// <summary>Mehrere Ziele wählbar (Nachfahren).</summary>
    MultiTarget: Boolean;
    /// <summary>Fehlende Abhängigkeiten sperren das Absenden.</summary>
    NeedsRequired: Boolean;
    /// <summary>'overrideSiblings', 'keepAbstract' oder '' ohne Wahl.</summary>
    OptionKind: string;
    /// <summary>„Klasse herauslösen“ (#2151): Name des Felds für die neue Klasse und „Aufrufer umschreiben“.
    /// </summary>
    WithField: Boolean;
  end;

  /// <summary>„Klasse herauslösen“ (#2151): Feld der alten Klasse für die neue und ob die Aufrufer umgeschrieben
  /// werden, statt Weiterleitungen anzulegen.</summary>
  TAtlasExtractionField = record
    Name: string;
    RewriteCallers: Boolean;
  end;

  /// <summary>Eingabe von „Mitglieder herauslösen“, wie sie der Dialog bearbeitet. Nur im Hauptthread.</summary>
  IAtlasClassExtractionModel = interface
    /// <summary>Klasse, Units, Hinweise und Art des Aufrufs aus prepare.</summary>
    ['{B2D84E57-91C3-4A6E-8F20-5C3A7D19E6B8}']
    function GetSource: TAtlasExtractionSource;
    /// <summary>Name des neuen Typs.</summary>
    function GetName: string;
    /// <summary>Name des neuen Typs setzen.</summary>
    procedure SetName(const AValue: string);
    /// <summary>Ziel-Unit; '' = die Unit der Klasse.</summary>
    function GetTargetUnit: string;
    /// <summary>Ziel-Unit setzen; '' = die Unit der Klasse.</summary>
    procedure SetTargetUnit(const AValue: string);
    /// <summary>Kandidat AIndex.</summary>
    function GetMember(AIndex: Integer): TAtlasExtractionMember;
    /// <summary>Zahl der Kandidaten.</summary>
    function GetCount: Integer;
    /// <summary>Ziel AIndex von „Mitglied verschieben“.</summary>
    function GetTarget(AIndex: Integer): TAtlasExtractionTarget;
    /// <summary>Zahl der Ziele von „Mitglied verschieben“.</summary>
    function GetTargetCount: Integer;
    /// <summary>Wahl nach Source.OptionKind: Geschwister überschreiben bzw. abstrakt lassen.</summary>
    function GetOption: Boolean;
    /// <summary>Wahl nach Source.OptionKind setzen.</summary>
    procedure SetOption(AValue: Boolean);
    /// <summary>Feld der alten Klasse und „Aufrufer umschreiben“.</summary>
    function GetField: TAtlasExtractionField;
    /// <summary>Feld der alten Klasse und „Aufrufer umschreiben“ setzen.</summary>
    procedure SetField(const AValue: TAtlasExtractionField);
    /// <summary>Häkchen setzen; gesperrte Einträge bleiben, wie sie sind. Mit Source.WithField hakt ein
    /// angehaktes Feld auch die Methoden und Properties an, die nur Gewähltes benutzen (#2151).</summary>
    procedure SetChecked(AIndex: Integer; AChecked: Boolean);
    /// <summary>Alle wählbaren Einträge an- bzw. abhaken.</summary>
    procedure CheckAll(AChecked: Boolean);
    /// <summary>Methode nur abstrakt nach oben bzw. ganz verschieben.</summary>
    procedure SetAbstract(AIndex: Integer; AAbstract: Boolean);
    /// <summary>Hat ein Kandidat die Wahl „abstrakt“?</summary>
    function HasModes: Boolean;
    /// <summary>Hat ein Kandidat Abhängigkeiten?</summary>
    function HasNeeds: Boolean;
    /// <summary>Erstes gewähltes, ganz wanderndes Mitglied AMember, das ANeeded benutzt, ohne dass ANeeded
    /// mitwandert; False ohne solches.</summary>
    function MissingDependency(out AMember, ANeeded: string): Boolean;
    /// <summary>Hakt alles an, was die gewählten Mitglieder benutzen; Zahl neu angehakter Einträge.</summary>
    function TakeDependencies: Integer;
    /// <summary>Erster Fehler; ASubject: betroffener Name.</summary>
    function Validate(out ASubject: string): TAtlasExtractionProblem; overload;
    /// <summary>Erster Fehler, ohne den betroffenen Namen.</summary>
    function Validate: TAtlasExtractionProblem; overload;
    /// <summary>Ziel-Unit für den Server; '' = die Unit der Klasse.</summary>
    function Target: string;
    /// <summary>„Mitglied verschieben“: Ziele statt Name und Unit.</summary>
    function IsMove: Boolean;
    /// <summary>Ziel an- bzw. abhaken; mit nur einem Ziel wählt es dieses allein.</summary>
    procedure SetTargetChecked(AIndex: Integer; AChecked: Boolean);
    /// <summary>Klasse, Units, Hinweise und Art des Aufrufs aus prepare.</summary>
    property Source: TAtlasExtractionSource read GetSource;
    /// <summary>Name des neuen Typs.</summary>
    property Name: string read GetName write SetName;
    /// <summary>Ziel-Unit; '' = die Unit der Klasse.</summary>
    property TargetUnit: string read GetTargetUnit write SetTargetUnit;
    /// <summary>Kandidat AIndex.</summary>
    property Members[AIndex: Integer]: TAtlasExtractionMember read GetMember; default;
    /// <summary>Zahl der Kandidaten.</summary>
    property Count: Integer read GetCount;
    /// <summary>Ziel AIndex von „Mitglied verschieben“.</summary>
    property Targets[AIndex: Integer]: TAtlasExtractionTarget read GetTarget;
    /// <summary>Zahl der Ziele von „Mitglied verschieben“.</summary>
    property TargetCount: Integer read GetTargetCount;
    /// <summary>Wahl nach Source.OptionKind: Geschwister überschreiben bzw. abstrakt lassen.</summary>
    property Option: Boolean read GetOption write SetOption;
    /// <summary>Feld der alten Klasse und „Aufrufer umschreiben“ (#2151); nur mit Source.WithField.</summary>
    property Field: TAtlasExtractionField read GetField write SetField;
  end;

implementation

end.
