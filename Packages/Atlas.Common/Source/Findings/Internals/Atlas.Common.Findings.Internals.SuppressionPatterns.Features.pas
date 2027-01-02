/// <summary>Merkmale einer Stelle mit Unterdrückung oder Baseline-Eintrag (#2614) aus Syntaxbaum und
/// Quelltext.</summary>
/// <remarks>
/// Merkmale einer Stelle, an der eine Regel unterdrückt oder in die Baseline gelegt wurde (#2614). Sie kommen aus dem
/// Syntaxbaum und dem Quelltext der Zeile, nicht aus der Regel; welche Merkmale eine Regel braucht, entscheiden die
/// Durchgänge des Gruppierens (SuppressionPatterns).
/// - Shape: Rumpf des Handlers, in dem die Zeile steht: empty, exit, continue, break, result (Result := …), other;
///   '' außerhalb eines Handlers.
/// - Access: was der geschützte Teil (try) tut: file-read, file-write, parse, other; '' außerhalb eines Handlers.
/// - Context: umgebende Routine: thread-execute (Execute), destructor, routine, unit.
/// - Call: erster Aufruf der Zeile ohne Qualifizierer, mit Stelle des Arguments, wenn die erste Zahl der Zeile in
///   seinen Klammern steht (SetBounds#2).
/// - Value: erste Zahl der Zeile (magic-number).
/// - Kind: Art der Anweisung der Zeile (AssignStatement, CallStatement …); '' ohne.
/// - Reason: Begründung nach "--" im Unterdrückungskommentar, normalisiert (NormalizeReason); '' ohne.
/// Reine Logik ohne VCL, Dateien und Regeln.</remarks>
unit Atlas.Common.Findings.Internals.SuppressionPatterns.Features;

interface

uses
  System.SysUtils,
  Atlas.Common.Pascal.SyntaxTree;

type
  TSuppressionFeatures = record
    Shape: string;
    Access: string;
    Context: string;
    Call: string;
    Value: string;
    Kind: string;
    Reason: string;
  end;

  TSuppressionFeatureReader = class
  private
    /// <summary>Offset des ersten und Ende des letzten Tokens (ohne Kommentare) der Zeile ALine; False und beide -1,
    /// wenn die Zeile kein solches Token hat.</summary>
    class function LineStart(ATree: TSyntaxTree; ALine: Integer; out AOffset, AEnd: Integer): Boolean; static;
    /// <summary>Wörter im Rumpf eines except- bzw. on-Handlers ohne Kopf (except bzw. on … do) und ohne Kommentare,
    /// klein und mit Leerzeichen getrennt.</summary>
    class function HandlerBody(ATree: TSyntaxTree; AHandler: TSyntaxNode): string; static;
    /// <summary>Form eines Handler-Rumpfs: empty, exit, continue, break, result (beginnt mit Result :=) oder
    /// other.</summary>
    class function ShapeOf(const ABody: string): string; static;
    /// <summary>Was der geschützte Teil eines try (bis except) tut, an Schlüsselwörtern im Text: file-read, file-write,
    /// parse oder other.</summary>
    class function AccessOf(const AText: string; ATry: TSyntaxNode): string; static;
    /// <summary>Umgebende Routine von ANode: thread-execute (Execute), destructor (Destroy), routine oder unit
    /// außerhalb einer Routine.</summary>
    class function ContextOf(ANode: TSyntaxNode): string; static;
    /// <summary>Liest aus den Token der Zeile die erste Zahl (Value) und den ersten Aufruf, mit der Stelle des
    /// Arguments, wenn die Zahl darin steht (Call, etwa SetBounds#2).</summary>
    class procedure ReadLine(ATree: TSyntaxTree; AOffset, AEnd: Integer; var AFeatures: TSuppressionFeatures); static;
  public
    /// <summary>Merkmale der Zeile ALine (ab 0) in ATree; AReason ist die Begründung der Unterdrückung ('' ohne).
    /// </summary>
    class function Extract(const AText: string; ATree: TSyntaxTree; ALine: Integer;
      const AReason: string): TSuppressionFeatures; static;
    /// <summary>Begründung vergleichbar machen: klein, nur Wörter, ohne Füllwörter, höchstens die ersten vier;
    /// alles ab dem ersten Semikolon, Doppelpunkt oder Komma entfällt (der Anfang nennt die Art, der Rest den
    /// Einzelfall).</summary>
    class function NormalizeReason(const AText: string): string; static;
    /// <summary>Begründung eines Kommentars ("// lsp-ignore: a -- Begründung"); '' ohne.</summary>
    class function ReasonOf(const AComment: string): string; static;
    /// <summary>Ordner der ersten zwei Ebenen eines Pfads mit '/' (Packages/Atlas.Common), sonst der Ordner.</summary>
    class function AreaOf(const APath: string): string; static;
  end;

implementation

uses
  System.Types,
  System.StrUtils,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxNodes;

const
  cMaxReasonWords = 4;
  cFileRead: array[0..13] of string = ('readalltext', 'readallbytes', 'readalllines', 'loadfromfile', 'loadfromstream',
    'tfile.read', 'tfile.get', 'tfile.exists', 'tfile.open', 'openread', 'tfilestream.create', 'readfile',
    'tdirectory.getfiles', 'fileage');
  cFileWrite: array[0..6] of string = ('writealltext', 'writeallbytes', 'savetofile', 'deletefile', 'tfile.delete',
    'tdirectory.delete', 'renamefile');
  cParse: array[0..2] of string = ('parsejsonvalue', 'strtoint', 'strtofloat');
  cStopWords: array[0..33] of string = ('der', 'die', 'das', 'den', 'ein', 'eine', 'und', 'ist', 'sind', 'wird',
    'werden', 'nach', 'mit', 'ohne', 'für', // german-ok (Stoppwort in Begründungen)
    'bei', 'von', 'aus', 'zur', 'zum', 'im', 'in', 'zu', 'auf', 'an', 'the', 'a', 'of', 'to', 'for', 'with', 'is',
    'are', 'on');

/// <summary>Das Token liegt nicht in der Zeile von AOffset bis AEnd, oder es ist ein Kommentar.</summary>
function OutsideLine(const AToken: TPascalToken; AOffset, AEnd: Integer): Boolean;
begin
  Result := (AToken.Offset < AOffset) or (AToken.Offset >= AEnd) or (AToken.Kind = TPascalTokenKind.Comment);
end;

function ContainsAny(const AText: string; const AParts: array of string): Boolean;
var
  mPart: string;
begin
  for mPart in AParts do
  begin
    if Pos(mPart, AText) > 0 then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function IsStopWord(const AWord: string): Boolean;
var
  mWord: string;
begin
  for mWord in cStopWords do
  begin
    if mWord = AWord then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

{ TSuppressionFeatureReader }

class function TSuppressionFeatureReader.NormalizeReason(const AText: string): string;
var
  mText, mWord: string;
  I, mCount: Integer;
  mWords: TStringDynArray;
begin
  Result := '';
  mText := LowerCase(AText);
  // Der Anfang nennt die Art, der Rest den Einzelfall.
  for I := 1 to Length(mText) do
  begin
    if CharInSet(mText[I], [';', ':', ',']) then
    begin
      mText := Copy(mText, 1, I - 1);
      Break;
    end;
  end;
  mWords := SplitString(mText, ' ');
  mCount := 0;
  for mWord in mWords do
  begin
    if (mWord = '') or IsStopWord(mWord) then
    begin
      Continue;
    end;
    if Result <> '' then
    begin
      Result := Result + ' ';
    end;
    Result := Result + mWord;
    Inc(mCount);
    if mCount >= cMaxReasonWords then
    begin
      Break;
    end;
  end;
end;

class function TSuppressionFeatureReader.ReasonOf(const AComment: string): string;
var
  mPosition: Integer;
begin
  Result := '';
  mPosition := Pos(' -- ', AComment);
  if mPosition > 0 then
  begin
    Result := Trim(Copy(AComment, mPosition + 4, MaxInt));
    // Ende eines { }- oder (* *)-Kommentars gehört nicht zur Begründung.
    if EndsText('}', Result) then
    begin
      Result := Trim(Copy(Result, 1, Length(Result) - 1));
    end
    else if EndsText('*)', Result) then
    begin
      Result := Trim(Copy(Result, 1, Length(Result) - 2));
    end;
  end;
end;

class function TSuppressionFeatureReader.AreaOf(const APath: string): string;
var
  mParts: TStringDynArray;
  mPath: string;
begin
  mPath := StringReplace(APath, '\', '/', [rfReplaceAll]);
  mParts := SplitString(mPath, '/');
  if Length(mParts) <= 1 then
  begin
    Result := '';
  end
  else if Length(mParts) = 2 then
  begin
    Result := mParts[0];
  end
  else
  begin
    Result := mParts[0] + '/' + mParts[1];
  end;
end;

/// <summary>Anfang und Ende (Offset hinter dem letzten Token) der Codetoken der Zeile ALine.</summary>
class function TSuppressionFeatureReader.LineStart(ATree: TSyntaxTree; ALine: Integer;
  out AOffset, AEnd: Integer): Boolean;
var
  mToken: TPascalToken;
begin
  Result := False;
  AOffset := -1;
  AEnd := -1;
  for mToken in ATree.Tokens do
  begin
    if (mToken.Kind = TPascalTokenKind.Comment) or (mToken.StartPos.Line <> ALine) then
    begin
      Continue;
    end;
    if AOffset < 0 then
    begin
      AOffset := mToken.Offset;
    end;
    AEnd := mToken.Offset + Length(mToken.Text);
    Result := True;
  end;
end;

/// <summary>Codetoken des Handlers ohne seinen Kopf ("on E: Exception do", bei ExceptBlock ohne "except"), klein und
/// mit Leerzeichen davor; Kommentare zählen nicht.</summary>
class function TSuppressionFeatureReader.HandlerBody(ATree: TSyntaxTree; AHandler: TSyntaxNode): string;
var
  mToken: TPascalToken;
  mHead: Boolean;
begin
  Result := '';
  mHead := True;
  for mToken in ATree.Tokens do
  begin
    if (mToken.Offset < AHandler.StartOffset) or (mToken.Offset >= AHandler.EndOffset) or
      (mToken.Kind = TPascalTokenKind.Comment) then
    begin
      Continue;
    end;
    if mHead then
    begin
      if AHandler.Kind = TSyntaxKind.ExceptionHandler then
      begin
        mHead := not mToken.IsKeyword('do');
        Continue;
      end;
      mHead := False;
      if mToken.IsKeyword('except') then
      begin
        Continue;
      end;
    end;
    Result := Result + ' ' + LowerCase(mToken.Text);
  end;
end;

/// <summary>Rumpf ohne begin, end und Semikolon, mit Leerzeichen davor und danach.</summary>
function BodyWords(const ABody: string): string;
var
  mPrevious: string;
begin
  Result := StringReplace(ABody, ' ;', ' ', [rfReplaceAll]) + ' ';
  repeat
    mPrevious := Result;
    Result := StringReplace(StringReplace(Result, ' begin ', ' ', [rfReplaceAll]), ' end ', ' ', [rfReplaceAll]);
  until Result = mPrevious;
end;

class function TSuppressionFeatureReader.ShapeOf(const ABody: string): string;
var
  mBody: string;
begin
  mBody := BodyWords(ABody);
  if Trim(mBody) = '' then
  begin
    Result := 'empty';
  end
  else if Pos(' exit ', mBody) > 0 then
  begin
    Result := 'exit';
  end
  else if Pos(' continue ', mBody) > 0 then
  begin
    Result := 'continue';
  end
  else if Pos(' break ', mBody) > 0 then
  begin
    Result := 'break';
  end
  else if StartsStr(' result :=', mBody) then
  begin
    Result := 'result';
  end
  else
  begin
    Result := 'other';
  end;
end;

/// <summary>Was der geschützte Teil von ATry tut, aus seinem Quelltext (alles vor dem except-Teil).</summary>
class function TSuppressionFeatureReader.AccessOf(const AText: string; ATry: TSyntaxNode): string;
var
  mPart: TSyntaxNode;
  mEnd: Integer;
  mBody: string;
begin
  mEnd := ATry.EndOffset;
  mPart := ATry.FindChild(TSyntaxKind.ExceptBlock);
  if mPart <> nil then
  begin
    mEnd := mPart.StartOffset;
  end;
  mBody := LowerCase(Copy(AText, ATry.StartOffset + 1, mEnd - ATry.StartOffset));
  if ContainsAny(mBody, cFileRead) then
  begin
    Result := 'file-read';
  end
  else if ContainsAny(mBody, cFileWrite) then
  begin
    Result := 'file-write';
  end
  else if ContainsAny(mBody, cParse) then
  begin
    Result := 'parse';
  end
  else
  begin
    Result := 'other';
  end;
end;

class function TSuppressionFeatureReader.ContextOf(ANode: TSyntaxNode): string;
var
  mRoutine: TSyntaxNode;
  mName: string;
begin
  mRoutine := TSyntaxNodes.Nearest(ANode, [TSyntaxKind.RoutineDecl]);
  if mRoutine = nil then
  begin
    Exit('unit');
  end;
  mName := LowerCase(mRoutine.Name);
  if EndsStr('.execute', mName) or (mName = 'execute') then
  begin
    Result := 'thread-execute';
  end
  else if EndsStr('.destroy', mName) then
  begin
    Result := 'destructor';
  end
  else
  begin
    Result := 'routine';
  end;
end;

type
  /// <summary>Folgt dem ersten Aufruf einer Zeile über ihre Token.</summary>
  TFirstCall = record
  private
    FDepth: Integer;
    FPrevious: TPascalToken;
    /// <summary>Öffnende Klammer: Steht ein Bezeichner davor, beginnt hier der erste Aufruf.</summary>
    procedure Open;
  public
    /// <summary>Name des ersten Aufrufs; '' ohne.</summary>
    Callee: string;
    /// <summary>Stelle des laufenden Arguments (ab 0).</summary>
    Argument: Integer;
    /// <summary>Das letzte Token steht in den Klammern des ersten Aufrufs.</summary>
    Inside: Boolean;
    /// <summary>Nimmt das nächste Token der Zeile auf.</summary>
    procedure Next(const AToken: TPascalToken);
  end;

procedure TFirstCall.Open;
begin
  Inc(FDepth);
  if (FDepth = 1) and (Callee = '') and (FPrevious.Kind = TPascalTokenKind.Identifier) then
  begin
    Callee := FPrevious.Text;
    Inside := True;
  end;
end;

procedure TFirstCall.Next(const AToken: TPascalToken);
begin
  if AToken.IsSymbol('(') then
  begin
    Open;
  end
  else if AToken.IsSymbol(')') then
  begin
    Dec(FDepth);
    Inside := Inside and (FDepth > 0);
  end
  else if Inside and AToken.IsSymbol(',') and (FDepth = 1) then
  begin
    Inc(Argument);
  end;
  FPrevious := AToken;
end;

/// <summary>Erste Zahl der Zeile und ihr erster Aufruf, mit Stelle der Zahl, wenn sie unter seinen Argumenten steht.
/// </summary>
class procedure TSuppressionFeatureReader.ReadLine(ATree: TSyntaxTree; AOffset, AEnd: Integer;
  var AFeatures: TSuppressionFeatures);
var
  mToken: TPascalToken;
  mCall: TFirstCall;
begin
  mCall := Default(TFirstCall);
  for mToken in ATree.Tokens do
  begin
    if OutsideLine(mToken, AOffset, AEnd) then
    begin
      Continue;
    end;
    mCall.Next(mToken);
    if (mToken.Kind = TPascalTokenKind.Number) and (AFeatures.Value = '') then
    begin
      AFeatures.Value := mToken.Text;
      if mCall.Inside then
      begin
        AFeatures.Call := mCall.Callee + '#' + IntToStr(mCall.Argument);
      end;
    end;
  end;
  if AFeatures.Call = '' then
  begin
    AFeatures.Call := mCall.Callee;
  end;
end;

class function TSuppressionFeatureReader.Extract(const AText: string; ATree: TSyntaxTree; ALine: Integer;
  const AReason: string): TSuppressionFeatures;
var
  mOffset, mEnd: Integer;
  mNode, mHandler, mTry: TSyntaxNode;
begin
  Result := Default(TSuppressionFeatures);
  Result.Reason := NormalizeReason(AReason);
  if not LineStart(ATree, ALine, mOffset, mEnd) then
  begin
    Exit;
  end;
  mNode := ATree.InnermostAt(mOffset);
  Result.Context := ContextOf(mNode);
  mHandler := TSyntaxNodes.Nearest(mNode, [TSyntaxKind.ExceptionHandler, TSyntaxKind.ExceptBlock]);
  if mHandler <> nil then
  begin
    Result.Shape := ShapeOf(HandlerBody(ATree, mHandler));
    mTry := TSyntaxNodes.Nearest(mHandler, [TSyntaxKind.TryStatement]);
    if mTry <> nil then
    begin
      Result.Access := AccessOf(AText, mTry);
    end;
  end;
  mNode := TSyntaxNodes.Nearest(mNode, [TSyntaxKind.AssignStatement, TSyntaxKind.CallStatement, TSyntaxKind.IfStatement,
    TSyntaxKind.RaiseStatement, TSyntaxKind.ForStatement, TSyntaxKind.WhileStatement]);
  if mNode <> nil then
  begin
    Result.Kind := SyntaxKindName(mNode.Kind);
  end;
  ReadLine(ATree, mOffset, mEnd, Result);
end;

end.
