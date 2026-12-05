unit Atlas.IDE.Designer.Forms.Contract.Similar;

// Vertrag zu Atlas.IDE.Designer.Forms.Similar (#3093): Datentypen und die Schnittstelle der Logik, über die das
// Hosting des Features rechnet. Die Logik selbst steht in Root; die Shell reicht sie über die Zugänge
// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
// an das Hosting.

interface

type
  TAtlasSimilarItem = record
    Name: string;
    /// <summary>Klasse zuerst, dann ihre Vorfahren (TEdit, TCustomEdit, TWinControl …).</summary>
    Classes: TArray<string>;
    /// <summary>Name des Elternelements; '' = direkt auf dem Formular bzw. nichtvisuell.</summary>
    ParentName: string;
    Visual: Boolean;
    /// <summary>Gespeicherte Eigenschaften als „Font.Name = 'Tahoma'“.</summary>
    Values: TArray<string>;
    /// <summary>Zugewiesene Ereignis-Handler (Methodennamen).</summary>
    Handlers: TArray<string>;
    Selected: Boolean;
    class function Create(const AName: string; const AClasses: TArray<string>; const AParentName: string;
      AVisual: Boolean): TAtlasSimilarItem; static;
  end;
{$SCOPEDENUMS ON}
  TAtlasSimilarKind = (SameClass, ClassAndDescendants, SameParent, Children, AllChildren, SameValue, SameHandler,
    Invert);
  TAtlasSimilarScope = (Form, Parent);
{$SCOPEDENUMS OFF}

  /// <summary>Anfrage an TAtlasSimilar.Find.</summary>
  TAtlasSimilarQuery = record
    Kind: TAtlasSimilarKind;
    /// <summary>Index des Bezugs in den Komponenten.</summary>
    Reference: Integer;
    /// <summary>Wert („Font.Name = 'Tahoma'“) bzw. Handler bei SameValue und SameHandler.</summary>
    Argument: string;
    Scope: TAtlasSimilarScope;
    class function Create(AKind: TAtlasSimilarKind; AReference: Integer; AScope: TAtlasSimilarScope;
      const AArgument: string): TAtlasSimilarQuery; static;
  end;

  /// <summary>Logik von TAtlasSimilar für das Hosting.</summary>
  IAtlasSimilar = interface
    ['{0DA21C6F-E5B4-48C7-9E4F-B75959156E1B}']
    function Reference(const AItems: TArray<TAtlasSimilarItem>): Integer;
    function CommonBase(const AItems: TArray<TAtlasSimilarItem>; AReference: Integer): string;
    function Find(const AItems: TArray<TAtlasSimilarItem>; const AQuery: TAtlasSimilarQuery): TArray<Integer>;
    function OfferedValues(const AItem: TAtlasSimilarItem): TArray<string>;
  end;

implementation

uses
  System.SysUtils;


{ TAtlasSimilarItem }

class function TAtlasSimilarItem.Create(const AName: string; const AClasses: TArray<string>;
  const AParentName: string; AVisual: Boolean): TAtlasSimilarItem;
begin
  Result := Default(TAtlasSimilarItem);
  Result.Name := AName;
  Result.Classes := AClasses;
  Result.ParentName := AParentName;
  Result.Visual := AVisual;
end;

{ TAtlasSimilarQuery }

class function TAtlasSimilarQuery.Create(AKind: TAtlasSimilarKind; AReference: Integer; AScope: TAtlasSimilarScope;
  const AArgument: string): TAtlasSimilarQuery;
begin
  Result.Kind := AKind;
  Result.Reference := AReference;
  Result.Scope := AScope;
  Result.Argument := AArgument;
end;

end.
