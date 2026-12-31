/// <summary>Logik des Hover-Baums für das Hosting, umgesetzt mit den Internals des Features (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.HoverTree;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.HoverTree;

type
  /// <summary>Setzt IAtlasDebugHoverTreeLogic um.</summary>
  TAtlasDebugHoverTreeLogic = class(TInterfacedObject, IAtlasDebugHoverTreeLogic)
  public
    /// <inheritdoc/>
    function NewChanges: IAtlasValueChanges;
    /// <inheritdoc/>
    function NewTree(const AChanges: IAtlasValueChanges): IAtlasHoverTree;
    /// <inheritdoc/>
    function CompletionParams(const AUri: string; ALine: Integer; const AExpression: string): string;
    /// <inheritdoc/>
    function PropertiesOf(const AAnswer: string): TArray<string>;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.HoverTree;

{ TAtlasDebugHoverTreeLogic }

function TAtlasDebugHoverTreeLogic.NewChanges: IAtlasValueChanges;
begin
  Result := TAtlasValueChanges.Create;
end;

function TAtlasDebugHoverTreeLogic.NewTree(const AChanges: IAtlasValueChanges): IAtlasHoverTree;
begin
  Result := TAtlasHoverTree.Create(AChanges);
end;

function TAtlasDebugHoverTreeLogic.CompletionParams(const AUri: string; ALine: Integer;
  const AExpression: string): string;
begin
  Result := TAtlasHoverTree.CompletionParams(AUri, ALine, AExpression);
end;

function TAtlasDebugHoverTreeLogic.PropertiesOf(const AAnswer: string): TArray<string>;
begin
  Result := TAtlasHoverTree.PropertiesOf(AAnswer);
end;

end.
