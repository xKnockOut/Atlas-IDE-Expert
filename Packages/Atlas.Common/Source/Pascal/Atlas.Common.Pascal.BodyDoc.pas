unit Atlas.Common.Pascal.BodyDoc;

// Kommentar über dem Rumpf einer Methode finden (#2426): Der ///-Block steht
// oft nur über der Implementierung, nicht über der Deklaration in der Klasse.
// Gesucht wird der Rumpf im implementation-Teil nach Name und Parametertypen.

interface

uses
  System.Generics.Collections,
  Atlas.Common.Pascal.SyntaxTree;

type
  /// <summary>Ein Rumpf im implementation-Teil: Parametertypen, ob der Kopf die Parameterliste weglässt, und
  /// die Zeile des Rumpfkopfs (0-basiert).</summary>
  TBodyDocEntry = record
    ParamTypes: TArray<string>;
    WithoutParams: Boolean;
    Line: Integer;
  end;

  /// <summary>Alle Rümpfe einer Unit, einmal aufgebaut, für viele Suchen (Regel xmldoc-mismatch): qualifizierter
  /// Name (ohne Beachtung der Groß-/Kleinschreibung) zu den Rümpfen in Quelltextreihenfolge.</summary>
  TBodyDocIndex = class
  strict private
    FLines: TArray<string>;
    FBodies: TDictionary<string, TArray<TBodyDocEntry>>;
    procedure Build(ATree: TSyntaxTree; const AText: string);
    procedure Add(const AQualified: string; const AEntry: TBodyDocEntry);
  public
    /// <summary>Index über den Baum ATree von AText; ATree wird nur hier gelesen.</summary>
    constructor Create(ATree: TSyntaxTree; const AText: string); overload;
    /// <summary>Wie oben mit den schon geteilten Zeilen ALines von AText.</summary>
    constructor Create(ATree: TSyntaxTree; const AText: string; const ALines: TArray<string>); overload;
    destructor Destroy; override;
    /// <summary>Wie TBodyDoc.Find.</summary>
    function Find(const AQualified: string; const AParamTypes: TArray<string>; out ALine: Integer): string;
  end;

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

/// <summary>Erstes Token ab AOffset (Binärsuche); Length(ATokens) ohne.</summary>
function FirstTokenFrom(const ATokens: TArray<TPascalToken>; AOffset: Integer): Integer;
var
  mLow, mHigh, mMiddle: Integer;
begin
  mLow := 0;
  mHigh := Length(ATokens);
  while mLow < mHigh do
  begin
    mMiddle := (mLow + mHigh) div 2;
    if ATokens[mMiddle].Offset < AOffset then
    begin
      mLow := mMiddle + 1;
    end
    else
    begin
      mHigh := mMiddle;
    end;
  end;
  Result := mLow;
end;

/// <summary>Token des Namens im Kopf der Routine ARoutine: das erste Bezeichner-Token mit dem Kurznamen.</summary>
function NameTokenOf(const ATokens: TArray<TPascalToken>; ARoutine: TSyntaxNode): Integer;
var
  mIndex: Integer;
  mName: string;
begin
  mName := TTextNames.LastPart(ARoutine.Name);
  for mIndex := FirstTokenFrom(ATokens, ARoutine.StartOffset) to High(ATokens) do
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

{ TBodyDocIndex }

constructor TBodyDocIndex.Create(ATree: TSyntaxTree; const AText: string);
begin
  Create(ATree, AText, TTextLines.SplitLines(AText));
end;

constructor TBodyDocIndex.Create(ATree: TSyntaxTree; const AText: string; const ALines: TArray<string>);
begin
  inherited Create;
  FLines := ALines;
  FBodies := TDictionary<string, TArray<TBodyDocEntry>>.Create;
  Build(ATree, AText);
end;

destructor TBodyDocIndex.Destroy;
begin
  FBodies.Free;
  inherited;
end;

procedure TBodyDocIndex.Add(const AQualified: string; const AEntry: TBodyDocEntry);
var
  mKey: string;
  mEntries: TArray<TBodyDocEntry>;
begin
  mKey := UpperCase(AQualified);
  if not FBodies.TryGetValue(mKey, mEntries) then
  begin
    mEntries := nil;
  end;
  SetLength(mEntries, Length(mEntries) + 1);
  mEntries[High(mEntries)] := AEntry;
  FBodies.AddOrSetValue(mKey, mEntries);
end;

procedure TBodyDocIndex.Build(ATree: TSyntaxTree; const AText: string);
var
  mSection, mRoutine: TSyntaxNode;
  mIndex: Integer;
  mHeader: TSignatureHeader;
  mEntry: TBodyDocEntry;
begin
  mSection := ATree.Root.FindChild(TSyntaxKind.ImplementationSection);
  if mSection = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mSection.ChildCount - 1 do
  begin
    mRoutine := mSection[mIndex];
    if (mRoutine.Kind = TSyntaxKind.RoutineDecl) and (TRoutineBody.BodyOf(mRoutine) <> nil) and
      TPascalSignatures.ReadHeader(AText, ATree.Tokens, NameTokenOf(ATree.Tokens, mRoutine), mHeader) then
    begin
      mEntry := Default(TBodyDocEntry);
      mEntry.ParamTypes := Copy(mHeader.ParamTypes);
      mEntry.WithoutParams := mHeader.OpenToken < 0;
      mEntry.Line := mRoutine.StartPos.Line;
      Add(mRoutine.Name, mEntry);
    end;
  end;
end;

function TBodyDocIndex.Find(const AQualified: string; const AParamTypes: TArray<string>;
  out ALine: Integer): string;
var
  mEntries: TArray<TBodyDocEntry>;
  mIndex, mBodyLine: Integer;
begin
  Result := '';
  ALine := -1;
  if not FBodies.TryGetValue(UpperCase(AQualified), mEntries) then
  begin
    Exit;
  end;
  mBodyLine := -1;
  for mIndex := 0 to High(mEntries) do
  begin
    if TTextNames.SameTypes(mEntries[mIndex].ParamTypes, AParamTypes) then
    begin
      mBodyLine := mEntries[mIndex].Line;
      Break;
    end;
  end;
  // Ohne Überladung darf der Rumpf die Parameter weglassen.
  if (mBodyLine < 0) and (Length(mEntries) = 1) and mEntries[0].WithoutParams then
  begin
    mBodyLine := mEntries[0].Line;
  end;
  if mBodyLine >= 0 then
  begin
    Result := TXmlDoc.CommentAbove(FLines, mBodyLine);
    if Result <> '' then
    begin
      ALine := mBodyLine;
    end;
  end;
end;

{ TBodyDoc }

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
  mIndex: TBodyDocIndex;
begin
  mIndex := TBodyDocIndex.Create(ATree, AText);
  try
    Result := mIndex.Find(AQualified, AParamTypes, ALine);
  finally
    mIndex.Free;
  end;
end;

end.
