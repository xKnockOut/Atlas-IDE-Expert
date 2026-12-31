/// <summary>Vertrag des Mausrads im Editor: waagerecht scrollen und beim Ziehen die Markierung mitwachsen
/// lassen.</summary>
/// <remarks>
/// Vertrag des Mausrads im Editor (#3412): Umschalt+Mausrad scrollt waagerecht, Mausrad bei gedrückter linker
/// Maustaste scrollt und lässt die Markierung mitwachsen. Gerechnet wird in Atlas.IDE.Editor.Wheel.Internals.Steps;
/// Atlas.IDE.Editor.Wheel.Providers.Rules stellt das als IAtlasWheelRules für den Editorteil
/// (Atlas.IDE.Editor.Wheel.Hosting.Editor) bereit.</remarks>
unit Atlas.IDE.Editor.Wheel.Contract;

interface

type
  {$SCOPEDENUMS ON}
  /// <summary>Was Atlas mit einer Raste des Mausrads im Editor tut: nichts (der IDE lassen), waagerecht scrollen
  /// oder scrollen und die Markierung mitziehen.</summary>
  TAtlasWheelAction = (None, Horizontal, ExtendSelection);
  {$SCOPEDENUMS OFF}

  /// <summary>Zustand beim Drehen: gedrückte Tasten und Maustaste, dazu die eingeschalteten Funktionen.</summary>
  TAtlasWheelInput = record
    Shift: Boolean;
    Ctrl: Boolean;
    Alt: Boolean;
    LeftButton: Boolean;
    /// <summary>editor.shiftWheelHScroll an.</summary>
    HorizontalEnabled: Boolean;
    /// <summary>editor.selectWhileWheel an.</summary>
    SelectEnabled: Boolean;
  end;

  /// <summary>Rechnungen zum Mausrad; ohne Fenster und ohne Open Tools API.</summary>
  IAtlasWheelRules = interface
    ['{6F0E1C3B-8D52-4E8A-9C41-2B7D5A1E9F36}']
    /// <summary>Was mit der Drehung geschieht.</summary>
    function Action(const AInput: TAtlasWheelInput): TAtlasWheelAction;
    /// <summary>Schritte aus ADelta (wie WM_MOUSEWHEEL, 120 je Raste, positiv = nach oben) bei APerNotch Schritten
    /// je Raste; ARest sammelt Bruchteile feiner Räder und Touchpads und fängt beim Richtungswechsel neu an.
    /// Positiv = nach unten bzw. rechts.</summary>
    function Steps(var ARest: Integer; ADelta, APerNotch: Integer): Integer;
    /// <summary>Neue erste sichtbare Spalte (1-basiert) nach ASteps Zeichen nach rechts.</summary>
    function LeftColumn(ALeft, ASteps: Integer): Integer;
    /// <summary>Neue erste sichtbare Zeile (1-basiert) nach ASteps Zeilen nach unten, höchstens so, dass die letzte
    /// Zeile ALineCount noch oben stehen kann.</summary>
    function TopRow(ATop, ASteps, ALineCount: Integer): Integer;
    /// <summary>Zeilen je Raste aus der Windows-Einstellung; „eine Seite“ (WHEEL_PAGESCROLL) oder unsinnige Werte
    /// werden zu APageLines.</summary>
    function LinesPerNotch(ASystemLines: Cardinal; APageLines: Integer): Integer;
    /// <summary>Zeichen je Raste aus der Windows-Einstellung; 0 oder unsinnige Werte werden zur Vorgabe 3.</summary>
    function CharsPerNotch(ASystemChars: Cardinal): Integer;
  end;

implementation

end.
