unit Lsp.Hover.Bindings;

// Eingesetzte Typargumente im Hover (#2566): Über einem Mitglied eines generischen Typs (FFindings.Add bei
// FFindings: TObjectList<TFinding>) zeigt der Hover die Deklaration mit den Typargumenten der Instanz
// ("function Add(const Value: TFinding): Integer;") und darunter die Bindung samt Herkunft
// ("T = TFinding · aus FFindings: TObjectList<TFinding>").
//
// Die Bindungen liefert die Namensauflösung (TResolvedSymbol.Bindings, #263), auch über die Vererbung. Ersetzt
// wird wie im Parameter-Hint (#450): Typargumente ohne Unit (TResolverQueries.UnqualifyBindings), eingesetzt mit
// TPascalTypeTexts.SubstituteWords. Bindungen, die nicht sicher sind (das aufgelöste Symbol ist nicht das Ziel
// der Definition, ein Typargument ist leer oder selbst ein Typparameter), ersetzen nichts.

interface

uses
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Lsp.HoverTypes;

type
  /// <summary>Ein gebundener Typparameter: T = TFinding.</summary>
  THoverBinding = record
    Name: string;
    TypeText: string;
    /// <summary>Fundort des (äußersten) Typs; Target.FileName '' bei eingebauten Typen.</summary>
    Target: THoverTypeRef;
  end;

  /// <summary>Wo das Symbol steht, dessen Bindungen der Hover sucht.</summary>
  THoverBindingSite = record
    Resolver: TNameResolver;
    /// <summary>Unit der Datei mit dem Hover: Von dort werden die Typargumente aufgelöst.</summary>
    FromUnit: TUnitIndex;
    Tree: TSyntaxTree;
    FileName: string;
    Position: TTextPosition;
    /// <summary>Datei und Namensanfang des Ziels der Definition.</summary>
    TargetFile: string;
    TargetStart: TTextPosition;
  end;

  THoverBindings = record
    Items: TArray<THoverBinding>;
    /// <summary>Deklaration ohne Ersetzung (function Add(const Value: T): Integer;).</summary>
    Generic: string;
    /// <summary>Name und Typ des Ausdrucks vor dem Punkt (FFindings: TObjectList&lt;TFinding&gt;); '' ohne.</summary>
    Origin: string;
    function IsEmpty: Boolean;
    /// <summary>"K = string, V = TList&lt;TFinding&gt;".</summary>
    function ItemsText: string;
    /// <summary>Die Bindungen mit Herkunft: "T = TFinding · aus FFindings: TObjectList&lt;TFinding&gt;".</summary>
    function LineText: string;
    /// <summary>Für den Atlas-Tooltip (atlas.bindings); nil ohne Bindungen. Der Aufrufer übernimmt das Objekt.
    /// </summary>
    function ToJson: TJSONObject;
    /// <summary>Bindungen des Symbols an ASite.Position; ersetzt sie in ADeclaration, wenn es welche gibt.
    /// </summary>
    class function Apply(const ASite: THoverBindingSite; var ADeclaration: string): THoverBindings; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.TypeTexts,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TBindingText = (From);

const
  cTexts: array[TBindingText] of TAtlasText = (
    (De: ' · aus %s'; En: ' · from %s'));

{$SCOPEDENUMS OFF}

/// <summary>Index des Tokens, in dem APosition steht; -1 ohne.</summary>
function TokenAt(const ATokens: TArray<TPascalToken>; const APosition: TTextPosition): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(ATokens) do
  begin
    if (TTextPosition.Compare(ATokens[mIndex].StartPos, APosition) <= 0) and
      (TTextPosition.Compare(APosition, ATokens[mIndex].EndPos) < 0) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

/// <summary>Name und Typ des Bezeichners direkt vor dem Punkt vor APosition ("FFindings: TObjectList&lt;TFinding&gt;");
/// ohne Typangabe (var X := …) der Typ des Mitglieds mit den Bindungen. '' ohne Punkt davor.</summary>
function OriginOf(const ASite: THoverBindingSite; const AMember: TResolvedSymbol;
  const ABindings: TArray<string>): string;
var
  mTokens: TArray<TPascalToken>;
  mIndex: Integer;
  mQualifier: TResolvedSymbol;
  mType: string;
begin
  Result := '';
  mTokens := ASite.Tree.Tokens;
  mIndex := TokenAt(mTokens, ASite.Position);
  if (mIndex < 2) or not mTokens[mIndex - 1].IsSymbol('.') or
    (mTokens[mIndex - 2].Kind <> TPascalTokenKind.Identifier) then
  begin
    Exit;
  end;
  mQualifier := ASite.Resolver.Resolve(ASite.Tree, ASite.FileName, mTokens[mIndex - 2].StartPos);
  if not mQualifier.Found then
  begin
    Exit;
  end;
  mType := ASite.Resolver.Queries.UnqualifyType(mQualifier.TypeName);
  // Der Index trägt die Typargumente getrennt (TypeName TObjectList, TypeArgs TFinding, #263).
  if (mType <> '') and (mQualifier.TypeArgs <> '') and (Pos('<', mType) = 0) then
  begin
    mType := mType + '<' + ASite.Resolver.Queries.UnqualifyType(mQualifier.TypeArgs) + '>';
  end;
  if mType = '' then
  begin
    mType := TPascalTypeTexts.GenericName(AMember.Container, ABindings);
  end;
  Result := mQualifier.Name + ': ' + mType;
end;

/// <summary>Das aufgelöste Symbol ist das Ziel der Definition und jedes Typargument ist ein bekannter Typ.</summary>
function IsSafe(const ASite: THoverBindingSite; const AResolved: TResolvedSymbol;
  const ABindings: TArray<string>): Boolean;
var
  mBinding, mValue: string;
begin
  Result := (Length(ABindings) > 0) and SameText(AResolved.FileName, ASite.TargetFile) and
    (AResolved.SelectionRange.StartPos = ASite.TargetStart);
  for mBinding in ABindings do
  begin
    mValue := Copy(mBinding, Pos('=', mBinding) + 1, MaxInt);
    // Ungebunden (T=T) oder leer: nur vermutet.
    Result := Result and (Pos('=', mBinding) > 1) and (mValue <> '') and
      not SameText(mValue, Copy(mBinding, 1, Pos('=', mBinding) - 1));
  end;
end;

/// <summary>Fundort des äußersten Typs in ATypeText, aufgelöst aus AFromUnit.</summary>
function TargetOf(const ASite: THoverBindingSite; const ATypeText: string): THoverTypeRef;
var
  mLink: THoverLink;
begin
  Result := Default(THoverTypeRef);
  Result.Name := ATypeText;
  for mLink in TLspHoverTypes.Links(ASite.Resolver, ASite.FromUnit, ATypeText, '') do
  begin
    if mLink.Start = 0 then
    begin
      Result := mLink.Target;
      Result.Name := ATypeText;
      Exit;
    end;
  end;
end;

{ THoverBindings }

function THoverBindings.IsEmpty: Boolean;
begin
  Result := Length(Items) = 0;
end;

function THoverBindings.ItemsText: string;
var
  mItem: THoverBinding;
begin
  Result := '';
  for mItem in Items do
  begin
    if Result <> '' then
    begin
      Result := Result + ', ';
    end;
    Result := Result + mItem.Name + ' = ' + mItem.TypeText;
  end;
end;

function THoverBindings.LineText: string;
begin
  Result := ItemsText;
  if (Result <> '') and (Origin <> '') then
  begin
    Result := Result + cTexts[TBindingText.From].Fmt([Origin]);
  end;
end;

function THoverBindings.ToJson: TJSONObject;
var
  mItems: TJSONArray;
  mItem: THoverBinding;
  mJson: TJSONObject;
begin
  Result := nil;
  if IsEmpty then
  begin
    Exit;
  end;
  Result := TJSONObject.Create;
  Result.AddPair('declaration', Generic);
  if Origin <> '' then
  begin
    Result.AddPair('origin', Origin);
  end;
  mItems := TJSONArray.Create;
  for mItem in Items do
  begin
    mJson := TJSONObject.Create;
    mJson.AddPair('name', mItem.Name);
    mJson.AddPair('type', mItem.TypeText);
    if mItem.Target.FileName <> '' then
    begin
      mJson.AddPair('file', mItem.Target.FileName);
      mJson.AddPair('line', TJSONNumber.Create(mItem.Target.Line));
      mJson.AddPair('character', TJSONNumber.Create(mItem.Target.Character));
    end;
    mItems.AddElement(mJson);
  end;
  Result.AddPair('items', mItems);
  Result.AddPair('text', LineText);
end;

class function THoverBindings.Apply(const ASite: THoverBindingSite; var ADeclaration: string): THoverBindings;
var
  mResolved: TResolvedSymbol;
  mBindings: TArray<string>;
  mBinding: string;
  mItem: THoverBinding;
  mSubstituted: string;
begin
  Result := Default(THoverBindings);
  if (ASite.Resolver = nil) or (ASite.Tree = nil) then
  begin
    Exit;
  end;
  mResolved := ASite.Resolver.Resolve(ASite.Tree, ASite.FileName, ASite.Position);
  mBindings := ASite.Resolver.Queries.UnqualifyBindings(mResolved.Bindings);
  if not IsSafe(ASite, mResolved, mBindings) then
  begin
    Exit;
  end;
  mSubstituted := TPascalTypeTexts.SubstituteWords(ADeclaration, mBindings);
  // Kommt kein Typparameter in der Deklaration vor (Feld vom Typ Integer), bleibt der Hover wie bisher.
  if mSubstituted = ADeclaration then
  begin
    Exit;
  end;
  for mBinding in mBindings do
  begin
    mItem.Name := Copy(mBinding, 1, Pos('=', mBinding) - 1);
    mItem.TypeText := Copy(mBinding, Pos('=', mBinding) + 1, MaxInt);
    mItem.Target := TargetOf(ASite, mItem.TypeText);
    Result.Items := Result.Items + [mItem];
  end;
  Result.Generic := ADeclaration;
  Result.Origin := OriginOf(ASite, mResolved, mBindings);
  ADeclaration := mSubstituted;
end;

initialization
  TAtlasTextTables.Add('Lsp.Hover.Bindings', cTexts);

end.
