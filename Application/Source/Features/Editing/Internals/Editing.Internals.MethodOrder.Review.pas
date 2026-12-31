/// <summary>Prüfung je Typ, ob seine Rümpfe in der Ordnung stehen und ein Typkommentar fehlt.</summary>
/// <remarks>
/// Prüfung je Typ, ob seine Rümpfe in der Ordnung stehen und ein Typkommentar fehlt (Regel method-order, #1840).
/// </remarks>
unit Editing.Internals.MethodOrder.Review;

interface

uses
  Atlas.Common.Semantics.ClassBodies,
  Editing.Internals.MethodOrder.Types,
  Editing.Internals.MethodOrder.Blocks,
  Editing.Internals.MethodOrder.Headers;

type
  /// <summary>Prüft die Typen einer Unit für Review.</summary>
  TOrderReview = record
    Lines: TArray<string>;
    LineBreak: string;
    Options: TMethodOrderOptions;
    Blocks: TBlocks;
    Headers: THeaders;
    // Formen der Typen der Unit; gehört Review.
    Shapes: TTypeShapes;
    /// <summary>Prüfergebnis für den Typ ATypeName: Bereich und abweichende Rümpfe.</summary>
    function ReviewOf(const ATypeName: string): TMethodTypeReview;
    /// <summary>Ergänzt in AReview den fehlenden Typkommentar, wenn die Einstellung ihn verlangt.</summary>
    procedure AddComment(var AReview: TMethodTypeReview);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Semantics.ClassCompletion,
  Editing.Internals.MethodOrder.Arrangement,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.TypeComments;

/// <summary>Kopie von ABlocks, in der nur die Rümpfe von ATypeName (ohne AAll: keine) verschiebbar bleiben.
/// </summary>
function MovableOnly(const ABlocks: TBlocks; const ATypeName: string; AAll: Boolean): TBlocks;
var
  mIndex: Integer;
begin
  Result := Copy(ABlocks);
  for mIndex := 0 to High(Result) do
  begin
    if not AAll or not SameText(Result[mIndex].TypeName, ATypeName) then
    begin
      Result[mIndex].Fixed := True;
    end;
  end;
end;

/// <summary>Kommentar des Typs ATypeName aus AHeaders; leer ohne.</summary>
function HeadersOf(const AHeaders: THeaders; const ATypeName: string): THeaders;
var
  mIndex: Integer;
begin
  Result := nil;
  mIndex := IndexOfHeader(AHeaders, ATypeName);
  if mIndex >= 0 then
  begin
    Result := TArray<THeader>.Create(AHeaders[mIndex]);
  end;
end;

/// <summary>Steht über den Rümpfen von ATypeName ein Typkommentar in irgendeiner Form (auch eine Region, die
/// Rümpfe anderer Typen umschließt)?</summary>
function HasTypeComment(const ALines: TArray<string>; const ABlocks: TBlocks; const ATypeName: string): Boolean;
var
  mBlocks: TBlocks;
  mFirst, mLast: Integer;
begin
  mBlocks := Copy(ABlocks);
  Result := TypeRange(mBlocks, ATypeName, mFirst, mLast) and
    CommentAbove(ALines, mBlocks, mFirst, mLast, ATypeName).Found;
end;

/// <summary>Bereich von ATypeName im Kopf des Rumpfs ABlock; ohne Fund der Anfang des Kopfs.</summary>
function NameRangeOf(const ALines: TArray<string>; const ABlock: TBlock; const ATypeName: string): TTextRange;
var
  mLine: string;
  mColumn, mLength: Integer;
begin
  mLine := LowerCase(ALines[ABlock.Header]);
  mLength := Length(ATypeName);
  mColumn := Pos(LowerCase(ATypeName) + '.', mLine);
  if mColumn = 0 then
  begin
    // Generische Typen: TListe<T> steht im Kopf auch als TListe<TElement>.
    mLength := Length(SplitString(ATypeName, '<')[0]);
    mColumn := Pos(LowerCase(Copy(ATypeName, 1, mLength)) + '<', mLine);
  end;
  if mColumn = 0 then
  begin
    mColumn := Length(mLine) - Length(TrimLeft(mLine)) + 1;
    mLength := Length(Trim(mLine));
  end;
  Result := TTextRange.Create(ABlock.Header, mColumn - 1, ABlock.Header, mColumn - 1 + mLength);
end;

/// <summary>Zeile des Kommentars AHeader, die den Typnamen nennt; sonst die erste.</summary>
function CommentTextOf(const AHeader: THeader): string;
var
  mLine: string;
begin
  Result := '';
  for mLine in AHeader.Lines do
  begin
    if ContainsText(mLine, AHeader.TypeName) then
    begin
      Exit(Trim(mLine));
    end;
  end;
  if AHeader.Lines <> nil then
  begin
    Result := Trim(AHeader.Lines[0]);
  end;
end;

{ TOrderReview }

function TOrderReview.ReviewOf(const ATypeName: string): TMethodTypeReview;
var
  mFirst, mLast: Integer;
begin
  Result := Default(TMethodTypeReview);
  Result.TypeName := ATypeName;
  TypeRange(Blocks, ATypeName, mFirst, mLast);
  Result.NameRange := NameRangeOf(Lines, Blocks[mFirst], ATypeName);
  Result.OrderEdits := ArrangeBlocks(Lines, MovableOnly(Blocks, ATypeName, True), HeadersOf(Headers, ATypeName),
    Options, LineBreak).Edits;
  AddComment(Result);
end;

procedure TOrderReview.AddComment(var AReview: TMethodTypeReview);
var
  mHeader: THeader;
begin
  if (Options.TypeComment = TTypeCommentStyle.Off) or HasTypeComment(Lines, Blocks, AReview.TypeName) then
  begin
    Exit;
  end;
  mHeader := Default(THeader);
  mHeader.TypeName := AReview.TypeName;
  mHeader.Comment := TTypeComment.None;
  Restyle(mHeader, Options, Shapes.ShapeOf(AReview.TypeName).Summary);
  AReview.CommentText := CommentTextOf(mHeader);
  AReview.CommentEdits := ArrangeBlocks(Lines, MovableOnly(Blocks, AReview.TypeName, False),
    TArray<THeader>.Create(mHeader), Options, LineBreak).Edits;
end;

end.
