/// <summary>Teile einer Klasse für „Klasse in eigene Unit verschieben“: Typdeklaration, Attribute, Vorwärtsdeklaration
/// und Rümpfe mit ihren Textbereichen.</summary>
/// <remarks>
/// Teile einer Klasse für „Klasse in eigene Unit verschieben“ (#103 Teil B): Typdeklaration, Attribute,
/// Vorwärtsdeklaration und Methodenrümpfe finden, ihre Textbereiche samt Kommentaren und Leerzeilen bestimmen,
/// bedingte Übersetzung um sie erkennen und die Bereiche aus der Ursprungs-Unit entfernen.</remarks>
unit Editing.Internals.MoveClass.Pieces;

interface

uses
  Atlas.Text.Lines,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Editing.Internals.MoveClass.Shared;

type
  TOffsetRange = record
    Start: Integer;
    Stop: Integer;
  end;

/// <summary>Bereich von AStart (einschließlich) bis AStop (ausschließlich).</summary>
function MakeRange(AStart, AStop: Integer): TOffsetRange;

/// <summary>True, wenn AOffset in einem der Bereiche ARanges liegt.</summary>
function InRanges(const ARanges: TArray<TOffsetRange>; AOffset: Integer): Boolean;

/// <summary>Steht ARange außerhalb jeder bedingten Übersetzung und sind die Direktiven darin ausgeglichen?</summary>
function Unconditional(const ATokens: TArray<TPascalToken>; const ARange: TOffsetRange): Boolean;

/// <summary>Beginn samt Kommentaren in den Zeilen direkt darüber.</summary>
function WithLeadingComments(const AText: string; const ALines: TLineTable; const ATokens: TArray<TPascalToken>;
  AStart: Integer): Integer;

/// <summary>Typkommentar der Klasse AClassName ({ TKunde }, // TKunde, Trennlinie) über der Zeile AFirstLine, mit
/// Leerzeilen dazwischen (#1838); Start = Stop ohne. Regionen bleiben, ihr Ende stünde sonst allein.</summary>
function TypeHeaderRange(const ASource: TMoveClassSource; const ALines: TLineTable; AFirstLine: Integer;
  const AClassName: string): TOffsetRange;

/// <summary>Bereich zum Entfernen: ganze Zeilen, wenn das Stück allein darauf steht, samt einer Leerzeile
/// dahinter, wenn davor auch eine steht.</summary>
function RemovalRange(const AText: string; const ALines: TLineTable; const APiece: TOffsetRange): TOffsetRange;

/// <summary>Text eines Stücks ab Zeilenanfang (Einrückung bleibt), wenn davor nur Leerraum steht.</summary>
function PieceText(const AText: string; const ALines: TLineTable; const APiece: TOffsetRange): string;

/// <summary>True, wenn die Typdeklaration ADecl eine Klasse oder ein Record ist (generische Parameter
/// übergangen).</summary>
function IsClassOrRecord(ADecl: TSyntaxNode): Boolean;

/// <summary>True, wenn ADecl eine Vorwärtsdeklaration ist.</summary>
function IsForward(ADecl: TSyntaxNode): Boolean;

/// <summary>Typdeklarationen aus interface und implementation in Quelltextreihenfolge.</summary>
function TypeDecls(ARoot: TSyntaxNode): TArray<TSyntaxNode>;

/// <summary>Bindet die Unit eine Formulardatei ein?</summary>
function HasFormResource(const AText: string): Boolean;

/// <summary>True, wenn AAncestor wie ein Formular aussieht: TForm, TFrame, TDataModule oder ein Name auf Form bzw.
/// Frame.</summary>
function IsFormAncestor(const AAncestor: string): Boolean;

/// <summary>Vorfahr einer Klasse wie geschrieben; '' ohne.</summary>
function AncestorName(ATypeNode: TSyntaxNode): string;

/// <summary>Attribute direkt vor ADecl im Typabschnitt.</summary>
function AttributesBefore(ATypeSection, ADecl: TSyntaxNode): TArray<TSyntaxNode>;

/// <summary>Methodenrümpfe der Klasse AClassName unter den Kindern von AImplementation.</summary>
function MethodsOf(AImplementation: TSyntaxNode; const AClassName: string): TArray<TSyntaxNode>;

/// <summary>Insertion Sort nach Beginn; stabil bei gleichem Beginn.</summary>
procedure SortByStart(var ARanges: TArray<TOffsetRange>);

/// <summary>Löschungen aus sortierten Bereichen; überlappende fasst es zusammen.</summary>
function MergedEdits(const ARanges: TArray<TOffsetRange>; const ALines: TLineTable): TArray<TTextEdit>;

/// <summary>True, wenn AText ohne Diagnosen des Parsers gelesen wird.</summary>
function ParsesCleanly(const AText: string): Boolean;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Pascal.RoutineBody,
  Atlas.Common.Pascal.TypeComments,
  Atlas.Common.Pascal.SyntaxNodes,
  Editing.Internals.MoveClass.UsesLists;

function MakeRange(AStart, AStop: Integer): TOffsetRange;
begin
  Result.Start := AStart;
  Result.Stop := AStop;
end;

function InRanges(const ARanges: TArray<TOffsetRange>; AOffset: Integer): Boolean;
var
  mItem: TOffsetRange;
begin
  for mItem in ARanges do
  begin
    if (AOffset >= mItem.Start) and (AOffset < mItem.Stop) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function IsSection(ANode: TSyntaxNode): Boolean;
begin
  Result := (ANode <> nil) and (ANode.Kind in [TSyntaxKind.InterfaceSection, TSyntaxKind.ImplementationSection]);
end;

function IsMethodOf(ARoutine: TSyntaxNode; const AClassName: string): Boolean;
begin
  Result := (ARoutine.Kind = TSyntaxKind.RoutineDecl) and StartsText(AClassName + '.', ARoutine.Name);
end;

function UpperDirective(const AToken: TPascalToken): string;
begin
  Result := UpperCase(AToken.Text);
  if Result.StartsWith('{$') then
  begin
    Result := Result.Substring(2);
  end
  else if Result.StartsWith('(*$') then
  begin
    Result := Result.Substring(3);
  end
  else
  begin
    Result := '';
  end;
end;

/// <summary>+1 öffnet, -1 schließt, 2 verzweigt ({$ELSE}); 0 sonst.</summary>
function ConditionalStep(const AToken: TPascalToken): Integer;
var
  mText: string;
begin
  Result := 0;
  if AToken.Kind <> TPascalTokenKind.Directive then
  begin
    Exit;
  end;
  mText := UpperDirective(AToken);
  if StartsText('IFDEF', mText) or StartsText('IFNDEF', mText) or StartsText('IFOPT', mText) or
    StartsText('IF ', mText) or StartsText('IF(', mText) then
  begin
    Result := 1;
  end
  else if StartsText('ENDIF', mText) or StartsText('IFEND', mText) then
  begin
    Result := -1;
  end
  else if StartsText('ELSE', mText) then
  begin
    Result := 2;
  end;
end;

/// <summary>Bricht das Token an dieser Stelle den Bereich auf? Innen darf keine Bedingung offen sein und weder
/// {$ELSE} noch {$ENDIF} eine von außen fortsetzen.</summary>
function BreaksRange(AStep, ADepth: Integer; AInside: Boolean): Boolean;
begin
  Result := AInside and ((ADepth > 0) or (AStep = -1) or (AStep = 2));
end;

/// <summary>Tiefe der bedingten Übersetzung nach einem Schritt; überzählige {$ENDIF} zählen nicht.</summary>
function NextDepth(ADepth, AStep: Integer): Integer;
begin
  Result := ADepth;
  if AStep = 1 then
  begin
    Result := ADepth + 1;
  end
  else if (AStep = -1) and (ADepth > 0) then
  begin
    Result := ADepth - 1;
  end;
end;

function Unconditional(const ATokens: TArray<TPascalToken>; const ARange: TOffsetRange): Boolean;
var
  mIndex, mDepth, mStep: Integer;
begin
  mDepth := 0;
  for mIndex := 0 to High(ATokens) do
  begin
    if ATokens[mIndex].Offset >= ARange.Stop then
    begin
      Break;
    end;
    mStep := ConditionalStep(ATokens[mIndex]);
    if BreaksRange(mStep, mDepth, ATokens[mIndex].Offset >= ARange.Start) then
    begin
      Exit(False);
    end;
    mDepth := NextDepth(mDepth, mStep);
  end;
  Result := mDepth = 0;
end;

/// <summary>Ist der Text zwischen AFrom und ATo nur Leerraum?</summary>
function Blank(const AText: string; AFrom, ATo: Integer): Boolean;
var
  mIndex: Integer;
begin
  for mIndex := AFrom + 1 to ATo do
  begin
    if not CharInSet(AText[mIndex], [' ', #9, #13, #10]) then
    begin
      Exit(False);
    end;
  end;
  Result := True;
end;

function BlankLine(const AText: string; const ALines: TLineTable; ALine: Integer): Boolean;
begin
  Result := (ALine >= 0) and (ALine < ALines.LineCount) and
    Blank(AText, ALines.LineStart(ALine), ALines.LineContentEnd(ALine));
end;

function WithLeadingComments(const AText: string; const ALines: TLineTable; const ATokens: TArray<TPascalToken>;
  AStart: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := AStart;
  mIndex := TRoutineBody.TokenAt(ATokens, AStart);
  if mIndex < 0 then
  begin
    Exit;
  end;
  while (mIndex > 0) and (ATokens[mIndex - 1].Kind = TPascalTokenKind.Comment) and
    (ATokens[mIndex - 1].EndPos.Line >= ALines.PositionAt(Result).Line - 1) and
    Blank(AText, ALines.LineStart(ATokens[mIndex - 1].StartPos.Line), ATokens[mIndex - 1].Offset) do
  begin
    Dec(mIndex);
    Result := ATokens[mIndex].Offset;
  end;
end;

function TypeHeaderRange(const ASource: TMoveClassSource; const ALines: TLineTable; AFirstLine: Integer;
  const AClassName: string): TOffsetRange;
var
  mComment: TTypeComment;
begin
  Result := MakeRange(0, 0);
  if not ASource.TypeComments then
  begin
    Exit;
  end;
  mComment := TTypeComments.Find(TTextLines.SplitLines(ASource.Text), AFirstLine, AFirstLine, AClassName);
  if mComment.Found and (mComment.Style <> TTypeCommentStyle.Region) and (mComment.Last < AFirstLine) then
  begin
    Result := MakeRange(ALines.LineStart(mComment.First), ALines.LineContentEnd(mComment.Last));
  end;
end;

function RemovalRange(const AText: string; const ALines: TLineTable; const APiece: TOffsetRange): TOffsetRange;
var
  mFirst, mLast: Integer;
begin
  Result := APiece;
  mFirst := ALines.PositionAt(APiece.Start).Line;
  mLast := ALines.PositionAt(APiece.Stop).Line;
  if not Blank(AText, ALines.LineStart(mFirst), APiece.Start) or
    not Blank(AText, APiece.Stop, ALines.LineContentEnd(mLast)) then
  begin
    Exit;
  end;
  Result.Start := ALines.LineStart(mFirst);
  Result.Stop := ALines.LineStart(mLast + 1);
  if (mLast + 1 < ALines.LineCount) and BlankLine(AText, ALines, mFirst - 1) and
    BlankLine(AText, ALines, mLast + 1) then
  begin
    Result.Stop := ALines.LineStart(mLast + 2);
  end;
end;

function PieceText(const AText: string; const ALines: TLineTable; const APiece: TOffsetRange): string;
var
  mStart: Integer;
begin
  mStart := ALines.LineStart(ALines.PositionAt(APiece.Start).Line);
  if not Blank(AText, mStart, APiece.Start) then
  begin
    mStart := APiece.Start;
  end;
  Result := Copy(AText, mStart + 1, APiece.Stop - mStart);
end;

function IsClassOrRecord(ADecl: TSyntaxNode): Boolean;
var
  mTypeNode: TSyntaxNode;
begin
  mTypeNode := TSyntaxNodes.FirstChildExcept(ADecl, [TSyntaxKind.GenericParams]);
  Result := (mTypeNode <> nil) and (mTypeNode.Kind in [TSyntaxKind.ClassType, TSyntaxKind.RecordType]);
end;

function IsForward(ADecl: TSyntaxNode): Boolean;
var
  mTypeNode: TSyntaxNode;
begin
  mTypeNode := TSyntaxNodes.FirstChildExcept(ADecl, [TSyntaxKind.GenericParams]);
  Result := (mTypeNode <> nil) and (mTypeNode.Kind = TSyntaxKind.ForwardType);
end;

procedure AddTypeDecls(ASection: TSyntaxNode; var AList: TArray<TSyntaxNode>);
var
  mItem, mInner: Integer;
begin
  for mItem := 0 to ASection.ChildCount - 1 do
  begin
    if ASection[mItem].Kind <> TSyntaxKind.TypeSection then
    begin
      Continue;
    end;
    for mInner := 0 to ASection[mItem].ChildCount - 1 do
    begin
      if ASection[mItem][mInner].Kind = TSyntaxKind.TypeDecl then
      begin
        AList := AList + [ASection[mItem][mInner]];
      end;
    end;
  end;
end;

function TypeDecls(ARoot: TSyntaxNode): TArray<TSyntaxNode>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to ARoot.ChildCount - 1 do
  begin
    if IsSection(ARoot[mIndex]) then
    begin
      AddTypeDecls(ARoot[mIndex], Result);
    end;
  end;
end;

function HasFormResource(const AText: string): Boolean;
begin
  Result := ContainsText(AText, '{$R *.dfm}') or ContainsText(AText, '{$R *.fmx}') or
    ContainsText(AText, '{$R *.xfm}');
end;

function IsFormAncestor(const AAncestor: string): Boolean;
var
  mName: string;
begin
  mName := LastPart(AAncestor);
  Result := MatchText(mName, ['TForm', 'TFrame', 'TDataModule']) or EndsText('Form', mName) or
    EndsText('Frame', mName);
end;

function AncestorName(ATypeNode: TSyntaxNode): string;
begin
  Result := '';
  if (ATypeNode.Kind = TSyntaxKind.ClassType) and (ATypeNode.ChildCount > 0) and
    (ATypeNode[0].Kind = TSyntaxKind.TypeReference) then
  begin
    Result := ATypeNode[0].Name;
  end;
end;

function AttributesBefore(ATypeSection, ADecl: TSyntaxNode): TArray<TSyntaxNode>;
var
  mIndex, mItem: Integer;
begin
  Result := nil;
  mIndex := -1;
  for mItem := 0 to ATypeSection.ChildCount - 1 do
  begin
    if ATypeSection[mItem] = ADecl then
    begin
      mIndex := mItem;
    end;
  end;
  while (mIndex > 0) and (ATypeSection[mIndex - 1].Kind = TSyntaxKind.Attribute) do
  begin
    Dec(mIndex);
    Result := TArray<TSyntaxNode>.Create(ATypeSection[mIndex]) + Result;
  end;
end;

function MethodsOf(AImplementation: TSyntaxNode; const AClassName: string): TArray<TSyntaxNode>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to AImplementation.ChildCount - 1 do
  begin
    if IsMethodOf(AImplementation[mIndex], AClassName) then
    begin
      Result := Result + [AImplementation[mIndex]];
    end;
  end;
end;

procedure SortByStart(var ARanges: TArray<TOffsetRange>);
var
  mIndex, mItem: Integer;
  mPiece: TOffsetRange;
begin
  for mIndex := 1 to High(ARanges) do
  begin
    mPiece := ARanges[mIndex];
    mItem := mIndex - 1;
    while (mItem >= 0) and (ARanges[mItem].Start > mPiece.Start) do
    begin
      ARanges[mItem + 1] := ARanges[mItem];
      Dec(mItem);
    end;
    ARanges[mItem + 1] := mPiece;
  end;
end;

function RemovalEdit(const ALines: TLineTable; const ARange: TOffsetRange): TTextEdit;
begin
  Result := TTextEdit.Create(TTextRange.Create(ALines.PositionAt(ARange.Start), ALines.PositionAt(ARange.Stop)), '');
end;

function MergedEdits(const ARanges: TArray<TOffsetRange>; const ALines: TLineTable): TArray<TTextEdit>;
var
  mPiece, mLast: TOffsetRange;
begin
  Result := nil;
  mLast := MakeRange(-1, -1);
  for mPiece in ARanges do
  begin
    if (mLast.Start >= 0) and (mPiece.Start <= mLast.Stop) then
    begin
      if mPiece.Stop > mLast.Stop then
      begin
        mLast.Stop := mPiece.Stop;
      end;
      Continue;
    end;
    if mLast.Start >= 0 then
    begin
      Result := Result + [RemovalEdit(ALines, mLast)];
    end;
    mLast := mPiece;
  end;
  if mLast.Start >= 0 then
  begin
    Result := Result + [RemovalEdit(ALines, mLast)];
  end;
end;

function ParsesCleanly(const AText: string): Boolean;
var
  mCheck: TSyntaxTree;
begin
  mCheck := TSyntaxTreeCache.Parse(AText);
  try
    Result := Length(mCheck.Diagnostics) = 0;
  finally
    mCheck.Free;
  end;
end;

end.
