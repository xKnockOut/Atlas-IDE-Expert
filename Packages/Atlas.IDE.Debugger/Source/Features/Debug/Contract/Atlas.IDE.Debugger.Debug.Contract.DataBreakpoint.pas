/// <summary>Datenhaltepunkte als Datentypen, Verträge und Logik für das Hosting (#584, #3093).</summary>
/// <remarks>
/// Ausdrücke, Plan und Anzeige der Werte rechnet Atlas.IDE.Debugger.Debug.Internals.DataBreakpoint; das Hosting
/// erreicht das über IAtlasDataBreakpointLogic (Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.DataBreakpoint;

interface

uses
  System.SysUtils;

const
  /// <summary>Plätze für Datenhaltepunkte (Debugregister des Prozessors).</summary>
  cAtlasDataBreakpointSlots = 4;
  /// <summary>Ausdruck für die Zeigergröße des Programms.</summary>
  cAtlasDataBreakpointPointerSizeExpression = 'SizeOf(Pointer)';
  /// <summary>Länge der Zeichengröße im Kopf eines Strings (IAtlasDataBreakpointLogic.ElementSizeAddress).</summary>
  cAtlasDataBreakpointElementSizeBytes = 2;

type
  {$SCOPEDENUMS ON}
  /// <summary>Wie die überwachten Bytes als Wert zu lesen sind. Text: Zeiger auf einen String (string, AnsiString,
  /// WideString); Character: Char oder AnsiChar; ShortText: ShortString, die Zeichen stehen im Feld selbst (#4573).
  /// </summary>
  TAtlasDataValueKind = (Signed, Unsigned, Boolean, Text, Raw, Character, ShortText);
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

  /// <summary>Logik der Datenhaltepunkte für das Hosting.</summary>
  IAtlasDataBreakpointLogic = interface
    ['{3E9FB04F-C0BE-4E51-8493-01E946D77ACC}']
    /// <summary>Feld oder Variable unter dem Cursor; ACharacter 0-basiert. '' ohne Bezeichner.</summary>
    function ExpressionAt(const ALine: string; ACharacter: Integer): string;
    /// <summary>Ausdruck für die Adresse eines Ausdrucks.</summary>
    function AddressExpression(AValue: string): string;
    /// <summary>Ausdruck für die Größe eines Ausdrucks in Byte.</summary>
    function SizeExpression(AValue: string): string;
    /// <summary>Adresse der Zeichengröße im Kopf des Strings, auf den ABytes (Text) zeigen; 0 ohne.</summary>
    function ElementSizeAddress(const ABytes: TBytes): UInt64;
    /// <summary>Ausdruck, der den Wert der Art AKind an AAddress liest; AElementSize: die Bytes an
    /// ElementSizeAddress, nil = unbekannt. '' für Arten, die ValueText aus den Bytes liest.</summary>
    function TextExpression(AKind: TAtlasDataValueKind; AAddress: UInt64; const AElementSize: TBytes): string;
    /// <summary>Positive ganze Zahl aus dem Ergebnis des Debuggers; False sonst.</summary>
    function TryParseSize(const AValue: string; out ASize: Integer): Boolean;
    /// <summary>Längste Überwachung für die Zeigergröße des Programms.</summary>
    function MaxLength(AValue: Integer): Integer;
    /// <summary>Plan für ein Feld der Größe ASize an AAddress.</summary>
    function Plan(AAddress: UInt64; ASize, AMaxLength: Integer): TAtlasDataWatchPlan;
    /// <summary>Freie Plätze bei so vielen aktiven Datenhaltepunkten.</summary>
    function FreeSlots(AValue: Integer): Integer;
    /// <summary>Wie die Bytes zu lesen sind: AValue ist der Text des Debuggers zu denselben ABytes.</summary>
    function KindOf(const AValue: string; const ABytes: TBytes; APartial: Boolean): TAtlasDataValueKind;
    /// <summary>Wert der Bytes für die Anzeige nach AKind; '' für Text und ShortText (TextExpression).</summary>
    function ValueText(AKind: TAtlasDataValueKind; const ABytes: TBytes): string;
    /// <summary>Unterscheiden sich die Bytes?</summary>
    function Changed(const AOld, ANew: TBytes): Boolean;
  end;

implementation

end.
