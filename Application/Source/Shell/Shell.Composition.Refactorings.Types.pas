/// <summary>„Typ ändern“ (#2153): Datenfluss und Prüfung für das Feature Editing.</summary>
/// <remarks>Übersetzt den Datenfluss des Sprachservers (Lsp.Adapters.DataFlow) in die Typen aus
/// Editing.Contract.ChangeType; die Prüfung mit den Regeln „Compiler vorab“ steht in Adapters.Editing.ChangeTypeCheck.
/// Editing kennt beide Features nicht.</remarks>
unit Shell.Composition.Refactorings.Types;

interface

uses
  Editing.Adapters.RefactoringCommands,
  Editing.Contract.ChangeType,
  Shell.Composition.Refactorings.Services;

type
  /// <summary>Was „Typ ändern“ aus anderen Features bekommt.</summary>
  TShellChangeType = record
    /// <summary>Datenfluss über den Index und die gelesenen Dateien aus AServices.</summary>
    class function Flow(const AServices: TShellRefactoringServices): TEditingFlowFunc; static;
    /// <summary>Prüfung mit den Regeln „Compiler vorab“ aus dem Regelumfeld von AServices.</summary>
    class function Check(const AServices: TShellRefactoringServices): TChangeTypeCheck; static;
  end;

implementation

uses
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.References,
  Adapters.Editing.ChangeTypeCheck,
  Lsp.Adapters.DataFlow,
  Shell.Composition.Rules;

/// <summary>Erste Stelle eines Knotens des Datenflusses.</summary>
function FlowPlace(const ANode: TDataFlowNode): TChangeTypePlace;
begin
  Result := Default(TChangeTypePlace);
  if ANode.Places <> nil then
  begin
    Result := TChangeTypePlace.Create(ANode.Places[0].FileName, ANode.Places[0].Position, ANode.Places[0].LineText);
  end;
end;

/// <summary>Kanten von „Typ ändern“ aus einem Knoten des Datenflusses: unsichere Kante, Symbole des Projekts und
/// von außen, ein Wert, der das Projekt verlässt; Konstanten und Zyklen zählen nicht.</summary>
function NodeLinks(const ANode: TDataFlowNode): TArray<TChangeTypeLink>;
var
  mLink: TChangeTypeLink;
  mSymbol: TDataFlowSymbol;
begin
  Result := nil;
  mLink := Default(TChangeTypeLink);
  mLink.Via := ANode.Via;
  mLink.Place := FlowPlace(ANode);
  if ANode.Unsafe then
  begin
    mLink.Kind := TChangeTypeLinkKind.Unsafe;
    mLink.Reason := ANode.UnsafeReason;
    Exit(TArray<TChangeTypeLink>.Create(mLink));
  end;
  for mSymbol in ANode.Sources do
  begin
    mLink.Name := mSymbol.Name;
    mLink.FileName := mSymbol.FileName;
    mLink.Position := mSymbol.Position;
    if mSymbol.Leaf = TDataFlowLeaf.None then
    begin
      mLink.Kind := TChangeTypeLinkKind.Symbol;
      Result := Result + [mLink];
    end
    else if mSymbol.Leaf = TDataFlowLeaf.Outside then
    begin
      mLink.Kind := TChangeTypeLinkKind.Outside;
      Result := Result + [mLink];
    end;
  end;
  if (ANode.Sources = nil) and (ANode.Kind in [TDataFlowKind.Output, TDataFlowKind.Outside]) then
  begin
    mLink.Kind := TChangeTypeLinkKind.Leaves;
    Result := Result + [mLink];
  end;
end;

/// <summary>Datenfluss in beide Richtungen als Kanten von „Typ ändern“ (#2153); eigene Routine, damit die anonyme
/// Methode nur ihre Parameter einfängt.</summary>
function FlowOf(AResolver: TNameResolver; const AIndex: ISymbolIndex; const AFiles: TArray<string>;
  const AReadText: TReferenceReadText; const ASourceOf: TPascalSourceFunc): TChangeTypeFlow;
begin
  Result :=
    function(const AFileName: string; const APosition: TTextPosition): TArray<TChangeTypeLink>
    var
      mText: string;
      mRequest: TDataFlowRequest;
      mDirection: TDataFlowDirection;
      mNode: TDataFlowNode;
    begin
      Result := nil;
      if not AReadText(AFileName, mText) then
      begin
        Exit;
      end;
      mRequest := Default(TDataFlowRequest);
      mRequest.Resolver := AResolver;
      mRequest.Index := AIndex;
      mRequest.Tree := TSyntaxTreeCache.Parse(mText);
      try
        mRequest.FileName := AFileName;
        mRequest.Position := APosition;
        mRequest.Files := AFiles;
        mRequest.ReadText := AReadText;
        mRequest.SourceOf := ASourceOf;
        for mDirection := Low(TDataFlowDirection) to High(TDataFlowDirection) do
        begin
          mRequest.Direction := mDirection;
          for mNode in TLspDataFlow.Analyze(mRequest).Nodes do
          begin
            Result := Result + NodeLinks(mNode);
          end;
        end;
      finally
        mRequest.Tree.Free;
      end;
    end;
end;

/// <summary>Prüfung nach „Typ ändern“ (#2153) als Methodenreferenz; eigene Routine, damit die anonyme Methode nur
/// ihren Parameter einfängt.</summary>
function CheckOf(const ACheck: IChangeTypeCheck): TChangeTypeCheck;
begin
  Result :=
    function(const AFileName, AOldText, ANewText: string): TArray<TChangeTypeFinding>
    begin
      Result := ACheck.NewFindings(AFileName, AOldText, ANewText);
    end;
end;

/// <summary>Datenfluss je Namensauflösung und Dateien; eigene Routine, damit die anonyme Methode nur ihre Parameter
/// einfängt.</summary>
function FlowsOf(const AIndex: ISymbolIndex; const AReadText: TReferenceReadText;
  const ASourceOf: TPascalSourceFunc): TEditingFlowFunc;
begin
  Result :=
    function(AResolver: TNameResolver; const AFiles: TArray<string>): TChangeTypeFlow
    begin
      Result := FlowOf(AResolver, AIndex, AFiles, AReadText, ASourceOf);
    end;
end;

{ TShellChangeType }

class function TShellChangeType.Flow(const AServices: TShellRefactoringServices): TEditingFlowFunc;
begin
  Result := FlowsOf(AServices.Index, AServices.ReadText, AServices.SourceOf);
end;

class function TShellChangeType.Check(const AServices: TShellRefactoringServices): TChangeTypeCheck;
begin
  Result := CheckOf(TChangeTypeCheckAdapter.Create(AServices.RuleContextFor, TShellRules.Selection, TShellRules.Checks));
end;

end.
