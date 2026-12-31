/// <summary>Refactoring-Befehle und ihre Code-Aktionen für den Server.</summary>
/// <remarks>Legt die Teile an (Editing.Internals.CommandParts.*), meldet ihre Befehle an und liefert ihre Code-Aktionen
/// in fester Reihenfolge; so stehen sie im Menü des Editors. Aktionen anderer Features reicht der Host herein, damit
/// sie ihren Platz dazwischen behalten.</remarks>
unit Editing.Adapters.RefactoringCommands;

interface

uses
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.JsonRpc.Contract.Commands,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.NameResolver,
  Editing.Internals.CommandParts;

type
  TEditingUriTextFunc = Editing.Internals.CommandParts.TEditingUriTextFunc;
  TEditingNamesFunc = Editing.Internals.CommandParts.TEditingNamesFunc;
  TEditingActionsFunc = Editing.Internals.CommandParts.TEditingActionsFunc;
  TEditingFlowFunc = Editing.Internals.CommandParts.TEditingFlowFunc;
  TEditingCommandServices = Editing.Internals.CommandParts.TEditingCommandServices;

  TEditingRefactoringCommands = class(TInterfacedObject, IServerCommandFeature)
  private
    /// <summary>Teile in der Reihenfolge ihrer Code-Aktionen.</summary>
    FParts: TArray<TEditingCommandPart>;
  public
    /// <summary>Befehle mit den Diensten AServices; legt alle Teile an.</summary>
    constructor Create(const AServices: TEditingCommandServices);
    /// <summary>Gibt die Teile frei.</summary>
    destructor Destroy; override;
    /// <summary>Meldet die Befehle an; sie laufen in der Reihenfolge der Nachrichten.</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
    /// <summary>Code-Aktionen aller Teile für den Bereich ARange der Datei AUri. Der Aufrufer übernimmt die Objekte.
    /// </summary>
    function Actions(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>;
    /// <summary>Stellen der Marke „braucht kein Self“ (#686) in ARange: Ende des Kopfs je Methode ohne Self.
    /// Mitglieder, Interfaces und Formular über AResolver und AReadText; für die Inlay-Hinweise.</summary>
    class function MethodMarkers(AResolver: TNameResolver; ATree: TSyntaxTree; const ATreeText, AFileName: string;
      const ARange: TTextRange; const AReadText: TDocumentReadText): TArray<TTextPosition>; static;
  end;

implementation

uses
  Editing.Internals.CommandParts.Conversions,
  Editing.Internals.CommandParts.Fixes,
  Editing.Internals.CommandParts.Source,
  Editing.Internals.CommandParts.SplitUnit,
  Editing.Internals.CommandParts.Structure,
  Editing.Internals.CommandParts.Types,
  Editing.Internals.CommandParts.Visibility,
  Editing.Internals.MethodWithoutSelf.Protocol;

{ TEditingRefactoringCommands }

constructor TEditingRefactoringCommands.Create(const AServices: TEditingCommandServices);
begin
  inherited Create;
  FParts := TArray<TEditingCommandPart>.Create(TEditingStructureCommands.Create(AServices),
    TEditingSplitUnitCommands.Create(AServices), TEditingVisibilityCommands.Create(AServices),
    TEditingConversionCommands.Create(AServices), TEditingTypeCommands.Create(AServices),
    TEditingFixCommands.Create(AServices), TEditingSourceCommands.Create(AServices));
end;

destructor TEditingRefactoringCommands.Destroy;
var
  mPart: TEditingCommandPart;
begin
  for mPart in FParts do
  begin
    mPart.Free;
  end;
  FParts := nil;
  inherited;
end;

procedure TEditingRefactoringCommands.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
var
  mPart: TEditingCommandPart;
begin
  for mPart in FParts do
  begin
    mPart.Register(ARegistrar);
  end;
end;

function TEditingRefactoringCommands.Actions(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>;
var
  mPart: TEditingCommandPart;
begin
  Result := nil;
  for mPart in FParts do
  begin
    Result := Result + mPart.Actions(AUri, ARange);
  end;
end;

class function TEditingRefactoringCommands.MethodMarkers(AResolver: TNameResolver; ATree: TSyntaxTree;
  const ATreeText, AFileName: string; const ARange: TTextRange;
  const AReadText: TDocumentReadText): TArray<TTextPosition>;
begin
  Result := TMethodWithoutSelfProtocol.MarkerPositions(AResolver, ATree, ATreeText, AFileName, ARange, AReadText);
end;

end.
