/// <summary>Vertrag der Diagnosen: Dienste der Prüfung, Diagnosen je Dokument und Stand der Projektprüfung.</summary>
unit Lsp.Contract.Diagnostics;

interface

uses
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Semantics.Contract;

type
  /// <summary>Symbole für das Dokument AUri; False, wenn kein Projekt sie festlegt.
  /// Wird im Hintergrund-Thread aufgerufen.</summary>
  TDefinesProvider = reference to function(const AUri: string; out ADefines: TArray<string>): Boolean;

  /// <summary>Gewählte Zielplattform und Konfiguration für AUri (#615); False = unbekannt.
  /// Hintergrund-Thread.</summary>
  TBuildTargetProvider = reference to function(const AUri: string; out APlatform, AConfig: string): Boolean;

  /// <summary>Index und Einstellungen für die uses-Prüfung (#284, #621); False ohne Index.</summary>
  TUsesContextProvider = reference to function(const AUri: string; out AContext: TUsesContext): Boolean;

  /// <summary>Zwischenstand der Diagnose (zweite Stufe): alle Meldungen außer den Treffern der Regeln, die andere
  /// Dateien lesen. AItems gehört dem Aufrufer. Hintergrund-Thread.</summary>
  TLspDiagnosticsInterim = reference to procedure(const AItems: TJSONArray);

  /// <summary>Diagnosen eines Dokuments, wie sie die Pull-Diagnosen brauchen.</summary>
  ILspSyntaxDiagnostics = interface
    ['{5D3B7A14-92C6-4E0F-8B51-F7A2C60D9E38}']
    /// <summary>Parameter von publishDiagnostics für ADocument; ACancelled bricht ab, AInterim bekommt den
    /// Zwischenstand vor den Regeln, die andere Dateien lesen (nil = ohne). Der Aufrufer übernimmt das Objekt.
    /// </summary>
    function Compute(const ADocument: ITextDocument; const ACancelled: TRuleCancelled;
      const AInterim: TLspDiagnosticsInterim): TJSONObject;
  end;

  /// <summary>Gründe, aus denen die Projektprüfung pausiert (atlas/workspaceCheck/pause).</summary>
  TLspCheckPause = record
  public const
    cCompile = 'compile';
    cDebug = 'debug';
    cIndex = 'index';
  end;

  /// <summary>Warteschlange der Projektprüfung für den Status (#1356).</summary>
  TWorkspaceCheckQueue = record
    /// <summary>Dateien, die noch drankommen.</summary>
    Waiting: Integer;
    /// <summary>1, während eine Datei geprüft wird, sonst 0.</summary>
    Running: Integer;
    /// <summary>Wartezeit der ältesten wartenden Datei; 0 ohne.</summary>
    OldestWaitMs: Int64;
  end;

implementation

end.
