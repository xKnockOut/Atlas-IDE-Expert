/// <summary>Befehl atlas.server.debugVariables (#853): Ausdrücke für das Fenster „Variablen“ beim Debug-Halt aus dem
/// Syntaxbaum (Autos und lokale Variablen).</summary>
/// <remarks>
/// Befehl atlas.server.debugVariables (#853): Ausdrücke für das Fenster
/// „Variablen“ beim Debug-Halt, aus dem Syntaxbaum.
///   - autos: Variablen, Felder und einfache Ausdrücke (Bezeichner, Punktketten,
///     Indizes, ^) der Anweisung in der Zeile des Halts, danach die der zuletzt
///     ausgeführten Anweisung (APreviousLine, nur in derselben Routine). Von
///     einer Steueranweisung zählt nur ihr Kopf (Bedingung, Grenzen,
///     Selektor), nicht ihr Rumpf. Ausdrücke mit Aufruf bleiben weg: bei einer
///     Kette die längste Kette ohne Aufruf davor, bei einem Aufruf seine
///     Argumente und das Objekt vor dem Punkt. Aufrufe mit Klammern erkennt die
///     Unit selbst, Getter und Aufrufe ohne Klammern meldet ACallsAt
///     (Namensauflösung über Lsp.StepTargets). AIsValue sagt, ob
///     der Bezeichner am Anfang eines Ausdrucks einen Wert hat (Variable, Feld,
///     Parameter); Typen, Konstanten und Unit-Namen bleiben so weg.
///   - locals: Self (in Methoden), Parameter, Result, lokale Variablen der
///     innersten benannten Routine, dazu Inline- und Schleifenvariablen, deren
///     Gültigkeit die Zeile des Halts umfasst. Reihenfolge wie im Quelltext.
/// Argumente: [uri, line, previousLine] (Zeilen ab 0, previousLine -1 ohne).
/// Antwort: {"format": 1, "autos": ["Betrag", "S"], "locals": ["Self", "S", "Betrag"]}</remarks>
unit Lsp.DebugVariables;

interface

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Lsp.EnclosingConditions;

type
  /// <summary>Hat der Bezeichner an APosition einen Wert (Variable, Feld, Parameter)?</summary>
  TLspIsValueAt = reference to function(const APosition: TTextPosition): Boolean;

  TLspDebugVariables = class
  public const
    cCommand = 'atlas.server.debugVariables';
    /// <summary>Längere Ausdrücke zeigt „Autos“ nicht.</summary>
    cMaxText = 100;
    cMaxAutos = 50;
  private
    FTree: TSyntaxTree;
    FText: string;
    FCallsAt: TLspCallsAt;
    FIsValue: TLspIsValueAt;
    FCalls: TArray<TTextPosition>;
    FFound: TList<string>;
    FSeen: TDictionary<string, Boolean>;
    /// <summary>Quelltext des Knotens ANode; '' ohne Knoten oder bei ungültigem Bereich.</summary>
    function TextOf(ANode: TSyntaxNode): string;
    /// <summary>True, wenn ANode einen Aufruf enthält: mit Klammern aus dem Baum, ohne Klammern und Getter über die
    /// Aufrufstellen der Zeile; anonyme Methoden zählen nicht.</summary>
    function HasCall(ANode: TSyntaxNode): Boolean;
    /// <summary>True, wenn der Anfang der Kette ANode ein Wert ist (kein Typ, keine Unit, keine Routine).</summary>
    function RootIsValue(ANode: TSyntaxNode): Boolean;
    /// <summary>Nimmt AText auf; leere, zu lange (über cMaxText) und schon gesehene Ausdrücke sowie alles über
    /// cMaxAutos fallen weg.</summary>
    procedure Add(const AText: string);
    /// <summary>Nimmt jeden Text aus ATexts mit Add auf.</summary>
    procedure AddAll(const ATexts: TArray<string>);
    procedure AddHeaderNames(AHeader: TSyntaxNode);
    procedure AddVarNames(ASection: TSyntaxNode);
    /// <summary>Nimmt die Kette ANode als Ausdruck auf, wenn sie keinen Aufruf enthält und mit einem Wert beginnt;
    /// sonst False.</summary>
    function TryAddChain(ANode: TSyntaxNode): Boolean;
    /// <summary>Aufruf ANode: der Empfänger (Obj in Obj.Methode) und die Argumente, nicht der Aufruf selbst.</summary>
    procedure CollectCall(ANode: TSyntaxNode);
    /// <summary>Sammelt die Ausdrücke unter ANode: Ketten ohne Aufruf, bei Aufrufen deren Teile; Literale fallen
    /// weg.</summary>
    procedure Collect(ANode: TSyntaxNode);
    /// <summary>Sammelt die Ausdrücke der Anweisung AStatement selbst (ohne Rümpfe und Zweige) samt Schleifen- und
    /// Inline-Variablen.</summary>
    procedure CollectStatement(AStatement: TSyntaxNode);
    /// <summary>Innerste Anweisung in ALine (0-basiert) und die Routine darum in ARoutine; nil außerhalb einer Routine
    /// oder für negative Zeilen.</summary>
    function StatementAt(ALine: Integer; out ARoutine: TSyntaxNode): TSyntaxNode;
    /// <summary>Self (bei Methoden), Parameter, Result und die var-Abschnitte der Routine ARoutine.</summary>
    procedure AddLocalsOf(ARoutine: TSyntaxNode);
    /// <summary>Inline-Variablen, die an ALine schon gelten, und Schleifenvariablen der Schleifen um ALine;
    /// verschachtelte Routinen zählen nicht.</summary>
    procedure AddScopedLocals(ARoutine: TSyntaxNode; ALine: Integer);
    /// <summary>Leert die gefundenen und gesehenen Ausdrücke und die Aufrufstellen für die nächste Sammlung.</summary>
    procedure Reset;
  public
    /// <summary>ACallsAt und AIsValue dürfen nil sein: Dann zählen nur Aufrufe mit Klammern, und jeder Bezeichner
    /// gilt als Wert.</summary>
    constructor Create(ATree: TSyntaxTree; const AText: string; const ACallsAt: TLspCallsAt;
      const AIsValue: TLspIsValueAt);
    destructor Destroy; override;
    /// <summary>Ausdrücke für „Autos“ beim Halt in ALine nach APreviousLine (-1 ohne), höchstens MaxAutos.</summary>
    function Autos(ALine, APreviousLine: Integer): TArray<string>;
    /// <summary>Lokale Variablen und Parameter der Routine mit ALine.</summary>
    function Locals(ALine: Integer): TArray<string>;
    /// <summary>Der Befehl: Antwort als JSON (format 1).</summary>
    function Execute(ALine, APreviousLine: Integer): TJSONObject;
    /// <summary>Antwort (format 1) mit autos und locals; der Aufrufer übernimmt das Objekt.</summary>
    class function ToJson(const AAutos, ALocals: TArray<string>): TJSONObject; static;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Text.Json,
  Atlas.Text.Lines,
  Atlas.Text.Names,
  Atlas.Common.Pascal.SyntaxNodes;

const
  cStatementKinds = [TSyntaxKind.AssignStatement, TSyntaxKind.CallStatement, TSyntaxKind.IfStatement,
    TSyntaxKind.CaseStatement, TSyntaxKind.ForStatement, TSyntaxKind.ForInStatement, TSyntaxKind.WhileStatement,
    TSyntaxKind.RepeatStatement, TSyntaxKind.WithStatement, TSyntaxKind.RaiseStatement, TSyntaxKind.InlineVar,
    TSyntaxKind.InlineConst];
  cExpressionKinds = [TSyntaxKind.Identifier, TSyntaxKind.Literal, TSyntaxKind.MemberAccess, TSyntaxKind.Call,
    TSyntaxKind.IndexAccess, TSyntaxKind.Dereference, TSyntaxKind.AddressOf, TSyntaxKind.SetConstructor,
    TSyntaxKind.BinaryExpr, TSyntaxKind.UnaryExpr, TSyntaxKind.ParenExpr, TSyntaxKind.RangeExpr,
    TSyntaxKind.IfExpr];
  cChainKinds = [TSyntaxKind.MemberAccess, TSyntaxKind.IndexAccess, TSyntaxKind.Dereference];
  // Bezeichner ohne Wert für den Debugger.
  cNoValueWords: array[0..3] of string = ('nil', 'true', 'false', 'inherited');

function Contains(ANode: TSyntaxNode; ALine: Integer): Boolean;
begin
  Result := (ANode.StartPos.Line <= ALine) and (ALine <= ANode.EndPos.Line);
end;

function Before(const A, B: TTextPosition): Boolean;
begin
  Result := (A.Line < B.Line) or ((A.Line = B.Line) and (A.Character < B.Character));
end;

function IsNoValueWord(const AText: string): Boolean;
var
  mWord: string;
begin
  Result := False;
  for mWord in cNoValueWords do
  begin
    if SameText(mWord, AText) then
    begin
      Exit(True);
    end;
  end;
end;

{ TLspDebugVariables }

constructor TLspDebugVariables.Create(ATree: TSyntaxTree; const AText: string; const ACallsAt: TLspCallsAt;
  const AIsValue: TLspIsValueAt);
begin
  inherited Create;
  FTree := ATree;
  FText := AText;
  FCallsAt := ACallsAt;
  FIsValue := AIsValue;
  FFound := TList<string>.Create;
  FSeen := TDictionary<string, Boolean>.Create;
end;

destructor TLspDebugVariables.Destroy;
begin
  FreeAndNil(FSeen);
  FreeAndNil(FFound);
  inherited Destroy;
end;

function TLspDebugVariables.TextOf(ANode: TSyntaxNode): string;
begin
  Result := '';
  if (ANode = nil) or (ANode.EndOffset <= ANode.StartOffset) or (ANode.EndOffset > Length(FText)) then
  begin
    Exit;
  end;
  Result := Copy(FText, ANode.StartOffset + 1, ANode.EndOffset - ANode.StartOffset);
  // Mehrzeilig bzw. mit Leerraum: in eine Zeile, ohne Leerzeichen um Punkte und Klammern.
  Result := TTextLines.NormalizeLineBreaks(Result, ' ').Replace(#9, ' ');
  while Pos('  ', Result) > 0 do
  begin
    Result := Result.Replace('  ', ' ');
  end;
  Result := Trim(Result.Replace(' .', '.').Replace('. ', '.').Replace(' [', '[').Replace('[ ', '[')
    .Replace(' ]', ']').Replace(' ^', '^'));
end;

function TLspDebugVariables.HasCall(ANode: TSyntaxNode): Boolean;
var
  mPosition: TTextPosition;
  mFound: TSyntaxNode;
begin
  // Aufrufe mit Klammern und anonyme Methoden sieht der Baum selbst.
  mFound := ANode.Search(
    function(ANext: TSyntaxNode): TSyntaxSearchStep
    begin
      Result := TSyntaxSearchStep.Descend;
      if ANext.Kind in [TSyntaxKind.Call, TSyntaxKind.AnonymousMethod, TSyntaxKind.GenericArgs,
        TSyntaxKind.InheritedExpr] then
      begin
        Result := TSyntaxSearchStep.Found;
      end;
    end);
  Result := mFound <> nil;
  if Result then
  begin
    Exit;
  end;
  // Getter und Aufrufe ohne Klammern: aus der Namensauflösung.
  for mPosition in FCalls do
  begin
    if not Before(mPosition, ANode.StartPos) and Before(mPosition, ANode.EndPos) then
    begin
      Exit(True);
    end;
  end;
end;

function TLspDebugVariables.RootIsValue(ANode: TSyntaxNode): Boolean;
var
  mRoot: TSyntaxNode;
begin
  mRoot := ANode;
  while (mRoot.Kind in cChainKinds) and (mRoot.ChildCount > 0) do
  begin
    mRoot := mRoot.Children[0];
  end;
  Result := (mRoot.Kind = TSyntaxKind.Identifier) and (mRoot.Name <> '') and not IsNoValueWord(mRoot.Name);
  if Result and not SameText(mRoot.Name, 'Self') and Assigned(FIsValue) then
  begin
    Result := FIsValue(mRoot.StartPos);
  end;
end;

procedure TLspDebugVariables.Add(const AText: string);
var
  mKey: string;
begin
  mKey := LowerCase(AText.Replace(' ', ''));
  if (AText = '') or (Length(AText) > cMaxText) or FSeen.ContainsKey(mKey) or (FFound.Count >= cMaxAutos) then
  begin
    Exit;
  end;
  FSeen.Add(mKey, True);
  FFound.Add(AText);
end;

procedure TLspDebugVariables.AddAll(const ATexts: TArray<string>);
var
  mText: string;
begin
  for mText in ATexts do
  begin
    Add(mText);
  end;
end;

/// <summary>Parameter und Result aus dem Kopf AHeader einer Routine.</summary>
procedure TLspDebugVariables.AddHeaderNames(AHeader: TSyntaxNode);
var
  mParams: TSyntaxNode;
  mIndex: Integer;
begin
  mParams := AHeader.FindChild(TSyntaxKind.Parameters);
  if mParams <> nil then
  begin
    for mIndex := 0 to mParams.ChildCount - 1 do
    begin
      AddAll(TTextNames.SplitList(mParams.Children[mIndex].Name));
    end;
  end;
  // Ergebnistyp direkt am Kopf: Funktion bzw. Operator.
  if AHeader.FindChild(TSyntaxKind.TypeReference) <> nil then
  begin
    Add('Result');
  end;
end;

/// <summary>Variablen des var-Abschnitts ASection.</summary>
procedure TLspDebugVariables.AddVarNames(ASection: TSyntaxNode);
var
  mDecl: Integer;
begin
  for mDecl := 0 to ASection.ChildCount - 1 do
  begin
    if ASection.Children[mDecl].Kind = TSyntaxKind.VarDecl then
    begin
      AddAll(TTextNames.SplitList(ASection.Children[mDecl].Name));
    end;
  end;
end;

function TLspDebugVariables.TryAddChain(ANode: TSyntaxNode): Boolean;
begin
  Result := not HasCall(ANode) and RootIsValue(ANode);
  if Result then
  begin
    Add(TextOf(ANode));
  end;
end;

procedure TLspDebugVariables.CollectCall(ANode: TSyntaxNode);
var
  mIndex: Integer;
  mCallee: TSyntaxNode;
begin
  // Obj.Methode(X): Obj und X, nicht den Aufruf. F(X), Integer(X): nur X.
  mCallee := ANode.Children[0];
  if (mCallee.Kind in cChainKinds) and (mCallee.ChildCount > 0) then
  begin
    Collect(mCallee.Children[0]);
    for mIndex := 1 to mCallee.ChildCount - 1 do
    begin
      Collect(mCallee.Children[mIndex]);
    end;
  end;
  for mIndex := 1 to ANode.ChildCount - 1 do
  begin
    Collect(ANode.Children[mIndex]);
  end;
end;

procedure TLspDebugVariables.Collect(ANode: TSyntaxNode);
var
  mIndex: Integer;
begin
  if (ANode = nil) or not (ANode.Kind in cExpressionKinds) then
  begin
    Exit;
  end;
  case ANode.Kind of
    TSyntaxKind.Literal:
      ;
    TSyntaxKind.Identifier:
      TryAddChain(ANode);
    TSyntaxKind.MemberAccess, TSyntaxKind.IndexAccess, TSyntaxKind.Dereference:
      begin
        // Längste Kette ohne Aufruf; sonst die Kette davor.
        if not TryAddChain(ANode) and (ANode.ChildCount > 0) then
        begin
          Collect(ANode.Children[0]);
        end;
        // Indizes zählen für sich: Liste[I] zeigt auch I.
        if ANode.Kind = TSyntaxKind.IndexAccess then
        begin
          for mIndex := 1 to ANode.ChildCount - 1 do
          begin
            Collect(ANode.Children[mIndex]);
          end;
        end;
      end;
    TSyntaxKind.Call:
      if ANode.ChildCount > 0 then
      begin
        CollectCall(ANode);
      end;
  else
    for mIndex := 0 to ANode.ChildCount - 1 do
    begin
      Collect(ANode.Children[mIndex]);
    end;
  end;
end;

procedure TLspDebugVariables.CollectStatement(AStatement: TSyntaxNode);
var
  mIndex: Integer;
begin
  if AStatement = nil then
  begin
    Exit;
  end;
  if Assigned(FCallsAt) then
  begin
    FCalls := FCallsAt(AStatement.StartPos.Line);
  end;
  // Schleifen- und Inline-Variablen tragen ihren Namen am Knoten.
  if AStatement.Kind in [TSyntaxKind.ForStatement, TSyntaxKind.ForInStatement, TSyntaxKind.InlineVar] then
  begin
    AddAll(TTextNames.SplitList(AStatement.Name));
  end;
  // Nur die Ausdrücke der Anweisung selbst: Rümpfe und Zweige sind eigene Anweisungen.
  for mIndex := 0 to AStatement.ChildCount - 1 do
  begin
    Collect(AStatement.Children[mIndex]);
  end;
end;

function TLspDebugVariables.StatementAt(ALine: Integer; out ARoutine: TSyntaxNode): TSyntaxNode;
var
  mPath: TArray<TSyntaxNode>;
  mIndex: Integer;
begin
  Result := nil;
  ARoutine := nil;
  if ALine < 0 then
  begin
    Exit;
  end;
  mPath := TSyntaxNodes.LinePath(FTree.Root, ALine);
  for mIndex := High(mPath) downto 0 do
  begin
    if (Result = nil) and (mPath[mIndex].Kind in cStatementKinds) then
    begin
      Result := mPath[mIndex];
    end;
    if mPath[mIndex].Kind = TSyntaxKind.RoutineDecl then
    begin
      ARoutine := mPath[mIndex];
      Exit;
    end;
  end;
  // Außerhalb einer Routine (initialization) gibt es keine Autos aus einer Routine.
  Result := nil;
end;

procedure TLspDebugVariables.AddLocalsOf(ARoutine: TSyntaxNode);
var
  mHeader: TSyntaxNode;
  mIndex: Integer;
begin
  mHeader := ARoutine.FindChild(TSyntaxKind.RoutineHeader);
  // Methoden „TKlasse.Name“ haben Self.
  if ContainsStr(ARoutine.Name, '.') then
  begin
    Add('Self');
  end;
  if mHeader <> nil then
  begin
    AddHeaderNames(mHeader);
  end;
  for mIndex := 0 to ARoutine.ChildCount - 1 do
  begin
    if ARoutine.Children[mIndex].Kind = TSyntaxKind.VarSection then
    begin
      AddVarNames(ARoutine.Children[mIndex]);
    end;
  end;
end;

procedure TLspDebugVariables.AddScopedLocals(ARoutine: TSyntaxNode; ALine: Integer);
var
  mBlock: TSyntaxNode;
begin
  mBlock := ARoutine.FindChild(TSyntaxKind.Block);
  if mBlock = nil then
  begin
    Exit;
  end;
  mBlock.Walk(
    function(ANode: TSyntaxNode): Boolean
    var
      mScoped: Boolean;
    begin
      // Verschachtelte Routinen und anonyme Methoden haben eigene Variablen.
      Result := not (ANode.Kind in [TSyntaxKind.RoutineDecl, TSyntaxKind.AnonymousMethod]);
      // Inline-Variable: gültig ab ihrer Zeile bis zum Ende ihres Blocks; Schleifenvariable: in der Schleife.
      mScoped := ((ANode.Kind = TSyntaxKind.InlineVar) and (ANode.StartPos.Line < ALine) and
        (ANode.Parent <> nil) and Contains(ANode.Parent, ALine)) or
        ((ANode.Kind in [TSyntaxKind.ForStatement, TSyntaxKind.ForInStatement]) and Contains(ANode, ALine));
      if mScoped then
      begin
        AddAll(TTextNames.SplitList(ANode.Name));
      end;
    end);
end;

procedure TLspDebugVariables.Reset;
begin
  FFound.Clear;
  FSeen.Clear;
  FCalls := nil;
end;

function TLspDebugVariables.Autos(ALine, APreviousLine: Integer): TArray<string>;
var
  mCurrent, mPrevious, mRoutine, mPreviousRoutine: TSyntaxNode;
begin
  Reset;
  mCurrent := StatementAt(ALine, mRoutine);
  CollectStatement(mCurrent);
  if APreviousLine <> ALine then
  begin
    mPrevious := StatementAt(APreviousLine, mPreviousRoutine);
    // Die vorige Anweisung nur aus derselben Routine: Nach einem Rücksprung sind ihre Variablen weg.
    if (mPrevious <> nil) and (mPrevious <> mCurrent) and (mRoutine <> nil) and (mPreviousRoutine = mRoutine) then
    begin
      CollectStatement(mPrevious);
    end;
  end;
  Result := FFound.ToArray;
end;

function TLspDebugVariables.Locals(ALine: Integer): TArray<string>;
var
  mRoutine: TSyntaxNode;
begin
  Reset;
  StatementAt(ALine, mRoutine);
  if mRoutine = nil then
  begin
    Exit(nil);
  end;
  AddLocalsOf(mRoutine);
  AddScopedLocals(mRoutine, ALine);
  Result := FFound.ToArray;
end;

function TLspDebugVariables.Execute(ALine, APreviousLine: Integer): TJSONObject;
var
  mAutos: TArray<string>;
begin
  mAutos := Autos(ALine, APreviousLine);
  Result := ToJson(mAutos, Locals(ALine));
end;

class function TLspDebugVariables.ToJson(const AAutos, ALocals: TArray<string>): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('format', TJSONNumber.Create(1));
  Result.AddPair('autos', TJsonBuild.Strings(AAutos));
  Result.AddPair('locals', TJsonBuild.Strings(ALocals));
end;

end.
