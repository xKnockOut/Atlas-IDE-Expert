unit Atlas.IDE.Editor.Refactoring.Contract.Signature;

// Vertrag der Eingabemaske „Signatur ändern“ (#100): Zeilen, Fehlerarten und das Modell als Interface. Der Dialog
// (Hosting) arbeitet nur über IAtlasSignatureModel; die Umsetzung ohne VCL ist TAtlasSignatureModel (Root).

interface

type
  {$SCOPEDENUMS ON}
  /// <summary>Erster Fehler der neuen Liste.</summary>
  TAtlasSignatureProblem = (None, BadName, Duplicate, MissingType, MissingValue, AfterDefault, TypesFixed);
  {$SCOPEDENUMS OFF}

  TAtlasSignatureRow = record
    /// <summary>Stelle in der alten Liste; -1 = neu.</summary>
    Origin: Integer;
    Name: string;
    TypeName: string;
    Modifier: string;
    /// <summary>Standardwert aus der alten Deklaration; neue Parameter haben keinen.</summary>
    DefaultValue: string;
    /// <summary>Neue Parameter: Wert für die bisherigen Aufrufer.</summary>
    Value: string;
    function IsNew: Boolean;
  end;

  /// <summary>Neue Parameterliste einer Routine, wie sie der Dialog bearbeitet. Nur im Hauptthread.</summary>
  IAtlasSignatureModel = interface
    ['{6E0B4C1F-3A52-4F8B-9C61-2D7E5A8B0F14}']
    function GetName: string;
    function GetRow(AIndex: Integer): TAtlasSignatureRow;
    function GetCount: Integer;
    function GetUseOverload: Boolean;
    procedure SetUseOverload(AValue: Boolean);
    function GetOverloadPossible: Boolean;
    function GetVirtualOverload: Boolean;
    procedure SetVirtualOverload(AValue: Boolean);
    /// <summary>Neuer Parameter hinter AIndex (-1 = am Anfang); Index der neuen Zeile.</summary>
    function Add(AIndex: Integer; const AName, ATypeName, AModifier, AValue: string): Integer;
    procedure Remove(AIndex: Integer);
    /// <summary>Um ADelta Stellen verschieben; False am Rand.</summary>
    function MoveRow(AIndex, ADelta: Integer): Boolean;
    procedure Rename(AIndex: Integer; const AName: string);
    /// <summary>Typ, Modifizierer und Wert; nur bei neuen Parametern.</summary>
    procedure Change(AIndex: Integer; const ATypeName, AModifier, AValue: string);
    /// <summary>Wie die Deklaration danach aussieht, ohne Standardwerte neuer Parameter.</summary>
    function Preview: string;
    /// <summary>Erster Fehler; AName: betroffener Parameter.</summary>
    function Validate(out AName: string): TAtlasSignatureProblem; overload;
    function Validate: TAtlasSignatureProblem; overload;
    /// <summary>Hat sich etwas geändert?</summary>
    function Changed: Boolean;
    /// <summary>Hinweise zur Routine (fester Ereignistyp, Warnungen des Servers), je eine Zeile; '' ohne.</summary>
    function Notes: string;
    property Name: string read GetName;
    property Rows[AIndex: Integer]: TAtlasSignatureRow read GetRow; default;
    property Count: Integer read GetCount;
    /// <summary>Neue Parameter als Überladung (True) oder alle Aufrufer ändern.</summary>
    property UseOverload: Boolean read GetUseOverload write SetUseOverload;
    /// <summary>False bei Interface-Methoden und gebundenen Handlern.</summary>
    property OverloadPossible: Boolean read GetOverloadPossible;
    property VirtualOverload: Boolean read GetVirtualOverload write SetVirtualOverload;
  end;

implementation

{ TAtlasSignatureRow }

function TAtlasSignatureRow.IsNew: Boolean;
begin
  Result := Origin < 0;
end;

end.
