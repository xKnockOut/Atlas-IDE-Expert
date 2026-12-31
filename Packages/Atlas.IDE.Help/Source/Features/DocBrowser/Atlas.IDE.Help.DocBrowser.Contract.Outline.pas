/// <summary>Baum des Fensters „Atlas-Doku“, wie ihn die Ansicht sieht: Knoten, Ordneransicht, Kennzahlen und
/// IAtlasDocOutline.</summary>
/// <remarks>
/// Den Baum (#2430) rechnet Atlas.IDE.Help.DocBrowser.Providers.Outline ohne VCL; die Shell gibt ihn dem Dienst des
/// Fensters mit. Hier stehen auch die Werte von help.docBrowser.visibility, nach denen er filtert.</remarks>
unit Atlas.IDE.Help.DocBrowser.Contract.Outline;

interface

uses
  Atlas.IDE.Help.DocBrowser.Contract;

const
  /// <summary>Werte von help.docBrowser.visibility: gezeigt wird bis zu dieser Sichtbarkeit.</summary>
  cAtlasDocVisibilityPublished = 'published';
  cAtlasDocVisibilityPublic = 'public';
  cAtlasDocVisibilityProtected = 'protected';
  cAtlasDocVisibilityAll = 'all';

type
  /// <summary>Knoten des Baums.</summary>
  TAtlasDocNode = record
    Address: TAtlasDocAddress;
    Name: string;
    /// <summary>unit, class, record, function, property …</summary>
    Kind: string;
    /// <summary>Unit: Anteil dokumentierter Deklarationen (0..100); sonst -1.</summary>
    Percent: Double;
    Documented: Boolean;
    /// <summary>Hat (vermutlich) Kinder; ob es welche gibt, zeigt erst die Seite.</summary>
    Expandable: Boolean;
    /// <summary>Fundort, 1-basiert; FileName '' ohne.</summary>
    FileName: string;
    Line: Integer;
    /// <summary>Gekürzter Name für die Beschriftung (Unit in der Ordneransicht, #3885); '' = Name. Der volle Name
    /// steht im Tooltip.</summary>
    ShortName: string;
  end;

  /// <summary>Knoten mit festen Kindern: Projekt bzw. Ordner der Ordneransicht.</summary>
  TAtlasDocBranch = record
    Node: TAtlasDocNode;
    Children: TArray<TAtlasDocNode>;
  end;

  /// <summary>Ordneransicht (#3885): Wurzeln (Projekte bzw. Ordner und Units) und die Kinder je Projekt und Ordner.
  /// </summary>
  TAtlasDocLayout = record
    Roots: TArray<TAtlasDocNode>;
    Branches: TArray<TAtlasDocBranch>;
  end;

  /// <summary>Kennzahlen der Statuszeile.</summary>
  TAtlasDocOutlineStatus = record
    Units: Integer;
    Declarations: Integer;
    Percent: Double;
  end;

  /// <summary>Baum des Fensters „Atlas-Doku“: nimmt die Antworten des Servers auf und liefert die gefilterten Knoten.
  /// </summary>
  IAtlasDocOutline = interface
    ['{8B1D5E72-0C4F-4A93-B6D8-27E9F3A15C40}']
    /// <summary>Liest OnlyUndocumented.</summary>
    function GetOnlyUndocumented: Boolean;
    /// <summary>Setzt OnlyUndocumented.</summary>
    procedure SetOnlyUndocumented(AValue: Boolean);
    /// <summary>Liest Visibility.</summary>
    function GetVisibility: string;
    /// <summary>Setzt Visibility.</summary>
    procedure SetVisibility(const AValue: string);
    /// <summary>Liest ByFolder.</summary>
    function GetByFolder: Boolean;
    /// <summary>Setzt ByFolder.</summary>
    procedure SetByFolder(AValue: Boolean);
    /// <summary>Neue Antwort von atlas/docTree; verwirft geladene Seiten.</summary>
    procedure SetTree(const ATree: TAtlasDocTreeInfo);
    /// <summary>Merkt die Seite APage unter ihrer Adresse; eine ältere Seite derselben Adresse wird ersetzt.</summary>
    procedure AddPage(const APage: TAtlasDocPage);
    /// <summary>Geladene Seite zu AAddress; False, solange sie fehlt.</summary>
    function TryPage(const AAddress: TAtlasDocAddress; out APage: TAtlasDocPage): Boolean;
    /// <summary>Ist die Seite zu AAddress geladen?</summary>
    function HasPage(const AAddress: TAtlasDocAddress): Boolean;
    /// <summary>Adressen der geladenen Seiten.</summary>
    function PageAddresses: TArray<TAtlasDocAddress>;
    /// <summary>Geladene Seiten verwerfen (nach dem Speichern bzw. Ändern der Sichtbarkeit).</summary>
    procedure ClearPages;
    /// <summary>Baum des Fensters: mit ByFolder die Ordneransicht, sonst Projekte mit ihren Units (Groups) bzw. die
    /// Units flach (Units).</summary>
    function Layout: TAtlasDocLayout;
    /// <summary>Kinder von AAddress (Unit: Typen, Routinen; Typ: Mitglieder), gefiltert; nil, solange die Seite fehlt.
    /// </summary>
    function Children(const AAddress: TAtlasDocAddress): TArray<TAtlasDocNode>;
    /// <summary>Knoten zu AAddress aus dem Baum bzw. der Seite darüber; False, wenn er (noch) nicht bekannt ist.
    /// </summary>
    function TryNode(const AAddress: TAtlasDocAddress; out ANode: TAtlasDocNode): Boolean;
    /// <summary>Weg von der Unit bis AAddress (Unit, Typ, Mitglied).</summary>
    function PathTo(const AAddress: TAtlasDocAddress): TArray<TAtlasDocAddress>;
    /// <summary>Seite zu einem Verweis der Doku: AName "TTyp", "TTyp.Mitglied" oder ein Unit-Name, AUnitName die Unit
    /// des Ziels ('' = unbekannt: Unit gleichen Namens bzw. Typ einer geladenen Unit-Seite).</summary>
    function ResolveLink(const AName, AUnitName: string): TAtlasDocAddress;
    /// <summary>Zahlen für die Zeile unter dem Baum: Units, Deklarationen und Abdeckung in Prozent aus dem letzten
    /// Baum.</summary>
    function Status: TAtlasDocOutlineStatus;
    /// <summary>Die Unit kennt der Baum.</summary>
    function KnowsUnit(const AUnitName: string): Boolean;
    /// <summary>Nur undokumentierte Einträge zeigen („Nur undokumentiert“).</summary>
    property OnlyUndocumented: Boolean read GetOnlyUndocumented write SetOnlyUndocumented;
    /// <summary>published, public, protected oder all; Unbekanntes gilt wie public.</summary>
    property Visibility: string read GetVisibility write SetVisibility;
    /// <summary>Ordneransicht statt flach nach Projekt (#3885, gemerkt in ui.docBrowserByFolder).</summary>
    property ByFolder: Boolean read GetByFolder write SetByFolder;
  end;

implementation

end.
