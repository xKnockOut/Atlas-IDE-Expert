/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.Similar: Datentypen und die Schnittstelle der Logik, über die
/// das Hosting rechnet.</summary>
/// <remarks>
/// Vertrag zu Atlas.IDE.Designer.Forms.Internals.Similar (#3093): Datentypen und die Schnittstelle der Logik, über die
/// das Hosting des Features rechnet. Die Logik selbst steht in Internals; die Shell reicht sie über die Zugänge
/// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
/// an das Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.Similar;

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
    /// <summary>Komponente AName mit Ahnenreihe AClasses und Elternelement AParentName.</summary>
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
    /// <summary>Suche der Art AKind mit dem Bezug AReference im Bereich AScope und dem Argument AArgument.</summary>
    class function Create(AKind: TAtlasSimilarKind; AReference: Integer; AScope: TAtlasSimilarScope;
      const AArgument: string): TAtlasSimilarQuery; static;
  end;

  /// <summary>Logik von TAtlasSimilar für das Hosting.</summary>
  IAtlasSimilar = interface
    /// <summary>Erste gewählte Komponente; -1 ohne Auswahl.</summary>
    ['{0DA21C6F-E5B4-48C7-9E4F-B75959156E1B}']
    function Reference(const AItems: TArray<TAtlasSimilarItem>): Integer;
    /// <summary>Nächste gemeinsame Basisklasse der gewählten Komponenten (bzw. die Klasse des Bezugs allein); '' ohne
    /// gemeinsame.</summary>
    function CommonBase(const AItems: TArray<TAtlasSimilarItem>; AReference: Integer): string;
    /// <summary>Indizes der passenden Komponenten in Formularreihenfolge.</summary>
    function Find(const AItems: TArray<TAtlasSimilarItem>; const AQuery: TAtlasSimilarQuery): TArray<Integer>;
    /// <summary>Werte von AItem für „Gleicher Eigenschaftswert“: ohne Lage, Größe und TabOrder, die bei jeder
    /// Komponente anders sind.</summary>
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
