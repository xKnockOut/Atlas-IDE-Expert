/// <summary>Logik des Hover-Baums für das Hosting: setzt die Logik aus der Root und nimmt sie beim Abmelden
/// zurück.</summary>
/// <remarks>
/// Logik des Hover-Baums für das Hosting (#3093): füllt TAtlasDebugHoverTreeLogic mit TAtlasValueChanges und
/// TAtlasHoverTree (Root) und legt sie in TAtlasDebugHoverTreeSlot ab.</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.HoverTree;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.HoverTree;

/// <summary>Logik des Hover-Baums aus Root.</summary>
function HoverTreeLogic: TAtlasDebugHoverTreeLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseHoverTreeLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseHoverTreeLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic,
  Atlas.IDE.Debugger.Debug.Internals.HoverTree;

function HoverTreeLogic: TAtlasDebugHoverTreeLogic;
begin
  Result := Default(TAtlasDebugHoverTreeLogic);
  Result.NewChanges :=
    function: IAtlasValueChanges
    begin
      Result := TAtlasValueChanges.Create;
    end;
  Result.NewTree :=
    function(const AChanges: IAtlasValueChanges): IAtlasHoverTree
    begin
      Result := TAtlasHoverTree.Create(AChanges);
    end;
  Result.CompletionParams :=
    function(const AUri: string; ALine: Integer; const AExpression: string): string
    begin
      Result := TAtlasHoverTree.CompletionParams(AUri, ALine, AExpression);
    end;
  Result.PropertiesOf :=
    function(const AAnswer: string): TArray<string>
    begin
      Result := TAtlasHoverTree.PropertiesOf(AAnswer);
    end;
end;

procedure UseHoverTreeLogic;
begin
  TAtlasDebugHoverTreeSlot.Use(HoverTreeLogic);
end;

procedure ReleaseHoverTreeLogic;
begin
  TAtlasDebugHoverTreeSlot.Release;
end;

end.
