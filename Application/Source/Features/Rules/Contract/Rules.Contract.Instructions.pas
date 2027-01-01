/// <summary>Anweisungsdateien für KI-Assistenten: Stand und Schreiben des Konventionsabschnitts (#2615).</summary>
/// <remarks>
/// Rules.Providers.InstructionFiles setzt den Vertrag um. Den Zugriff auf die Dateien gibt der Host hinein.</remarks>
unit Rules.Contract.Instructions;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Configuration.Contract;

const
  /// <summary>Befehl des Plugins für die Anweisungsdateien.</summary>
  cInstructionsCommand = 'atlas.server.assistantInstructions';

type
{$SCOPEDENUMS ON}
  /// <summary>Stand des Abschnitts in einer Datei: aktuell, veraltet oder (noch) nicht vorhanden.</summary>
  TInstructionsState = (Current, Stale, Missing);
{$SCOPEDENUMS OFF}

  /// <summary>Liest eine Datei; False, wenn sie fehlt.</summary>
  TRuleInstructionsRead = reference to function(const AFileName: string; out ABytes: TBytes): Boolean;
  /// <summary>Schreibt eine Datei so, dass kein Leser einen halben Stand sieht; False mit Grund in AError.</summary>
  TRuleInstructionsWrite = reference to function(const AFileName: string; const ABytes: TBytes;
    out AError: string): Boolean;

  /// <summary>Eine Anweisungsdatei: Stand vor dem Lauf, alter und neuer Abschnitt, ob geschrieben.</summary>
  TInstructionsFile = record
    /// <summary>Wie in atlas.json angegeben.</summary>
    FileName: string;
    State: TInstructionsState;
    /// <summary>Vorhandener Abschnitt ('' ohne), Umbrüche als #10.</summary>
    OldSection: string;
    NewSection: string;
    Written: Boolean;
    /// <summary>Grund, wenn Schreiben scheiterte; sonst ''.</summary>
    Error: string;
  end;

  /// <summary>Stand und Schreiben der Anweisungsdateien eines Ordners mit den eingebauten Regeln.</summary>
  IRuleInstructionFiles = interface
    ['{0D8B4F63-A72E-4915-B6C0-3E9F1A57D284}']
    /// <summary>Stand jeder Datei aus ASettings.AssistantsInstructionFiles unter ARoot; mit AWrite werden
    /// veraltete und fehlende Abschnitte geschrieben. ALanguage ist die Sprache des Abschnitts ("de", sonst englisch).
    /// </summary>
    function Run(const ARoot: string; const ASettings: TServerSettings; const ALanguage: string;
      AWrite: Boolean): TArray<TInstructionsFile>;
    /// <summary>Soll der Befehl schreiben? [{"write": true}]; sonst nur der Stand.</summary>
    function WriteRequested(const AArguments: TJSONArray): Boolean;
    /// <summary>URI aus [{"uri": …}]; '' ohne.</summary>
    function UriOf(const AArguments: TJSONArray): string;
    /// <summary>Antwort des Befehls: {"files": [{"file", "state", "old", "new", "written", "error"}], "stale": n}.
    /// Der Aufrufer übernimmt das Objekt.</summary>
    function ToJson(const AFiles: TArray<TInstructionsFile>): TJSONObject;
    /// <summary>Anzahl der Dateien, deren Abschnitt nach dem Lauf nicht aktuell ist.</summary>
    function StaleCount(const AFiles: TArray<TInstructionsFile>): Integer;
  end;

implementation

end.
