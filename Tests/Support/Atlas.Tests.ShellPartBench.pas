unit Atlas.Tests.ShellPartBench;

// Testhilfe: Befehle eines Teils der Refactorings (TEditingCommandPart) oder eines Features ausführen, wie es der Server nach der
// Anmeldung tut. Dokumente, Index und Dateien im Speicher kommen von TLspRequestBench.

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.JsonRpc.Contract.Commands,
  Atlas.Common.Semantics.Contract,
  Atlas.Tests.LspRequests,
  Editing.Contract.CommandServices,
  Editing.Internals.CommandParts,
  Lsp.Adapters.Commands,
  Lsp.Contract.Diagnostics,
  Shell.Composition.Refactorings.Services;

type
  /// <summary>Ein Teil der Refactorings mit seinen Befehlen.</summary>
  TShellPartBench = class(TLspRequestBench)
  private
    FCommands: TLspCommands;
    FPart: TEditingCommandPart;
    FFeature: IServerCommandFeature;
    FSettings: TRefactoringSettings;
    FUses: TUsesContext;
    function SettingsFunc: TShellRefactoringSettingsFunc;
    function UsesFunc: TUsesContextProvider;
    function FilesFunc: TShellNamesFunc;
  public
    constructor Create;
    destructor Destroy; override;
    /// <summary>Dienste für den Teil: Index und Dateien der Prüfbank, kein Projekt.</summary>
    function Services: TShellRefactoringServices;
    /// <summary>Dieselben Dienste für Editing, ohne Aktionen zu Namenstabellen.</summary>
    function EditingServices: TEditingCommandServices;
    /// <summary>Übernimmt APart und meldet seine Befehle an.</summary>
    procedure Use(APart: TEditingCommandPart);
    /// <summary>Hält AFeature und meldet seine Befehle an.</summary>
    procedure UseFeature(const AFeature: IServerCommandFeature);
    /// <summary>Antwort des Befehls ACommand auf AArguments (JSON-Liste ohne Klammern) als JSON; bei EJsonRpcError
    /// ErrorText mit dessen Code.</summary>
    function Answer(const ACommand, AArguments: string): string;
    /// <summary>URI von AFileName als JSON-Text.</summary>
    class function Uri(const AFileName: string): string; static;
    /// <summary>Argumente URI und Position (ab 0).</summary>
    class function At(const AFileName: string; const APosition: TTextPosition): string; static;
    /// <summary>Einstellungen der Refactorings, am Anfang die Vorgaben.</summary>
    property Settings: TRefactoringSettings read FSettings write FSettings;
    /// <summary>uses-Umfeld aller Dateien, am Anfang leer.</summary>
    property UsesContext: TUsesContext read FUses write FUses;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Documents.Uris,
  Atlas.Common.JsonRpc.Contract,
  Shell.Composition.Refactorings.Editing,
  Shell.Composition.Refactorings.TestSupport;

{ TShellPartBench }

constructor TShellPartBench.Create;
begin
  inherited Create;
  FSettings := TRefactoringSettings.Default;
  FCommands := TLspCommands.Create;
end;

destructor TShellPartBench.Destroy;
begin
  FCommands.Free;
  FPart.Free;
  inherited;
end;

function TShellPartBench.SettingsFunc: TShellRefactoringSettingsFunc;
begin
  Result :=
    function(const AUri: string): TRefactoringSettings
    begin
      Result := FSettings;
    end;
end;

function TShellPartBench.UsesFunc: TUsesContextProvider;
begin
  Result :=
    function(const AUri: string; out AContext: TUsesContext): Boolean
    begin
      AContext := FUses;
      Result := True;
    end;
end;

function TShellPartBench.FilesFunc: TShellNamesFunc;
begin
  Result :=
    function: TArray<string>
    begin
      Result := Files;
    end;
end;

function TShellPartBench.Services: TShellRefactoringServices;
begin
  Result := NewRefactoringServices(Store, SettingsFunc());
  Result.Index := Index;
  Result.ReadText := Reader();
  Result.ProjectFiles := FilesFunc();
  Result.UsesContextFor := UsesFunc();
end;

function TShellPartBench.EditingServices: TEditingCommandServices;
begin
  Result := EditingServicesOf(Services, nil);
end;

procedure TShellPartBench.Use(APart: TEditingCommandPart);
begin
  FPart := APart;
  FPart.Register(FCommands);
end;

procedure TShellPartBench.UseFeature(const AFeature: IServerCommandFeature);
begin
  FFeature := AFeature;
  FFeature.RegisterCommands(FCommands);
end;

function TShellPartBench.Answer(const ACommand, AArguments: string): string;
var
  mArguments: TJSONArray;
  mResult: TJSONValue;
begin
  mArguments := TJSONObject.ParseJSONValue('[' + AArguments + ']') as TJSONArray;
  try
    try
      mResult := FCommands.Execute(ACommand, mArguments);
    except
      on E: EJsonRpcError do
        Exit(ErrorText(E.Code));
    end;
    try
      Result := mResult.ToJSON([]);
    finally
      mResult.Free;
    end;
  finally
    mArguments.Free;
  end;
end;

class function TShellPartBench.Uri(const AFileName: string): string;
begin
  Result := '"' + TDocumentUris.FromPath(AFileName) + '"';
end;

class function TShellPartBench.At(const AFileName: string; const APosition: TTextPosition): string;
begin
  Result := Format('%s,{"line":%d,"character":%d}', [Uri(AFileName), APosition.Line, APosition.Character]);
end;

end.
