/// <summary>Vertrag der vom Debugger geöffneten Dateien: Modus, IAtlasOpenedFiles und Logik.</summary>
/// <remarks>
/// Vertrag der vom Debugger geöffneten Dateien (debug.closeOpenedFiles) für das Hosting (#3093): Modus,
/// IAtlasOpenedFiles (umgesetzt in TAtlasOpenedFiles, Atlas.IDE.Debugger.Debug.Internals.OpenedFiles) und die Logik
/// TAtlasDebugOpenedFilesLogic.</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.OpenedFiles;

interface

{$SCOPEDENUMS ON}

type
  /// <summary>debug.closeOpenedFiles: nichts tun, nach der Sitzung fragen, selbst schließen.</summary>
  TAtlasCloseOpenedFiles = (Off, Ask, Auto);

  /// <summary>True: Datei bleibt offen (geändert, Haltepunkt, Lesezeichen).</summary>
  TAtlasOpenedFileKeep = reference to function(const AFileName: string): Boolean;

  /// <summary>Dateien, die der Debugger während einer Sitzung geöffnet hat.</summary>
  IAtlasOpenedFiles = interface
    /// <summary>Läuft eine Sitzung (zwischen BeginSession und EndSession)?</summary>
    ['{C1E84B37-5D2A-4F96-9B03-E7A6F15D82C4}']
    function GetActive: Boolean;
    /// <summary>Neue Sitzung; AOpenFiles waren schon offen.</summary>
    procedure BeginSession(const AOpenFiles: TArray<string>);
    /// <summary>Sitzung zu Ende: weitere Meldungen zählen nicht mehr, die Liste bleibt bis zur nächsten.</summary>
    procedure EndSession;
    /// <summary>AFileName ist zur Zeit ATick (ms) aufgegangen, AAtStop: Programm angehalten und AFileName ist die
    /// Stelle des Halts. True, wenn sie damit als vom Debugger geöffnet zählt.</summary>
    function Opened(const AFileName: string; AAtStop: Boolean; ATick: UInt64): Boolean;
    /// <summary>Halt in AFileName zur Zeit ATick: Ging sie kurz vorher auf, zählt sie als vom Debugger geöffnet
    /// (True).</summary>
    function Stopped(const AFileName: string; ATick: UInt64): Boolean;
    /// <summary>AFileName wurde geschlossen.</summary>
    procedure Closed(const AFileName: string);
    /// <summary>AFileName bleibt offen, egal was kommt.</summary>
    procedure Pin(const AFileName: string);
    /// <summary>Hat der Benutzer AFileName mit Pin festgehalten?</summary>
    function IsPinned(const AFileName: string): Boolean;
    /// <summary>Vom Debugger geöffnet und noch offen?</summary>
    function IsOpenedByDebugger(const AFileName: string): Boolean;
    /// <summary>Vorschau: ANew hat der Debugger gerade geöffnet; Ergebnis ist die vorige so geöffnete Datei, die
    /// nicht fest ist und nicht AKeep erfüllt ('' ohne). ANew wird die neue Vorschau.</summary>
    function PreviewToClose(const ANew: string; const AKeep: TAtlasOpenedFileKeep): string;
    /// <summary>Was nach der Sitzung zu schließen ist: vom Debugger geöffnet, noch offen, nicht fest und nicht AKeep,
    /// in der Reihenfolge des Öffnens.</summary>
    function ToClose(const AKeep: TAtlasOpenedFileKeep): TArray<string>;
    /// <summary>Vom Debugger geöffnete, noch offene Dateien.</summary>
    function Count: Integer;
    /// <summary>Läuft eine Sitzung?</summary>
    property Active: Boolean read GetActive;
  end;

  /// <summary>Neue, leere Liste.</summary>
  TAtlasOpenedFilesFactory = reference to function: IAtlasOpenedFiles;

  /// <summary>Wert von debug.closeOpenedFiles; Unbekanntes gilt als Ask (Vorgabe).</summary>
  TAtlasOpenedFilesModeOf = reference to function(const AText: string): TAtlasCloseOpenedFiles;

  /// <summary>Wert von AMode in debug.closeOpenedFiles (cCloseOpenedFilesModes).</summary>
  TAtlasOpenedFilesNameOf = reference to function(AMode: TAtlasCloseOpenedFiles): string;

  /// <summary>Schlüssel einer Datei: groß, „/“ als „\“.</summary>
  TAtlasOpenedFilesKeyOf = reference to function(const AFileName: string): string;

  /// <summary>Logik der vom Debugger geöffneten Dateien für das Hosting.</summary>
  TAtlasDebugOpenedFilesLogic = record
    /// <summary>Neue Liste (TAtlasOpenedFiles).</summary>
    NewOpenedFiles: TAtlasOpenedFilesFactory;
    /// <summary>Wert von debug.closeOpenedFiles; Unbekanntes gilt als Ask (Vorgabe).</summary>
    OpenedFilesModeOf: TAtlasOpenedFilesModeOf;
    /// <summary>Wert von AMode in debug.closeOpenedFiles (cCloseOpenedFilesModes).</summary>
    OpenedFilesNameOf: TAtlasOpenedFilesNameOf;
    /// <summary>Schlüssel einer Datei: groß, „/“ als „\“.</summary>
    OpenedFileKeyOf: TAtlasOpenedFilesKeyOf;
  end;

implementation

end.
