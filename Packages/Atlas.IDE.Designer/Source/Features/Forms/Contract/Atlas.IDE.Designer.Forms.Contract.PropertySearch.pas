/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.PropertySearch: Datentypen und die Schnittstelle der Logik,
/// über die das Hosting rechnet.</summary>
/// <remarks>
/// Vertrag zu Atlas.IDE.Designer.Forms.Internals.PropertySearch (#3093): Datentypen und die Schnittstelle der Logik,
/// über die das Hosting des Features rechnet. Die Logik selbst steht in Internals; die Shell reicht sie über die
/// Zugänge TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic
/// (Atlas.IDE.Designer.Forms.Hosting.*Logic) an das Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.PropertySearch;

interface

uses
  Atlas.IDE.Designer.Forms.Contract.FormModel;

type
{$SCOPEDENUMS ON}
  TAtlasPropertyOp = (Equals, NotEquals, Contains, IsSet, NotSet);
{$SCOPEDENUMS OFF}

  TAtlasPropertyCondition = record
    /// <summary>Pfad wie in der .dfm („Font.Name“); '' = die Klasse.</summary>
    Path: string;
    Op: TAtlasPropertyOp;
    /// <summary>Vergleichswert als Text (Strings ohne Hochkommas).</summary>
    Value: string;
  end;

  TAtlasPropertyQuery = record
    Conditions: TArray<TAtlasPropertyCondition>;
    /// <summary>Teil, der sich nicht lesen ließ; '' bei Erfolg.</summary>
    Invalid: string;
    /// <summary>Ist die Abfrage lesbar und hat mindestens eine Bedingung?</summary>
    function Valid: Boolean;
  end;

  TAtlasPropertyHit = record
    Component: string;
    TypeName: string;
    /// <summary>Gefundene Werte („Font.Name = 'Tahoma'“), mit „; “ getrennt.</summary>
    Found: string;
    /// <summary>Mindestens ein Wert kommt aus einem Vorfahrformular.</summary>
    FromAncestor: Boolean;
  end;

  /// <summary>Logik von TAtlasPropertySearch für das Hosting.</summary>
  IAtlasPropertySearch = interface
    /// <summary>Abfrage aus dem Text des Suchfelds; Invalid nennt den Teil, der sich nicht lesen ließ.</summary>
    ['{6CD531D8-3075-4FD9-80D8-FEDFA8DE7B21}']
    function ParseQuery(const AText: string): TAtlasPropertyQuery;
    /// <summary>Treffer in einem Formular; AChain[0] ist das Formular, danach seine Vorfahren
    /// (Formularmodell).</summary>
    function Search(const AQuery: TAtlasPropertyQuery;
      const AChain: TArray<TArray<TAtlasFormObject>>): TArray<TAtlasPropertyHit>;
    /// <summary>Vorfahrklasse von AClassName im Quelltext AUnitText („TfrmA = class(TfrmBasis)“); '' ohne.</summary>
    function AncestorOf(const AUnitText, AClassName: string): string;
  end;

implementation

uses
  System.SysUtils;


{ TAtlasPropertyQuery }

function TAtlasPropertyQuery.Valid: Boolean;
begin
  Result := (Invalid = '') and (Length(Conditions) > 0);
end;

end.
