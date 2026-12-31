/// <summary>Quelle des Werkzeugs refactor im MCP-Modus: Dateien öffnen, Aktionen und Befehle weiterreichen.</summary>
/// <remarks>
/// Host-Adapter (#2150): setzt IMcpRefactorHost über dem Dokumentspeicher des Laufs und den Umbauten des Servers um.
/// Die Umbauten (IMcpRefactorActions) stellt die Shell zusammen.</remarks>
unit Adapters.Mcp.RefactorHost;

interface

uses
  System.JSON,
  Atlas.Common.Documents.Contract,
  Mcp.Contract.Refactor;

type
  /// <summary>Code-Aktionen und Befehle des Servers über einem Dokumentspeicher.</summary>
  IMcpRefactorActions = interface
    ['{7B1D2C64-3E0F-4C59-9A57-1F6E0B8D4A23}']
    /// <summary>Aktionen an ARange des Dokuments AUri; der Aufrufer gibt das Ergebnis frei.</summary>
    function ActionsAt(const AUri: string; const ARange: TTextRange): TJSONArray;
    /// <summary>Führt ACommand aus; der Aufrufer gibt das Ergebnis frei.</summary>
    function Execute(const ACommand: string; const AArguments: TJSONArray): TJSONValue;
  end;

  /// <summary>refactor über den Code-Aktionen des Servers; lebt so lange wie die Werkzeuge, die es halten.</summary>
  TMcpRefactorHostAdapter = class(TInterfacedObject, IMcpRefactorHost)
  private
    FDocuments: IDocumentStore;
    FActions: IMcpRefactorActions;
  public
    /// <summary>ADocuments nimmt die Datei eines Aufrufs auf; AActions arbeitet über demselben Speicher.</summary>
    constructor Create(const ADocuments: IDocumentStore; const AActions: IMcpRefactorActions);
    /// <inheritdoc/>
    procedure Open(const AFileName, AText: string);
    /// <inheritdoc/>
    procedure Close(const AFileName: string);
    /// <inheritdoc/>
    function Actions(const AFileName: string; const ARange: TTextRange): TJSONArray;
    /// <inheritdoc/>
    function Execute(const ACommand: string; const AArguments: TJSONArray): TJSONValue;
  end;

implementation

uses
  Atlas.Common.Documents.Uris;

{ TMcpRefactorHostAdapter }

constructor TMcpRefactorHostAdapter.Create(const ADocuments: IDocumentStore; const AActions: IMcpRefactorActions);
begin
  inherited Create;
  FDocuments := ADocuments;
  FActions := AActions;
end;

procedure TMcpRefactorHostAdapter.Open(const AFileName, AText: string);
begin
  FDocuments.Open(TDocumentUris.FromPath(AFileName), 'pascal', 1, AText);
end;

procedure TMcpRefactorHostAdapter.Close(const AFileName: string);
begin
  FDocuments.Close(TDocumentUris.FromPath(AFileName));
end;

function TMcpRefactorHostAdapter.Actions(const AFileName: string; const ARange: TTextRange): TJSONArray;
begin
  Result := FActions.ActionsAt(TDocumentUris.FromPath(AFileName), ARange);
end;

function TMcpRefactorHostAdapter.Execute(const ACommand: string; const AArguments: TJSONArray): TJSONValue;
begin
  Result := FActions.Execute(ACommand, AArguments);
end;

end.
