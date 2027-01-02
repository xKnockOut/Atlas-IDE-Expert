/// <summary>Vertrag der Eingabemaske „Signatur ändern“: Zeilen, Fehlerarten und das Modell.</summary>
/// <remarks>
/// Der Dialog (#100, Hosting) arbeitet nur über IAtlasSignatureModel; umgesetzt ist es ohne VCL in
/// TAtlasSignatureModel (Internals).</remarks>
unit Atlas.IDE.Editor.Refactoring.Contract.Signature;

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
    /// <summary>Neuer Parameter ohne Stelle in der alten Liste?</summary>
    function IsNew: Boolean;
  end;

  /// <summary>Neue Parameterliste einer Routine, wie sie der Dialog bearbeitet. Nur im Hauptthread.</summary>
  IAtlasSignatureModel = interface
    ['{6E0B4C1F-3A52-4F8B-9C61-2D7E5A8B0F14}']
    /// <summary>Name der Routine.</summary>
    function GetName: string;
    /// <summary>Zeile AIndex der neuen Parameterliste.</summary>
    function GetRow(AIndex: Integer): TAtlasSignatureRow;
    /// <summary>Zahl der Parameter.</summary>
    function GetCount: Integer;
    /// <summary>Neue Parameter als Überladung?</summary>
    function GetUseOverload: Boolean;
    /// <summary>Neue Parameter als Überladung (True) oder alle Aufrufer ändern.</summary>
    procedure SetUseOverload(AValue: Boolean);
    /// <summary>False bei Interface-Methoden und gebundenen Handlern.</summary>
    function GetOverloadPossible: Boolean;
    /// <summary>Überladung virtueller Methoden ebenfalls virtual?</summary>
    function GetVirtualOverload: Boolean;
    /// <summary>Überladung virtueller Methoden ebenfalls virtual setzen.</summary>
    procedure SetVirtualOverload(AValue: Boolean);
    /// <summary>Neuer Parameter hinter AIndex (-1 = am Anfang); Index der neuen Zeile.</summary>
    function Add(AIndex: Integer; const AName, ATypeName, AModifier, AValue: string): Integer;
    /// <summary>Freier Name für einen neuen Parameter: APrefix mit der ersten Nummer ab Count + 1, die noch keiner
    /// trägt.</summary>
    function NewName(const APrefix: string): string;
    /// <summary>Parameter AIndex entfernen.</summary>
    procedure Remove(AIndex: Integer);
    /// <summary>Um ADelta Stellen verschieben; False am Rand.</summary>
    function MoveRow(AIndex, ADelta: Integer): Boolean;
    /// <summary>Parameter AIndex in AName umbenennen.</summary>
    procedure Rename(AIndex: Integer; const AName: string);
    /// <summary>Typ, Modifizierer und Wert; nur bei neuen Parametern.</summary>
    procedure Change(AIndex: Integer; const ATypeName, AModifier, AValue: string);
    /// <summary>Wie die Deklaration danach aussieht, ohne Standardwerte neuer Parameter.</summary>
    function Preview: string;
    /// <summary>Erster Fehler; AName: betroffener Parameter.</summary>
    function Validate(out AName: string): TAtlasSignatureProblem; overload;
    /// <summary>Erster Fehler, ohne den betroffenen Parameter.</summary>
    function Validate: TAtlasSignatureProblem; overload;
    /// <summary>Hat sich etwas geändert?</summary>
    function Changed: Boolean;
    /// <summary>Hinweise zur Routine (fester Ereignistyp, Warnungen des Servers), je eine Zeile; '' ohne.</summary>
    function Notes: string;
    /// <summary>Name der Routine.</summary>
    property Name: string read GetName;
    /// <summary>Zeile AIndex der neuen Parameterliste.</summary>
    property Rows[AIndex: Integer]: TAtlasSignatureRow read GetRow; default;
    /// <summary>Zahl der Parameter.</summary>
    property Count: Integer read GetCount;
    /// <summary>Neue Parameter als Überladung (True) oder alle Aufrufer ändern.</summary>
    property UseOverload: Boolean read GetUseOverload write SetUseOverload;
    /// <summary>False bei Interface-Methoden und gebundenen Handlern.</summary>
    property OverloadPossible: Boolean read GetOverloadPossible;
    /// <summary>Überladung virtueller Methoden ebenfalls virtual?</summary>
    property VirtualOverload: Boolean read GetVirtualOverload write SetVirtualOverload;
  end;

implementation

{ TAtlasSignatureRow }

function TAtlasSignatureRow.IsNew: Boolean;
begin
  Result := Origin < 0;
end;

end.
