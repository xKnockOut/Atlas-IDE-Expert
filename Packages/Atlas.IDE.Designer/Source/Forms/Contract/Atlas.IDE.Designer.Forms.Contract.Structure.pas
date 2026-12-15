unit Atlas.IDE.Designer.Forms.Contract.Structure;

// Vertrag zu Atlas.IDE.Designer.Forms.Structure (#3093): Datentypen und die Schnittstelle der Logik, über die das
// Hosting des Features rechnet. Die Logik selbst steht in Root; die Shell reicht sie über die Zugänge
// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
// an das Hosting.

interface

uses
  System.Types;

type
{$SCOPEDENUMS ON}
  /// <summary>Art einer nichtvisuellen Komponente (Gruppen „Nach Art“).</summary>
  TAtlasStructureKind = (Data, Actions, Dialogs, Images, Other);
  TAtlasStructureNodeKind = (Controls, NonVisual, Control, Group, Component, Link);
  TAtlasStructureFinding = (None, Empty, Unused);
  /// <summary>Nächster Schritt für den Befehl „Nichtvisuelle Komponenten ausblenden“ der IDE: nichts, ausführen,
  /// eigenes Ausblenden vergessen (der Benutzer hat selbst eingeblendet), später erneut versuchen.</summary>
  TAtlasStructureHideStep = (None, Execute, Forget, Wait);
{$SCOPEDENUMS OFF}

  /// <summary>Stand für TAtlasStructureHide.Step.</summary>
  TAtlasStructureHideState = record
    /// <summary>Ausblenden gewünscht (Fenster offen und designer.structureHideOnForm an).</summary>
    Wanted: Boolean;
    /// <summary>Atlas hat ausgeblendet und stellt beim Schließen zurück.</summary>
    Hid: Boolean;
    /// <summary>Ein visuelles Formular steht fertig im Designer: Erst dann darf die Umgebungsoption wechseln.
    /// </summary>
    Settled: Boolean;
    /// <summary>Befehl der IDE: zur Zeit ausgeblendet (nur mit Settled gelesen).</summary>
    Checked: Boolean;
    /// <summary>Befehl der IDE verfügbar (nur mit Settled gelesen).</summary>
    Enabled: Boolean;
  end;

  /// <summary>Verweis einer Komponente auf eine andere über eine Eigenschaft; Target leer = nicht gesetzt.
  /// </summary>
  TAtlasStructureRef = record
    Prop: string;
    Target: string;
    class function Create(const AProp, ATarget: string): TAtlasStructureRef; static;
  end;

  TAtlasStructureItem = record
    Name: string;
    /// <summary>Klasse und Vorfahren, die Klasse zuerst.</summary>
    ClassChain: TArray<string>;
    /// <summary>Steuerelement (im Baum nach Parent) oder nichtvisuelle Komponente.</summary>
    IsControl: Boolean;
    /// <summary>Name des Elternsteuerelements; beim Formular leer.</summary>
    Parent: string;
    /// <summary>Lage des Symbols einer nichtvisuellen Komponente (Left/Top der DFM).</summary>
    Position: TPoint;
    Refs: TArray<TAtlasStructureRef>;
    function ClassName: string;
  end;

  TAtlasStructureNode = record
    Kind: TAtlasStructureNodeKind;
    Level: Integer;
    /// <summary>Komponente der Zeile; bei einer Verknüpfung ihr Ziel bzw. ihre Quelle (leer bei Empty).</summary>
    Name: string;
    /// <summary>Klasse der Komponente, bei einer Gruppe nach Klasse die Klasse der Gruppe.</summary>
    ClassName: string;
    /// <summary>Art bei einer Gruppe nach Art.</summary>
    StructureKind: TAtlasStructureKind;
    /// <summary>Zeilen eines Bereichs bzw. einer Gruppe.</summary>
    Count: Integer;
    /// <summary>Eigenschaft einer Verknüpfung.</summary>
    Prop: string;
    /// <summary>Verknüpfung „← wird verwendet von“ statt „→ verweist auf“.</summary>
    Incoming: Boolean;
    Finding: TAtlasStructureFinding;
    /// <summary>Gleichbleibender Schlüssel für den Zustand auf- bzw. zugeklappt.</summary>
    Key: string;
  end;

  /// <summary>Abgleich der bisherigen mit den neuen Zeilen für den Baum: welche Zeilen bleiben, welche gelöscht und
  /// wo neue eingefügt werden.</summary>
  TAtlasStructurePatch = record
    /// <summary>Ganz neu aufbauen: vorher oder nachher leer, oder weniger als die Hälfte der Zeilen bleibt.
    /// </summary>
    Rebuild: Boolean;
    /// <summary>Bisherige Zeilen, die zu löschen sind (ihre Kinder gehen mit), aufsteigend.</summary>
    Deletes: TArray<Integer>;
    /// <summary>Je neue Zeile: bleibende bisherige Zeile, -1 = neu einfügen.</summary>
    OldIndex: TArray<Integer>;
    /// <summary>Je neue Zeile: Elternzeile (Index in der neuen Liste), -1 = oberste Ebene.</summary>
    Parents: TArray<Integer>;
    /// <summary>Je neue Zeile: bleibendes Geschwister (Index in der neuen Liste), vor dem sie einzufügen ist; -1
    /// = als letztes Kind anhängen. Nur für neue Zeilen gesetzt.</summary>
    Before: TArray<Integer>;
  end;

  /// <summary>Logik von TAtlasStructure für das Hosting.</summary>
  IAtlasStructure = interface
    ['{C4850595-020D-4E6D-A06E-F26B9C446C8B}']
    function Nodes(const AItems: TArray<TAtlasStructureItem>; const ARoot: string; AByKind: Boolean;
      const AFilter: string): TArray<TAtlasStructureNode>;
    function FreePosition(const AOccupied: TArray<TPoint>; const AClient: TSize): TPoint;
    function PatchOf(const AOld, ANew: TArray<TAtlasStructureNode>): TAtlasStructurePatch;
    /// <summary>Zeilen mit Kindern, aufsteigend (TAtlasStructure.RowsWithChildren).</summary>
    function RowsWithChildren(const ANodes: TArray<TAtlasStructureNode>): TArray<Integer>;
    /// <summary>Erste Zeile der Komponente AName (TAtlasStructure.IndexOfName); -1 ohne.</summary>
    function IndexOfName(const ANodes: TArray<TAtlasStructureNode>; const AName: string): Integer;
  end;

  /// <summary>Logik von TAtlasStructureHide für das Hosting.</summary>
  IAtlasStructureHide = interface
    ['{8CB85A2E-7940-4A19-B46B-D63E4D0F3D2E}']
    function Step(const AState: TAtlasStructureHideState): TAtlasStructureHideStep;
  end;

  /// <summary>Logik von TAtlasStructureModel für das Hosting.</summary>
  IAtlasStructureModel = interface
    ['{44E49A5B-E337-4E78-ACCB-45601256157C}']
    function Signature(const AItems: TArray<TAtlasStructureItem>; const ARootName: string): string;
    function QualifiedName(const AName, AOwnerName: string; AForeign: Boolean): string;
    function Occupied(const AItems: TArray<TAtlasStructureItem>): TArray<TPoint>;
    function PositionOf(ADesignInfo: Integer): TPoint;
    function DesignInfoOf(const APoint: TPoint): Integer;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.Generics.Defaults,
  System.Generics.Collections;


{ TAtlasStructureRef }

class function TAtlasStructureRef.Create(const AProp, ATarget: string): TAtlasStructureRef;
begin
  Result.Prop := AProp;
  Result.Target := ATarget;
end;

{ TAtlasStructureItem }

function TAtlasStructureItem.ClassName: string;
begin
  Result := '';
  if Length(ClassChain) > 0 then
  begin
    Result := ClassChain[0];
  end;
end;

end.
