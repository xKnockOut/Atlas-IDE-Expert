/// <summary>„Typ ändern“ (#2153): Datenfluss und Prüfung für das Feature Editing.</summary>
/// <remarks>Übersetzt den Datenfluss des Sprachservers (Lsp.Adapters.DataFlow) in die Typen aus
/// Editing.Contract.ChangeType; die Prüfung mit den Regeln „Compiler vorab“ steht in Adapters.Editing.ChangeTypeCheck.
/// Editing kennt beide Features nicht.</remarks>
unit Shell.Composition.Refactorings.Types;

interface

uses
  Editing.Contract.ChangeType,
  Editing.Contract.CommandServices,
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

type
  /// <summary>Datenfluss in beide Richtungen als Kanten von „Typ ändern“ (#2153), mit eigener Namensauflösung für
  /// einen Befehl.</summary>
  TShellChangeTypeFlow = class(TInterfacedObject)
  private
    FResolver: TNameResolver;
    FIndex: ISymbolIndex;
    FFiles: TArray<string>;
    FReadText: TReferenceReadText;
    FSourceOf: TPascalSourceFunc;
  public
    /// <summary>Datenfluss über AFiles mit Index, Namensräumen und Lesern aus AServices.</summary>
    constructor Create(const AServices: TShellRefactoringServices; const AFiles: TArray<string>);
    /// <summary>Gibt die Namensauflösung frei.</summary>
    destructor Destroy; override;
    /// <summary>Kanten des Symbols an APosition in AFileName; leer, wenn die Datei nicht lesbar ist.</summary>
    function Links(const AFileName: string; const APosition: TTextPosition): TArray<TChangeTypeLink>;
  end;

{ TShellChangeTypeFlow }

constructor TShellChangeTypeFlow.Create(const AServices: TShellRefactoringServices; const AFiles: TArray<string>);
begin
  inherited Create;
  FIndex := AServices.Index;
  FFiles := AFiles;
  FReadText := AServices.ReadText;
  FSourceOf := AServices.SourceOf;
  FResolver := TNameResolver.Create(AServices.Index, AServices.EnsureUnit);
  FResolver.Namespaces := AServices.Namespaces();
end;

destructor TShellChangeTypeFlow.Destroy;
begin
  FResolver.Free;
  inherited;
end;

function TShellChangeTypeFlow.Links(const AFileName: string; const APosition: TTextPosition): TArray<TChangeTypeLink>;
var
  mText: string;
  mRequest: TDataFlowRequest;
  mDirection: TDataFlowDirection;
  mNode: TDataFlowNode;
begin
  Result := nil;
  if not FReadText(AFileName, mText) then
  begin
    Exit;
  end;
  mRequest := Default(TDataFlowRequest);
  mRequest.Resolver := FResolver;
  mRequest.Index := FIndex;
  mRequest.Tree := TSyntaxTreeCache.Parse(mText);
  try
    mRequest.FileName := AFileName;
    mRequest.Position := APosition;
    mRequest.Files := FFiles;
    mRequest.ReadText := FReadText;
    mRequest.SourceOf := FSourceOf;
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

/// <summary>Datenfluss über AFiles; die Methodenreferenz hält das Objekt über seine Schnittstelle. Eigene Routine,
/// damit die anonyme Methode nur ihre Variablen einfängt.</summary>
function FlowOf(const AServices: TShellRefactoringServices; const AFiles: TArray<string>): TChangeTypeFlow;
var
  mFlow: TShellChangeTypeFlow;
  mHold: IInterface;
begin
  mFlow := TShellChangeTypeFlow.Create(AServices, AFiles);
  mHold := mFlow;
  Result :=
    function(const AFileName: string; const APosition: TTextPosition): TArray<TChangeTypeLink>
    begin
      Result := nil;
      if mHold <> nil then
      begin
        Result := mFlow.Links(AFileName, APosition);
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

{ TShellChangeType }

class function TShellChangeType.Flow(const AServices: TShellRefactoringServices): TEditingFlowFunc;
var
  mServices: TShellRefactoringServices;
begin
  mServices := AServices;
  Result :=
    function(const AFiles: TArray<string>): TChangeTypeFlow
    begin
      Result := FlowOf(mServices, AFiles);
    end;
end;

class function TShellChangeType.Check(const AServices: TShellRefactoringServices): TChangeTypeCheck;
begin
  Result := CheckOf(TChangeTypeCheckAdapter.Create(AServices.RuleContextFor, TShellRules.Selection, TShellRules.Checks));
end;

end.
