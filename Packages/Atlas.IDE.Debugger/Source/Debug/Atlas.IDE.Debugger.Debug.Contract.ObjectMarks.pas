unit Atlas.IDE.Debugger.Debug.Contract.ObjectMarks;

// Markierte Objekte beim Debuggen (#839) als Vertrag zwischen Logik und Hosting (#3093): Markierung, Leser für den
// Speicher und IAtlasObjectMarks. Umgesetzt in Atlas.IDE.Debugger.Debug.ObjectMarks; das Hosting erreicht diese
// Logik über TAtlasDebugObjectMarksLogic (Atlas.IDE.Debugger.Debug.Hosting.Logic).

interface

uses
  System.SysUtils;

const
  /// <summary>Anzahl der Farben einer Markierung.</summary>
  cAtlasObjectMarkColorCount = 8;
  /// <summary>Zeigergröße eines Win32- bzw. Win64-Programms.</summary>
  cAtlasObjectPointerSize32 = 4;
  cAtlasObjectPointerSize64 = 8;
  /// <summary>Ausdruck für die Adresse eines Objekts (%s: der Ausdruck).</summary>
  cAtlasObjectAddressExpression = 'Pointer(%s)';

type
  /// <summary>ACount Bytes ab AAddress aus dem angehaltenen Programm; False, wenn die Adresse nicht lesbar ist.
  /// </summary>
  TAtlasMemoryReader = reference to function(AAddress: UInt64; ACount: Integer; out ABytes: TBytes): Boolean;

  TAtlasObjectMark = record
    Address: UInt64;
    Caption: string;
    /// <summary>Klasse beim Markieren; '' wenn sie sich nicht lesen ließ.</summary>
    TypeName: string;
    /// <summary>Farbe 0 bis cAtlasObjectMarkColorCount - 1.</summary>
    Color: Integer;
    /// <summary>Ausdruck, unter dem das Objekt zuletzt zu sehen war.</summary>
    LastExpression: string;
    /// <summary>„Kunden.pas:42“ des Halts, an dem es zuletzt zu sehen war.</summary>
    LastPlace: string;
    /// <summary>An der Adresse steht inzwischen eine andere Klasse.</summary>
    Freed: Boolean;
  end;

  /// <summary>Tabelle Adresse → Etikett der laufenden Debug-Sitzung.</summary>
  IAtlasObjectMarks = interface
    ['{D1225A71-D565-4D70-A370-58B408C849F1}']
    /// <summary>AAddress mit ACaption markieren; schon markiert: Etikett und Klasse neu, Farbe bleibt.
    /// False für Adresse 0 oder leeres Etikett.</summary>
    function Mark(AAddress: UInt64; const ACaption, ATypeName, AExpression, APlace: string): Boolean;
    /// <summary>True, wenn es die Markierung gab.</summary>
    function Remove(AAddress: UInt64): Boolean;
    /// <summary>Farbe wechseln: AColor modulo cAtlasObjectMarkColorCount. True, wenn es die Markierung gibt.
    /// </summary>
    function SetColor(AAddress: UInt64; AColor: Integer): Boolean;
    /// <summary>Nicht freigegebene Markierung zu AAddress.</summary>
    function Find(AAddress: UInt64; out AMark: TAtlasObjectMark): Boolean;
    /// <summary>Etikett zu AAddress; '' ohne Markierung oder vermutlich freigegeben.</summary>
    function CaptionOf(AAddress: UInt64): string;
    /// <summary>Objekt unter AExpression an APlace gesehen. True, wenn sich etwas geändert hat.</summary>
    function Seen(AAddress: UInt64; const AExpression, APlace: string): Boolean;
    /// <summary>Beim Halt: An AAddress steht ATypeName ('' = nicht lesbar, dann bleibt alles). Eine andere Klasse
    /// als beim Markieren macht die Markierung zu „vermutlich freigegeben“. True, wenn sich das geändert hat.
    /// </summary>
    function Check(AAddress: UInt64; const ATypeName: string): Boolean;
    /// <summary>Alle Markierungen in der Reihenfolge des Markierens.</summary>
    function Items: TArray<TAtlasObjectMark>;
    function Count: Integer;
    procedure Clear;
  end;

  /// <summary>Neue, leere Tabelle.</summary>
  TAtlasObjectMarksFactory = reference to function: IAtlasObjectMarks;
  /// <summary>Etikett zum Vorschlagen aus Klasse und Namensfeld („TKunde“, „'Meier'“ → „Kunde Meier“).</summary>
  TAtlasObjectSuggest = reference to function(const ATypeName, ANameValue: string): string;
  /// <summary>Sieht der Wert aus wie ein Objekt, dessen Adresse sich lohnt?</summary>
  TAtlasObjectLooksLike = reference to function(const AValueText: string): Boolean;
  /// <summary>AValue mit dem Etikett nach AFormat (%0:s Wert, %1:s Etikett); ohne Etikett AValue.</summary>
  TAtlasObjectDecorate = reference to function(const AValue, ACaption, AFormat: string): string;
  /// <summary>Klassenname des Objekts an AAddress aus seiner VMT; '' wenn nicht lesbar.</summary>
  TAtlasObjectReadClassName = reference to function(AAddress: UInt64; APointerSize: Integer;
    const ARead: TAtlasMemoryReader): string;
  /// <summary>„Kunden.pas:42“ (ALine ab 1); ohne Datei ''.</summary>
  TAtlasObjectPlaceText = reference to function(const AFileName: string; ALine: Integer): string;
  /// <summary>Adresse aus dem Ergebnis des Debuggers; False für nil, 0 und alles andere.</summary>
  TAtlasObjectParseAddress = reference to function(const AValue: string; out AAddress: UInt64): Boolean;
  /// <summary>„$0A3F1C20“: mindestens acht Stellen, groß.</summary>
  TAtlasObjectAddressText = reference to function(AAddress: UInt64): string;

  /// <summary>Logik der markierten Objekte für das Hosting.</summary>
  TAtlasDebugObjectMarksLogic = record
    NewMarks: TAtlasObjectMarksFactory;
    Suggest: TAtlasObjectSuggest;
    LooksLikeObject: TAtlasObjectLooksLike;
    Decorate: TAtlasObjectDecorate;
    ReadClassName: TAtlasObjectReadClassName;
    PlaceText: TAtlasObjectPlaceText;
    TryParseAddress: TAtlasObjectParseAddress;
    AddressText: TAtlasObjectAddressText;
  end;

implementation

end.
