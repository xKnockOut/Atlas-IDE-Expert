/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.DesktopSwitch: Datentypen und die Schnittstelle der Logik,
/// über die das Hosting rechnet.</summary>
/// <remarks>
/// Vertrag zu Atlas.IDE.Designer.Forms.Internals.DesktopSwitch (#3093): Datentypen und die Schnittstelle der Logik,
/// über die das Hosting des Features rechnet. Die Logik selbst steht in Internals; die Shell reicht sie über die
/// Zugänge TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic
/// (Atlas.IDE.Designer.Forms.Hosting.*Logic) an das Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.DesktopSwitch;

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
    /// <summary>Aktion „nichts tun“.</summary>
    class function Nothing: TAtlasDesktopAction; static;
  end;

  /// <summary>Logik von TAtlasDesktopLayouts für das Hosting.</summary>
  IAtlasDesktopLayouts = interface
    /// <summary>Echte Layouts aus den Einträgen des Desktop-Auswahlfelds: ohne leere und ohne „&lt;kein&gt;“.</summary>
    ['{ADB9D990-B4D5-4E3A-AE8A-2EACA59E869C}']
    function Usable(const AItems: TArray<string>): TArray<string>;
    /// <summary>Anzeigename in ALayouts zum gespeicherten Namen AStored (Registry Session\DefaultDesktopName). Die
    /// mitgelieferten Layouts stehen dort englisch (Default Layout), das Auswahlfeld zeigt sie in der Sprache der IDE
    /// (Standard-Layout); verglichen wird zuerst genau, dann ohne Leer- und Bindestriche, dann über die bekannten
    /// Übersetzungen. Leer, wenn nichts passt.</summary>
    function DisplayName(const ALayouts: TArray<string>; const AStored: string): string;
    /// <summary>Stelle von AName in ALayouts (ohne Groß-/Kleinschreibung, ohne Leerzeichen an den Enden); -1, wenn
    /// AName fehlt oder leer ist. Die Auswahlliste der Optionsseite wählt damit den gespeicherten Namen.</summary>
    function IndexOf(const ALayouts: TArray<string>; const AName: string): Integer;
  end;

  /// <summary>Entscheidet, wann zwischen Code- und Designer-Desktop umgeschaltet wird (Zustand eines
  /// Umschalters).</summary>
  IAtlasDesktopSwitch = interface
    /// <summary>Alles vergessen (gemerktes Layout, Entprellen, gemeldetes fehlendes Layout).</summary>
    ['{832D9EE6-99A1-4732-975F-89BB68F99410}']
    procedure Reset;
    /// <summary>Ein Takt: was jetzt zu tun ist. Load heißt, die IDE soll Layout laden.</summary>
    function Step(const AOptions: TAtlasDesktopSwitchOptions; const AState: TAtlasDesktopState): TAtlasDesktopAction;
    /// <summary>Erster Teil eines Takts (Entprellen, Ruhe beim Build, Debuggen und Projektladen): Muss jetzt
    /// entschieden werden? Braucht von AState nur View, Ticks, Debugging, ProjectLoading und Building.</summary>
    function Due(const AOptions: TAtlasDesktopSwitchOptions; const AState: TAtlasDesktopState): Boolean;
    /// <summary>Zweiter Teil eines Takts, nur nach Due = True: Laden, Meldung oder nichts. Braucht zusätzlich
    /// CurrentLayout, Layouts und (bei IdeDefault) DefaultLayout.</summary>
    function Decide(const AOptions: TAtlasDesktopSwitchOptions; const AState: TAtlasDesktopState): TAtlasDesktopAction;
    /// <summary>Lesezugriff auf Remembered.</summary>
    function GetRemembered: string;
    /// <summary>Layout, das beim Wechsel in den Designer aktiv war; leer ohne.</summary>
    property Remembered: string read GetRemembered;
  end;

  /// <summary>Legt Desktop-Umschalter an.</summary>
  IAtlasDesktopSwitches = interface
    /// <summary>Neuer Umschalter mit leerem Zustand.</summary>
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
