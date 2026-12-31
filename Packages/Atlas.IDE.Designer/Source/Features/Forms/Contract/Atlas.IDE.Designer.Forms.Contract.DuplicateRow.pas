/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.DuplicateRow: Datentypen und die Schnittstelle der Logik,
/// über die das Hosting rechnet.</summary>
/// <remarks>
/// Vertrag zu Atlas.IDE.Designer.Forms.Internals.DuplicateRow (#3093): Datentypen und die Schnittstelle der Logik, über
/// die das Hosting des Features rechnet. Die Logik selbst steht in Internals; die Shell reicht sie über die Zugänge
/// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
/// an das Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.DuplicateRow;

interface

uses
  System.Classes,
  System.Types;

type
{$SCOPEDENUMS ON}
  TAtlasDuplicateDirection = (Down, Right);
{$SCOPEDENUMS OFF}

  /// <summary>Eingabe der Lageberechnung.</summary>
  TAtlasDuplicateRequest = record
    /// <summary>Umriss der Auswahl (alle markierten zusammen).</summary>
    Group: TRect;
    /// <summary>Innenfläche des Elternelements.</summary>
    Client: TRect;
    /// <summary>Übrige Steuerelemente im selben Elternelement.</summary>
    Others: TArray<TRect>;
    Direction: TAtlasDuplicateDirection;
    Gap: Integer;
    Count: Integer;
    /// <summary>Nachfolgende Steuerelemente verschieben.</summary>
    Push: Boolean;
  end;

  TAtlasDuplicateLayout = record
    /// <summary>Umriss je Kopie.</summary>
    Copies: TArray<TRect>;
    /// <summary>Kopie ragt heraus oder überdeckt ein anderes Steuerelement.</summary>
    Bad: TArray<Boolean>;
    /// <summary>Übrige Steuerelemente nach dem Verschieben (wie Others ohne Push).</summary>
    Others: TArray<TRect>;
    /// <summary>Liegt eine der Kopien außerhalb des Clients?</summary>
    function AnyBad: Boolean;
  end;

  /// <summary>Logik von TAtlasDuplicateRow für das Hosting.</summary>
  IAtlasDuplicateRow = interface
    /// <summary>Einträge der Liste, getrimmt, leere fallen weg.</summary>
    ['{36D76EB9-83E4-422C-9873-C0D8154C7B87}']
    function ParseList(const AText: string): TArray<string>;
    /// <summary>Anzahl der Kopien: Länge der Liste, sonst ACount (mindestens 1).</summary>
    function CopyCount(const AList: TArray<string>; ACount: Integer): Integer;
    /// <summary>Umriss aller Rechtecke.</summary>
    function UnionOf(const ARects: TArray<TRect>): TRect;
    /// <summary>Kleinster Abstand zu einem Nachbarn in Richtung ADirection (davor oder dahinter); -1 =
    /// keiner.</summary>
    function DetectGap(const AGroup: TRect; const AOthers: TArray<TRect>;
      ADirection: TAtlasDuplicateDirection): Integer;
    /// <summary>Lage der Kopien und der verschobenen übrigen Steuerelemente zur Anfrage ARequest; Bad markiert Kopien
    /// außerhalb des Clients.</summary>
    function Layout(const ARequest: TAtlasDuplicateRequest): TAtlasDuplicateLayout;
    /// <summary>Listeneintrag als Bezeichner: Wörter groß beginnend zusammen, Umlaute umschrieben.</summary>
    function Identifier(const AEntry: string): string;
    /// <summary>AName oder mit höherer Zahl am Ende, bis er nicht in ATaken steht (Groß/klein egal).</summary>
    function UniqueName(const AName: string; const ATaken: TArray<string>): string;
    /// <summary>Namen [Kopie][Steuerelement], eindeutig gegen ATaken und untereinander.</summary>
    function Names(const ANames, AEntries: TArray<string>; ACount: Integer;
      const ATaken: TArray<string>): TArray<TArray<string>>;
    /// <summary>Caption der Kopie: AEntry (mit Doppelpunkt wie im Original); AEntry = '' lässt ACaption.</summary>
    function CaptionFor(const ACaption, AEntry: string): string;
    /// <summary>TabOrder je Kopie und fokussierbarem Steuerelement, hinter AAfter.</summary>
    function TabOrders(AAfter, AWinCount, ACount: Integer): TArray<TArray<Integer>>;
    /// <summary>Verweis in der Kopie: zeigt ein Original auf ein anderes der Auswahl (FocusControl), dann auf dessen
    /// Kopie; sonst bleibt der Verweis.</summary>
    function MapReference(const ATarget: string; const AOriginals, ACopies: TArray<string>): string;
    /// <summary>Eigenschaft, die die Kopie nicht übernimmt: Name, Lage, TabOrder und ControlCollection (verweist auf
    /// die Kinder des Originals; die Kopie füllt sie selbst).</summary>
    function SkippedProperty(const AName: string): Boolean;
    /// <summary>Indizes in ATabOrders, aufsteigend nach TabOrder; bei Gleichstand in der alten Folge.</summary>
    function TabSequence(const ATabOrders: TArray<Integer>): TArray<Integer>;
    /// <summary>Vorgabe-Abstand AGap (bei 96 dpi) für APpi, wie MulDiv gerundet; APpi &lt;= 0 gilt als 96.</summary>
    function ScaledGap(AGap, APpi: Integer): Integer;
    /// <summary>Verschiebung der Kopie ACopy gegenüber dem Umriss der Auswahl.</summary>
    function ShiftOf(const AGroup: TRect; const ALayout: TAtlasDuplicateLayout; ACopy: Integer): TPoint;
    /// <summary>Listeneintrag der Kopie AIndex; '' hinter dem Ende der Liste.</summary>
    function EntryOf(const AEntries: TArray<string>; AIndex: Integer): string;
    /// <summary>Text der Vorschau: „lblFax, edtFax; lblMobil, edtMobil“.</summary>
    function PreviewText(const ANames: TArray<TArray<string>>): string;
    /// <summary>Hängt AComponent in AParent ein, wenn sie ein Elternelement hat und noch nicht dort steht.</summary>
    procedure PlaceIn(AComponent, AParent: TComponent);
  end;

implementation

uses
  System.SysUtils,
  System.Math;


{ TAtlasDuplicateLayout }

function TAtlasDuplicateLayout.AnyBad: Boolean;
var
  mBad: Boolean;
begin
  for mBad in Bad do
  begin
    if mBad then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

end.
