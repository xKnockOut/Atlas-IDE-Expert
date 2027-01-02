/// <summary>Symbole der Typparameter einer Datei für den SCIP-Export.</summary>
/// <remarks>
/// Framework-Feature Scip (#3959): Ein Typparameter ist ein Symbol unter dem Typ bzw. der Methode, die ihn vergibt
/// (TListe#[T]). Der Index führt Typparameter nur als Text; welcher Vergeber an einer Stelle gilt, sagt der Baum
/// (TTypeParameterOwners). Definition ist die Gruppe an der ersten Deklaration, die der Index als Symbol kennt; die
/// Köpfe der Rümpfe (TListe&lt;T&gt;.Suche&lt;U&gt;) und alle übrigen Stellen sind Verwendungen. Verdeckt eine lokale
/// Variable oder ein Parameter den Typparameter, gilt das Ziel der Namensauflösung.</remarks>
unit Atlas.Common.Scip.Internals.TypeParameters;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.Definitions,
  Atlas.Common.Semantics.TypeParameterOwners,
  Atlas.Common.Scip.Contract,
  Atlas.Common.Scip.Internals.Declarations;

type
  /// <summary>Typparameter eines Dokuments; sammelt die Symbolinformationen der gefundenen Definitionen.</summary>
  TScipTypeParameters = class
  private
    FTree: TSyntaxTree;
    FDeclarations: TScipDeclarations;
    FOwners: TTypeParameterOwners;
    /// <summary>Symbolinformationen in der Reihenfolge ihrer Definitionen.</summary>
    FInfos: TList<TScipSymbolInformation>;
    /// <summary>Symbolname des Typs bzw. der Methode vor der Gruppe von AOwner; '' beim Typ im Kopf eines Rumpfs, den
    /// der Index dort nicht führt.</summary>
    function NameOf(const AOwner: TTypeParameterOwner): string;
    /// <summary>Erster Vergeber in AOwners mit dem Typ bzw. der Methode von AOwners[AIndex], dessen Name im Index
    /// steht; ASymbol: dessen Symbolname. -1 ohne. Von überladenen Methoden zählt nur die mit demselben
    /// Symbolnamen.</summary>
    function DefiningOwner(const AOwners: TTypeParameterOwnerList; AIndex: Integer; out ASymbol: string): Integer;
    /// <summary>Zeigt ATarget auf eine lokale Variable oder einen Parameter, also auf keine der Gruppen von AOwners
    /// und kein Symbol des Index?</summary>
    function IsLocal(const AOwners: TTypeParameterOwnerList; const ATarget: TDefinitionTarget): Boolean;
    /// <summary>Kopf des Vergebers AOwner als Text: Name und Gruppe (TListe&lt;T: class&gt;).</summary>
    function HeadText(const AOwner: TTypeParameterOwner): string;
  public
    /// <summary>Typparameter im Baum ATree der Datei von ADeclarations; beide gehören dem Aufrufer.</summary>
    constructor Create(ATree: TSyntaxTree; ADeclarations: TScipDeclarations);
    destructor Destroy; override;
    /// <summary>Ist der Bezeichner ATokenIndex ein Typparameter? Nur für Bezeichner, die selbst keine Deklaration aus
    /// TScipDeclarations sind. ATargets: seine Ziele aus der Namensauflösung.
    /// ASymbol: Symbolname, ADefinition: Steht hier die Definition?</summary>
    function SymbolAt(ATokenIndex: Integer; const ATargets: TArray<TDefinitionTarget>; out ASymbol: string;
      out ADefinition: Boolean): Boolean;
    /// <summary>Symbolinformationen der Definitionen, die SymbolAt gefunden hat.</summary>
    function Infos: TArray<TScipSymbolInformation>;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.PathKeys,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Common.Scip.Internals.Symbols,
  Atlas.Common.Scip.Internals.Targets;

constructor TScipTypeParameters.Create(ATree: TSyntaxTree; ADeclarations: TScipDeclarations);
begin
  inherited Create;
  FTree := ATree;
  FDeclarations := ADeclarations;
  FOwners := TTypeParameterOwners.Create(ATree);
  FInfos := TList<TScipSymbolInformation>.Create;
end;

destructor TScipTypeParameters.Destroy;
begin
  FInfos.Free;
  FOwners.Free;
  inherited;
end;

function TScipTypeParameters.NameOf(const AOwner: TTypeParameterOwner): string;
var
  mTarget: TScipTarget;
begin
  Result := '';
  if (AOwner.NameToken >= 0) and FDeclarations.Find(FTree.Tokens[AOwner.NameToken].StartPos, '', mTarget) then
  begin
    Result := mTarget.Symbol;
  end;
end;

function TScipTypeParameters.DefiningOwner(const AOwners: TTypeParameterOwnerList; AIndex: Integer;
  out ASymbol: string): Integer;
var
  mIndex: Integer;
  mWanted: string;
begin
  mWanted := NameOf(AOwners[AIndex]);
  for mIndex := 0 to High(AOwners) do
  begin
    if AOwners[mIndex].SameOwner(AOwners[AIndex]) then
    begin
      ASymbol := NameOf(AOwners[mIndex]);
      if (ASymbol <> '') and ((mWanted = '') or (ASymbol = mWanted)) then
      begin
        Exit(mIndex);
      end;
    end;
  end;
  ASymbol := '';
  Result := -1;
end;

function TScipTypeParameters.IsLocal(const AOwners: TTypeParameterOwnerList;
  const ATarget: TDefinitionTarget): Boolean;
var
  mIndex: Integer;
  mGlobal: TScipTarget;
begin
  Result := False;
  if not TPathKeys.Same(ATarget.FileName, FDeclarations.Table.UnitIndex.FileName) or ATarget.IsWholeUnit or
    FDeclarations.Find(ATarget.SelectionRange.StartPos, ATarget.Container, mGlobal) then
  begin
    Exit;
  end;
  for mIndex := 0 to High(AOwners) do
  begin
    if TTextRange.Create(AOwners[mIndex].Group.StartPos, AOwners[mIndex].Group.EndPos).Encloses(
      ATarget.SelectionRange.StartPos) then
    begin
      Exit;
    end;
  end;
  Result := True;
end;

function TScipTypeParameters.HeadText(const AOwner: TTypeParameterOwner): string;
var
  mIndex: Integer;
begin
  Result := '';
  mIndex := AOwner.NameToken;
  while (mIndex <= High(FTree.Tokens)) and (FTree.Tokens[mIndex].Offset < AOwner.Group.EndOffset) do
  begin
    if IsCode(FTree.Tokens[mIndex]) then
    begin
      Result := Result + FTree.Tokens[mIndex].Text;
      if FTree.Tokens[mIndex].IsSymbol(',') or FTree.Tokens[mIndex].IsSymbol(':') or
        FTree.Tokens[mIndex].IsSymbol(';') then
      begin
        Result := Result + ' ';
      end;
    end;
    Inc(mIndex);
  end;
end;

function TScipTypeParameters.SymbolAt(ATokenIndex: Integer; const ATargets: TArray<TDefinitionTarget>;
  out ASymbol: string; out ADefinition: Boolean): Boolean;
var
  mOwners: TTypeParameterOwnerList;
  mOwner, mDefining, mOffset: Integer;
  mInfo: TScipSymbolInformation;
begin
  ASymbol := '';
  ADefinition := False;
  mOffset := FTree.Tokens[ATokenIndex].Offset;
  mOwners := FOwners.OwnersOf(FTree.Tokens[ATokenIndex].Text);
  mOwner := TTypeParameterOwners.IndexAt(mOwners, mOffset);
  Result := (mOwner >= 0) and not AfterDot(FTree.Tokens, ATokenIndex) and
    ((ATargets = nil) or not IsLocal(mOwners, ATargets[0]));
  if not Result then
  begin
    Exit;
  end;
  mDefining := DefiningOwner(mOwners, mOwner, ASymbol);
  if mDefining < 0 then
  begin
    Exit(False);
  end;
  ASymbol := TScipSymbols.TypeParameter(ASymbol, TPascalLexer.PlainName(FTree.Tokens[ATokenIndex].Text));
  ADefinition := mOwners[mDefining].DeclaresAt(mOffset);
  if ADefinition then
  begin
    mInfo := Default(TScipSymbolInformation);
    mInfo.Symbol := ASymbol;
    mInfo.Kind := TScipSymbols.cTypeParameterKind;
    mInfo.DisplayName := TPascalLexer.PlainName(FTree.Tokens[ATokenIndex].Text);
    mInfo.Documentation := TArray<string>.Create(TScipSymbols.CodeBlock(HeadText(mOwners[mDefining])));
    FInfos.Add(mInfo);
  end;
end;

function TScipTypeParameters.Infos: TArray<TScipSymbolInformation>;
begin
  Result := FInfos.ToArray;
end;

end.
