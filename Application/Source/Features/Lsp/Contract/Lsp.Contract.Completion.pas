/// <summary>Vertrag der Vervollständigung: was sie je Dokument vom Host erfragt und ihm meldet.</summary>
/// <remarks>
/// Contract des Hosted-Features Lsp: Rückrufe der Vervollständigung (Lsp.Adapters.Completion), die die Shell vor der
/// ersten Anfrage setzt. Rückrufe mit Einstellungen und Anfragen aus Atlas.Common.Completion stehen in
/// Lsp.Internals.Completion.Hooks, weil deren Typen im Root ihres Features liegen.</remarks>
unit Lsp.Contract.Completion;

interface

uses
  System.JSON,
  Atlas.Common.Index.Contract,
  Atlas.Common.Projects.Contract.UnitLookup,
  Atlas.Common.Completion.Contract;

type
  /// <summary>Präfix für Namensvorschläge (#452) der Art AKind im Projekt von AUri: Vorgabe der Projektdatei,
  /// sonst nach der Zählung im Index; '' ohne.</summary>
  TCompletionNamingFunc = reference to function(const AUri: string; AKind: TNamingKind): string;

  /// <summary>Sendet eine Benachrichtigung an den Client (z. B. $/progress); übernimmt AParams.</summary>
  TCompletionNotifyProc = reference to procedure(const AMethod: string; AParams: TJSONObject);

  /// <summary>Zeitmessung je Anfrage (#616), z. B. für ILogger.Debug.</summary>
  TCompletionLogProc = reference to procedure(const AText: string);

  /// <summary>Ist eine Funktion für das Dokument eingeschaltet (z. B. completeBlocks.docComment, #88)?</summary>
  TCompletionEnabledFunc = reference to function(const AUri: string): Boolean;

  /// <summary>Typen aus den Packages der IDE (atlas/ideTypes) für die Vervollständigung.</summary>
  TCompletionIdeTypesFunc = reference to function: TArray<TIdeTypeEntry>;

  /// <summary>Unit-Dateien aus Projektordner, Suchpfaden, Bibliotheks- und Browsing-Pfaden des Projekts zum Dokument
  /// AUri für die uses-Vervollständigung (#4019).</summary>
  TCompletionUnitFilesFunc = reference to function(const AUri: string): TArray<TUnitFileEntry>;

  /// <summary>Namensindex der Bibliothek zum Dokument AUri (#4020); leer, solange er nicht aufgebaut ist.</summary>
  TCompletionLibraryNamesFunc = reference to function(const AUri: string): TLibraryNames;

  /// <summary>Postfix-Vorlagen (#188) nach den Einstellungen eines Dokuments.</summary>
  TCompletionPostfixSettings = record
    /// <summary>Postfix-Vorlagen anbieten.</summary>
    Enabled: Boolean;
    /// <summary>for var Item in … (ab Delphi 10.3 und refactoring.inlineVar); sonst Eintrag im var-Abschnitt.
    /// </summary>
    InlineVar: Boolean;
  end;

  /// <summary>Postfix-Vorlagen für das Dokument AUri.</summary>
  TCompletionPostfixFunc = reference to function(const AUri: string): TCompletionPostfixSettings;

implementation

end.
