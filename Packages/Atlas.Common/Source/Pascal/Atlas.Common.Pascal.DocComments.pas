/// <summary>Erzeugt das Gerüst eines Dokumentationskommentars über einer Deklaration nach dem dritten "/".</summary>
/// <remarks>
/// Gerüst für Dokumentationskommentare (#88). Nach dem dritten "/" in einer
/// sonst leeren Zeile direkt über einer Deklaration entsteht
///   /// &lt;summary&gt;&lt;/summary&gt;
///   /// &lt;typeparam name="T"&gt;&lt;/typeparam&gt;   je generischem Parameter
///   /// &lt;param name="A"&gt;&lt;/param&gt;           je Parameter, in Reihenfolge
///   /// &lt;returns&gt;&lt;/returns&gt;                nur bei Funktionen und Operatoren
/// Properties, Typen, Felder und Konstanten erhalten nur &lt;summary&gt;. Dazu zwei
/// Code-Aktionen: Kommentar erzeugen und &lt;param&gt; an die Signatur anpassen.
/// Beim Anpassen fehlen keine Beschreibungen: Ein &lt;param&gt; ohne Parameter in der
/// Signatur wird zu &lt;!-- entfernt: Name: Beschreibung --&gt; und nicht gelöscht.
/// Steht "///" über einer Methodenimplementierung TFoo.Bar, entsteht das Gerüst
/// an der Deklaration in der Klasse (vor ihren Attributen), und die Zeile mit
/// "///" entfällt. Überladungen unterscheidet Atlas an den Parameternamen.
/// "Parameter abgleichen" (Strg+Leer in einem bestehenden Block) liefert
/// dieselbe Anpassung wie die Code-Aktion.
/// Abschaltbar mit "completeBlocks.docComment" (Aufrufer prüft die Einstellung).
/// "Signatur ändern" (#2424) passt den Block mit ChangeParams an: &lt;param&gt; in der neuen
/// Reihenfolge, umbenannte mit ihrer Beschreibung, neue leer, entfernte als
/// &lt;!-- entfernt: … --&gt;; &lt;paramref&gt; folgen der Umbenennung.</remarks>
unit Atlas.Common.Pascal.DocComments;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.CodeActions.Contract;

type
  TDocSignature = record
    IsRoutine: Boolean;
    HasResult: Boolean;
    TypeParams: TArray<string>;
    Params: TArray<string>;
  end;

  /// <summary>Ein Parameter der neuen Signatur für <see cref="TDocComments.ChangeParams"/>.</summary>
  TDocParamChange = record
    /// <summary>Stelle in der alten Parameterliste; -1 für einen neuen Parameter.</summary>
    Origin: Integer;
    /// <summary>Neuer Name.</summary>
    Name: string;
  end;

  TDocComments = class
  public
    /// <summary>Signatur der Deklaration, die in Zeile ALine beginnt.</summary>
    class function Signature(const ALines: TArray<string>; ALine: Integer): TDocSignature; static;
    /// <summary>Kommentarzeilen zur Signatur, jede mit AIndent davor.</summary>
    class function Skeleton(const ASignature: TDocSignature; const AIndent: string): TArray<string>; static;
    /// <summary>Gerüst nach dem dritten "/" an APosition; False, wenn die Zeile nicht passt.</summary>
    class function AfterSlash(const AText: string; ATree: TSyntaxTree; const APosition: TTextPosition;
      out AEdit: TTextEdit): Boolean; overload; static;
    /// <summary>Wie oben; über einer Methodenimplementierung TFoo.Bar das Gerüst an der Deklaration in der
    /// Klasse: AEdits = Gerüst einfügen, Zeile mit "///" löschen. False, wenn die Deklaration schon dokumentiert
    /// ist oder die Zeile nicht passt.</summary>
    class function AfterSlash(const AText: string; ATree: TSyntaxTree; const APosition: TTextPosition;
      out AEdits: TArray<TTextEdit>): Boolean; overload; static;
    /// <summary>"Parameter abgleichen" für den ///-Block, in dem Zeile ALine liegt: fehlende &lt;param&gt;
    /// ergänzen, überzählige markieren. False, wenn der Block zu keiner Routine gehört oder schon passt.</summary>
    class function AdjustBlock(const AText: string; ATree: TSyntaxTree; ALine: Integer;
      out AAction: TCodeAction): Boolean; static;
    /// <summary>Code-Aktionen zur Deklaration in Zeile ALine: Kommentar erzeugen, &lt;param&gt; anpassen.</summary>
    class function Actions(const AText: string; ATree: TSyntaxTree; ALine: Integer): TArray<TCodeAction>; static;
    /// <summary>Passt den ///-Block über der Deklaration in Zeile ALine an eine neue Signatur an (#2424):
    /// &lt;param&gt; in der Reihenfolge von AChanges, umbenannte mit ihrer Beschreibung, neue leer, entfernte als
    /// &lt;!-- entfernt: … --&gt;; &lt;paramref&gt; folgen der Umbenennung. AOldNames: Parameter der alten
    /// Signatur. False, wenn der Block kein &lt;param&gt; hat, die &lt;param&gt; nicht zusammenstehen oder sich
    /// nichts ändert.</summary>
    class function ChangeParams(const AText: string; ALine: Integer; const AOldNames: TArray<string>;
      const AChanges: TArray<TDocParamChange>; out AEdit: TTextEdit): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Text.Lines,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Arrays;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TDocCommentsText = (AddMissingParam, AdaptTheDocumentationToThe, SynchronizeParameters,
    GenerateDocumentationComment);

const
  cTexts: array[TDocCommentsText] of TAtlasText = (
    (De: 'Fehlende <param> ergänzen'; En: 'Add missing <param>'),
    (De: 'Dokumentation an die Signatur anpassen'; En: 'Adapt the documentation to the signature'),
    (De: 'Parameter abgleichen'; En: 'Synchronize parameters'),
    (De: 'Dokumentationskommentar erzeugen'; En: 'Generate documentation comment'));

{$SCOPEDENUMS OFF}

const
  cDeclarationKinds = [TSyntaxKind.TypeDecl, TSyntaxKind.ConstDecl, TSyntaxKind.VarDecl, TSyntaxKind.Field,
    TSyntaxKind.PropertyDecl, TSyntaxKind.RoutineHeader, TSyntaxKind.RoutineDecl];
  cRoutineWords: array[0..4] of string = ('function', 'procedure', 'constructor', 'destructor', 'operator');

type
  TSyntaxKinds = set of TSyntaxKind;

/// <summary>Teile von AText an ASeparator auf Klammertiefe 0.</summary>
function SplitTop(const AText: string; ASeparator: Char): TArray<string>;
var
  mIndex, mDepth, mStart: Integer;
begin
  Result := nil;
  mDepth := 0;
  mStart := 1;
  for mIndex := 1 to Length(AText) do
    case AText[mIndex] of
      '(', '[', '<':
        Inc(mDepth);
      ')', ']', '>':
        Dec(mDepth);
    else
      if (AText[mIndex] = ASeparator) and (mDepth = 0) then
      begin
        Result := Result + [Copy(AText, mStart, mIndex - mStart)];
        mStart := mIndex + 1;
      end;
    end;
  Result := Result + [Copy(AText, mStart, MaxInt)];
end;

/// <summary>Deklarationstext ab ALine bis zum ";" auf Klammertiefe 0.</summary>
function DeclarationText(const ALines: TArray<string>; ALine: Integer): string;
var
  mLine, mIndex, mDepth: Integer;
  mText: string;
  mInTypeParams: Boolean;
begin
  Result := '';
  mDepth := 0;
  mInTypeParams := False;
  for mLine := ALine to High(ALines) do
  begin
    mText := ALines[mLine];
    if Pos('//', mText) > 0 then
    begin
      mText := Copy(mText, 1, Pos('//', mText) - 1);
    end;
    for mIndex := 1 to Length(mText) do
    begin
      case mText[mIndex] of
        '(':
          Inc(mDepth);
        ')':
          Dec(mDepth);
        // Auch in <T: class; U: record> trennt das Semikolon nur.
        '<':
          mInTypeParams := mDepth = 0;
        '>':
          mInTypeParams := False;
        ';':
          if (mDepth = 0) and not mInTypeParams then
          begin
            Exit(Result + Copy(mText, 1, mIndex));
          end;
      end;
    end;
    Result := Result + mText + ' ';
  end;
end;

/// <summary>Namen aus einer Parametergruppe "const [Ref] A, B: Integer = 0".</summary>
function GroupNames(const AGroup: string): TArray<string>;
var
  mText, mName: string;
  mColon, mBracket: Integer;
begin
  Result := nil;
  mText := Trim(AGroup);
  mColon := Pos(':', mText);
  if mColon > 0 then
  begin
    mText := Copy(mText, 1, mColon - 1);
  end;
  // Attribute wie [Ref] entfernen.
  mBracket := Pos(']', mText);
  if (Pos('[', mText) > 0) and (mBracket > 0) then
  begin
    mText := Copy(mText, 1, Pos('[', mText) - 1) + Copy(mText, mBracket + 1, MaxInt);
  end;
  mText := Trim(mText);
  for mName in ['const ', 'var ', 'out ', 'constref '] do
  begin
    if StartsText(mName, mText) then
    begin
      mText := Trim(Copy(mText, Length(mName) + 1, MaxInt));
    end;
  end;
  for mName in SplitTop(mText, ',') do
  begin
    if IsValidIdent(Trim(mName)) then
    begin
      Result := Result + [Trim(mName)];
    end;
  end;
end;

/// <summary>Text der Routinendeklaration ab ALine hinter "class" und dem Schlüsselwort; False, wenn dort keine
/// Routine beginnt. AWord: function, procedure, constructor, destructor oder operator.</summary>
function RoutineText(const ALines: TArray<string>; ALine: Integer; out AWord, AText: string): Boolean;
begin
  AText := Trim(DeclarationText(ALines, ALine));
  if StartsText('class ', AText) then
  begin
    AText := Trim(Copy(AText, 7, MaxInt));
  end;
  AWord := LowerCase(Copy(AText, 1, Pos(' ', AText + ' ') - 1));
  Result := IndexText(AWord, cRoutineWords) >= 0;
  if Result then
  begin
    AText := Trim(Copy(AText, Length(AWord) + 1, MaxInt));
  end;
end;

/// <summary>Name der Routine mit generischen Parametern, ohne Parameterliste und Ergebnistyp.</summary>
function RoutineHead(const AText: string; AOpen: Integer): string;
begin
  Result := AText;
  if AOpen > 0 then
  begin
    Result := Copy(AText, 1, AOpen - 1);
  end;
  // Nur außerhalb von <…>: In <T: class; U> gehören ":" und ";" zu den Einschränkungen.
  Result := SplitTop(SplitTop(Result, ';')[0], ':')[0];
end;

/// <summary>Generische Parameter am Namen (nicht am Klassennamen davor).</summary>
function TypeParamsOf(const AHead: string): TArray<string>;
var
  mLess: Integer;
  mParts: TArray<string>;
  mGroup, mName: string;
begin
  Result := nil;
  mParts := SplitTop(AHead, '.');
  mName := mParts[High(mParts)];
  mLess := Pos('<', mName);
  if mLess = 0 then
  begin
    Exit;
  end;
  // Gruppen wie bei Parametern: "K, V: class; U"; hinter dem Doppelpunkt stehen Einschränkungen, keine Namen.
  for mGroup in SplitTop(Copy(mName, mLess + 1, LastDelimiter('>', mName) - mLess - 1), ';') do
  begin
    Result := Result + GroupNames(mGroup);
  end;
end;

/// <summary>Parameternamen der Liste, die an AOpen beginnt; leer ohne Liste.</summary>
function ParamsOf(const AText: string; AOpen: Integer): TArray<string>;
var
  mClose: Integer;
  mPart: string;
begin
  Result := nil;
  mClose := 0;
  if AOpen > 0 then
  begin
    mClose := MatchingParen(AText, AOpen);
  end;
  if mClose = 0 then
  begin
    Exit;
  end;
  for mPart in SplitTop(Copy(AText, AOpen + 1, mClose - AOpen - 1), ';') do
  begin
    Result := Result + GroupNames(mPart);
  end;
end;

{ TDocComments }

class function TDocComments.Signature(const ALines: TArray<string>; ALine: Integer): TDocSignature;
var
  mWord, mText: string;
  mOpen: Integer;
begin
  Result := Default(TDocSignature);
  if not RoutineText(ALines, ALine, mWord, mText) then
  begin
    Exit;
  end;
  Result.IsRoutine := True;
  Result.HasResult := MatchText(mWord, ['function', 'operator']);
  mOpen := Pos('(', mText);
  Result.TypeParams := TypeParamsOf(RoutineHead(mText, mOpen));
  Result.Params := ParamsOf(mText, mOpen);
end;

class function TDocComments.Skeleton(const ASignature: TDocSignature; const AIndent: string): TArray<string>;
var
  mName: string;
begin
  Result := [AIndent + '/// <summary></summary>'];
  for mName in ASignature.TypeParams do
  begin
    Result := Result + [AIndent + Format('/// <typeparam name="%s"></typeparam>', [mName])];
  end;
  for mName in ASignature.Params do
  begin
    Result := Result + [AIndent + Format('/// <param name="%s"></param>', [mName])];
  end;
  if ASignature.HasResult then
  begin
    Result := Result + [AIndent + '/// <returns></returns>'];
  end;
end;

/// <summary>Erster Knoten einer der Arten AKinds, der in Zeile ALine beginnt; nil sonst. Search statt
/// Rekursion; unter ANode nur Knoten, die ALine überdecken.</summary>
function NodeAt(ANode: TSyntaxNode; ALine: Integer; const AKinds: TSyntaxKinds): TSyntaxNode; overload;
var
  mRoot: TSyntaxNode;
  mLine: Integer;
  mKinds: TSyntaxKinds;
begin
  mRoot := ANode;
  mLine := ALine;
  mKinds := AKinds;
  Result := ANode.Search(
    function(ACandidate: TSyntaxNode): TSyntaxSearchStep
    begin
      if (ACandidate <> mRoot) and ((ACandidate.StartPos.Line > mLine) or (ACandidate.EndPos.Line < mLine)) then
      begin
        Exit(TSyntaxSearchStep.Skip);
      end;
      Result := TSyntaxSearchStep.Descend;
      if (ACandidate.Kind in mKinds) and (ACandidate.StartPos.Line = mLine) then
      begin
        Result := TSyntaxSearchStep.Found;
      end;
    end);
end;

function FindDeclaration(ANode: TSyntaxNode; ALine: Integer): Boolean;
begin
  Result := NodeAt(ANode, ALine, cDeclarationKinds) <> nil;
end;

/// <summary>Beginnt in Zeile ALine eine Deklaration (Typ, Konstante, Variable, Feld, Property, Routine)?</summary>
function IsDeclarationLine(ATree: TSyntaxTree; const ALines: TArray<string>; ALine: Integer): Boolean;
begin
  Result := (ATree <> nil) and (ATree.Root <> nil) and (ALine >= 0) and (ALine <= High(ALines)) and
    (Trim(ALines[ALine]) <> '') and FindDeclaration(ATree.Root, ALine);
end;

function IsDocLine(const ALine: string): Boolean;
begin
  Result := StartsStr('///', TrimLeft(ALine));
end;

function IsAttributeLine(const ALine: string): Boolean;
begin
  Result := StartsStr('[', Trim(ALine)) and EndsStr(']', Trim(ALine));
end;

/// <summary>Knoten der Art AKind, der in Zeile ALine beginnt; nil sonst.</summary>
function NodeAt(ANode: TSyntaxNode; ALine: Integer; AKind: TSyntaxKind): TSyntaxNode; overload;
begin
  Result := NodeAt(ANode, ALine, [AKind]);
end;

/// <summary>Typdeklaration AName unter ANode, durch Abschnitte und Typrümpfe, nicht in andere Typen hinein.
/// </summary>
function FindType(ANode: TSyntaxNode; const AName: string): TSyntaxNode;
const
  cContainers = [TSyntaxKind.InterfaceSection, TSyntaxKind.ImplementationSection, TSyntaxKind.TypeSection,
    TSyntaxKind.ClassType, TSyntaxKind.ObjectType, TSyntaxKind.RecordType, TSyntaxKind.HelperType];
var
  mIndex: Integer;
begin
  for mIndex := 0 to ANode.ChildCount - 1 do
  begin
    Result := ANode[mIndex];
    if (Result.Kind = TSyntaxKind.TypeDecl) and SameText(Result.Name, AName) then
    begin
      Exit;
    end;
    if Result.Kind in cContainers then
    begin
      Result := FindType(Result, AName);
      if Result <> nil then
      begin
        Exit;
      end;
    end;
  end;
  Result := nil;
end;

/// <summary>Parameternamen eines RoutineHeader-Knotens in Reihenfolge.</summary>
function HeaderParams(AHeader: TSyntaxNode): TArray<string>;
var
  mParameters: TSyntaxNode;
  mIndex: Integer;
  mName: string;
begin
  Result := nil;
  mParameters := AHeader.FindChild(TSyntaxKind.Parameters);
  if mParameters = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mParameters.ChildCount - 1 do
  begin
    if mParameters[mIndex].Kind = TSyntaxKind.Parameter then
    begin
      for mName in mParameters[mIndex].Name.Split([',']) do
      begin
        Result := Result + [Trim(mName)];
      end;
    end;
  end;
end;

/// <summary>Rumpf (Klasse, Objekt, Record, Helfer) des Typs, dessen Methode AParts benennt ("TFoo.Bar",
/// "TFoo.TInner.Bar" zerlegt an den Punkten); nil, wenn er fehlt.</summary>
function TypeBody(ARoot: TSyntaxNode; const AParts: TArray<string>): TSyntaxNode;
var
  mType: TSyntaxNode;
  mIndex: Integer;
begin
  Result := nil;
  mType := ARoot;
  mIndex := 0;
  while (mType <> nil) and (mIndex < High(AParts)) do
  begin
    mType := FindType(mType, AParts[mIndex]);
    Inc(mIndex);
  end;
  if mType = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mType.ChildCount - 1 do
  begin
    if mType[mIndex].Kind in [TSyntaxKind.ClassType, TSyntaxKind.ObjectType, TSyntaxKind.RecordType,
      TSyntaxKind.HelperType] then
    begin
      Result := mType[mIndex];
    end;
  end;
end;

/// <summary>Deklaration AName in ABody: bei Überladungen die mit den Parameternamen AParams, sonst die einzige;
/// nil, wenn sie fehlt oder nicht eindeutig ist.</summary>
function MatchingHeader(ABody: TSyntaxNode; const AName: string; const AParams: TArray<string>): TSyntaxNode;
var
  mMember: TSyntaxNode;
  mIndex, mCount: Integer;
begin
  Result := nil;
  mCount := 0;
  for mIndex := 0 to ABody.ChildCount - 1 do
  begin
    mMember := ABody[mIndex];
    if (mMember.Kind = TSyntaxKind.RoutineHeader) and SameText(mMember.Name, AName) then
    begin
      // Überladung: an den Parameternamen erkennen.
      if TTextArrays.SameTexts(HeaderParams(mMember), AParams) then
      begin
        Exit(mMember);
      end;
      Inc(mCount);
      Result := mMember;
    end;
  end;
  if mCount <> 1 then
  begin
    Result := nil;
  end;
end;

/// <summary>Deklaration (RoutineHeader in der Klasse) zur Methodenimplementierung in Zeile ALine; nil, wenn die
/// Zeile keine Methode TFoo.Bar beginnt oder die Deklaration fehlt bzw. nicht eindeutig ist.</summary>
function MethodDeclaration(ATree: TSyntaxTree; const ALines: TArray<string>; ALine: Integer): TSyntaxNode;
var
  mRoutine, mBody: TSyntaxNode;
  mParts: TArray<string>;
begin
  Result := nil;
  mRoutine := nil;
  if (ATree <> nil) and (ATree.Root <> nil) then
  begin
    mRoutine := NodeAt(ATree.Root, ALine, TSyntaxKind.RoutineDecl);
  end;
  if (mRoutine = nil) or (Pos('.', mRoutine.Name) = 0) then
  begin
    Exit;
  end;
  mParts := mRoutine.Name.Split(['.']);
  mBody := TypeBody(ATree.Root, mParts);
  if mBody <> nil then
  begin
    Result := MatchingHeader(mBody, mParts[High(mParts)], TDocComments.Signature(ALines, ALine).Params);
  end;
end;

class function TDocComments.AfterSlash(const AText: string; ATree: TSyntaxTree; const APosition: TTextPosition;
  out AEdit: TTextEdit): Boolean;
var
  mLines: TArray<string>;
  mLine: Integer;
  mSkeleton: TArray<string>;
begin
  Result := False;
  mLines := TTextLines.SplitLines(AText);
  mLine := APosition.Line;
  if (mLine < 0) or (mLine >= High(mLines)) or (Trim(mLines[mLine]) <> '///') then
  begin
    Exit;
  end;
  // Schon dokumentiert oder kein Ziel darunter.
  if ((mLine > 0) and IsDocLine(mLines[mLine - 1])) or not IsDeclarationLine(ATree, mLines, mLine + 1) then
  begin
    Exit;
  end;
  mSkeleton := TDocComments.Skeleton(TDocComments.Signature(mLines, mLine + 1), TTextLines.IndentOf(mLines[mLine]));
  AEdit := TTextEdit.Create(TTextRange.Create(mLine, 0, mLine, Length(mLines[mLine])),
    TTextLines.JoinLines(mSkeleton, TTextLines.LineBreakOf(AText)));
  Result := True;
end;

class function TDocComments.AfterSlash(const AText: string; ATree: TSyntaxTree; const APosition: TTextPosition;
  out AEdits: TArray<TTextEdit>): Boolean;
var
  mLines: TArray<string>;
  mLine, mTarget: Integer;
  mDeclaration: TSyntaxNode;
  mEdit: TTextEdit;
  mLB: string;
begin
  AEdits := nil;
  mLines := TTextLines.SplitLines(AText);
  mLine := APosition.Line;
  mDeclaration := nil;
  if (mLine >= 0) and (mLine < High(mLines)) and (Trim(mLines[mLine]) = '///') and
    not ((mLine > 0) and IsDocLine(mLines[mLine - 1])) then
  begin
    mDeclaration := MethodDeclaration(ATree, mLines, mLine + 1);
  end;
  if mDeclaration = nil then
  begin
    Result := TDocComments.AfterSlash(AText, ATree, APosition, mEdit);
    if Result then
    begin
      AEdits := [mEdit];
    end;
    Exit;
  end;
  // Über den Attributen der Deklaration einfügen.
  mTarget := mDeclaration.StartPos.Line;
  while (mTarget > 0) and IsAttributeLine(mLines[mTarget - 1]) do
  begin
    Dec(mTarget);
  end;
  // Schon dokumentiert: "///" bleibt, wie getippt.
  Result := not ((mTarget > 0) and IsDocLine(mLines[mTarget - 1]));
  if not Result then
  begin
    Exit;
  end;
  mLB := TTextLines.LineBreakOf(AText);
  AEdits := [TTextEdit.Create(TTextRange.Create(mTarget, 0, mTarget, 0),
    TTextLines.JoinLines(TDocComments.Skeleton(TDocComments.Signature(mLines, mDeclaration.StartPos.Line),
    TTextLines.IndentOf(mLines[mDeclaration.StartPos.Line])), mLB) + mLB),
    TTextEdit.Create(TTextRange.Create(mLine, 0, mLine + 1, 0), '')];
end;

class function TDocComments.AdjustBlock(const AText: string; ATree: TSyntaxTree; ALine: Integer;
  out AAction: TCodeAction): Boolean;
var
  mLines: TArray<string>;
  mLine: Integer;
  mActions: TArray<TCodeAction>;
begin
  Result := False;
  AAction := Default(TCodeAction);
  mLines := TTextLines.SplitLines(AText);
  if (ALine < 0) or (ALine > High(mLines)) or not IsDocLine(mLines[ALine]) then
  begin
    Exit;
  end;
  mLine := ALine;
  while (mLine <= High(mLines)) and IsDocLine(mLines[mLine]) do
  begin
    Inc(mLine);
  end;
  while (mLine <= High(mLines)) and IsAttributeLine(mLines[mLine]) do
  begin
    Inc(mLine);
  end;
  if mLine > High(mLines) then
  begin
    Exit;
  end;
  mActions := TDocComments.Actions(AText, ATree, mLine);
  // Ohne Block liefert Actions "erzeugen"; hier steht ein Block, also nur der Abgleich.
  Result := mActions <> nil;
  if Result then
  begin
    AAction := mActions[0];
    AAction.Title := cTexts[TDocCommentsText.SynchronizeParameters].Text;
  end;
end;

/// <summary>Name aus einer Zeile "/// &lt;param name="X"&gt;"; '' sonst.</summary>
function ParamName(const ALine: string): string;
var
  mStart, mStop: Integer;
begin
  Result := '';
  mStart := Pos('<param name="', ALine);
  if mStart = 0 then
  begin
    Exit;
  end;
  mStart := mStart + Length('<param name="');
  mStop := PosEx('"', ALine, mStart);
  if mStop > mStart then
  begin
    Result := Copy(ALine, mStart, mStop - mStart);
  end;
end;

/// <summary>Bearbeitungen, die den &lt;param&gt; ab Zeile ALine als &lt;!-- entfernt: Name --&gt; markieren;
/// die Beschreibung bleibt im Kommentar. ALast = letzte Kommentarzeile, bis zu der &lt;/param&gt; gesucht
/// wird.</summary>
function MarkRemoved(const ALines: TArray<string>; ALine, ALast: Integer; const AName: string): TArray<TTextEdit>;
const
  cCloseTag = '</param>';
var
  mOpen, mOpenEnd, mClose, mLine: Integer;
  mDescription: string;
begin
  mOpen := Pos('<param name="', ALines[ALine]);
  mOpenEnd := PosEx('>', ALines[ALine], mOpen);
  mClose := PosEx(cCloseTag, ALines[ALine], mOpenEnd);
  if mClose > 0 then
  begin
    // "--" ist in einem XML-Kommentar nicht erlaubt.
    mDescription := Trim(StringReplace(Copy(ALines[ALine], mOpenEnd + 1, mClose - mOpenEnd - 1), '--', '–',
      [rfReplaceAll]));
    if mDescription <> '' then
    begin
      mDescription := ': ' + mDescription;
    end;
    Result := [TTextEdit.Create(TTextRange.Create(ALine, mOpen - 1, ALine, mClose - 1 + Length(cCloseTag)),
      Format('<!-- entfernt: %s%s -->', [AName, mDescription]))];
    Exit;
  end;
  // Mehrzeilig: Anfang und Ende des Tags ersetzen, die Zeilen dazwischen bleiben.
  Result := [TTextEdit.Create(TTextRange.Create(ALine, mOpen - 1, ALine, mOpenEnd),
    Format('<!-- entfernt: %s:', [AName]))];
  for mLine := ALine + 1 to ALast do
  begin
    mClose := Pos(cCloseTag, ALines[mLine]);
    if mClose > 0 then
    begin
      Result := Result + [TTextEdit.Create(TTextRange.Create(mLine, mClose - 1, mLine, mClose - 1 + Length(cCloseTag)),
        '-->')];
      Exit;
    end;
  end;
  // Kein Ende gefunden: nur den Anfang markieren und schließen.
  Result := [TTextEdit.Create(TTextRange.Create(ALine, mOpen - 1, ALine, mOpenEnd),
    Format('<!-- entfernt: %s -->', [AName]))];
end;

/// <summary>Erste Zeile über den Attributen der Deklaration in Zeile ALine.</summary>
function AboveAttributes(const ALines: TArray<string>; ALine: Integer): Integer;
begin
  Result := ALine;
  while (Result > 0) and IsAttributeLine(ALines[Result - 1]) do
  begin
    Dec(Result);
  end;
end;

type
  /// <summary>///-Block über einer Deklaration: Zeilen First..Top - 1 (leer bei First = Top).</summary>
  TDocBlock = record
    Lines: TArray<string>;
    First: Integer;
    Top: Integer;
    Indent: string;
    LineBreak: string;
    class function Create(const AText: string; const ALines: TArray<string>; ALine: Integer): TDocBlock; static;
    /// <summary>Zeile hinter dem letzten &lt;summary&gt;, &lt;typeparam&gt; oder &lt;param&gt;.</summary>
    function Anchor: Integer;
    function ExistingParams: TArray<string>;
    /// <summary>&lt;param&gt; ohne Parameter in AParams als entfernt markieren.</summary>
    function MarkStale(const AParams: TArray<string>): TArray<TTextEdit>;
    /// <summary>Fehlende &lt;param&gt; aus AParams am Anker einfügen; leer, wenn keiner fehlt.</summary>
    function InsertMissing(const AParams: TArray<string>): TArray<TTextEdit>;
  end;

{ TDocBlock }

class function TDocBlock.Create(const AText: string; const ALines: TArray<string>; ALine: Integer): TDocBlock;
begin
  Result.Lines := ALines;
  Result.Indent := TTextLines.IndentOf(ALines[ALine]);
  Result.LineBreak := TTextLines.LineBreakOf(AText);
  // Der Kommentar steht über den Attributen der Deklaration.
  Result.Top := AboveAttributes(ALines, ALine);
  Result.First := Result.Top;
  while (Result.First > 0) and IsDocLine(ALines[Result.First - 1]) do
  begin
    Dec(Result.First);
  end;
end;

function TDocBlock.Anchor: Integer;
var
  mLine: Integer;
begin
  Result := First;
  for mLine := First to Top - 1 do
  begin
    if (ParamName(Lines[mLine]) <> '') or ContainsText(Lines[mLine], '</summary>') or
      ContainsText(Lines[mLine], '<typeparam') or ContainsText(Lines[mLine], '</param>') then
    begin
      Result := mLine + 1;
    end;
  end;
end;

function TDocBlock.ExistingParams: TArray<string>;
var
  mLine: Integer;
begin
  Result := nil;
  for mLine := First to Top - 1 do
  begin
    if ParamName(Lines[mLine]) <> '' then
    begin
      Result := Result + [ParamName(Lines[mLine])];
    end;
  end;
end;

function TDocBlock.MarkStale(const AParams: TArray<string>): TArray<TTextEdit>;
var
  mLine: Integer;
  mName: string;
begin
  Result := nil;
  for mLine := First to Top - 1 do
  begin
    mName := ParamName(Lines[mLine]);
    if (mName <> '') and (IndexText(mName, AParams) < 0) then
    begin
      Result := Result + MarkRemoved(Lines, mLine, Top - 1, mName);
    end;
  end;
end;

function TDocBlock.InsertMissing(const AParams: TArray<string>): TArray<TTextEdit>;
var
  mExisting: TArray<string>;
  mName, mInserted: string;
begin
  Result := nil;
  mExisting := ExistingParams;
  mInserted := '';
  for mName in AParams do
  begin
    if IndexText(mName, mExisting) < 0 then
    begin
      mInserted := mInserted + Indent + Format('/// <param name="%s"></param>', [mName]) + LineBreak;
    end;
  end;
  if mInserted <> '' then
  begin
    Result := [TTextEdit.Create(TTextRange.Create(Anchor, 0, Anchor, 0), mInserted)];
  end;
end;

class function TDocComments.Actions(const AText: string; ATree: TSyntaxTree; ALine: Integer): TArray<TCodeAction>;
var
  mLines: TArray<string>;
  mSignature: TDocSignature;
  mBlock: TDocBlock;
  mStale: TArray<TTextEdit>;
  mAction: TCodeAction;
begin
  Result := nil;
  mLines := TTextLines.SplitLines(AText);
  if not IsDeclarationLine(ATree, mLines, ALine) or IsDocLine(mLines[ALine]) then
  begin
    Exit;
  end;
  mSignature := TDocComments.Signature(mLines, ALine);
  mBlock := TDocBlock.Create(AText, mLines, ALine);
  mAction := Default(TCodeAction);
  mAction.Kind := cRewriteKind;
  if mBlock.First = mBlock.Top then
  begin
    mAction.Title := cTexts[TDocCommentsText.GenerateDocumentationComment].Text;
    mAction.Edits := [TTextEdit.Create(TTextRange.Create(mBlock.Top, 0, mBlock.Top, 0),
      TTextLines.JoinLines(TDocComments.Skeleton(mSignature, mBlock.Indent), mBlock.LineBreak) + mBlock.LineBreak)];
  end
  else if mSignature.IsRoutine then
  begin
    // Vorhandene <param> mit der Signatur abgleichen.
    mStale := mBlock.MarkStale(mSignature.Params);
    mAction.Edits := mStale + mBlock.InsertMissing(mSignature.Params);
    mAction.Title := cTexts[TDocCommentsText.AddMissingParam].Text;
    if mStale <> nil then
    begin
      mAction.Title := cTexts[TDocCommentsText.AdaptTheDocumentationToThe].Text;
    end;
  end;
  if mAction.Edits <> nil then
  begin
    Result := [mAction];
  end;
end;

type
  /// <summary>Ein &lt;param&gt; im Block: Zeilen Start..Stop.</summary>
  TParamGroup = record
    Name: string;
    Start: Integer;
    Stop: Integer;
  end;

/// <summary>&lt;param&gt; des Blocks in Reihenfolge; ein mehrzeiliger reicht bis &lt;/param&gt;.</summary>
function ParamGroups(const ABlock: TDocBlock): TArray<TParamGroup>;
var
  mLine: Integer;
  mGroup: TParamGroup;
begin
  Result := nil;
  mLine := ABlock.First;
  while mLine < ABlock.Top do
  begin
    mGroup.Name := ParamName(ABlock.Lines[mLine]);
    if mGroup.Name = '' then
    begin
      Inc(mLine);
      Continue;
    end;
    mGroup.Start := mLine;
    mGroup.Stop := mLine;
    while (mGroup.Stop < ABlock.Top - 1) and not ContainsStr(ABlock.Lines[mGroup.Stop], '</param>') do
    begin
      Inc(mGroup.Stop);
    end;
    if not ContainsStr(ABlock.Lines[mGroup.Stop], '</param>') then
    begin
      mGroup.Stop := mLine;
    end;
    Result := Result + [mGroup];
    mLine := mGroup.Stop + 1;
  end;
end;

/// <summary>Zeilen ALines[AStart..AStop]; ist AOld gesetzt, beginnt die erste mit dem auf ANew
/// umbenannten &lt;param&gt;.</summary>
function GroupLines(const ALines: TArray<string>; AStart, AStop: Integer; const AOld, ANew: string): TArray<string>;
begin
  Result := Copy(ALines, AStart, AStop - AStart + 1);
  Result[0] := StringReplace(Result[0], Format('<param name="%s"', [AOld]), Format('<param name="%s"', [ANew]), []);
end;

/// <summary>Zeilen des &lt;param&gt; AGroup als &lt;!-- entfernt: … --&gt;, wie "Parameter abgleichen".</summary>
function RemovedLines(const ALines: TArray<string>; const AGroup: TParamGroup): TArray<string>;
var
  mEdit: TTextEdit;
  mLine: Integer;
begin
  Result := Copy(ALines, AGroup.Start, AGroup.Stop - AGroup.Start + 1);
  // MarkRemoved ändert je Zeile höchstens eine Stelle.
  for mEdit in MarkRemoved(ALines, AGroup.Start, AGroup.Stop, AGroup.Name) do
  begin
    mLine := mEdit.Range.StartPos.Line - AGroup.Start;
    Result[mLine] := Copy(Result[mLine], 1, mEdit.Range.StartPos.Character) + mEdit.NewText +
      Copy(Result[mLine], mEdit.Range.EndPos.Character + 1, MaxInt);
  end;
end;

/// <summary>&lt;paramref name="X"&gt; in ALine nach AOldNames/ANewNames umbenannt (gleichzeitig, auch bei
/// Tausch).</summary>
function RenameRefs(const ALine: string; const AOldNames, ANewNames: TArray<string>): string;
const
  cRef = '<paramref name="';
var
  mStart, mStop, mIndex: Integer;
begin
  Result := ALine;
  mStart := Pos(cRef, Result);
  while mStart > 0 do
  begin
    mStart := mStart + Length(cRef);
    mStop := PosEx('"', Result, mStart);
    if mStop = 0 then
    begin
      Break;
    end;
    mIndex := IndexText(Copy(Result, mStart, mStop - mStart), AOldNames);
    if mIndex >= 0 then
    begin
      Result := Copy(Result, 1, mStart - 1) + ANewNames[mIndex] + Copy(Result, mStop, MaxInt);
      mStop := mStart + Length(ANewNames[mIndex]);
    end;
    mStart := PosEx(cRef, Result, mStop);
  end;
end;

/// <summary>Stehen die Gruppen ohne Lücke hintereinander?</summary>
function Contiguous(const AGroups: TArray<TParamGroup>): Boolean;
var
  mIndex: Integer;
begin
  Result := True;
  for mIndex := 1 to High(AGroups) do
  begin
    if AGroups[mIndex].Start <> AGroups[mIndex - 1].Stop + 1 then
    begin
      Exit(False);
    end;
  end;
end;

/// <summary>Alter Name des Parameters AChange; '' bei einem neuen.</summary>
function OldNameOf(const AOldNames: TArray<string>; const AChange: TDocParamChange): string;
begin
  Result := '';
  if (AChange.Origin >= 0) and (AChange.Origin <= High(AOldNames)) then
  begin
    Result := AOldNames[AChange.Origin];
  end;
end;

/// <summary>Erste noch nicht verwendete Gruppe zum Namen AOld; -1 ohne.</summary>
function FreeGroup(const AGroups: TArray<TParamGroup>; const AUsed: TArray<Boolean>; const AOld: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  if AOld = '' then
  begin
    Exit;
  end;
  for mIndex := 0 to High(AGroups) do
  begin
    if not AUsed[mIndex] and SameText(AGroups[mIndex].Name, AOld) then
    begin
      Exit(mIndex);
    end;
  end;
end;

/// <summary>&lt;param&gt;-Zeilen in der Reihenfolge von AChanges, entfernte am Ende als Kommentar; ARefOld und
/// ARefNew erhalten die Umbenennungen für &lt;paramref&gt;.</summary>
function NewParamLines(const ALines: TArray<string>; const ABlock: TDocBlock; const AGroups: TArray<TParamGroup>;
  const AOldNames: TArray<string>; const AChanges: TArray<TDocParamChange>;
  out ARefOld, ARefNew: TArray<string>): TArray<string>;
var
  mUsed: TArray<Boolean>;
  mChange: TDocParamChange;
  mIndex, mGroup: Integer;
  mOld: string;
begin
  Result := nil;
  ARefOld := nil;
  ARefNew := nil;
  SetLength(mUsed, Length(AGroups));
  for mChange in AChanges do
  begin
    mOld := OldNameOf(AOldNames, mChange);
    if (mOld <> '') and not SameStr(mOld, mChange.Name) then
    begin
      ARefOld := ARefOld + [mOld];
      ARefNew := ARefNew + [mChange.Name];
    end;
    mGroup := FreeGroup(AGroups, mUsed, mOld);
    if mGroup < 0 then
    begin
      Result := Result + [ABlock.Indent + Format('/// <param name="%s"></param>', [mChange.Name])];
      Continue;
    end;
    mUsed[mGroup] := True;
    Result := Result + GroupLines(ALines, AGroups[mGroup].Start, AGroups[mGroup].Stop, AGroups[mGroup].Name,
      mChange.Name);
  end;
  for mIndex := 0 to High(AGroups) do
  begin
    if not mUsed[mIndex] then
    begin
      Result := Result + RemovedLines(ALines, AGroups[mIndex]);
    end;
  end;
end;

class function TDocComments.ChangeParams(const AText: string; ALine: Integer; const AOldNames: TArray<string>;
  const AChanges: TArray<TDocParamChange>; out AEdit: TTextEdit): Boolean;
var
  mLines, mNew, mRefOld, mRefNew: TArray<string>;
  mBlock: TDocBlock;
  mGroups: TArray<TParamGroup>;
  mIndex: Integer;
begin
  Result := False;
  AEdit := Default(TTextEdit);
  mLines := TTextLines.SplitLines(AText);
  if (ALine < 0) or (ALine > High(mLines)) then
  begin
    Exit;
  end;
  mBlock := TDocBlock.Create(AText, mLines, ALine);
  mGroups := ParamGroups(mBlock);
  if (mGroups = nil) or not Contiguous(mGroups) then
  begin
    Exit;
  end;
  mNew := Copy(mLines, mBlock.First, mGroups[0].Start - mBlock.First) +
    NewParamLines(mLines, mBlock, mGroups, AOldNames, AChanges, mRefOld, mRefNew) +
    Copy(mLines, mGroups[High(mGroups)].Stop + 1, mBlock.Top - mGroups[High(mGroups)].Stop - 1);
  for mIndex := 0 to High(mNew) do
  begin
    mNew[mIndex] := RenameRefs(mNew[mIndex], mRefOld, mRefNew);
  end;
  if TTextArrays.Same<string>(mNew, Copy(mLines, mBlock.First, mBlock.Top - mBlock.First)) then
  begin
    Exit;
  end;
  AEdit := TTextEdit.Create(TTextRange.Create(mBlock.First, 0, mBlock.Top, 0),
    TTextLines.JoinLines(mNew, mBlock.LineBreak) + mBlock.LineBreak);
  Result := True;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Pascal.DocComments', cTexts);

end.
