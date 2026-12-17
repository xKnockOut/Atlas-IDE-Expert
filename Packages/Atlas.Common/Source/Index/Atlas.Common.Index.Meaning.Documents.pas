/// <summary>Baut die Dokumente der Suche nach Bedeutung (#2294) aus dem Syntaxbaum: eines je Routine mit Rumpf und je
/// Typ.</summary>
/// <remarks>
/// Dokumente der Suche nach Bedeutung (#2294) aus dem Syntaxbaum einer Unit: eines je Routine mit Rumpf
/// (Methoden als TFoo.Bar) und eines je Typ.
///
/// Felder einer Routine: Name (Wortteile des letzten Namensteils), Doku (Kommentare über dem Rumpf, über der
/// Deklaration in der Klasse bzw. im interface), Kommentare und Strings im Rumpf, Zusammenhang (Klasse und Unit).
/// Felder eines Typs: Name, Doku über der Deklaration, Kommentare in der Deklaration, Zusammenhang (Unit und
/// Namen der Mitglieder). Konstanten und Variablen bekommen kein eigenes Dokument: Texttabellen würden sonst
/// jede Frage treffen.</remarks>
unit Atlas.Common.Index.Meaning.Documents;

interface

uses
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Index.Meaning;

type
  TMeaningDocuments = class
  public
    /// <summary>Dokumente der Unit AUnitName (Datei AFileName) aus ATree; nil ohne Baum.</summary>
    class function Build(ATree: TSyntaxTree; const AUnitName, AFileName: string): TArray<TMeaningDocument>;
      static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Common.Pascal.RoutineSignatures,
  Atlas.Common.Pascal.DeclarationParts;

type
  /// <summary>Ein Lauf von Build.</summary>
  TDocumentRun = class
  private
    FTree: TSyntaxTree;
    FUnitName: string;
    FFileName: string;
    FBuilder: TMeaningDocumentBuilder;
    /// <summary>Doku je Routinenname (klein): Kommentare über Methodenköpfen und Deklarationen im interface.
    /// </summary>
    FDocs: TDictionary<string, string>;
    function TokenText(AFrom, ATo: Integer; AKinds: TPascalTokenKinds): string;
    procedure CollectMemberDocs;
    procedure CollectInterfaceDocs(const AParts: TArray<TDeclarationPart>);
    function RoutineDocument(const APart: TDeclarationPart): TMeaningDocument;
    function TypeDocument(const APart: TDeclarationPart): TMeaningDocument;
  public
    constructor Create(ATree: TSyntaxTree; const AUnitName, AFileName: string);
    destructor Destroy; override;
    function Run: TArray<TMeaningDocument>;
  end;

{ TDocumentRun }

constructor TDocumentRun.Create(ATree: TSyntaxTree; const AUnitName, AFileName: string);
begin
  inherited Create;
  FTree := ATree;
  FUnitName := AUnitName;
  FFileName := AFileName;
  FBuilder := TMeaningDocumentBuilder.Create;
  FDocs := TDictionary<string, string>.Create;
end;

destructor TDocumentRun.Destroy;
begin
  FDocs.Free;
  FBuilder.Free;
  inherited Destroy;
end;

function TDocumentRun.TokenText(AFrom, ATo: Integer; AKinds: TPascalTokenKinds): string;
var
  mTokens: TArray<TPascalToken>;
  mIndex: Integer;
begin
  Result := '';
  mTokens := FTree.Tokens;
  mIndex := FTree.FirstTokenFrom(AFrom);
  while (mIndex <= High(mTokens)) and (mTokens[mIndex].Offset < ATo) do
  begin
    if mTokens[mIndex].Kind in AKinds then
    begin
      Result := Result + ' ' + mTokens[mIndex].Text;
    end;
    Inc(mIndex);
  end;
end;

procedure TDocumentRun.CollectMemberDocs;
var
  mHeader: TSyntaxNode;
  mStart, mLine: Integer;
  mKey: string;
begin
  for mHeader in TSyntaxNodes.OfKind(FTree.Root, TSyntaxKind.RoutineHeader) do
  begin
    if (mHeader.Parent = nil) or (mHeader.Parent.Kind = TSyntaxKind.RoutineDecl) then
    begin
      Continue;
    end;
    mStart := TDeclarationParts.CommentStart(FTree, mHeader, mLine);
    if mStart < mHeader.StartOffset then
    begin
      mKey := LowerCase(TRoutineSignatures.WithoutTypeParams(mHeader.EnclosingTypeName + '.' + mHeader.Name));
      FDocs.AddOrSetValue(mKey, TokenText(mStart, mHeader.StartOffset, [TPascalTokenKind.Comment]));
    end;
  end;
end;

procedure TDocumentRun.CollectInterfaceDocs(const AParts: TArray<TDeclarationPart>);
var
  mPart: TDeclarationPart;
begin
  for mPart in AParts do
  begin
    if (mPart.Kind = TDeclarationPartKind.Routine) and not mPart.IsBody and (mPart.StartOffset < mPart.DeclOffset) then
    begin
      FDocs.AddOrSetValue(LowerCase(mPart.Name), TokenText(mPart.StartOffset, mPart.DeclOffset,
        [TPascalTokenKind.Comment]));
    end;
  end;
end;

/// <summary>Letzter Teil eines Namens mit Punkten (Bar bei TFoo.Bar).</summary>
function LastName(const AName: string): string;
var
  mDot: Integer;
begin
  mDot := LastDelimiter('.', AName);
  Result := Copy(AName, mDot + 1, MaxInt);
end;

function TDocumentRun.RoutineDocument(const APart: TDeclarationPart): TMeaningDocument;
var
  mDoc: string;
begin
  FBuilder.Add(TMeaningField.Name, LastName(APart.Name));
  if FDocs.TryGetValue(LowerCase(APart.Name), mDoc) then
  begin
    FBuilder.Add(TMeaningField.Doc, mDoc);
  end;
  FBuilder.Add(TMeaningField.Doc, TokenText(APart.StartOffset, APart.DeclOffset, [TPascalTokenKind.Comment]));
  FBuilder.Add(TMeaningField.Comment, TokenText(APart.DeclOffset, APart.EndOffset, [TPascalTokenKind.Comment]));
  FBuilder.Add(TMeaningField.Text, TokenText(APart.DeclOffset, APart.EndOffset, [TPascalTokenKind.StringLiteral]));
  if APart.Owner <> APart.Name then
  begin
    FBuilder.Add(TMeaningField.Context, APart.Owner);
  end;
  FBuilder.Add(TMeaningField.Context, FUnitName);
  Result := FBuilder.Finish(APart.Name, TMeaningKind.Routine, FUnitName, FFileName, APart.DeclLine);
end;

function TDocumentRun.TypeDocument(const APart: TDeclarationPart): TMeaningDocument;
begin
  FBuilder.Add(TMeaningField.Name, APart.Name);
  FBuilder.Add(TMeaningField.Doc, TokenText(APart.StartOffset, APart.DeclOffset, [TPascalTokenKind.Comment]));
  FBuilder.Add(TMeaningField.Comment, TokenText(APart.DeclOffset, APart.EndOffset, [TPascalTokenKind.Comment]));
  FBuilder.Add(TMeaningField.Context, FUnitName + ' ' + string.Join(' ', APart.Members));
  Result := FBuilder.Finish(APart.Name, TMeaningKind.TypeDecl, FUnitName, FFileName, APart.DeclLine);
end;

function TDocumentRun.Run: TArray<TMeaningDocument>;
var
  mParts: TArray<TDeclarationPart>;
  mPart: TDeclarationPart;
begin
  Result := nil;
  mParts := TDeclarationParts.Collect(FTree);
  CollectMemberDocs;
  CollectInterfaceDocs(mParts);
  for mPart in mParts do
  begin
    if (mPart.Kind = TDeclarationPartKind.Routine) and mPart.IsBody then
    begin
      Result := Result + [RoutineDocument(mPart)];
    end
    else if mPart.Kind = TDeclarationPartKind.TypeDecl then
    begin
      Result := Result + [TypeDocument(mPart)];
    end;
  end;
end;

{ TMeaningDocuments }

class function TMeaningDocuments.Build(ATree: TSyntaxTree; const AUnitName, AFileName: string):
  TArray<TMeaningDocument>;
var
  mRun: TDocumentRun;
begin
  Result := nil;
  if (ATree = nil) or (ATree.Root = nil) then
  begin
    Exit;
  end;
  mRun := TDocumentRun.Create(ATree, AUnitName, AFileName);
  try
    Result := mRun.Run;
  finally
    mRun.Free;
  end;
end;

end.
