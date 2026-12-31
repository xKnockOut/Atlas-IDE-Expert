/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.TabOrder: Datentypen und die Schnittstelle der Logik, über
/// die das Hosting rechnet.</summary>
/// <remarks>
/// Vertrag zu Atlas.IDE.Designer.Forms.Internals.TabOrder (#3093): Datentypen und die Schnittstelle der Logik, über die
/// das Hosting des Features rechnet. Die Logik selbst steht in Internals; die Shell reicht sie über die Zugänge
/// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
/// an das Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.TabOrder;

interface

uses
  System.SysUtils,
  System.Types,
  System.Generics.Collections;

type
  /// <summary>Steuerelement mit TabOrder für die Tab-Reihenfolge.</summary>
  TAtlasTabStop = record
    Name: string;
    ParentName: string;
    TabOrder: Integer;
    /// <summary>Lage im Client der Wurzel.</summary>
    Bounds: TRect;
    /// <summary>TabStop = True: Tab bleibt hier stehen.</summary>
    Focusable: Boolean;
    /// <summary>Hat Kinder (Panel, GroupBox, Frame, Registerseite): Tab führt hinein.</summary>
    Container: Boolean;
    /// <summary>Im Designer zu sehen; False z. B. auf einer verborgenen Registerseite. Solche bekommen keine
    /// Marke, zählen aber für Lücken und Doppelte ihrer Geschwister mit.</summary>
    Shown: Boolean;
    /// <summary>Fokussierbar, ohne Kinder.</summary>
    class function Create(const AName, AParentName: string; ATabOrder: Integer;
      const ABounds: TRect): TAtlasTabStop; static;
    /// <summary>Erreicht Tab das Steuerelement oder seine Kinder?</summary>
    function Reached: Boolean;
  end;
{$SCOPEDENUMS ON}
  /// <summary>Auffälligkeit einer Marke; None = in Ordnung.</summary>
  TAtlasTabIssue = (None, Jump, Gap, Duplicate);
{$SCOPEDENUMS OFF}

  /// <summary>TabOrder := Order für das Steuerelement Name.</summary>
  TAtlasTabAssignment = record
    Name: string;
    Order: Integer;
    /// <summary>Zuweisung der TabOrder AOrder an AName.</summary>
    class function Create(const AName: string; AOrder: Integer): TAtlasTabAssignment; static;
  end;
{$SCOPEDENUMS ON}
  /// <summary>Normal = Akzentfarbe, Warn = auffällig, Muted = ohne TabStop, Picked = schon geklickt.</summary>
  TAtlasTabMarkStyle = (Normal, Warn, Muted, Picked);
{$SCOPEDENUMS OFF}

  /// <summary>Marke eines sichtbaren Steuerelements; Texte der Hinweise setzt die Anzeige.</summary>
  TAtlasTabMark = record
    /// <summary>Index des Stops.</summary>
    Index: Integer;
    Name: string;
    /// <summary>TabOrder, Pfad oder „–“ (ohne TabStop).</summary>
    Text: string;
    Style: TAtlasTabMarkStyle;
    /// <summary>Auffälligkeit bei Style = Warn.</summary>
    Issue: TAtlasTabIssue;
    /// <summary>Weg mit Namen (NamedPath).</summary>
    Path: string;
    /// <summary>Liegt in einem Container mit TabOrder: Der Hinweis nennt den ganzen Weg.</summary>
    Nested: Boolean;
    /// <summary>Farbgruppe; -1 = Akzentfarbe.</summary>
    Group: Integer;
    /// <summary>Oben rechts des Steuerelements, verschoben um AOffset.</summary>
    Anchor: TPoint;
  end;

  /// <summary>Ergebnis von „Nach Lesereihenfolge sortieren“.</summary>
  TAtlasTabSortPlan = record
    /// <summary>Zuweisungen für die Lesereihenfolge; leer, wenn schon alles stimmt.</summary>
    Apply: TArray<TAtlasTabAssignment>;
    /// <summary>Zuweisungen für den alten Stand (Rückgängig), aufsteigend wie beim Sortieren.</summary>
    Undo: TArray<TAtlasTabAssignment>;
    /// <summary>Zahl der Steuerelemente mit neuer TabOrder.</summary>
    Changed: Integer;
  end;

  /// <summary>Logik von TAtlasTabMarks für das Hosting.</summary>
  IAtlasTabMarks = interface
    /// <summary>Marken der sichtbaren Stops. APaths: Pfad statt Nummer; AGroups aus TAtlasTabOrder.Groups, nil = ohne
    /// Farben; APicked: im Modus „Reihenfolge klicken“ schon geklickt.</summary>
    ['{A21B92F1-906C-456C-8AD6-AD842A9AFAC8}']
    function Marks(const AStops: TArray<TAtlasTabStop>; ARightToLeft, APaths: Boolean;
      const AGroups: TArray<Integer>; const AOffset: TPoint; const APicked: TFunc<string, Boolean>):
      TArray<TAtlasTabMark>;
    /// <summary>Indizes der sichtbaren Container mit Farbgruppe (gestrichelter Rahmen).</summary>
    function Frames(const AStops: TArray<TAtlasTabStop>; const AGroups: TArray<Integer>): TArray<Integer>;
    /// <summary>Sortieren nach Lesereihenfolge mit dem Stand zum Rückgängigmachen.</summary>
    function SortPlan(const AStops: TArray<TAtlasTabStop>; ARightToLeft: Boolean): TAtlasTabSortPlan;
  end;

  /// <summary>Logik von TAtlasTabOrder für das Hosting.</summary>
  IAtlasTabOrder = interface
    /// <summary>Je Stop die Farbgruppe (0 .. ACount - 1), die er als Container mit Kindern seinen Kindern gibt; -1 ohne
    /// Kinder. Sie unterscheidet sich von der seines Elternelements und der des vorigen Containers unter demselben
    /// Elternelement (ab ACount = 3). Vergeben in Tab-Reihenfolge, damit sie beim Umschalten der Registerseiten gleich
    /// bleibt.</summary>
    ['{F4A9FA71-E394-46CE-B839-9168D2E0A4FD}']
    function Groups(const AStops: TArray<TAtlasTabStop>; ACount: Integer): TArray<Integer>;
  end;

  /// <summary>Zustand der Tab-Reihenfolge per Klick: nächste Nummer je Container, geklickte Steuerelemente,
  /// Ausgangsstand.</summary>
  IAtlasTabClicks = interface
    /// <summary>Modus beginnen; AStops ist der Stand für Esc.</summary>
    ['{1ADD231B-0BCB-4D46-B5EA-2A3B21ACAE1F}']
    procedure Start(const AStops: TArray<TAtlasTabStop>);
    /// <summary>TabOrder für den Klick auf AName unter AParentName; -1, wenn AName schon geklickt ist.</summary>
    function Next(const AName, AParentName: string): Integer;
    /// <summary>Ist AName seit Start geklickt?</summary>
    function Clicked(const AName: string): Boolean;
    /// <summary>Zahl der Klicks seit Start.</summary>
    function Count: Integer;
    /// <summary>Zuweisungen, die den Stand vor dem ersten Klick wiederherstellen.</summary>
    function Restore: TArray<TAtlasTabAssignment>;
    /// <summary>Modus beenden (Enter bzw. nach Esc).</summary>
    procedure Reset;
    /// <summary>Lesezugriff auf Active.</summary>
    function GetActive: Boolean;
    /// <summary>Läuft der Modus „Reihenfolge klicken“?</summary>
    property Active: Boolean read GetActive;
  end;

  /// <summary>Legt Zustände für die Tab-Reihenfolge per Klick an.</summary>
  IAtlasTabClickStates = interface
    /// <summary>Neuer Modus „Reihenfolge klicken“, inaktiv.</summary>
    ['{74E8D532-A8F4-4BEB-A506-CDCE978392C3}']
    function New: IAtlasTabClicks;
  end;

implementation

uses
  System.Math;


{ TAtlasTabStop }

class function TAtlasTabStop.Create(const AName, AParentName: string; ATabOrder: Integer;
  const ABounds: TRect): TAtlasTabStop;
begin
  Result.Name := AName;
  Result.ParentName := AParentName;
  Result.TabOrder := ATabOrder;
  Result.Bounds := ABounds;
  Result.Focusable := True;
  Result.Container := False;
  Result.Shown := True;
end;

function TAtlasTabStop.Reached: Boolean;
begin
  Result := Focusable or Container;
end;

{ TAtlasTabAssignment }

class function TAtlasTabAssignment.Create(const AName: string; AOrder: Integer): TAtlasTabAssignment;
begin
  Result.Name := AName;
  Result.Order := AOrder;
end;

end.
