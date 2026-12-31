/// <summary>Vertrag zum Mitlesen von Logdateien im Ereignisprotokoll: IAtlasLogTail und Logik.</summary>
/// <remarks>
/// Vertrag zum Mitlesen von Logdateien im Ereignisprotokoll (#4002) für das Hosting: IAtlasLogTail verfolgt eine Datei
/// ab ihrem Ende beim Start, auch nach Rotation und Neuanlage; umgesetzt in TAtlasLogTail
/// (Atlas.IDE.Debugger.Debug.Internals.LogTail). Das Öffnen (geteilt, ohne den Schreiber zu stören) stellt das Hosting.</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.LogTail;

interface

uses
  System.Classes;

type
  /// <summary>Woran eine Datei beim nächsten Öffnen wiederzuerkennen ist.</summary>
  TAtlasLogStamp = record
    /// <summary>Kennung auf dem Datenträger; 0 = unbekannt.</summary>
    FileId: UInt64;
    /// <summary>Zeit des letzten Schreibens, nur zum Vergleichen; 0 = unbekannt.</summary>
    Written: UInt64;
  end;

  /// <summary>Öffnet AFileName zum Lesen; nil, wenn die Datei fehlt oder sich gerade nicht öffnen lässt (gesperrt,
  /// Netzlaufwerk nicht erreichbar). AMissing: Es gibt sie sicher nicht. AStamp gehört zur geöffneten Datei. Den
  /// Stream gibt der Aufrufer frei.</summary>
  TAtlasLogOpen = reference to function(const AFileName: string; out AMissing: Boolean;
    out AStamp: TAtlasLogStamp): TStream;

  /// <summary>Verfolgt eine Logdatei. Alle Aufrufe aus einem Thread, hält die Datei nur während eines Aufrufs offen.
  /// </summary>
  IAtlasLogTail = interface
    ['{C4D17B9E-2A63-4F58-B0E4-91A6D8357C2F}']
    /// <summary>Merkt das Ende der Datei als Beginn; fehlt sie, zählt sie später ab ihrem Anfang. Ist sie gerade nicht
    /// lesbar, gilt das Ende beim ersten gelungenen Lesen.</summary>
    procedure Start;
    /// <summary>Neue vollständige Zeilen seit dem letzten Aufruf; True, wenn sofort weitere zu lesen sind.</summary>
    function Poll(out ALines: TArray<string>): Boolean;
    /// <summary>Angefangene letzte Zeile ohne Zeilenende (nach dem Ende des Programms).</summary>
    function Flush: TArray<string>;
    /// <summary>Voller Pfad der Datei.</summary>
    function FileName: string;
  end;

  /// <summary>Neues Mitlesen von AFileName; ACodePage gilt für Zeilen, die kein gültiges UTF-8 sind.</summary>
  TAtlasLogTailFactory = reference to function(const AFileName: string; const AOpen: TAtlasLogOpen;
    ACodePage: Integer): IAtlasLogTail;

  /// <summary>Logik zum Mitlesen von Logdateien für das Hosting.</summary>
  TAtlasDebugLogTailLogic = record
    /// <summary>Neues Mitlesen einer Datei (TAtlasLogTail).</summary>
    NewLogTail: TAtlasLogTailFactory;
  end;

implementation

end.
