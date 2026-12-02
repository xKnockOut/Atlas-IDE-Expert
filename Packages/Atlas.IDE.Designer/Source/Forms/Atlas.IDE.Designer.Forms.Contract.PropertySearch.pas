unit Atlas.IDE.Designer.Forms.Contract.PropertySearch;

// Vertrag zu Atlas.IDE.Designer.Forms.PropertySearch (#3093): Datentypen und die Schnittstelle der Logik, über die
// das Hosting des Features rechnet. Die Logik selbst steht in Root; die Shell reicht sie über die Zugänge
// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
// an das Hosting.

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
    ['{6CD531D8-3075-4FD9-80D8-FEDFA8DE7B21}']
    function ParseQuery(const AText: string): TAtlasPropertyQuery;
    function Search(const AQuery: TAtlasPropertyQuery;
      const AChain: TArray<TArray<TAtlasFormObject>>): TArray<TAtlasPropertyHit>;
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
