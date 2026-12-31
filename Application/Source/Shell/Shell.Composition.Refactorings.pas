/// <summary>Fassade der Refactorings des Servers: legt die Teile an, meldet ihre Befehle an und liefert ihre
/// Code-Aktionen.</summary>
/// <remarks>
/// Internals-Rolle Shell: Fassade der Refactorings des Servers. Legt die Teile an, meldet ihre Befehle an und liefert
/// ihre Code-Aktionen in fester Reihenfolge (so stehen sie im Menü des Editors). Auch die Befehle des Debuggers
/// (Lsp.Adapters.Stepping, Lsp.Adapters.MethodBreakpoints) laufen hierüber, sie brauchen dieselben Dienste,
/// ebenso der Profiler (Shell.Composition.Profiler), den StopForeignWork beim Ende des Servers zuerst anhält.</remarks>
unit Shell.Composition.Refactorings;

interface

uses
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.JsonRpc.Contract.Commands,
  Lsp.Adapters.Commands,
  Shell.Composition.Refactorings.Services,
  Shell.Composition.Profiler;

type
  TShellRefactorings = class(TShellRefactoringPart)
  private
    FParts: TArray<TShellRefactoringPart>;
    /// <summary>Befehle des Debuggers aus dem Feature Lsp.</summary>
    FFeatures: TArray<IServerCommandFeature>;
    /// <summary>Einer der Teile (nicht besitzend).</summary>
    FProfiler: TShellProfiler;
  public
    /// <summary>Refactorings mit den Diensten AServices; legt alle Teile an.</summary>
    constructor Create(const AServices: TShellRefactoringServices);
    destructor Destroy; override;
    procedure Register(ACommands: TLspCommands); override;
    function Actions(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>; override;
    /// <summary>Erster Schritt beim Ende des Servers: hält einen laufenden Profiler-Lauf an und schreibt ihn, bevor
    /// der Client den Server nach seiner Schonfrist hart beendet.</summary>
    procedure StopForeignWork;
  end;

implementation

uses
  Shell.Composition.Refactorings.Structure,
  Shell.Composition.Refactorings.SplitUnit,
  Shell.Composition.Refactorings.Visibility,
  Shell.Composition.Refactorings.Conversions,
  Shell.Composition.Refactorings.Types,
  Shell.Composition.Refactorings.Fixes,
  Shell.Composition.Refactorings.Explain,
  Shell.Composition.Refactorings.Editing,
  Lsp.Adapters.Stepping,
  Lsp.Adapters.MethodBreakpoints;

{ TShellRefactorings }

constructor TShellRefactorings.Create(const AServices: TShellRefactoringServices);
var
  mProfiler: TShellProfiler;
begin
  inherited Create(AServices);
  mProfiler := TShellProfiler.Create(AServices);
  FParts := TArray<TShellRefactoringPart>.Create(TShellStructureRefactorings.Create(AServices),
    TShellSplitUnitRefactorings.Create(AServices),
    TShellVisibilityRefactorings.Create(AServices),
    TShellConversionRefactorings.Create(AServices), TShellTypeRefactorings.Create(AServices),
    TShellFixRefactorings.Create(AServices), TShellExplainRefactorings.Create(AServices),
    TShellEditingRefactorings.Create(AServices), mProfiler);
  FFeatures := TArray<IServerCommandFeature>.Create(TLspStepping.Create(BaseServices(AServices)),
    TLspMethodBreakpointCommands.Create(BaseServices(AServices)));
  // FParts besitzt ihn, FProfiler kennt ihn nur.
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
  for mPart in FParts do
  begin
    mPart.Register(ACommands);
  end;
  for mFeature in FFeatures do
  begin
    mFeature.RegisterCommands(ACommands);
  end;
end;

function TShellRefactorings.Actions(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>;
var
  mPart: TShellRefactoringPart;
begin
  Result := nil;
  for mPart in FParts do
  begin
    Result := Result + mPart.Actions(AUri, ARange);
  end;
end;

end.
