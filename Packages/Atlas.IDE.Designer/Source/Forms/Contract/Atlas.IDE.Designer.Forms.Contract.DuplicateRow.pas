unit Atlas.IDE.Designer.Forms.Contract.DuplicateRow;

// Vertrag zu Atlas.IDE.Designer.Forms.DuplicateRow (#3093): Datentypen und die Schnittstelle der Logik, über die das
// Hosting des Features rechnet. Die Logik selbst steht in Root; die Shell reicht sie über die Zugänge
// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
// an das Hosting.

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
    function AnyBad: Boolean;
  end;

  /// <summary>Logik von TAtlasDuplicateRow für das Hosting.</summary>
  IAtlasDuplicateRow = interface
    ['{36D76EB9-83E4-422C-9873-C0D8154C7B87}']
    function ParseList(const AText: string): TArray<string>;
    function CopyCount(const AList: TArray<string>; ACount: Integer): Integer;
    function UnionOf(const ARects: TArray<TRect>): TRect;
    function DetectGap(const AGroup: TRect; const AOthers: TArray<TRect>;
      ADirection: TAtlasDuplicateDirection): Integer;
    function Layout(const ARequest: TAtlasDuplicateRequest): TAtlasDuplicateLayout;
    function Identifier(const AEntry: string): string;
    function UniqueName(const AName: string; const ATaken: TArray<string>): string;
    function Names(const ANames, AEntries: TArray<string>; ACount: Integer;
      const ATaken: TArray<string>): TArray<TArray<string>>;
    function CaptionFor(const ACaption, AEntry: string): string;
    function TabOrders(AAfter, AWinCount, ACount: Integer): TArray<TArray<Integer>>;
    function MapReference(const ATarget: string; const AOriginals, ACopies: TArray<string>): string;
    function SkippedProperty(const AName: string): Boolean;
    function TabSequence(const ATabOrders: TArray<Integer>): TArray<Integer>;
    function ScaledGap(AGap, APpi: Integer): Integer;
    function ShiftOf(const AGroup: TRect; const ALayout: TAtlasDuplicateLayout; ACopy: Integer): TPoint;
    function EntryOf(const AEntries: TArray<string>; AIndex: Integer): string;
    function PreviewText(const ANames: TArray<TArray<string>>): string;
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
