/// <summary>Datenhaltepunkte als Datentypen, Verträge und Logik für das Hosting.</summary>
/// <remarks>
/// Datenhaltepunkte (#850) als Datentypen und Verträge für Logik und Hosting (#3093). Ausdrücke, Plan und Anzeige der
/// Werte rechnet Atlas.IDE.Debugger.Debug.DataBreakpoint; das Hosting erreicht das über TAtlasDataBreakpointLogic
/// (Atlas.IDE.Debugger.Debug.Hosting.Logic).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.DataBreakpoint;

interface

uses
  System.SysUtils;

const
  /// <summary>Plätze für Datenhaltepunkte (Debugregister des Prozessors).</summary>
  cAtlasDataBreakpointSlots = 4;
  /// <summary>Ausdruck für die Zeigergröße des Programms.</summary>
  cAtlasDataBreakpointPointerSizeExpression = 'SizeOf(Pointer)';

type
  {$SCOPEDENUMS ON}
  /// <summary>Wie die überwachten Bytes als Wert zu lesen sind.</summary>
  TAtlasDataValueKind = (Signed, Unsigned, Boolean, Text, Raw);
  {$SCOPEDENUMS OFF}

  /// <summary>Was ein Hardware-Platz für ein Feld überwacht. Length 0: nichts möglich.</summary>
  TAtlasDataWatchPlan = record
    Address: UInt64;
    Length: Integer;
    /// <summary>Größe des ganzen Felds.</summary>
    Size: Integer;
    /// <summary>Nur der erste Teil des Felds (Length kleiner als Size).</summary>
    Partial: Boolean;
  end;

  /// <summary>Feld oder Variable unter dem Cursor; ACharacter 0-basiert. '' ohne Bezeichner.</summary>
  TAtlasDataExpressionAt = reference to function(const ALine: string; ACharacter: Integer): string;
  /// <summary>Positive ganze Zahl aus dem Ergebnis des Debuggers; False sonst.</summary>
  TAtlasDataTryParseSize = reference to function(const AValue: string; out ASize: Integer): Boolean;
  /// <summary>Plan für ein Feld der Größe ASize an AAddress.</summary>
  TAtlasDataPlanOf = reference to function(AAddress: UInt64; ASize, AMaxLength: Integer): TAtlasDataWatchPlan;
  /// <summary>Wie die Bytes zu lesen sind: AValue ist der Text des Debuggers zu denselben ABytes.</summary>
  TAtlasDataKindOf = reference to function(const AValue: string; const ABytes: TBytes;
    APartial: Boolean): TAtlasDataValueKind;
  /// <summary>Wert der Bytes für die Anzeige nach AKind.</summary>
  TAtlasDataValueText = reference to function(AKind: TAtlasDataValueKind; const ABytes: TBytes): string;
  /// <summary>Unterscheiden sich die Bytes?</summary>
  TAtlasDataChanged = reference to function(const AOld, ANew: TBytes): Boolean;

  /// <summary>Logik der Datenhaltepunkte für das Hosting.</summary>
  TAtlasDataBreakpointLogic = record
    ExpressionAt: TAtlasDataExpressionAt;
    /// <summary>Ausdruck für die Adresse eines Ausdrucks.</summary>
    AddressExpression: TFunc<string, string>;
    /// <summary>Ausdruck für die Größe eines Ausdrucks in Byte.</summary>
    SizeExpression: TFunc<string, string>;
    /// <summary>Ausdruck, der einen String an der Adresse liest.</summary>
    TextExpression: TFunc<UInt64, string>;
    TryParseSize: TAtlasDataTryParseSize;
    /// <summary>Längste Überwachung für die Zeigergröße des Programms.</summary>
    MaxLength: TFunc<Integer, Integer>;
    Plan: TAtlasDataPlanOf;
    /// <summary>Freie Plätze bei so vielen aktiven Datenhaltepunkten.</summary>
    FreeSlots: TFunc<Integer, Integer>;
    KindOf: TAtlasDataKindOf;
    ValueText: TAtlasDataValueText;
    Changed: TAtlasDataChanged;
  end;

implementation

end.
