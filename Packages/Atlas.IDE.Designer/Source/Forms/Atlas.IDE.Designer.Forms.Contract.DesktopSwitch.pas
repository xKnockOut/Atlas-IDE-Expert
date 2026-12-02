unit Atlas.IDE.Designer.Forms.Contract.DesktopSwitch;

// Vertrag zu Atlas.IDE.Designer.Forms.DesktopSwitch (#3093): Datentypen und die Schnittstelle der Logik, über die das
// Hosting des Features rechnet. Die Logik selbst steht in Root; die Shell reicht sie über die Zugänge
// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
// an das Hosting.

interface

type
{$SCOPEDENUMS ON}
  TAtlasDesktopView = (Unknown, Code, Designer);
  TAtlasDesktopReturn = (Previous, IdeDefault);
  TAtlasDesktopActionKind = (None, Load, Missing);
{$SCOPEDENUMS OFF}

  TAtlasDesktopSwitchOptions = record
    Enabled: Boolean;
    /// <summary>Name des Layouts für den Designer; leer = Funktion ohne Wirkung.</summary>
    DesignerLayout: string;
    ReturnTo: TAtlasDesktopReturn;
    SkipWhileDebugging: Boolean;
    /// <summary>So lange (ms) muss eine Ansicht stehen bleiben, bevor umgeschaltet wird.</summary>
    Delay: Integer;
    /// <summary>Vorgaben: aus, zurück zum vorherigen Layout, nicht beim Debuggen, 300 ms.</summary>
    class function Defaults: TAtlasDesktopSwitchOptions; static;
  end;

  /// <summary>Was die IDE gerade zeigt, je Takt erhoben.</summary>
  TAtlasDesktopState = record
    View: TAtlasDesktopView;
    /// <summary>Zeitpunkt in ms (fortlaufender Zähler).</summary>
    Ticks: UInt64;
    Debugging: Boolean;
    ProjectLoading: Boolean;
    /// <summary>Die IDE übersetzt gerade (oder ihre Ruhezeit danach läuft noch); die Felder dahinter bleiben dann
    /// leer.</summary>
    Building: Boolean;
    /// <summary>Aktives Layout der IDE; leer, wenn unbekannt.</summary>
    CurrentLayout: string;
    /// <summary>Standard-Layout der IDE (Desktop und Layout › Standard); leer, wenn unbekannt.</summary>
    DefaultLayout: string;
    /// <summary>Vorhandene Layouts.</summary>
    Layouts: TArray<string>;
  end;

  TAtlasDesktopAction = record
    Kind: TAtlasDesktopActionKind;
    /// <summary>Zu ladendes bzw. fehlendes Layout.</summary>
    Layout: string;
    /// <summary>True beim Wechsel in den Designer (danach bekommt der Designer den Fokus zurück).</summary>
    ToDesigner: Boolean;
    class function Nothing: TAtlasDesktopAction; static;
  end;

  /// <summary>Logik von TAtlasDesktopLayouts für das Hosting.</summary>
  IAtlasDesktopLayouts = interface
    ['{ADB9D990-B4D5-4E3A-AE8A-2EACA59E869C}']
    function Usable(const AItems: TArray<string>): TArray<string>;
    function DisplayName(const ALayouts: TArray<string>; const AStored: string): string;
  end;

  /// <summary>Entscheidet, wann zwischen Code- und Designer-Desktop umgeschaltet wird (Zustand eines
  /// Umschalters).</summary>
  IAtlasDesktopSwitch = interface
    ['{832D9EE6-99A1-4732-975F-89BB68F99410}']
    procedure Reset;
    function Step(const AOptions: TAtlasDesktopSwitchOptions; const AState: TAtlasDesktopState): TAtlasDesktopAction;
    function Due(const AOptions: TAtlasDesktopSwitchOptions; const AState: TAtlasDesktopState): Boolean;
    function Decide(const AOptions: TAtlasDesktopSwitchOptions; const AState: TAtlasDesktopState): TAtlasDesktopAction;
    function GetRemembered: string;
    property Remembered: string read GetRemembered;
  end;

  /// <summary>Legt Desktop-Umschalter an.</summary>
  IAtlasDesktopSwitches = interface
    ['{B7BCEA54-D517-446D-BB24-135140F3B29B}']
    function New: IAtlasDesktopSwitch;
  end;

implementation

uses
  System.SysUtils;

const
  /// <summary>Vorgabe für das Entprellen in ms.</summary>
  cDefaultDelay = 300;


{ TAtlasDesktopSwitchOptions }

class function TAtlasDesktopSwitchOptions.Defaults: TAtlasDesktopSwitchOptions;
begin
  Result := Default(TAtlasDesktopSwitchOptions);
  Result.ReturnTo := TAtlasDesktopReturn.Previous;
  Result.SkipWhileDebugging := True;
  Result.Delay := cDefaultDelay;
end;

{ TAtlasDesktopAction }

class function TAtlasDesktopAction.Nothing: TAtlasDesktopAction;
begin
  Result := Default(TAtlasDesktopAction);
  Result.Kind := TAtlasDesktopActionKind.None;
end;

end.
