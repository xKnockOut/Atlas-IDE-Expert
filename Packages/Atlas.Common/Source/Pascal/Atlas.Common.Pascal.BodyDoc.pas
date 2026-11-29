unit Atlas.Common.Pascal.BodyDoc;

// Kommentar über dem Rumpf einer Methode finden (#2426): Der ///-Block steht
// oft nur über der Implementierung, nicht über der Deklaration in der Klasse.
// Gesucht wird der Rumpf im implementation-Teil nach Name und Parametertypen.

interface

uses
  Atlas.Common.Pascal.SyntaxTree;

type
  TBodyDoc = class
  public
    /// <summary>Text des ///-Blocks über dem Rumpf von AQualified (wie im Rumpf: TFoo.Bar, verschachtelt
    /// TAussen.TInnen.Bar; ohne Beachtung der Groß-/Kleinschreibung) mit den Parametertypen AParamTypes;
    /// ALine ist die Zeile des Rumpfkopfs (0-basiert). '' und ALine = -1 ohne Rumpf oder ohne Block. Ein
    /// einziger Rumpf ohne Parameterliste passt immer.</summary>
    class function Find(const AText, AQualified: string; const AParamTypes: TArray<string>;
      out ALine: Integer): string; overload; static;
    /// <summary>Wie oben mit dem schon geparsten Baum ATree von AText (der Aufrufer gibt ihn frei), damit
    /// wiederholte Aufrufe nicht neu parsen.</summary>
    class function Find(ATree: TSyntaxTree; const AText, AQualified: string; const AParamTypes: TArray<string>;
      out ALine: Integer): string; overload; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Lines,
  Atlas.Text.Names,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Pascal.RoutineBody,
  Atlas.Common.Pascal.Signatures,
  Atlas.Common.Pascal.XmlDoc;

/// <summary>Token des Namens im Kopf der Routine ARoutine: das erste Bezeichner-Token mit dem Kurznamen.</summary>
function NameTokenOf(const ATokens: TArray<TPascalToken>; ARoutine: TSyntaxNode): Integer;
var
  mIndex: Integer;
  mName: string;
begin
  mName := TTextNames.LastPart(ARoutine.Name);
  for mIndex := 0 to High(ATokens) do
  begin
    if ATokens[mIndex].Offset >= ARoutine.EndOffset then
    begin
      Break;
    end;
    if (ATokens[mIndex].Offset >= ARoutine.StartOffset) and
      (ATokens[mIndex].Kind = TPascalTokenKind.Identifier) and SameText(ATokens[mIndex].Text, mName) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

/// <summary>Rumpf zu AQualified und AParamTypes im implementation-Teil; nil ohne.</summary>
function FindBodyNode(ATree: TSyntaxTree; const AText, AQualified: string;
  const AParamTypes: TArray<string>): TSyntaxNode;
var
  mSection, mRoutine, mSingle: TSyntaxNode;
  mIndex, mCount: Integer;
  mHeader, mSingleHeader: TSignatureHeader;
begin
  Result := nil;
  mSection := ATree.Root.FindChild(TSyntaxKind.ImplementationSection);
  if mSection = nil then
  begin
    Exit;
  end;
  mCount := 0;
  mSingle := nil;
  mSingleHeader := Default(TSignatureHeader);
  for mIndex := 0 to mSection.ChildCount - 1 do
  begin
    mRoutine := mSection[mIndex];
    if (mRoutine.Kind = TSyntaxKind.RoutineDecl) and SameText(mRoutine.Name, AQualified) and
      (TRoutineBody.BodyOf(mRoutine) <> nil) and
      TPascalSignatures.ReadHeader(AText, ATree.Tokens, NameTokenOf(ATree.Tokens, mRoutine), mHeader) then
    begin
      Inc(mCount);
      mSingle := mRoutine;
      mSingleHeader := mHeader;
      if TTextNames.SameTypes(mHeader.ParamTypes, AParamTypes) then
      begin
        Exit(mRoutine);
      end;
    end;
  end;
  // Ohne Überladung darf der Rumpf die Parameter weglassen.
  if (mCount = 1) and (mSingleHeader.OpenToken < 0) then
  begin
    Result := mSingle;
  end;
end;

class function TBodyDoc.Find(const AText, AQualified: string; const AParamTypes: TArray<string>;
  out ALine: Integer): string;
var
  mTree: TSyntaxTree;
begin
  mTree := TSyntaxTreeCache.Parse(AText);
  try
    Result := Find(mTree, AText, AQualified, AParamTypes, ALine);
  finally
    mTree.Free;
  end;
end;

class function TBodyDoc.Find(ATree: TSyntaxTree; const AText, AQualified: string;
  const AParamTypes: TArray<string>; out ALine: Integer): string;
var
  mBody: TSyntaxNode;
begin
  Result := '';
  ALine := -1;
  mBody := FindBodyNode(ATree, AText, AQualified, AParamTypes);
  if mBody <> nil then
  begin
    Result := TXmlDoc.CommentAbove(TTextLines.SplitLines(AText), mBody.StartPos.Line);
    if Result <> '' then
    begin
      ALine := mBody.StartPos.Line;
    end;
  end;
end;

end.
