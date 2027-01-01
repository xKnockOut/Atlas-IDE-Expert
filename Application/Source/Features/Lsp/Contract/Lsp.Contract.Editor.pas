/// <summary>Vertrag der Anfragen und Befehle im Editor: was der Host je Dokument liefert.</summary>
unit Lsp.Contract.Editor;

interface

uses
  Atlas.Common.Pascal.Contract,
  System.JSON,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Projects.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Semantics.Contract;

type
  /// <summary>Geltende Einstellungen des Dokuments AUri; das Feature liest seinen Abschnitt selbst.</summary>
  TLspSettingsFunc = reference to function(const AUri: string): TServerSettings;

  /// <summary>Sprachversion des Dokuments AUri (z. B. "12"); '' = neueste.</summary>
  TLspLanguageLevelFunc = reference to function(const AUri: string): string;

  /// <summary>Schreibt ANewText in AFileName; AEdit ist dieselbe Änderung als Edit (#473).</summary>
  TLspResourceStringWrite = reference to procedure(const AFileName, ANewText: string; const AEdit: TTextEdit);

  /// <summary>Vervollständigung an APosition in ADocument als Antwort von textDocument/completion; der Aufrufer
  /// übernimmt das Ergebnis.</summary>
  TLspCompletionFunc = reference to function(const ADocument: ITextDocument; const AUri: string;
    const APosition: TTextPosition; const ACancellation: IJsonRpcCancellationToken): TJSONValue;

  /// <summary>Was der Host zu den Direktiven eines Dokuments weiß.</summary>
  TLspDirectiveSource = record
    /// <summary>Das Dokument gehört zu einem Projekt; sonst ist Project leer.</summary>
    HasProject: Boolean;
    Project: TProjectInfo;
    IncludePaths: TArray<string>;
    /// <summary>Bedingte Symbole sind bekannt, dieselben wie beim Abblenden inaktiver Zweige.</summary>
    HasDefines: Boolean;
    Defines: TArray<string>;
    /// <summary>Antwort auf Declared(X) in Direktiven; nil = unbekannt.</summary>
    Declared: TDeclaredFunc;
    /// <summary>Codepages je Ordner für Include-Dateien; nil = UTF-8.</summary>
    Encodings: IFileEncodings;
  end;

  /// <summary>Direktiven des Dokuments AUri.</summary>
  TLspDirectiveSourceFunc = reference to function(const AUri: string): TLspDirectiveSource;

  /// <summary>Einstellungen der Refactorings für AUri.</summary>
  TLspRefactoringFunc = TRefactoringSettingsFunc;

  /// <summary>Angaben des Clients zu seinen Einstellungen.</summary>
  ILspClientSettings = interface
    ['{7E0C9A35-41B8-4D2F-A6E3-5C1D8F207B94}']
    /// <summary>Abschnitt atlas aus den Parametern von didChangeConfiguration als JSON; sonst ''.</summary>
    function EditorSettings(const AParams: TJSONValue): string;
    /// <summary>Sprache des Clients aus initialize (#1458): initializationOptions.locale (IDE-Plugin), sonst locale
    /// (LSP 3.16); '' ohne Angabe. Gewählt wird mit TAtlasLocale.Resolve.</summary>
    function Locale(const AParams: TJSONValue): string;
  end;

  /// <summary>Übernimmt ungespeicherten Text nach der Tipp-Pause in den Index (#492).</summary>
  ILspIndexRefresh = interface
    ['{C2A7F6E1-0D94-4B53-9E18-6A3B75D0C84F}']
    /// <summary>Text einer Pascal-Quelle hat sich geändert; andere Dateien werden ignoriert.</summary>
    procedure Changed(const AFileName, AText: string);
    /// <summary>Verwirft ein geplantes Neueinlesen für die geschlossene Datei AFileName.</summary>
    procedure Closed(const AFileName: string);
  end;

  /// <summary>uses-Listen je Datei seit der letzten Übernahme (#896).</summary>
  ILspUsesChanges = interface
    ['{19D5B0C7-E83A-4F64-B2C9-0F7E46A1D35B}']
    /// <summary>Haben sich die uses-Listen von AFileName gegenüber dem letzten Aufruf geändert? Beim ersten Aufruf je
    /// Datei True (der Stand davor ist unbekannt).</summary>
    function Changed(const AFileName, AText: string): Boolean;
    /// <summary>Datei geschlossen: Der nächste Changed gilt wieder als erster.</summary>
    procedure Forget(const AFileName: string);
  end;

  /// <summary>Weitere Code-Aktionen für einen Bereich.</summary>
  ILspExtraActions = interface
    ['{4B96D2F8-73CE-4A05-8D1B-E6F03C95A72D}']
    /// <summary>Code-Aktionen im Bereich ARange der Datei AUri; der Aufrufer übernimmt die Objekte.</summary>
    function Actions(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>;
  end;

implementation

end.
