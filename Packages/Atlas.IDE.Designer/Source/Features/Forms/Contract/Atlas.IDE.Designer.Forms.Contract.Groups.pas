/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.Groups: Datentypen und die Schnittstelle der Logik, über die
/// das Hosting rechnet.</summary>
/// <remarks>
/// Vertrag zu Atlas.IDE.Designer.Forms.Internals.Groups (#3093): Datentypen und die Schnittstelle der Logik, über die
/// das Hosting des Features rechnet. Die Logik selbst steht in Internals; die Shell reicht sie über die Zugänge
/// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
/// an das Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.Groups;

interface

uses
  System.Types,
  Atlas.IDE.Designer.Forms.Contract.SelectionSets;

type
  /// <summary>Lage und Klasse einer Komponente für die Kopie-Erkennung.</summary>
  TAtlasGroupShape = record
    Name: string;
    ClassName: string;
    Bounds: TRect;
    /// <summary>Mitglied AName der Klasse AClassName mit Lage ABounds.</summary>
    class function Create(const AName, AClassName: string; const ABounds: TRect): TAtlasGroupShape; static;
  end;

  /// <summary>Konstanten von TAtlasDesignerGroups, die auch das Hosting braucht.</summary>
  TAtlasDesignerGroupsConsts = record
  public const
    cMinMembers = 2;
  end;

  /// <summary>Logik von TAtlasGroupRules für das Hosting.</summary>
  IAtlasGroupRules = interface
    /// <summary>Schlüssel des Formulars in der Ablage: geteilt nur der Dateiname (die Datei liegt daneben), lokal der
    /// ganze Pfad.</summary>
    ['{E0A8465E-2C6D-40C5-883C-B5ADC81515FA}']
    function FormKey(const AFormFile: string; AShared: Boolean): string;
    /// <summary>Datei der Ablage: geteilt neben dem Formular, lokal in ALocalData\Atlas (leer: ATemp\Atlas).</summary>
    function StorePath(const AFormFile: string; AShared: Boolean; const ALocalData, ATemp: string): string;
    /// <summary>Gehört ein Name aus ASelected zu AMembers (ohne Groß-/Kleinschreibung)?</summary>
    function Touches(const AMembers, ASelected: TArray<string>): Boolean;
    /// <summary>designer.groups.memberClick = doubleClick: Wird das zuletzt zur Gruppe ergänzte Mitglied ASingle
    /// innerhalb der Doppelklickzeit noch einmal allein angeklickt, wählt der Klick es allein.</summary>
    function SecondClick(ADoubleClickMode: Boolean; const ANames: TArray<string>; const ASingle: string;
      AElapsedMs, ADoubleClickMs: UInt64): Boolean;
    /// <summary>Rahmen um die Mitglieder: Vereinigung der nicht leeren Lagen, um AGap größer; leer ohne.</summary>
    function Frame(const ABounds: TArray<TRect>; AGap: Integer): TRect;
    /// <summary>Index der Lage oben links (oberste, bei Gleichstand linke); -1 ohne.</summary>
    function TopLeft(const ABounds: TArray<TRect>): Integer;
  end;

  /// <summary>Gruppen der Komponenten je Formular mit Speicherform als JSON.</summary>
  IAtlasDesignerGroups = interface
    /// <summary>Gruppen des Formulars AForm.</summary>
    ['{48754280-0E4C-4A8A-AC00-383C62125DCB}']
    function GroupsOf(const AForm: string): TArray<TAtlasSelectionSet>;
    /// <summary>Neue Gruppe aus AMembers (mindestens zwei); Ergebnis: Index oder -1.</summary>
    function Add(const AForm, AName: string; const AMembers: TArray<string>): Integer;
    /// <summary>Gruppe von AMember auflösen; False, wenn AMember in keiner ist.</summary>
    function Ungroup(const AForm, AMember: string): Boolean;
    /// <summary>Index der Gruppe von AMember oder -1.</summary>
    function IndexOf(const AForm, AMember: string): Integer;
    /// <summary>ASelection plus alle Mitglieder der berührten Gruppen, ohne Doppelte.</summary>
    function Expand(const AForm: string; const ASelection: TArray<string>): TArray<string>;
    /// <summary>Das Mitglied AOldName heißt jetzt ANewName.</summary>
    procedure ComponentRenamed(const AForm, AOldName, ANewName: string);
    /// <summary>Das Mitglied AName ist gelöscht; Gruppen mit zu wenigen Mitgliedern fallen weg.</summary>
    procedure ComponentDeleted(const AForm, AName: string);
    /// <summary>Alle Gruppen des Formulars ersetzen (Rückgängig).</summary>
    procedure Restore(const AForm: string; const AGroups: TArray<TAtlasSelectionSet>);
    /// <summary>Ist ANew eine Kopie einer Gruppe? Dann neue Gruppe; Ergebnis: Index oder -1.</summary>
    function AddCopy(const AForm: string; const AGroupShapes: TArray<TArray<TAtlasGroupShape>>;
      const ANew: TArray<TAtlasGroupShape>): Integer;
    /// <summary>Gruppen als JSON.</summary>
    function ToJson: string;
    /// <summary>Ersetzt die Gruppen aus JSON; False bei unbrauchbarem Text.</summary>
    function LoadJson(const AText: string): Boolean;
    /// <summary>Lesezugriff auf Changed.</summary>
    function GetChanged: Boolean;
    /// <summary>Schreibzugriff auf Changed.</summary>
    procedure SetChanged(const AValue: Boolean);
    /// <summary>Wurden die Gruppen seit dem letzten Speichern geändert?</summary>
    property Changed: Boolean read GetChanged write SetChanged;
  end;

  /// <summary>Legt Gruppenspeicher an und prüft Gruppen ohne Zustand.</summary>
  IAtlasGroupStores = interface
    /// <summary>Neue, leere Ablage der Gruppen.</summary>
    ['{2BC5BA8D-907A-4EEB-B8B2-A3D841BBB573}']
    function New: IAtlasDesignerGroups;
    /// <summary>Alle Parents gleich (mindestens ein Eintrag)?</summary>
    function SameParent(const AParents: TArray<string>): Boolean;
    /// <summary>Text des ersten Labels ohne &amp; und Doppelpunkt, sonst gemeinsamer Wortteil der Namen.</summary>
    function SuggestName(const AMembers: TArray<string>; const AFirstLabel: string): string;
    /// <summary>Gleiche Klassen und gleiche Lage zueinander (nach Lage geordnet)?</summary>
    function IsCopy(const AGroup, ANew: TArray<TAtlasGroupShape>): Boolean;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Math;


{ TAtlasGroupShape }

class function TAtlasGroupShape.Create(const AName, AClassName: string; const ABounds: TRect): TAtlasGroupShape;
begin
  Result.Name := AName;
  Result.ClassName := AClassName;
  Result.Bounds := ABounds;
end;

end.
