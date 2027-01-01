/// <summary>Fassade der Refactorings des Servers: legt die Teile an, meldet ihre Befehle an und liefert ihre
/// Code-Aktionen.</summary>
/// <remarks>
/// Host-Rolle Shell: Fassade der Refactorings des Servers. Die Refactorings selbst stehen in Editing
/// (Editing.Adapters.RefactoringCommands); dazu kommen die Befehle aus Lsp, die dieselben Dienste brauchen (Debugger,
/// Namenstabellen), das Erklären von Compilermeldungen und der Profiler (Shell.Composition.Profiler), den
/// StopForeignWork beim Ende des Servers zuerst anhält.</remarks>
unit Shell.Composition.Refactorings;

interface

uses
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.JsonRpc.Contract.Commands,
  Editing.Adapters.RefactoringCommands,
  Editing.Contract.CommandServices,
  Lsp.Adapters.Commands,
  Shell.Composition.Refactorings.Services,
  Shell.Composition.Profiler;

type
  TShellRefactorings = class
  private
    /// <summary>Refactorings mit Code-Aktionen; FFeatures hält sie.</summary>
    FEditing: TEditingRefactoringCommands;
    FEditingServices: TEditingCommandServices;
    /// <summary>Befehle der Features Editing und Lsp.</summary>
    FFeatures: TArray<IServerCommandFeature>;
    /// <summary>Teile der Shell.</summary>
    FParts: TArray<TShellRefactoringPart>;
    /// <summary>Einer der Teile (nicht besitzend).</summary>
    FProfiler: TShellProfiler;
  public
    /// <summary>Refactorings mit den Diensten AServices; legt alle Teile an.</summary>
    constructor Create(const AServices: TShellRefactoringServices);
    /// <summary>Gibt die Teile frei.</summary>
    destructor Destroy; override;
    /// <summary>Meldet die Befehle aller Teile an.</summary>
    procedure Register(ACommands: TLspCommands);
    /// <summary>Code-Aktionen der Refactorings für den Bereich.</summary>
    function Actions(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>;
    /// <summary>Erster Schritt beim Ende des Servers: hält einen laufenden Profiler-Lauf an und schreibt ihn, bevor
    /// der Client den Server nach seiner Schonfrist hart beendet.</summary>
    procedure StopForeignWork;
    /// <summary>Dienste, mit denen Editing arbeitet, auch für seine Quellen der Vervollständigung.</summary>
    property EditingServices: TEditingCommandServices read FEditingServices;
  end;

implementation

uses
  Shell.Composition.Refactorings.Editing,
  Shell.Composition.Refactorings.Explain,
  Lsp.Adapters.EnumTableCommands,
  Lsp.Adapters.Stepping,
  Lsp.Adapters.MethodBreakpoints;

{ TShellRefactorings }

constructor TShellRefactorings.Create(const AServices: TShellRefactoringServices);
var
  mTables: TLspEnumTableCommands;
  mEditing: TEditingRefactoringCommands;
  mProfiler: TShellProfiler;
begin
  inherited Create;
  mTables := TLspEnumTableCommands.Create(BaseServices(AServices), AServices.SettingsFor, AServices.ProjectFiles);
  FFeatures := TArray<IServerCommandFeature>.Create(mTables, TLspStepping.Create(BaseServices(AServices)),
    TLspMethodBreakpointCommands.Create(BaseServices(AServices)));
  FEditingServices := EditingServicesOf(AServices, mTables);
  // FFeatures hält ihn, FEditing kennt ihn nur.
  mEditing := TEditingRefactoringCommands.Create(FEditingServices);
  FFeatures := FFeatures + [mEditing];
  FEditing := mEditing;
  // FParts besitzt ihn, FProfiler kennt ihn nur.
  mProfiler := TShellProfiler.Create(AServices);
  FParts := TArray<TShellRefactoringPart>.Create(TShellExplainRefactorings.Create(AServices), mProfiler);
  FProfiler := mProfiler;
end;

destructor TShellRefactorings.Destroy;
var
  mPart: TShellRefactoringPart;
begin
  for mPart in FParts do
  begin
    mPart.Free;
  end;
  FParts := nil;
  FProfiler := nil;
  FEditing := nil;
  FFeatures := nil;
  inherited;
end;

procedure TShellRefactorings.StopForeignWork;
begin
  FProfiler.StopRun;
end;

procedure TShellRefactorings.Register(ACommands: TLspCommands);
var
  mFeature: IServerCommandFeature;
  mPart: TShellRefactoringPart;
begin
  for mFeature in FFeatures do
  begin
    mFeature.RegisterCommands(ACommands);
  end;
  for mPart in FParts do
  begin
    mPart.Register(ACommands);
  end;
end;

function TShellRefactorings.Actions(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>;
begin
  Result := FEditing.Actions(AUri, ARange);
end;

end.
