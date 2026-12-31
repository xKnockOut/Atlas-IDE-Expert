/// <summary>Vertrag der Suchbefehle von Lsp: was sie vom Host brauchen.</summary>
unit Lsp.Contract.Search;

interface

uses
  System.SysUtils,
  Atlas.Common.History.Contract;

type
  /// <summary>Eigene Synonyme für die Datei AUri ("wort=synonym,synonym").</summary>
  TLspMeaningSynonyms = TFunc<string, TArray<string>>;

  /// <summary>True, solange der Index eines Projekts entsteht.</summary>
  TLspOutputIndexing = reference to function: Boolean;

  /// <summary>JSON-Objekt-Text deployment.required des Projekts (Plattform → Dateien); '' ohne.</summary>
  TLspRequiredFiles = reference to function(const AProjectFile: string): string;

  /// <summary>Versionsverwaltung zur Datei bzw. zum Ordner AFileName; False mit AError, wenn keine greift.</summary>
  TLspHistorySource = reference to function(const AFileName: string; out AVcs: ISymbolHistoryVcs;
    out AError: string): Boolean;

  /// <summary>Zeitlimit einer Anfrage in ms (requestTimeoutMs); 0 = ohne.</summary>
  TLspHistoryTimeout = reference to function: Cardinal;

implementation

end.
