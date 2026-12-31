/// <summary>Contract des Framework-Features Logging: Stufen, Logeintrag, Logger (API) und Senke (SPI); keine Diagnose
/// über stdout.</summary>
/// <remarks>
/// Alle Diagnoseausgaben laufen über ILogger, nie über stdout. Namen, Pfade und fremder Text sind im Text eines
/// Eintrags gekennzeichnet (Atlas.Text.LogMarks, #1478). Senken, die Klartext schreiben, nehmen TLogEntryText
/// (Atlas.Common.Logging.EntryText); anonym schreibende ersetzen die Kennzeichen selbst.</remarks>
unit Atlas.Common.Logging.Contract;

interface

{$SCOPEDENUMS ON}

uses
  System.SysUtils;

type
  /// <summary>Stufe eines Logeintrags, aufsteigend nach Wichtigkeit.</summary>
  TLogLevel = (Debug, Info, Warning, Error);

  /// <summary>Ein Logeintrag. Unveränderlich nach dem Erzeugen.</summary>
  TLogEntry = record
  private
    FTimestamp: TDateTime;
    FLevel: TLogLevel;
    FText: string;
  public
    /// <summary>AText darf Kennzeichen (TLogMarks) tragen.</summary>
    constructor Create(ATimestamp: TDateTime; ALevel: TLogLevel; const AText: string);
    /// <summary>Einzeilige Darstellung, z. B. "2026-10-07 19:50:00.123 [INFO] Text", mit den Kennzeichen des
    /// Texts.</summary>
    function ToText: string;
    /// <summary>Ortszeit, zu der der Eintrag entstand.</summary>
    property Timestamp: TDateTime read FTimestamp;
    /// <summary>Stufe des Eintrags; Senken und Logger filtern nach ihr.</summary>
    property Level: TLogLevel read FLevel;
    /// <summary>Text mit Kennzeichen (TLogMarks); Klartext über TLogEntryText.Plain.</summary>
    property Text: string read FText;
  end;

  /// <summary>Ziel für Logeinträge (SPI), z. B. Debug-Ausgabe, Datei, stderr.</summary>
  ILogSink = interface
    ['{0E7B6C1D-9A43-4E0F-8D25-6F1B2C3A4D51}']
    /// <summary>Schreibt einen Eintrag. Darf selbst nicht loggen.</summary>
    procedure Write(const AEntry: TLogEntry);
  end;

  /// <summary>Die letzten Logzeilen für den Fehlerbericht (#108). Threadsicher.</summary>
  IRecentLogLines = interface
    ['{2F8D6A41-7C3E-4B19-8E50-1A9C4D7B3E62}']
    /// <summary>Gemerkte Zeilen, älteste zuerst, je Eintrag wie TLogEntry.ToText.</summary>
    function Lines: TArray<string>;
  end;

  /// <summary>Zentraler Zugang zum Logging (API). Threadsicher.</summary>
  ILogger = interface
    ['{7C2D4E91-3B5A-4F68-A1C0-2E9D8B7F6A13}']
    /// <summary>Schreibt AText (darf Kennzeichen tragen) mit der Stufe ALevel an alle Senken, deren Mindeststufe
    /// erreicht ist; threadsicher, wirft nie wegen einer Senke.</summary>
    procedure Log(ALevel: TLogLevel; const AText: string);
    /// <summary>Wie Log mit Stufe Debug.</summary>
    procedure Debug(const AText: string);
    /// <summary>Wie Log mit Stufe Info.</summary>
    procedure Info(const AText: string);
    /// <summary>Wie Log mit Stufe Warning.</summary>
    procedure Warning(const AText: string);
    /// <summary>Wie Log mit Stufe Error.</summary>
    procedure Error(const AText: string);
  end;

implementation

const
  cLevelNames: array[TLogLevel] of string = ('DEBUG', 'INFO', 'WARNING', 'ERROR');

{ TLogEntry }

constructor TLogEntry.Create(ATimestamp: TDateTime; ALevel: TLogLevel; const AText: string);
begin
  FTimestamp := ATimestamp;
  FLevel := ALevel;
  FText := AText;
end;

function TLogEntry.ToText: string;
begin
  Result := FormatDateTime('yyyy"-"mm"-"dd hh":"nn":"ss"."zzz', FTimestamp) +
    ' [' + cLevelNames[FLevel] + '] ' + FText;
end;

end.
