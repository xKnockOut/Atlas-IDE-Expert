/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.Components: Datentypen und die Schnittstelle der Logik, über
/// die das Hosting rechnet.</summary>
/// <remarks>
/// Vertrag zu Atlas.IDE.Designer.Forms.Internals.Components (#3093): Datentypen und die Schnittstelle der Logik, über
/// die das Hosting des Features rechnet. Die Logik selbst steht in Internals; die Shell reicht sie über die Zugänge
/// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
/// an das Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.Components;

interface

uses
  System.Types;

type
  /// <summary>Komponente des Formulars, wie Leiste und Suchfenster sie sehen.</summary>
  TAtlasDesignerItem = record
    Name: string;
    TypeName: string;
    /// <summary>Steuerelement (TControl); False = nichtvisuelle Komponente.</summary>
    Visual: Boolean;
    /// <summary>Steuerelement mit Kindern (TWinControl mit csAcceptsControls).</summary>
    Container: Boolean;
    /// <summary>Caption bzw. Text; '' ohne.</summary>
    Caption: string;
    /// <summary>Name des Elternelements; '' = direkt auf dem Formular bzw. nichtvisuell.</summary>
    ParentName: string;
    /// <summary>Lage im Formular (Client der Wurzel); leer bei nichtvisuellen ohne Symbol.</summary>
    Bounds: TRect;
    /// <summary>Gesetzte Eigenschaften für die Vorschau („Caption=OK“).</summary>
    Properties: TArray<string>;
    /// <summary>Belegte Ereignisse („OnClick=btnOKClick“).</summary>
    Events: TArray<string>;
    /// <summary>Eintrag für die Komponente AName der Klasse AClassName; AVisual: sichtbares Steuerelement.</summary>
    class function Create(const AName, AClassName: string; AVisual: Boolean): TAtlasDesignerItem; static;
  end;
{$SCOPEDENUMS ON}
  /// <summary>Worin gesucht wird.</summary>
  TAtlasDesignerField = (Name, Caption, ClassName);
  /// <summary>Welche Komponenten die Liste zeigt.</summary>
  TAtlasDesignerKind = (All, Controls, NonVisual, Containers);
  TAtlasDesignerGrouping = (Hierarchy, ClassName, Flat);
  TAtlasAlignKind = (Lefts, Rights, Tops, Bottoms, CentersH, CentersV, CenterInParentH, CenterInParentV,
    SameWidth, SameHeight, SpaceH, SpaceV);
{$SCOPEDENUMS OFF}

  TAtlasDesignerFields = set of TAtlasDesignerField;

  /// <summary>Zeile der Trefferliste: Gruppenkopf (Item = -1) oder Komponente.</summary>
  TAtlasDesignerRow = record
    Header: Boolean;
    Caption: string;
    /// <summary>Zahl der Treffer der Gruppe (nur Kopf).</summary>
    Count: Integer;
    /// <summary>Index in den Komponenten; -1 im Kopf.</summary>
    Item: Integer;
  end;

  /// <summary>Logik von TAtlasDesignerAlign für das Hosting.</summary>
  IAtlasDesignerAlign = interface
    /// <summary>Neue Lage der Auswahl ARects (ARects[0] = Bezug); AParent = Client des gemeinsamen Elternelements.
    /// Abstände verteilen braucht mindestens drei.</summary>
    ['{7B935AEF-6052-413F-951E-1CFD02E31A53}']
    function Apply(AKind: TAtlasAlignKind; const ARects: TArray<TRect>; const AParent: TRect): TArray<TRect>;
    /// <summary>Wirkt AKind auf ACount gewählte Steuerelemente?</summary>
    function Applicable(AKind: TAtlasAlignKind; ACount: Integer): Boolean;
    /// <summary>Beginnt mit AKind eine neue Gruppe im Menü (Kanten, Mitten, im Elternelement, Größe, Abstände)? Davor
    /// steht ein Trennstrich.</summary>
    function StartsGroup(AKind: TAtlasAlignKind): Boolean;
  end;

  /// <summary>Logik von TAtlasDesignerRowGroups für das Hosting.</summary>
  IAtlasDesignerRowGroups = interface
    /// <summary>Zeilen für die Treffer AHits (beste zuerst); flach ohne Köpfe. ARootName heißt die Gruppe ohne
    /// Elternelement.</summary>
    ['{0F06C1BF-7DF6-4443-A95B-9F5D46943318}']
    function Rows(const AItems: TArray<TAtlasDesignerItem>; const AHits: TArray<Integer>;
      AGrouping: TAtlasDesignerGrouping; const ARootName: string): TArray<TAtlasDesignerRow>;
  end;

  /// <summary>Logik von TAtlasDesignerSearch für das Hosting.</summary>
  IAtlasDesignerSearch = interface
    /// <summary>Indizes der Treffer in AItems, beste zuerst. Ohne Suchwort alle der Art nach Namen. AFuzzy nimmt
    /// unscharfe Treffer in Name und Caption dazu.</summary>
    ['{8F79BDA4-D0D4-4BDD-921F-DF676B004029}']
    function Find(const AItems: TArray<TAtlasDesignerItem>; const APattern: string;
      AFields: TAtlasDesignerFields; AKind: TAtlasDesignerKind; AFuzzy: Boolean): TArray<Integer>; overload;
    /// <summary>Find ohne unscharfe Treffer.</summary>
    function Find(const AItems: TArray<TAtlasDesignerItem>; const APattern: string;
      AFields: TAtlasDesignerFields; AKind: TAtlasDesignerKind): TArray<Integer>; overload;
    /// <summary>Methode zum Ereignis OnClick, sonst zum ersten belegten Ereignis („OnX = Methode“); '' ohne.</summary>
    function EventMethod(const AEvents: TArray<string>): string;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.Generics.Defaults,
  System.Generics.Collections;


{ TAtlasDesignerItem }

class function TAtlasDesignerItem.Create(const AName, AClassName: string; AVisual: Boolean): TAtlasDesignerItem;
begin
  Result := Default(TAtlasDesignerItem);
  Result.Name := AName;
  Result.TypeName := AClassName;
  Result.Visual := AVisual;
end;

end.
