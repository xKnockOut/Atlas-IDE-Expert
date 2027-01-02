/// <summary>Absturzsicherheit: geschützte Einstiegspunkte, Sicherung je Feature und Quelle, rotierendes
/// Protokoll.</summary>
/// <remarks>
/// Absturzsicherheit (#493), Teil ohne Windows und Open Tools API:
/// - TAtlasGuard.Run: jeder Einstiegspunkt aus der IDE (Timer, Notifier,
///   Zeichnen, Tasten) läuft hierüber. Exceptions verlassen Atlas nie in
///   Richtung IDE; sie werden protokolliert und dem Feature angerechnet.
/// - Sicherung: 3 Fehler eines Features innerhalb von 5 Minuten schalten nur
///   dieses Feature ab (Run tut dann nichts mehr), mit einer Warnung über
///   OnWarning und OnTripped (Eintrag in der Benachrichtigungszentrale).
///   Wieder einschalten über Reset (Menü Atlas).
/// - Ein Feature je sichtbarer Funktion: Eine gemeinsame Sicherung für viele
///   Units würde bei einem Zeichenfehler der Minimap auch Gliederung,
///   Brotkrumen und Sticky Scroll abschalten. EditorCommands gilt nur für
///   ausdrücklich aufgerufene Editorbefehle.
/// - Derselbe Fehler (Klasse und Stelle) eines Features innerhalb von cRepeatMs
///   nach dem zuletzt gezählten zählt nicht erneut und steht nicht einzeln im
///   Protokoll: Ein Zeichendurchlauf meldet einen Fehler sonst für jede Zeile
///   und löste die Sicherung in einer Millisekunde aus. Die nächste gezählte
///   Zeile nennt, wie oft er seit der letzten Meldung übergangen wurde.
/// - Sicherung je Quelle (Provider): ReportProvider zählt Fehler einer
///   einzelnen Datenquelle, etwa der Vervollständigung vom Server; nach 3
///   Fehlern in 5 Minuten fällt nur diese Quelle aus, die übrigen laufen weiter.
/// - Langsame Quelle: Eine Zeitüberschreitung ist kein Fehler und zählt nicht
///   zur Sicherung (sonst schaltete ein beschäftigter Rechner Quellen ab).
///   ReportProviderSlow schreibt je Quelle höchstens eine Zeile je
///   cSlowLogSeconds mit der Zahl der übergangenen Meldungen.
/// - Zeitmessung (Diagnose-Fenster, Reiter „Hauptthread“): Ist Timing gesetzt,
///   meldet Run Beginn und Ende jedes Aufrufs, ReportProviderSlow jede langsame
///   Quelle. Ohne Diagnosemodus ist Timing nil, und Run prüft nur dieses Feld.
///   Timing ist eine abstrakte Klasse, damit diese Unit den Rekorder
///   (Atlas.Plugin.Diagnostics.PluginTimings) nicht kennen muss.
/// - RunIde: Arbeit der IDE innerhalb eines Atlas-Aufrufs (Projekt öffnen).
///   Ihre Zeit zählt wie ein modaler Dialog nicht als Zeit von Atlas; sonst
///   stünde das Projektladen als Zeit der Willkommensseite da (#1987).
///   Exceptions laufen unverändert zum äußeren Run.
/// - Laufende Funktion für den Einfrier-Wächter (#1988): Run meldet das
///   Feature, RunIde die Arbeit der IDE an TAtlasRunningFeature.
///   CurrentFeatureName liest daraus den Namen, auch aus dem Wächter-Thread;
///   so nennt ein Hänger auch Einstiegspunkte ohne TAtlasActivity.Scope
///   (Zeichnen, Timer, Notifier) statt „ohne Atlas“.
/// - Disable schaltet ein Feature wie die Sicherung ab, auf Wunsch aus dem
///   Diagnose-Fenster; wieder an wie nach der Sicherung (Menü Atlas). Die
///   Hänger-Sicherung (#4009) schaltet über Fuse.Trip ab.
/// - TAtlasRotatingLog: Protokoll unter %LOCALAPPDATA%\Atlas\Logs, höchstens
///   5 Dateien à 1 MB. Jede Fehlerzeile nennt Atlas-Version, Feature bzw.
///   Quelle, Fehlerklasse, Meldung (eine Zeile, gekürzt) und den Stack-Trace;
///   nie Quelltext aus dem Editor. Den Stack-Trace liefert Exception.StackTrace
///   (falls ein Anbieter installiert ist), sonst der Haken StackOf
///   (Atlas.Plugin.Diagnostics.StackCapture: Mitschnitt beim Auslösen).
/// - Schreibfehler des Protokolls: Ein Fehler beim Rotieren darf das Anhängen
///   nicht verhindern, und kein Fehler darf still verschwinden. Ein
///   benannter Mutex je Ordner sperrt Rotieren und Schreiben über alle IDE-Prozesse
///   (die IDE des Benutzers und eine Bau-IDE teilen den Ordner;
///   ohne Sperre öffneten zwei Schreiber dieselbe Datei exklusiv). Scheitert
///   das Rotieren, wird trotzdem angehängt und der Grund einmal vermerkt.
///   Scheitert das Anhängen, zählt Add die verlorenen Zeilen, meldet den
///   ersten Fehler (und jeden neuen Grund) über OnError und schreibt beim
///   nächsten Gelingen eine Zeile über die Lücke.
/// - Anonym (#1478): Jede Zeile läuft vor dem Schreiben durch
///   TAtlasLogRedactor (Atlas.Plugin.Diagnostics.LogRedaction). Namen, Pfade und
///   fremder Text sind an der Stelle gekennzeichnet, an der die Zeile entsteht
///   (Atlas.Text.LogMarks); die Meldung einer Exception kennzeichnet ErrorText
///   bzw. ErrorLine. Klarnamen nur mit diagnostics.log.names (Redactor.Names).
///   Warnungen an die Oberfläche gehen ohne Kennzeichen im Klartext.
/// - Befehle des Benutzers (TAtlasCommandScope): Für Hintergrundfunktionen ist
///   Schweigen richtig, ein Fehler beim Zeichnen soll die IDE nicht mit Meldungen
///   fluten. Ein Befehl, den der Benutzer gerade ausgelöst hat (Menü, Palette,
///   Taste, Antwort des Servers darauf), darf dagegen nicht still scheitern: Sein
///   erster Fehler und ein Aufruf unter einer abgeschalteten Funktion stehen
///   sofort in der Meldungsansicht. Die Verteiler setzen den Merker; kein
///   Aufrufer von Run muss sein Ergebnis auswerten. Die Zählung bleibt gleich.
/// </remarks>
unit Atlas.Plugin.Diagnostics.Guard;

interface

uses
  System.SysUtils,
  System.SyncObjs,
  System.Generics.Collections,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.LogRedaction;

type
  /// <summary>Funktion, der Fehler angerechnet werden (Atlas.Plugin.Diagnostics.Contract).</summary>
  TAtlasFeature = Atlas.Plugin.Diagnostics.Contract.TAtlasFeature;
  TAtlasFeatures = Atlas.Plugin.Diagnostics.Contract.TAtlasFeatures;

  /// <summary>Protokoll gestört: Grund des Schreibfehlers; '' = schreibt wieder.</summary>
  TAtlasLogError = reference to procedure(const AMessage: string);

  TAtlasRotatingLog = class
  private
    FFolder: string;
    FMaxBytes: Int64;
    FMaxFiles: Integer;
    FLock: TCriticalSection;
    /// <summary>Seit dem letzten gelungenen Schreiben verlorene Zeilen.</summary>
    FFailed: Integer;
    /// <summary>Verlorene Zeilen seit dem Start.</summary>
    FLost: Integer;
    FLastError: string;
    FRotateError: string;
    FOnError: TAtlasLogError;
    FRedactor: TAtlasLogRedactor;
    /// <summary>atlas.log zu atlas.1.log usw. weiterreichen; die älteste Datei fällt weg.</summary>
    procedure Rotate;
    /// <summary>Rotiert eine volle Datei; Zeile über ein gescheitertes Rotieren oder ''.</summary>
    function RotateIfFull(const AStamp: string): string;
    /// <summary>Schreibt ALine samt ausstehender Meldungen; die Sperre hält der Aufrufer.</summary>
    procedure WriteLocked(const ALine: string);
    /// <summary>ALine an atlas.log anhängen, über Prozesse hinweg gesperrt; Ergebnis: Fehlertext oder ''.</summary>
    function AppendLine(const ALine: string): string;
    function Clean(const AText: string): string;
  public
    /// <summary>So lange wartet Add auf einen anderen Prozess, der gerade schreibt; danach schreibt es trotzdem.
    /// </summary>
    const cLockTimeoutMs = 2000;
    /// <summary>Protokoll in AFolder, je Datei höchstens AMaxBytes, höchstens AMaxFiles Dateien.</summary>
    constructor Create(const AFolder: string; AMaxBytes: Int64; AMaxFiles: Integer); overload;
    /// <summary>Wie oben mit AMaxFiles = 5.</summary>
    constructor Create(const AFolder: string; AMaxBytes: Int64); overload;
    /// <summary>Wie oben mit AMaxBytes = 1 MB und AMaxFiles = 5.</summary>
    constructor Create(const AFolder: string); overload;
    destructor Destroy; override;
    /// <summary>Zeile mit Zeitstempel anhängen. Wirft nie; ein Schreibfehler zählt die Zeile als verloren und meldet
    /// sich über OnError.</summary>
    procedure Add(const AText: string);
    /// <summary>Name des benannten Mutex für AFolder (Groß-/Kleinschreibung und Schlussstrich egal).</summary>
    class function MutexName(const AFolder: string): string; static;
    /// <summary>Aktuelle Datei (atlas.log); ältere heißen atlas.1.log … atlas.4.log.</summary>
    function FileName: string;
    /// <summary>Ordner der Protokolldateien (Tests stellen ihn um).</summary>
    property Folder: string read FFolder write FFolder;
    /// <summary>Seit dem Start verlorene Zeilen.</summary>
    property Lost: Integer read FLost;
    /// <summary>Grund des letzten Schreibfehlers; '' = das letzte Schreiben gelang.</summary>
    property LastError: string read FLastError;
    /// <summary>Erster Schreibfehler nach einem gelungenen Schreiben und jeder neue Grund; '' sobald wieder
    /// geschrieben wird. Läuft außerhalb der Sperren im Thread des Schreibers und darf selbst protokollieren.
    /// </summary>
    property OnError: TAtlasLogError read FOnError write FOnError;
    /// <summary>%LOCALAPPDATA%\Atlas\Logs.</summary>
    class function DefaultFolder: string; static;
    /// <summary>Anonymisiert jede Zeile vor dem Schreiben (#1478); gehört dem Protokoll.</summary>
    property Redactor: TAtlasLogRedactor read FRedactor;
  end;

  TAtlasFuse = class
  public const
    cLimit = 3;
    cWindowMinutes = 5;
    /// <summary>Derselbe Fehler eines Features so kurz nach dem zuletzt gezählten zählt nicht erneut.</summary>
    cRepeatMs = 1000;
    /// <summary>Langsame Quelle: höchstens eine Protokollzeile je Quelle in diesem Abstand.</summary>
    cSlowLogSeconds = 60;
  private
    FFailures: array[TAtlasFeature] of TArray<TDateTime>;
    // Zuletzt gezählter Fehler je Feature (Schlüssel, Zeit) und übergangene Wiederholungen seitdem.
    FLastKey: array[TAtlasFeature] of string;
    FLastCounted: array[TAtlasFeature] of TDateTime;
    FRepeats: array[TAtlasFeature] of Integer;
    FTripped: TAtlasFeatures;
    FProviderFailures: TDictionary<string, TArray<TDateTime>>;
    // Kleingeschriebener Name → Name wie gemeldet.
    FProvidersTripped: TDictionary<string, string>;
    // Langsame Quellen, kleingeschriebener Name → Zeit der letzten Protokollzeile bzw. seitdem übergangene.
    FSlowLogged: TDictionary<string, TDateTime>;
    FSlowSkipped: TDictionary<string, Integer>;
    FClock: TFunc<TDateTime>;
    FLock: TCriticalSection;
    /// <summary>Zählt einen Fehler zu AStamps; True, wenn es cLimit Fehler im Zeitfenster sind.</summary>
    function Count(var AStamps: TArray<TDateTime>): Boolean;
  public
    /// <summary>Sicherung mit der Uhr AClock; nil = Now.</summary>
    constructor Create(const AClock: TFunc<TDateTime>); overload;
    /// <summary>Wie oben mit AClock = nil.</summary>
    constructor Create; overload;
    destructor Destroy; override;
    /// <summary>Fehler zählen; True, wenn die Sicherung dadurch gerade auslöst.</summary>
    function Failed(AFeature: TAtlasFeature): Boolean; overload;
    /// <summary>Wie Failed, mit dem Schlüssel des Fehlers (Klasse und Stelle). Derselbe Schlüssel innerhalb von
    /// cRepeatMs nach dem zuletzt gezählten zählt nicht (ARepeat = True). ASkipped: so viele Wiederholungen des
    /// zuletzt gezählten Fehlers wurden seitdem übergangen.</summary>
    function Failed(AFeature: TAtlasFeature; const AKey: string; out ARepeat: Boolean;
      out ASkipped: Integer): Boolean; overload;
    /// <summary>Hat die Sicherung für AFeature ausgelöst?</summary>
    function Tripped(AFeature: TAtlasFeature): Boolean;
    /// <summary>Alle Features, deren Sicherung ausgelöst hat.</summary>
    function TrippedSet: TAtlasFeatures;
    /// <summary>Sicherung von AFeature zurücksetzen; das Feature läuft wieder.</summary>
    procedure Reset(AFeature: TAtlasFeature);
    /// <summary>Feature abschalten wie nach dem Auslösen, ohne Fehler zu zählen.</summary>
    procedure Trip(AFeature: TAtlasFeature);
    /// <summary>Wie Failed, für eine einzelne Quelle (Name ohne Groß-/Kleinschreibung).</summary>
    function ProviderFailed(const AName: string): Boolean;
    /// <summary>Hat die Sicherung für die Quelle AName ausgelöst?</summary>
    function ProviderTripped(const AName: string): Boolean;
    /// <summary>Namen aller Quellen, deren Sicherung ausgelöst hat.</summary>
    function TrippedProviders: TArray<string>;
    /// <summary>Sicherung der Quelle AName zurücksetzen.</summary>
    procedure ResetProvider(const AName: string);
    /// <summary>Langsame Antwort der Quelle AName, kein Fehler: True, wenn eine Protokollzeile fällig ist (die
    /// erste, danach höchstens eine je cSlowLogSeconds). ASkipped: seit der letzten Zeile übergangene Meldungen.
    /// </summary>
    function ProviderSlow(const AName: string; out ASkipped: Integer): Boolean;
    /// <summary>Alle Features und Quellen.</summary>
    procedure ResetAll;
  end;

  TAtlasGuardMessage = reference to procedure(const AText: string);
  /// <summary>Stacktrace zur gerade behandelten Ausnahme; '' ohne.</summary>
  TAtlasGuardStackFunc = reference to function(AE: Exception): string;
  /// <summary>Sicherung eines Features hat ausgelöst; AClassName ist die Klasse der letzten Ausnahme, AMessage ihre
  /// Meldung (gekürzt). Die Meldung kann Namen aus dem Projekt enthalten, die Klasse nicht.</summary>
  TAtlasGuardTripped = reference to procedure(AFeature: TAtlasFeature; const AClassName, AMessage: string);

  /// <summary>Messpunkte von Run und ReportProviderSlow; der Rekorder des Diagnose-Fensters leitet hiervon ab.
  /// </summary>
  TAtlasGuardTiming = class
  public
    /// <summary>Beginn eines Aufrufs; das Ergebnis geht unverändert an Leave.</summary>
    function Enter: Integer; virtual; abstract;
    /// <summary>Ende des Aufrufs, der mit Enter begann (auch nach einem Fehler).</summary>
    procedure Leave(AFeature: TAtlasFeature; AToken: Integer); virtual; abstract;
    /// <summary>Zeit, die nicht Atlas gehört, beginnt im laufenden Aufruf: Arbeit der IDE (RunIde), ein modaler
    /// Dialog oder eine eigene Nachrichtenschleife; ohne Wirkung, wenn nicht überschrieben.</summary>
    procedure ModalBegin; virtual;
    /// <summary>Die mit ModalBegin begonnene Zeit ist zu Ende (auch nach einem Fehler).</summary>
    procedure ModalEnd; virtual;
    /// <summary>Die Quelle AName war zu langsam (Zeitlimit oder vorige Anfrage läuft noch).</summary>
    procedure ProviderSlow(const AName: string); virtual; abstract;
  end;

  TAtlasGuard = class
  private class var
    FFuse: TAtlasFuse;
    FLog: TAtlasRotatingLog;
    FOnWarning: TAtlasGuardMessage;
    FOnFailure: TProc<TAtlasFeature>;
    FStackOf: TAtlasGuardStackFunc;
    FOnTripped: TAtlasGuardTripped;
    FTiming: TAtlasGuardTiming;
    /// <summary>Protokollzeile zum Fehler AE an der Stelle AWhere, mit Version und Stacktrace.</summary>
    class function ErrorLine(const AWhere: string; AE: Exception): string; static;
  public
    /// <summary>Höchstlänge einer Fehlermeldung im Protokoll; mehr könnte Quelltext enthalten.</summary>
    const cMaxMessageLength = 300;
    /// <summary>Sicherung und rotierendes Protokoll anlegen.</summary>
    class constructor Create;
    /// <summary>Rückrufe lösen, Protokoll und Sicherung freigeben.</summary>
    class destructor Destroy;
    /// <summary>Führt AProc geschützt aus; False bei Fehler oder abgeschaltetem Feature.</summary>
    class function Run(AFeature: TAtlasFeature; const AProc: TProc): Boolean; static;
    /// <summary>AProc als Prozedur, die über Run geschützt läuft (für Befehle, Menüeinträge und Ereignisse).
    /// </summary>
    class function Wrap(AFeature: TAtlasFeature; const AProc: TProc): TProc; static;
    /// <summary>AProc ist Arbeit der IDE (etwa IOTAActionServices.OpenProject): Ihre Zeit zählt im
    /// Diagnosemodus nicht als Zeit von Atlas. Fängt keine Exception; dafür sorgt das äußere Run.</summary>
    class procedure RunIde(const AProc: TProc); static;
    /// <summary>Name der innersten Funktion, die im Hauptthread über Run läuft; '' ohne oder während
    /// RunIde. Aus jedem Thread, ohne Sperre (der Einfrier-Wächter fragt, während der Hauptthread steht).
    /// </summary>
    class function CurrentFeatureName: string; static;
    /// <summary>Fehler aus einem eigenen except-Block melden (zählt wie in Run).</summary>
    class procedure Report(AFeature: TAtlasFeature; AE: Exception); static;
    /// <summary>Feature durch die Sicherung abgeschaltet?</summary>
    class function Disabled(AFeature: TAtlasFeature): Boolean; static;
    /// <summary>AFeature wieder einschalten.</summary>
    class procedure Enable(AFeature: TAtlasFeature); static;
    /// <summary>Alle Features und Quellen wieder einschalten.</summary>
    class procedure EnableAll; static;
    /// <summary>Feature bis zum Neustart (oder bis Enable) abschalten, ohne Fehler; aus dem Diagnose-Fenster.
    /// </summary>
    class procedure Disable(AFeature: TAtlasFeature); static;
    /// <summary>Alle abgeschalteten Features.</summary>
    class function DisabledSet: TAtlasFeatures; static;
    /// <summary>Protokolliert eine Zeile ins rotierende Protokoll.</summary>
    class procedure Log(const AText: string); static;
    /// <summary>„Klasse: Meldung“ mit gekennzeichneter, einzeiliger Meldung (#1478) für eine Protokollzeile.
    /// </summary>
    class function ErrorText(AE: Exception): string; static;
    /// <summary>AText einzeilig und gekürzt (SafeMessage), als fremder Text gekennzeichnet (#1478).</summary>
    class function MessageText(const AText: string): string; static;
    /// <summary>Klarnamen im Protokoll (diagnostics.log.names); Vorgabe aus.</summary>
    class procedure SetLogNames(AValue: Boolean); static;
    /// <summary>Name von AFeature für Protokoll und Diagnose-Fenster.</summary>
    class function FeatureName(AFeature: TAtlasFeature): string; static;
    /// <summary>Fehler der Quelle AName melden; nach 3 in 5 Minuten fällt nur sie aus.</summary>
    class procedure ReportProvider(const AName: string; AE: Exception); overload; static;
    /// <summary>Fehler AMessage der Quelle AName melden; nach 3 in 5 Minuten fällt nur sie aus.</summary>
    class procedure ReportProvider(const AName, AMessage: string); overload; static;
    /// <summary>Quelle AName war zu langsam (Zeitlimit überschritten oder vorige Anfrage läuft noch): zählt nicht
    /// zur Sicherung; eine Protokollzeile je Quelle und cSlowLogSeconds mit der Zahl der übergangenen.</summary>
    class procedure ReportProviderSlow(const AName, AText: string); static;
    /// <summary>Führt AProc für die Quelle AName geschützt aus; False bei Fehler oder abgeschalteter Quelle.</summary>
    class function RunProvider(const AName: string; const AProc: TProc): Boolean; static;
    /// <summary>Ist die Quelle AName abgeschaltet?</summary>
    class function ProviderDisabled(const AName: string): Boolean; static;
    /// <summary>Quelle AName wieder einschalten.</summary>
    class procedure EnableProvider(const AName: string); static;
    /// <summary>Namen aller abgeschalteten Quellen.</summary>
    class function DisabledProviders: TArray<string>; static;
    /// <summary>Meldung einzeilig und gekürzt, damit kein Quelltext ins Protokoll gelangt.</summary>
    class function SafeMessage(const AText: string): string; static;
    /// <summary>Warnungen für die Meldungsansicht (nie als Dialog).</summary>
    class property OnWarning: TAtlasGuardMessage read FOnWarning write FOnWarning;
    /// <summary>Nach jedem gezählten Fehler eines Features, aus jedem Thread (Startmarke des abgesicherten
    /// Starts, #722).</summary>
    class property OnFailure: TProc<TAtlasFeature> read FOnFailure write FOnFailure;
    /// <summary>Stacktrace für Fehlerzeilen, wenn E.StackTrace leer ist (im except-Block aufgerufen).</summary>
    class property StackOf: TAtlasGuardStackFunc read FStackOf write FStackOf;
    /// <summary>Nach dem Auslösen der Sicherung eines Features (Benachrichtigungszentrale), im Thread des Fehlers.
    /// </summary>
    class property OnTripped: TAtlasGuardTripped read FOnTripped write FOnTripped;
    /// <summary>Sicherung der Features und Quellen.</summary>
    class property Fuse: TAtlasFuse read FFuse;
    /// <summary>Messpunkte des Diagnose-Fensters; nil (Vorgabe) misst nichts. Gehört dem Setzenden.</summary>
    class property Timing: TAtlasGuardTiming read FTiming write FTiming;
    /// <summary>Rotierendes Protokoll atlas.log.</summary>
    class property RotatingLog: TAtlasRotatingLog read FLog;
  end;

  /// <summary>Befehl, den der Benutzer gerade ausgelöst hat: Sein erster Fehler (Report) und ein Aufruf unter einer
  /// abgeschalteten Funktion (Run) erscheinen sofort in der Meldungsansicht, einmal je Befehl. Nur im Hauptthread;
  /// geschachtelte Befehle zählen mit, es gilt der äußere Name. In anderen Threads tun Enter und Leave nichts.
  /// </summary>
  TAtlasCommandScope = class
  private class var
    FDepth: Integer;
    FName: string;
    FReported: Boolean;
    FOnFailed: TProc;
  public
    /// <summary>Rückruf und Namen lösen.</summary>
    class destructor Destroy;
    /// <summary>Beginn des Befehls AName (Text aus Menü, Palette oder Taste; Kürzel-&amp; und Auslassungspunkte
    /// fallen weg).</summary>
    class procedure Enter(const AName: string); static;
    /// <summary>Ende des Befehls (Gegenstück zu Enter); nur im Hauptthread.</summary>
    class procedure Leave; static;
    /// <summary>Name des laufenden Befehls; '' ohne Befehl oder außerhalb des Hauptthreads.</summary>
    class function Current: string; static;
    /// <summary>AProc als Befehl AName, geschützt über TAtlasGuard.Run(AFeature); False bei Fehler oder
    /// abgeschalteter Funktion (beides schon gemeldet). AName '' läuft wie TAtlasGuard.Run, ohne Befehl.</summary>
    class function Run(AFeature: TAtlasFeature; const AName: string; const AProc: TProc): Boolean; static;
    /// <summary>AProc als Prozedur, die über Run als Befehl AName läuft.</summary>
    class function Wrap(AFeature: TAtlasFeature; const AName: string; const AProc: TProc): TProc; static;
    /// <summary>Menütext ohne Kürzel-&amp; (&amp;&amp; bleibt ein &amp;) und ohne Auslassungspunkte am Ende.</summary>
    class function CleanName(const ACaption: string): string; static;
    /// <summary>Nach der Meldung eines gescheiterten Befehls (Base holt die Meldungsansicht nach vorn); im
    /// Hauptthread.</summary>
    class property OnFailed: TProc read FOnFailed write FOnFailed;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.DateUtils,
  Atlas.Text.LogMarks,
  Atlas.Plugin.Diagnostics.LateCalls,
  Atlas.Plugin.Diagnostics.FaultPoints,
  Atlas.Plugin.Diagnostics.ModuleTime,
  Atlas.Plugin.Diagnostics.RunningFeature,
  Atlas.Plugin.Product.Version,
  Atlas.Plugin.Localization.Language,
  Atlas.Text.Reporting,
  Atlas.Text.AppData,
  Atlas.Text.PathKeys;

{$SCOPEDENUMS ON}

type
  /// <summary>Benutzertexte dieser Unit (#1458).</summary>
  TGuardText = (FeatureTripped, SourceTripped, CommandFailed, CommandSwitchedOff);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TGuardText] of TAtlasUiText = (
    (De: 'Atlas: %s nach %d Fehlern in %d Minuten abgeschaltet (zuletzt: %s). Wieder einschalten unter Tools > ' +
      'Optionen > Drittanbieter > Atlas oder über Atlas > Abgeschaltete Funktionen einschalten.';
     En: 'Atlas: %s switched off after %d errors in %d minutes (last: %s). Switch it on again under Tools > Options ' +
      '> Third Party > Atlas or via Atlas > Re-enable switched-off features.'),
    (De: 'Atlas: Quelle „%s“ nach %d Fehlern in %d Minuten abgeschaltet (zuletzt: %s); die übrigen Quellen laufen ' +
      'weiter. Wieder einschalten unter Tools > Optionen > Drittanbieter > Atlas oder über Atlas > Abgeschaltete ' +
      'Funktionen einschalten.';
     En: 'Atlas: source "%s" switched off after %d errors in %d minutes (last: %s); the other sources keep running. ' +
      'Switch it on again under Tools > Options > Third Party > Atlas or via Atlas > Re-enable switched-off features.'),
    (De: 'Atlas: Der Befehl „%s“ ist gescheitert (%s: %s). Einzelheiten im Atlas-Protokoll.';
     En: 'Atlas: The command "%s" failed (%s: %s). Details in the Atlas log.'),
    (De: 'Atlas: Der Befehl „%s“ läuft nicht, weil „%s“ abgeschaltet ist. Wieder einschalten unter Atlas > ' +
      'Abgeschaltete Funktionen einschalten.';
     En: 'Atlas: The command "%s" does not run because "%s" is switched off. Switch it on again via Atlas > ' +
      'Re-enable switched-off features.'));
  // Name je Funktion, in der Reihenfolge von TAtlasFeature.
  cFeatureNames: array[TAtlasFeature] of TAtlasUiText = (
    (De: 'Vervollständigung'; En: 'Completion'),
    (De: 'Parameter-Hint'; En: 'Parameter hint'),
    (De: 'Tooltip'; En: 'Tooltip'),
    (De: 'Klammerpaare'; En: 'Bracket pairs'),
    (De: 'Probleme'; En: 'Problems'),
    (De: 'Neuladen'; En: 'Reload'),
    (De: 'Befehlspalette'; En: 'Command palette'),
    (De: 'Prüfung beim Speichern'; En: 'Check on save'),
    (De: 'Wächter'; En: 'Watchdog'),
    (De: 'Server'; En: 'Server'),
    (De: 'Einstellungen'; En: 'Settings'),
    (De: 'Menü'; En: 'Menu'),
    (De: 'Dateien'; En: 'Files'),
    (De: 'Inlay-Hints'; En: 'Inlay hints'),
    (De: 'Ergebnisfenster'; En: 'Results window'),
    (De: 'Editorbefehle'; En: 'Editor commands'),
    (De: 'Formulare'; En: 'Forms'),
    (De: 'Compile-Ereignisse'; En: 'Compile events'),
    (De: 'Statusfeld'; En: 'Status field'),
    (De: 'Willkommensseite'; En: 'Welcome page'),
    (De: 'Tastenkürzel-Tipps'; En: 'Shortcut tips'),
    (De: 'Notizen'; En: 'Notes'),
    (De: 'Lesezeichen'; En: 'Bookmarks'),
    (De: 'Benachrichtigungen'; En: 'Notifications'),
    (De: 'Brotkrumenleiste'; En: 'Breadcrumbs'),
    (De: 'Gliederung'; En: 'Outline'),
    (De: 'Mitlaufender Kopf'; En: 'Sticky scroll'),
    (De: 'Minimap'; En: 'Minimap'),
    (De: 'Änderungsmarken'; En: 'Change marks'),
    (De: 'Atlas-Spalte'; En: 'Atlas column'),
    (De: 'Rekursionssymbole'; En: 'Recursion markers'),
    (De: 'Übersichtsleiste'; En: 'Overview ruler'),
    (De: 'Gleichen Text hervorheben'; En: 'Highlight same text'),
    (De: 'Mehrere Einfügemarken'; En: 'Multiple carets'),
    (De: 'Bezeichner mitziehen'; En: 'Linked identifier editing'),
    (De: 'Code Lens'; En: 'Code Lens'),
    (De: 'Navigationsverlauf'; En: 'Navigation history'),
    (De: 'Definition einblenden'; En: 'Peek definition'),
    (De: 'Einfügen mit uses-Ergänzung'; En: 'Paste with uses completion'),
    (De: 'Markierung umschließen'; En: 'Surround selection'),
    (De: 'Umschließung entfernen'; En: 'Remove surrounding'),
    (De: 'Ausblenden am Element'; En: 'Hide at element'),
    (De: 'Atlas-Suche'; En: 'Atlas Search'),
    (De: 'Units suchen'; En: 'Search units'),
    (De: 'Erzeugen-Menü'; En: 'Generate menu'),
    (De: 'Kommentar und Muster fortsetzen'; En: 'Continue comment and pattern'),
    (De: 'Schnellbefehle'; En: 'Quick commands'),
    (De: 'Gehe zu Definition'; En: 'Go to definition'),
    (De: 'Editorleiste'; En: 'Editor toolbar'),
    (De: 'Schnelle Lesezeichen'; En: 'Quick bookmarks'),
    (De: 'Atlas-Statusleiste'; En: 'Atlas status bar'),
    (De: 'Architekturübersicht'; En: 'Architecture overview'),
    (De: 'Unit-Beziehungen'; En: 'Unit relations'),
    (De: 'Weg zwischen Symbolen'; En: 'Path between symbols'),
    (De: 'Projektaufgaben'; En: 'Project tasks'),
    (De: 'Debuggen'; En: 'Debugging'),
    (De: 'Austrittspunkte'; En: 'Exit points'),
    (De: 'Neu zugewiesene Variablen'; En: 'Reassigned variables'),
    (De: 'Typ des Ausdrucks'; En: 'Type of expression'),
    (De: 'Methodenreihenfolge'; En: 'Method order'),
    (De: 'Issue-Kennungen'; En: 'Issue keys'),
    (De: 'Issues in der Zeilenhistorie'; En: 'Issues in line history'),
    (De: 'Code-Abfragen'; En: 'Code queries'),
    (De: 'Hotspots'; En: 'Hotspots'),
    (De: 'Designer-Leiste'; En: 'Designer bar'),
    (De: 'Tracker'; En: 'Tracker'),
    (De: 'Willkommensseite: Aktualisieren'; En: 'Welcome page: updates'),
    (De: 'Regionen falten'; En: 'Region folding'),
    (De: 'Einrückung beim Tippen'; En: 'Indent while typing'),
    (De: 'Gelernte Vorschläge'; En: 'Learned suggestions'),
    (De: 'Mausrad im Editor'; En: 'Mouse wheel in editor'),
    (De: 'Rückgängig nur für Text'; En: 'Undo text changes only'),
    (De: 'Aktivitätsleisten'; En: 'Activity bars'),
    (De: 'Atlas-Doku'; En: 'Atlas Docs'),
    (De: 'Code-Vorlagen mit Atlas-Platzhaltern'; En: 'Code templates with Atlas placeholders'),
    (De: 'Reiter „Atlas“ unter dem Editor'; En: '“Atlas” tab below the editor'),
    (De: 'Unit aufteilen'; En: 'Split unit'),
    (De: 'Leiste über erzeugten Dateien'; En: 'Bar above generated files'),
    (De: 'Branch-Übersicht'; En: 'Branch overview'),
    (De: 'Commit-Nachricht'; En: 'Commit message'),
    (De: 'Commits aufteilen'; En: 'Split into commits'),
    (De: 'Merge-Konflikte'; En: 'Merge conflicts'),
    (De: 'Offene Issues zur Unit'; En: 'Open issues for the unit'),
    (De: 'Vergleich nach Methoden'; En: 'Compare by method'),
    (De: 'Atlas-Struktur'; En: 'Atlas Structure'),
    (De: 'Ereignis-Karte'; En: 'Event map'),
    (De: 'Issue-Hinweis an der unit-Zeile'; En: 'Issue hint at the unit line'),
    (De: 'Änderungen prüfen'; En: 'Check changes'),
    (De: 'Lokaler Verlauf'; En: 'Local history'));

{ TAtlasRotatingLog }

constructor TAtlasRotatingLog.Create(const AFolder: string; AMaxBytes: Int64; AMaxFiles: Integer);
begin
  inherited Create;
  FFolder := AFolder;
  FMaxBytes := AMaxBytes;
  FMaxFiles := AMaxFiles;
  FLock := TCriticalSection.Create;
  FRedactor := TAtlasLogRedactor.Create(TAtlasLogRedactor.EnvironmentIdentity);
end;

const
  // Vorgaben des Protokolls: Größe, ab der rotiert wird, und Zahl der alten Dateien.
  cDefaultMaxBytes = 1024 * 1024;
  cDefaultKeep = 5;
  cRotateFailed = 'Protokoll: Rotieren gescheitert (%s: %s); schreibe weiter in atlas.log';
  cNotWritten = 'Protokoll: %d Zeilen nicht geschrieben (zuletzt: %s)';
  // FNV-1a (32 Bit).
  cFnvOffset = 2166136261;
  cFnvPrime = 16777619;
  cMutexPrefix = 'Local\Atlas.Log.';

constructor TAtlasRotatingLog.Create(const AFolder: string; AMaxBytes: Int64);
begin
  Create(AFolder, AMaxBytes, cDefaultKeep);
end;

constructor TAtlasRotatingLog.Create(const AFolder: string);
begin
  Create(AFolder, cDefaultMaxBytes, cDefaultKeep);
end;

destructor TAtlasRotatingLog.Destroy;
begin
  FRedactor.Free;
  FLock.Free;
  inherited;
end;

procedure TAtlasRotatingLog.Rotate;
var
  mIndex: Integer;
  mOlder, mNewer: string;
begin
  // atlas.log → atlas.1.log → … → atlas.(Max-1).log; die älteste fällt weg.
  for mIndex := FMaxFiles - 1 downto 1 do
  begin
    mOlder := TPath.Combine(FFolder, Format('atlas.%d.log', [mIndex]));
    if mIndex = 1 then
    begin
      mNewer := FileName;
    end
    else
    begin
      mNewer := TPath.Combine(FFolder, Format('atlas.%d.log', [mIndex - 1]));
    end;
    if TFile.Exists(mOlder) then
    begin
      TFile.Delete(mOlder);
    end;
    if TFile.Exists(mNewer) then
    begin
      TFile.Move(mNewer, mOlder);
    end;
  end;
end;

/// <summary>Rotiert eine volle Datei; Ergebnis: die Zeile über ein gescheitertes Rotieren, sonst ''. Nur unter
/// FLock.</summary>
function TAtlasRotatingLog.RotateIfFull(const AStamp: string): string;
begin
  Result := '';
  if not TFile.Exists(FileName) or (TFile.GetSize(FileName) < FMaxBytes) then
  begin
    Exit;
  end;
  try
    Rotate;
    FRotateError := '';
  except
    // Rotieren gescheitert (z. B. eine ältere Datei ist woanders gesperrt): trotzdem anhängen, die Datei wird
    // dann größer, aber die Zeile geht nicht verloren.
    on E: Exception do
    begin
      if E.Message <> FRotateError then
      begin
        FRotateError := E.Message;
        Result := AStamp + Format(cRotateFailed, [E.ClassName, Clean(E.Message)]) + sLineBreak;
      end;
    end;
  end;
end;

procedure TAtlasRotatingLog.WriteLocked(const ALine: string);
var
  mStamp, mLines: string;
begin
  mStamp := FormatDateTime('yyyy-mm-dd hh":"nn":"ss.zzz', Now) + ' ';
  mLines := RotateIfFull(mStamp);
  if FFailed > 0 then
  begin
    mLines := mLines + mStamp + Format(cNotWritten, [FFailed, Clean(FLastError)]) + sLineBreak;
  end;
  TFile.AppendAllText(FileName, mLines + ALine, TEncoding.UTF8);
end;

function TAtlasRotatingLog.AppendLine(const ALine: string): string;
var
  mLock: TMutex;
  mOwned: Boolean;
begin
  Result := '';
  try
    ForceDirectories(FFolder);
    // Je Zeile öffnen statt im Objekt halten: Der Ordner kann wechseln (Tests stellen ihn um), und eine gehaltene
    // Sperre bliebe samt Pfad stehen.
    mLock := TMutex.Create(nil, False, MutexName(FFolder));
    try
      // Abgebrochen heißt: Ein anderer Prozess endete beim Schreiben; die Sperre gehört dann uns.
      mOwned := mLock.WaitFor(cLockTimeoutMs) in [wrSignaled, wrAbandoned];
      try
        WriteLocked(ALine);
      finally
        if mOwned then
        begin
          mLock.Release;
        end;
      end;
    finally
      mLock.Free;
    end;
  except
    on E: Exception do
    begin
      Result := E.ClassName + ': ' + E.Message;
    end;
  end;
end;

/// <summary>Fehlermeldung fürs Protokoll: ohne den Ordner (enthält den Benutzernamen), einzeilig und gekürzt.</summary>
function TAtlasRotatingLog.Clean(const AText: string): string;
begin
  Result := TAtlasGuard.SafeMessage(StringReplace(AText, ExcludeTrailingPathDelimiter(FFolder), 'Logs',
    [rfReplaceAll, rfIgnoreCase]));
end;

procedure TAtlasRotatingLog.Add(const AText: string);
var
  mFailure, mError: string;
  mNotify: Boolean;
begin
  FLock.Enter;
  try
    mFailure := AppendLine(FormatDateTime('yyyy-mm-dd hh":"nn":"ss.zzz', Now) + ' ' + FRedactor.Redact(AText) +
      sLineBreak);
    if mFailure = '' then
    begin
      mNotify := FFailed > 0;
      FFailed := 0;
      FLastError := '';
    end
    else
    begin
      Inc(FFailed);
      Inc(FLost);
      mNotify := mFailure <> FLastError;
      FLastError := mFailure;
    end;
    mError := FLastError;
  finally
    FLock.Leave;
  end;
  // Außerhalb der Sperren: Der Empfänger darf selbst protokollieren.
  if mNotify and Assigned(FOnError) then
  begin
    FOnError(mError);
  end;
end;

class function TAtlasRotatingLog.MutexName(const AFolder: string): string;
var
  mKey: string;
  mHash: Cardinal;
  mIndex: Integer;
begin
  // FNV-1a über den Ordner; ein Mutexname darf außer nach „Local\“ keinen Backslash enthalten.
  mKey := TPathKeys.KeyOf(AFolder);
  mHash := cFnvOffset;
  for mIndex := 1 to Length(mKey) do
  begin
    mHash := Cardinal((UInt64(mHash xor Ord(mKey[mIndex])) * cFnvPrime) and $FFFFFFFF);
  end;
  Result := cMutexPrefix + IntToHex(mHash, SizeOf(mHash) * 2);
end;

function TAtlasRotatingLog.FileName: string;
begin
  Result := TPath.Combine(FFolder, 'atlas.log');
end;

class function TAtlasRotatingLog.DefaultFolder: string;
begin
  Result := TPath.Combine(TPath.Combine(TAppData.Local, 'Atlas'), 'Logs');
end;

{ TAtlasFuse }

constructor TAtlasFuse.Create(const AClock: TFunc<TDateTime>);
begin
  inherited Create;
  FClock := AClock;
  if not Assigned(FClock) then
  begin
    FClock :=
      function: TDateTime
      begin
        Result := Now;
      end;
  end;
  FLock := TCriticalSection.Create;
  FProviderFailures := TDictionary<string, TArray<TDateTime>>.Create;
  FProvidersTripped := TDictionary<string, string>.Create;
  FSlowLogged := TDictionary<string, TDateTime>.Create;
  FSlowSkipped := TDictionary<string, Integer>.Create;
end;

constructor TAtlasFuse.Create;
begin
  Create(nil);
end;

destructor TAtlasFuse.Destroy;
begin
  FSlowSkipped.Free;
  FSlowLogged.Free;
  FProvidersTripped.Free;
  FProviderFailures.Free;
  FLock.Free;
  inherited;
end;

function TAtlasFuse.Count(var AStamps: TArray<TDateTime>): Boolean;
var
  mTime, mStamp: TDateTime;
  mRecent: TArray<TDateTime>;
begin
  mTime := FClock;
  mRecent := nil;
  for mStamp in AStamps do
  begin
    if MinutesBetween(mTime, mStamp) < cWindowMinutes then
    begin
      mRecent := mRecent + [mStamp];
    end;
  end;
  mRecent := mRecent + [mTime];
  AStamps := mRecent;
  Result := Length(mRecent) >= cLimit;
end;

function TAtlasFuse.Failed(AFeature: TAtlasFeature): Boolean;
var
  mRepeated: Boolean;
  mSkipped: Integer;
begin
  Result := Failed(AFeature, '', mRepeated, mSkipped);
end;

function TAtlasFuse.Failed(AFeature: TAtlasFeature; const AKey: string; out ARepeat: Boolean;
  out ASkipped: Integer): Boolean;
var
  mTime: TDateTime;
begin
  FLock.Enter;
  try
    Result := False;
    ARepeat := False;
    ASkipped := 0;
    mTime := FClock;
    // Fester Abstand ab dem zuletzt gezählten, nicht gleitend: Ein Fehler, der bei jedem Zeichnen kommt, zählt so
    // einmal je cRepeatMs und löst die Sicherung weiterhin aus.
    if (AKey <> '') and (AKey = FLastKey[AFeature]) and
      (MilliSecondsBetween(mTime, FLastCounted[AFeature]) < cRepeatMs) then
    begin
      ARepeat := True;
      Inc(FRepeats[AFeature]);
      Exit;
    end;
    ASkipped := FRepeats[AFeature];
    FLastKey[AFeature] := AKey;
    FLastCounted[AFeature] := mTime;
    FRepeats[AFeature] := 0;
    if AFeature in FTripped then
    begin
      Exit;
    end;
    if Count(FFailures[AFeature]) then
    begin
      Include(FTripped, AFeature);
      Result := True;
    end;
  finally
    FLock.Leave;
  end;
end;

function TAtlasFuse.Tripped(AFeature: TAtlasFeature): Boolean;
begin
  FLock.Enter;
  try
    Result := AFeature in FTripped;
  finally
    FLock.Leave;
  end;
end;

function TAtlasFuse.TrippedSet: TAtlasFeatures;
begin
  FLock.Enter;
  try
    Result := FTripped;
  finally
    FLock.Leave;
  end;
end;

procedure TAtlasFuse.Reset(AFeature: TAtlasFeature);
begin
  FLock.Enter;
  try
    Exclude(FTripped, AFeature);
    FFailures[AFeature] := nil;
    FLastKey[AFeature] := '';
    FRepeats[AFeature] := 0;
  finally
    FLock.Leave;
  end;
end;

procedure TAtlasFuse.Trip(AFeature: TAtlasFeature);
begin
  FLock.Enter;
  try
    Include(FTripped, AFeature);
  finally
    FLock.Leave;
  end;
end;

function TAtlasFuse.ProviderFailed(const AName: string): Boolean;
var
  mKey: string;
  mStamps: TArray<TDateTime>;
begin
  mKey := AnsiLowerCase(AName);
  FLock.Enter;
  try
    Result := False;
    if FProvidersTripped.ContainsKey(mKey) then
    begin
      Exit;
    end;
    if not FProviderFailures.TryGetValue(mKey, mStamps) then
    begin
      mStamps := nil;
    end;
    if Count(mStamps) then
    begin
      FProvidersTripped.Add(mKey, AName);
      Result := True;
    end;
    FProviderFailures.AddOrSetValue(mKey, mStamps);
  finally
    FLock.Leave;
  end;
end;

function TAtlasFuse.ProviderTripped(const AName: string): Boolean;
begin
  FLock.Enter;
  try
    Result := FProvidersTripped.ContainsKey(AnsiLowerCase(AName));
  finally
    FLock.Leave;
  end;
end;

function TAtlasFuse.TrippedProviders: TArray<string>;
begin
  FLock.Enter;
  try
    Result := FProvidersTripped.Values.ToArray;
  finally
    FLock.Leave;
  end;
end;

procedure TAtlasFuse.ResetProvider(const AName: string);
var
  mKey: string;
begin
  mKey := AnsiLowerCase(AName);
  FLock.Enter;
  try
    FProvidersTripped.Remove(mKey);
    FProviderFailures.Remove(mKey);
  finally
    FLock.Leave;
  end;
end;

function TAtlasFuse.ProviderSlow(const AName: string; out ASkipped: Integer): Boolean;
var
  mKey: string;
  mTime, mLogged: TDateTime;
begin
  mKey := AnsiLowerCase(AName);
  FLock.Enter;
  try
    mTime := FClock;
    if not FSlowSkipped.TryGetValue(mKey, ASkipped) then
    begin
      ASkipped := 0;
    end;
    Result := not FSlowLogged.TryGetValue(mKey, mLogged) or (SecondsBetween(mTime, mLogged) >= cSlowLogSeconds);
    if Result then
    begin
      FSlowLogged.AddOrSetValue(mKey, mTime);
      FSlowSkipped.AddOrSetValue(mKey, 0);
    end
    else
    begin
      FSlowSkipped.AddOrSetValue(mKey, ASkipped + 1);
      ASkipped := 0;
    end;
  finally
    FLock.Leave;
  end;
end;

procedure TAtlasFuse.ResetAll;
var
  mFeature: TAtlasFeature;
begin
  for mFeature := Low(TAtlasFeature) to High(TAtlasFeature) do
  begin
    Reset(mFeature);
  end;
  FLock.Enter;
  try
    FProvidersTripped.Clear;
    FProviderFailures.Clear;
    FSlowLogged.Clear;
    FSlowSkipped.Clear;
  finally
    FLock.Leave;
  end;
end;

{ TAtlasGuard }

class constructor TAtlasGuard.Create;
begin
  FFuse := TAtlasFuse.Create;
  FLog := TAtlasRotatingLog.Create(TAtlasRotatingLog.DefaultFolder);
end;

class destructor TAtlasGuard.Destroy;
begin
  FOnWarning := nil;
  FStackOf := nil;
  FOnTripped := nil;
  FreeAndNil(FLog);
  FreeAndNil(FFuse);
end;

const
  cErrorLine = 'Atlas %s · Fehler in %s: %s';
  cNoTrace = 'nicht verfügbar (%s)';
  cSkippedRepeats = '%s (seit der letzten Meldung %d Wiederholungen übergangen)';
  cSkippedSlow = ' (dazu %d weitere seit der letzten Meldung)';

class function TAtlasGuard.ErrorLine(const AWhere: string; AE: Exception): string;
var
  mTrace: string;
begin
  Result := Format(cErrorLine, [TAtlasPluginVersion.cVersion, AWhere, ErrorText(AE)]);
  // E.StackTrace nur mit installiertem Anbieter (JCL, madExcept); sonst der Mitschnitt des Plugins.
  mTrace := Trim(AE.StackTrace);
  if (mTrace = '') and Assigned(FStackOf) then
    try
      mTrace := Trim(FStackOf(AE));
    except
      // Sicherheitsnetz: Ein Fehler beim Auflösen darf die Fehlerzeile selbst nicht verhindern.
      on Inner: Exception do
        mTrace := Format(cNoTrace, [Inner.ClassName]);
    end;
  if mTrace <> '' then
  begin
    Result := Result + sLineBreak + '  Stack: ' + StringReplace(mTrace, sLineBreak, sLineBreak + '  ', [rfReplaceAll]);
  end;
end;

class function TAtlasGuard.Disabled(AFeature: TAtlasFeature): Boolean;
begin
  Result := (FFuse <> nil) and FFuse.Tripped(AFeature);
end;

class procedure TAtlasGuard.Enable(AFeature: TAtlasFeature);
begin
  if FFuse <> nil then
  begin
    FFuse.Reset(AFeature);
  end;
  Log(Format('%s wieder eingeschaltet', [FeatureName(AFeature)]));
end;

class procedure TAtlasGuard.EnableAll;
var
  mFeature: TAtlasFeature;
  mName: string;
begin
  for mFeature in DisabledSet do
  begin
    Enable(mFeature);
  end;
  for mName in DisabledProviders do
  begin
    EnableProvider(mName);
  end;
end;

class procedure TAtlasGuard.Disable(AFeature: TAtlasFeature);
begin
  if FFuse <> nil then
  begin
    FFuse.Trip(AFeature);
  end;
  Log(Format('%s im Diagnose-Fenster bis zum Neustart ausgeschaltet', [FeatureName(AFeature)]));
end;

class function TAtlasGuard.DisabledSet: TAtlasFeatures;
begin
  if FFuse = nil then
  begin
    Result := [];
  end
  else
  begin
    Result := FFuse.TrippedSet;
  end;
end;

class procedure TAtlasGuard.Log(const AText: string);
begin
  if FLog <> nil then
  begin
    FLog.Add(AText);
  end;
end;

/// <summary>Senke für TReporting.Failed: Fehler von Bausteinen unterhalb der Fehlergrenze ins Protokoll.</summary>
procedure LogFailed(const AWhere: string; AE: Exception);
begin
  TAtlasGuard.Log(TAtlasGuard.ErrorLine(AWhere, AE));
end;

/// <summary>AText ins Protokoll und an TAtlasGuard.OnWarning (Meldungsansicht).</summary>
procedure Warn(const AText: string);
begin
  TAtlasGuard.Log(AText);
  if Assigned(TAtlasGuard.FOnWarning) then
  begin
    // Auch die Warnung darf nicht in die IDE durchschlagen.
    TReporting.Quietly(
      procedure
      begin
        TAtlasGuard.FOnWarning(TLogMarks.Plain(AText));
      end);
  end;
end;

/// <summary>Klasse und Stelle (ExceptAddr) des gerade behandelten Fehlers; ohne Stelle Klasse und Meldung.
/// </summary>
function FailureKey(AE: Exception): string;
begin
  // ExceptAddr gehört zur gerade behandelten Ausnahme; Report läuft in deren except-Block.
  if ExceptAddr <> nil then
  begin
    Result := Format('%s@%p', [AE.ClassName, ExceptAddr]);
  end
  else
  begin
    Result := AE.ClassName + ': ' + AE.Message;
  end;
end;

/// <summary>Erster Fehler des laufenden Befehls? True genau einmal je äußerem Befehl, mit seinem Namen.</summary>
function FirstCommandFailure(out AName: string): Boolean;
begin
  AName := TAtlasCommandScope.Current;
  Result := (AName <> '') and not TAtlasCommandScope.FReported;
  if Result then
  begin
    TAtlasCommandScope.FReported := True;
  end;
end;

/// <summary>Gescheiterter Befehl: Zeile in die Meldungsansicht, dann OnFailed (Ansicht nach vorn).</summary>
procedure WarnCommand(const AText: string);
var
  mFailed: TProc;
begin
  Warn(AText);
  mFailed := TAtlasCommandScope.FOnFailed;
  // Auch das Zeigen der Meldung darf nicht in die IDE durchschlagen.
  TReporting.Quietly(mFailed);
end;

class procedure TAtlasGuard.Report(AFeature: TAtlasFeature; AE: Exception);
var
  mFailure: TProc<TAtlasFeature>;
  mTripped: TAtlasGuardTripped;
  mFired, mRepeated: Boolean;
  mSkipped: Integer;
  mWhere, mCommand: string;
begin
  // Ein Befehl des Benutzers: sofort sagen, dass er gescheitert ist, auch wenn derselbe Fehler gerade schon im
  // Hintergrund gezählt wurde (der Benutzer hat geklickt und erwartet eine Antwort).
  if FirstCommandFailure(mCommand) then
  begin
    WarnCommand(cTexts[TGuardText.CommandFailed].Fmt([mCommand, AE.ClassName,
      TLogMarks.Text(SafeMessage(AE.Message))]));
  end;
  mFired := False;
  mRepeated := False;
  mSkipped := 0;
  if FFuse <> nil then
  begin
    mFired := FFuse.Failed(AFeature, FailureKey(AE), mRepeated, mSkipped);
  end;
  // Derselbe Fehler kurz nach dem gezählten (etwa für jede Zeile eines Zeichendurchlaufs): nicht noch einmal
  // protokollieren und nicht zählen; die nächste gezählte Zeile nennt die Zahl.
  if mRepeated then
  begin
    Exit;
  end;
  mWhere := FeatureName(AFeature);
  if mSkipped > 0 then
  begin
    mWhere := Format(cSkippedRepeats, [mWhere, mSkipped]);
  end;
  Log(ErrorLine(mWhere, AE));
  mFailure := FOnFailure;
  if Assigned(mFailure) then
  begin
    // Die Meldung eines Fehlers darf selbst keinen auslösen.
    TReporting.Quietly(
      procedure
      begin
        mFailure(AFeature);
      end);
  end;
  if not mFired then
  begin
    Exit;
  end;
  Warn(cTexts[TGuardText.FeatureTripped].Fmt([FeatureName(AFeature), TAtlasFuse.cLimit, TAtlasFuse.cWindowMinutes,
    TLogMarks.Text(SafeMessage(AE.Message))]));
  mTripped := FOnTripped;
  if Assigned(mTripped) then
  begin
    // Auch der Eintrag in der Zentrale darf nicht in die IDE durchschlagen.
    TReporting.Quietly(
      procedure
      begin
        mTripped(AFeature, AE.ClassName, SafeMessage(AE.Message));
      end);
  end;
end;

class function TAtlasGuard.ErrorText(AE: Exception): string;
begin
  Result := AE.ClassName + ': ' + MessageText(AE.Message);
end;

class function TAtlasGuard.MessageText(const AText: string): string;
begin
  Result := TLogMarks.Text(SafeMessage(AText));
end;

class procedure TAtlasGuard.SetLogNames(AValue: Boolean);
begin
  if FLog <> nil then
  begin
    FLog.Redactor.Names := AValue;
  end;
end;

class function TAtlasGuard.FeatureName(AFeature: TAtlasFeature): string;
begin
  Result := cFeatureNames[AFeature].Text;
end;

class procedure TAtlasGuard.ReportProvider(const AName: string; AE: Exception);
begin
  Log(ErrorLine('Quelle ' + AName, AE));
  if (FFuse <> nil) and FFuse.ProviderFailed(AName) then
  begin
    Warn(cTexts[TGuardText.SourceTripped].Fmt([AName, TAtlasFuse.cLimit, TAtlasFuse.cWindowMinutes,
      TLogMarks.Text(SafeMessage(AE.Message))]));
  end;
end;

class procedure TAtlasGuard.ReportProvider(const AName, AMessage: string);
var
  mError: Exception;
begin
  mError := Exception.Create(AMessage);
  try
    ReportProvider(AName, mError);
  finally
    mError.Free;
  end;
end;

class procedure TAtlasGuard.ReportProviderSlow(const AName, AText: string);
var
  mSkipped: Integer;
  mSuffix: string;
  mTiming: TAtlasGuardTiming;
begin
  mTiming := FTiming;
  if mTiming <> nil then
  begin
    mTiming.ProviderSlow(AName);
  end;
  if (FFuse = nil) or not FFuse.ProviderSlow(AName, mSkipped) then
  begin
    Exit;
  end;
  mSuffix := '';
  if mSkipped > 0 then
  begin
    mSuffix := Format(cSkippedSlow, [mSkipped]);
  end;
  Log(Format('Quelle %s langsam: %s%s; zählt nicht als Fehler', [AName, MessageText(AText), mSuffix]));
end;

function RunGuarded(AFeature: TAtlasFeature; const AProc: TProc): Boolean;
var
  mTick: TAtlasModuleTick;
begin
  mTick.Measured := False;
  try
    try
      // Im Schutz: Auch ein Fehler der Messung erreicht die IDE nicht.
      TAtlasModuleTime.Start(AProc, mTick);
      TAtlasLateCalls.NoteEvent(AProc);
      TAtlasFaultPoints.BeforeFeature(AFeature);
      AProc();
      Result := True;
    except
      on E: EAbort do
        Result := False;
      on E: Exception do
      begin
        TAtlasGuard.Report(AFeature, E);
        Result := False;
      end;
    end;
  finally
    TAtlasModuleTime.Stop(mTick);
  end;
end;

class function TAtlasGuard.Wrap(AFeature: TAtlasFeature; const AProc: TProc): TProc;
begin
  Result :=
    procedure
    begin
      Run(AFeature, AProc);
    end;
end;

class function TAtlasGuard.Run(AFeature: TAtlasFeature; const AProc: TProc): Boolean;
var
  mTiming: TAtlasGuardTiming;
  mToken, mDepth: Integer;
  mCommand: string;
begin
  if Disabled(AFeature) then
  begin
    // Abgeschaltet: Ein Befehl des Benutzers sagt das, statt still zurückzukehren.
    if FirstCommandFailure(mCommand) then
    begin
      WarnCommand(cTexts[TGuardText.CommandSwitchedOff].Fmt([mCommand, FeatureName(AFeature)]));
    end;
    Exit(False);
  end;
  mDepth := TAtlasRunningFeature.Enter(AFeature);
  try
    // Einmal lesen: Schaltet der Diagnosemodus mitten im Aufruf um, endet der Aufruf beim selben Rekorder.
    mTiming := FTiming;
    if mTiming = nil then
    begin
      Exit(RunGuarded(AFeature, AProc));
    end;
    mToken := mTiming.Enter;
    try
      Result := RunGuarded(AFeature, AProc);
    finally
      mTiming.Leave(AFeature, mToken);
    end;
  finally
    TAtlasRunningFeature.Leave(mDepth);
  end;
end;

class procedure TAtlasGuard.RunIde(const AProc: TProc);
var
  mTiming: TAtlasGuardTiming;
  mDepth: Integer;
  mTick: TAtlasModuleTick;
begin
  mDepth := TAtlasRunningFeature.EnterIde;
  TAtlasModuleTime.StartIde(mTick);
  try
    mTiming := FTiming;
    if mTiming = nil then
    begin
      AProc();
      Exit;
    end;
    mTiming.ModalBegin;
    try
      AProc();
    finally
      mTiming.ModalEnd;
    end;
  finally
    TAtlasModuleTime.Stop(mTick);
    TAtlasRunningFeature.Leave(mDepth);
  end;
end;

class function TAtlasGuard.CurrentFeatureName: string;
var
  mFeature: TAtlasFeature;
begin
  Result := '';
  if TAtlasRunningFeature.Named(mFeature) then
  begin
    Result := FeatureName(mFeature);
  end;
end;

{ TAtlasCommandScope }

class destructor TAtlasCommandScope.Destroy;
begin
  FOnFailed := nil;
  FName := '';
end;

class procedure TAtlasCommandScope.Enter(const AName: string);
begin
  if TThread.CurrentThread.ThreadID <> MainThreadID then
  begin
    Exit;
  end;
  if FDepth = 0 then
  begin
    FName := CleanName(AName);
    FReported := False;
  end;
  Inc(FDepth);
  // Die Hänger-Sicherung schaltet wegen eines Befehls keine Funktion ab (#4345).
  TAtlasRunningFeature.CommandBegin;
end;

class procedure TAtlasCommandScope.Leave;
begin
  if (TThread.CurrentThread.ThreadID <> MainThreadID) or (FDepth = 0) then
  begin
    Exit;
  end;
  TAtlasRunningFeature.CommandEnd;
  Dec(FDepth);
  if FDepth = 0 then
  begin
    FName := '';
  end;
end;

class function TAtlasCommandScope.Current: string;
begin
  Result := '';
  if (FDepth > 0) and (TThread.CurrentThread.ThreadID = MainThreadID) then
  begin
    Result := FName;
  end;
end;

class function TAtlasCommandScope.Run(AFeature: TAtlasFeature; const AName: string; const AProc: TProc): Boolean;
begin
  // Ohne Namen kein Befehl (etwa die Antwort auf eine Anfrage aus dem Hintergrund): still wie bisher.
  if AName = '' then
  begin
    Exit(TAtlasGuard.Run(AFeature, AProc));
  end;
  Enter(AName);
  try
    Result := TAtlasGuard.Run(AFeature, AProc);
  finally
    Leave;
  end;
end;

class function TAtlasCommandScope.Wrap(AFeature: TAtlasFeature; const AName: string; const AProc: TProc): TProc;
begin
  Result :=
    procedure
    begin
      Run(AFeature, AName, AProc);
    end;
end;

class function TAtlasCommandScope.CleanName(const ACaption: string): string;
const
  cDots = '...';
  cEllipsis = '…';
var
  mIndex: Integer;
begin
  Result := '';
  mIndex := 1;
  while mIndex <= Length(ACaption) do
  begin
    if ACaption[mIndex] = '&' then
    begin
      Inc(mIndex);
      if (mIndex <= Length(ACaption)) and (ACaption[mIndex] = '&') then
      begin
        Result := Result + '&';
        Inc(mIndex);
      end;
      Continue;
    end;
    Result := Result + ACaption[mIndex];
    Inc(mIndex);
  end;
  Result := Trim(Result);
  if Result.EndsWith(cDots) then
  begin
    Result := TrimRight(Copy(Result, 1, Length(Result) - Length(cDots)));
  end
  else if Result.EndsWith(cEllipsis) then
  begin
    Result := TrimRight(Copy(Result, 1, Length(Result) - Length(cEllipsis)));
  end;
end;

{ TAtlasGuardTiming }

procedure TAtlasGuardTiming.ModalBegin;
begin
  // Ohne Rekorder nichts zu tun.
end;

procedure TAtlasGuardTiming.ModalEnd;
begin
  // Ohne Rekorder nichts zu tun.
end;

class function TAtlasGuard.RunProvider(const AName: string; const AProc: TProc): Boolean;
begin
  if ProviderDisabled(AName) then
  begin
    Exit(False);
  end;
  try
    AProc();
    Result := True;
  except
    on E: EAbort do
      Result := False;
    on E: Exception do
    begin
      ReportProvider(AName, E);
      Result := False;
    end;
  end;
end;

class function TAtlasGuard.ProviderDisabled(const AName: string): Boolean;
begin
  Result := (FFuse <> nil) and FFuse.ProviderTripped(AName);
end;

class procedure TAtlasGuard.EnableProvider(const AName: string);
begin
  if FFuse <> nil then
  begin
    FFuse.ResetProvider(AName);
  end;
  Log(Format('Quelle %s wieder eingeschaltet', [AName]));
end;

class function TAtlasGuard.DisabledProviders: TArray<string>;
begin
  if FFuse = nil then
  begin
    Result := nil;
  end
  else
  begin
    Result := FFuse.TrippedProviders;
  end;
end;

class function TAtlasGuard.SafeMessage(const AText: string): string;
var
  mBuilder: TStringBuilder;
  mCh: Char;
  mSpace: Boolean;
begin
  // Zeilenumbrüche und Steuerzeichen werden zu einem Leerzeichen; Folgen davon zu einem.
  mBuilder := TStringBuilder.Create;
  try
    mSpace := False;
    for mCh in AText do
    begin
      if CharInSet(mCh, [#0..#32]) then
      begin
        mSpace := True;
      end
      else
      begin
        if mSpace and (mBuilder.Length > 0) then
        begin
          mBuilder.Append(' ');
        end;
        mSpace := False;
        mBuilder.Append(mCh);
      end;
    end;
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
  if Length(Result) > cMaxMessageLength then
  begin
    Result := Copy(Result, 1, cMaxMessageLength) + '…';
  end;
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.Plugin.Diagnostics.Guard', cTexts);
  TAtlasTextLanguage.AddTable('Atlas.Plugin.Diagnostics.Guard (cFeatureNames)', cFeatureNames);
  TReporting.ReplaceSink(LogFailed);

finalization
  TReporting.ReplaceSink(nil);

end.
