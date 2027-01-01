/// <summary>Was refactor vom Server braucht: Code-Aktionen und Befehle für eine geöffnete Datei (#2150).</summary>
/// <remarks>
/// Der Host hält ein eigenes Dokument je Aufruf: Mcp öffnet die Datei mit ihrem Text, fragt Aktionen ab, führt Befehle
/// aus und schließt sie wieder (Mcp.Internals.RefactorSession).</remarks>
unit Mcp.Contract.Refactor;

interface

uses
  System.JSON,
  Atlas.Common.Documents.Contract;

type
  /// <summary>Umbauten des Servers für die geöffnete Datei.</summary>
  IMcpRefactorHost = interface
    ['{2BD0AEF6-9A39-4A3E-8966-B708304A4EA2}']
    /// <summary>Öffnet AFileName mit dem Text AText; er gilt bis Close vor dem Stand auf der Platte.</summary>
    procedure Open(const AFileName, AText: string);
    /// <summary>Schließt AFileName wieder.</summary>
    procedure Close(const AFileName: string);
    /// <summary>Code-Aktionen an ARange (ab 0) der geöffneten Datei als LSP-CodeAction-Liste. Der Aufrufer übernimmt
    /// das Array.</summary>
    function Actions(const AFileName: string; const ARange: TTextRange): TJSONArray;
    /// <summary>Führt einen Befehl des Servers aus (workspace/executeCommand); der Aufrufer übernimmt das Ergebnis.
    /// Fehler des Befehls als EJsonRpcError.</summary>
    function Execute(const ACommand: string; const AArguments: TJSONArray): TJSONValue;
  end;

implementation

end.
