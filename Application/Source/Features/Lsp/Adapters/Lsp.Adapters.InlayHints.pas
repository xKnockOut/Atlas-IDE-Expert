/// <summary>Inlay Hints (textDocument/inlayHint): Parameternamen vor Argumenten, abgeleitete Typen von Inline-Variablen
/// und Markierungen hinter dem end langer Blöcke.</summary>
/// <remarks>
/// Inlay Hints (textDocument/inlayHint):
///   - Parameternamen vor den Argumenten eines Aufrufs (über die Parameterhilfe, #32), aus der Überladung, die
///     die Namensauflösung wie im Hover nach den Argumenttypen wählt;
///     entfällt, wenn das Argument schon so heißt,
///   - abgeleiteter Typ hinter var X := …, const X = … und for var X in … (Literale, Konstruktoren, Funktionen,
///     Variablen, Elemente von Arrays und Enumeratoren; #453), dazu die Aktion „Typ ausschreiben“
///     (Editing.Internals.ExplicitType) mit uses-Eintrag für die Unit des Typs; die Ableitung liegt in
///     Semantics.InferredTypes,
///   - Endmarkierungen hinter dem end langer Blöcke: Routine, Typ, if/while/for/with/case/try,
///   - hinter {$I datei.inc} die Symbole, die die Datei dort setzt und die eine Bedingung dieser Unit
///     prüft: „definiert COMPLIB_VCL“ (#860), aus dem Präprozessor-Lauf des gemeinsamen Baums,
///   - hinter Steuerzeichen wie ^C im Wert einer Konstanten ihr Code „#3“ (#862),
///   - hinter dem Kopf einer Methode, die Self nicht braucht, eine Marke (#686); die Stellen liefert Editing über
///     TInlayHintSource.MethodMarkers, die Komposition setzt sie.
/// Was erscheint, steuert "inlayHints" in atlas.json.</remarks>
unit Lsp.Adapters.InlayHints;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Preprocessor,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.Contract,
  Lsp.Internals.InlayHints.Settings,
  Lsp.Contract.Editor;

type
  TInlayHint = record
    Position: TTextPosition;
    Text: string;
    /// <summary>InlayHintKind des LSP: 1 Typ, 2 Parameter, 0 ohne.</summary>
    Kind: Integer;
    PaddingLeft: Boolean;
    PaddingRight: Boolean;
    /// <summary>Endmarke (#620): Anfang des Blocks, zu dem ein Klick springt; nur mit HasBlockStart.</summary>
    BlockStart: TTextPosition;
    HasBlockStart: Boolean;
    /// <summary>Hinweis hinter {$I} (#860): gesetzte Symbole und Name der Include-Datei; leer sonst.</summary>
    Defines: TArray<string>;
    IncludeFile: string;
    /// <summary>Code eines Steuerzeichens wie ^C (#862); nur mit ControlChar.</summary>
    CharCode: Integer;
    ControlChar: Boolean;
    /// <summary>Marke „braucht kein Self“ am Ende des Kopfs einer Methode (#686).</summary>
    MethodWithoutSelf: Boolean;
  end;

  /// <summary>Stellen der Marke „braucht kein Self“ in ARange (#686); Mitglieder, Interfaces und Formular über
  /// AResolver und AReadText.</summary>
  TInlayMethodMarkers = reference to function(AResolver: TNameResolver; ATree: TSyntaxTree;
    const ATreeText, AFileName: string; const ARange: TTextRange;
    const AReadText: TDocumentReadText): TArray<TTextPosition>;

  /// <summary>Woraus die Hinweise entstehen: Baum mit Text und Datei, Namensauflösung und Index.</summary>
  TInlayHintSource = record
    Resolver: TNameResolver;
    Index: ISymbolIndex;
    Tree: TSyntaxTree;
    /// <summary>Text, aus dem Tree gelesen wurde.</summary>
    TreeText: string;
    FileName: string;
    ReadText: TDocumentReadText;
    /// <summary>Stellen der Marken „braucht kein Self“; nil: keine Marken.</summary>
    MethodMarkers: TInlayMethodMarkers;
    /// <summary>Quelle mit Namensauflösung, Index, Baum samt Text und Dateiname und Leser für andere Dateien; nichts
    /// wird übernommen.</summary>
    class function Create(AResolver: TNameResolver; const AIndex: ISymbolIndex; ATree: TSyntaxTree;
      const ATreeText, AFileName: string; const AReadText: TDocumentReadText): TInlayHintSource; overload; static;
  end;

  TLspInlayHints = class(TInterfacedObject, INamespaceFeature)
  public const
    cMethod = 'textDocument/inlayHint';
    cMaxLabelLength = 50;
    /// <summary>Längste Bedingung einer Endmarke (#620), danach „…“.</summary>
    cMaxEndLabelLength = 40;
    /// <summary>Mindestlänge des Blocks aus der Anfrage (#620, editor.blockEndLabels.minLines im Plugin); geht
    /// inlayHints.endMarkerMinLines vor.</summary>
    cMinLinesParam = 'atlas.endMarkerMinLines';
    /// <summary>Text der Marke „braucht kein Self“ für Clients (#686).</summary>
    cMethodWithoutSelfText = 'Self unused';
  public
    /// <summary>Anfang der Beschriftung hinter {$I} (#860).</summary>
    class function DefinesPrefix: string; static;
  private
    /// <summary>Quelle der Symbole je Datei (Projekt); nil = Vordefinitionen.</summary>
    FSourceOf: TPascalSourceFunc;
    FStore: IDocumentStore;
    FIndex: ISymbolIndex;
    FEnsureUnit: TEnsureUnitFunc;
    FReadText: TDocumentReadText;
    FSettings: TLspSettingsFunc;
    FNamespaces: TArray<string>;
    FMethodMarkers: TInlayMethodMarkers;
    /// <summary>Beantwortet textDocument/inlayHint (Arbeitsthread): Hinweise im Bereich aus AParams; JSON-null für
    /// unbekannte Dokumente, EJsonRpcError ohne uri und range.</summary>
    function Handle(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
  private
    /// <summary>Unter TSharedNamespaces gelesen und ersetzt: Die Komposition setzt sie
    /// beim Laden eines Projekts, Anfragen lesen sie in Worker-Threads.</summary>
    function GetNamespaces: TArray<string>;
    /// <summary>Ersetzt die Namespaces unter TSharedNamespaces; laufende Anfragen behalten ihren gelesenen
    /// Stand.</summary>
    procedure SetNamespaces(const AValue: TArray<string>);
  public
    /// <summary>Inlay Hints über AStore und AIndex; AReadText liest andere Dateien, ASettings liefert die Einstellungen
    /// je Dokument, AEnsureUnit lädt fehlende Units nach.</summary>
    constructor Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc; const AIndex: ISymbolIndex;
      const AReadText: TDocumentReadText;
      const ASettings: TLspSettingsFunc; const AEnsureUnit: TEnsureUnitFunc); overload;
    /// <summary>Wie oben mit AEnsureUnit = nil.</summary>
    constructor Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc; const AIndex: ISymbolIndex;
      const AReadText: TDocumentReadText;
      const ASettings: TLspSettingsFunc); overload;
    /// <summary>Registriert textDocument/inlayHint als nebenläufige Anfrage.</summary>
    procedure Attach(const ARegistrar: IJsonRpcRegistrar);
    /// <summary>Parameternamen vor den Argumenten der Aufrufe in ARange, nur in Anweisungsblöcken; die Überladung kommt
    /// aus der Parameterhilfe.</summary>
    class function ParameterNames(const ASource: TInlayHintSource; const ARange: TTextRange): TArray<TInlayHint>;
      static;
    /// <summary>Abgeleitete Typen (": Typ") hinter Inline-Variablen ohne Typangabe in ARange.</summary>
    class function InferredTypes(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName: string;
      const ARange: TTextRange): TArray<TInlayHint>; static;
    /// <summary>Markierungen hinter dem end von Routinen, Typen und Steueranweisungen mit mindestens AMinLines Zeilen
    /// in ARange.</summary>
    class function EndMarkers(ATree: TSyntaxTree; const ARange: TTextRange;
      AMinLines: Integer): TArray<TInlayHint>; static;
    /// <summary>Hinter jedem {$I datei} in ARange die Symbole, die die Include-Datei setzt und die eine
    /// $IFDEF/$IF-Bedingung von ATree prüft (#860); AProcessed ist der Präprozessor-Lauf zum Baum.</summary>
    class function IncludeDefines(ATree: TSyntaxTree; const AProcessed: TPreprocessorResult;
      const ARange: TTextRange): TArray<TInlayHint>; static;
    /// <summary>Hinter jedem Steuerzeichen wie ^C im Wert einer Konstanten in ARange sein Code „#3“ (#862);
    /// ATreeText ist der Text, aus dem ATree gelesen wurde.</summary>
    class function ControlChars(ATree: TSyntaxTree; const ATreeText: string;
      const ARange: TTextRange): TArray<TInlayHint>; static;
    /// <summary>Hinter dem Kopf jeder Methode in ARange, die Self nicht braucht, die Marke „braucht kein Self“ (#686);
    /// die Stellen aus ASource.MethodMarkers, ohne sie keine.</summary>
    class function MethodMarkerHints(const ASource: TInlayHintSource; const ARange: TTextRange): TArray<TInlayHint>;
      static;
    /// <summary>Alle eingeschalteten Hinweise in ARange, nach Position sortiert.</summary>
    class function Collect(const ASource: TInlayHintSource; const ARange: TTextRange;
      const ASettings: TInlayHintSettings): TArray<TInlayHint>; overload; static;
    /// <summary>Wie oben, dazu die Symbole hinter {$I} aus dem Präprozessor-Lauf AProcessed (#860).</summary>
    class function Collect(const ASource: TInlayHintSource; const ARange: TTextRange;
      const ASettings: TInlayHintSettings; const AProcessed: TPreprocessorResult): TArray<TInlayHint>; overload;
      static;
    /// <summary>InlayHint[] des LSP. Der Aufrufer übernimmt das Objekt.</summary>
    class function ToJson(const AHints: TArray<TInlayHint>): TJSONArray; static;
    /// <summary>Unit-Namespaces des Projekts (DCC_Namespace) für die Namensauflösung.</summary>
    property Namespaces: TArray<string> read GetNamespaces write SetNamespaces;
    /// <summary>Stellen der Marken „braucht kein Self“ (#686); setzt die Komposition aus Editing.</summary>
    property MethodMarkers: TInlayMethodMarkers read FMethodMarkers write FMethodMarkers;
  end;

implementation

uses
  Atlas.Common.Semantics.Namespaces,
  System.StrUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Common.Documents.Uris,
  Atlas.Common.JsonRpc.Positions,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Common.Pascal.TreeCache,
  Lsp.Internals.SignatureHelp,
  Atlas.Common.Semantics.RequestCancellation,
  Atlas.Text.Chars,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Names,
  Atlas.Common.Semantics.InferredTypes,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Semantics.Refactoring.Settings;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TInlayHintsText = (FieldsTextDocumentUriAndRange, Defines);

const
  cTexts: array[TInlayHintsText] of TAtlasText = (
    (De: 'Felder "textDocument.uri" und "range" fehlen'; En: 'Fields "textDocument.uri" and "range" missing'),
    (De: 'definiert '; En: 'defines '));

{$SCOPEDENUMS OFF}

{ TLspInlayHints }

constructor TLspInlayHints.Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc;
  const AIndex: ISymbolIndex;
  const AReadText: TDocumentReadText; const ASettings: TLspSettingsFunc; const AEnsureUnit: TEnsureUnitFunc);
begin
  inherited Create;
  FSourceOf := ASourceOf;
  FStore := AStore;
  FIndex := AIndex;
  FReadText := AReadText;
  FSettings := ASettings;
  FEnsureUnit := AEnsureUnit;
end;

const
  cKindType = 1;
  cKindParameter = 2;
  cParameterModifiers: array[0..4] of string = ('const ', 'var ', 'out ', 'constref ', '[ref] ');

/// <summary>Parametername aus "const A: Integer = 1" bzw. "A".</summary>
function ParameterName(const AText: string): string;
var
  mModifier: string;
  mColon: Integer;
begin
  Result := Trim(AText);
  for mModifier in cParameterModifiers do
  begin
    if StartsText(mModifier, Result) then
    begin
      Delete(Result, 1, Length(mModifier));
    end;
  end;
  mColon := Pos(':', Result);
  if mColon > 0 then
  begin
    Result := Copy(Result, 1, mColon - 1);
  end;
  mColon := Pos('=', Result);
  if mColon > 0 then
  begin
    Result := Copy(Result, 1, mColon - 1);
  end;
  Result := Trim(Result);
end;

/// <summary>True für ) ] , . ; : davor kein Leerzeichen.</summary>
function IsClosingSymbol(const AToken: TPascalToken): Boolean;
begin
  Result := AToken.IsSymbol(')') or AToken.IsSymbol(']') or AToken.IsSymbol(',') or AToken.IsSymbol('.') or
    AToken.IsSymbol(';');
end;

/// <summary>True für ( und [.</summary>
function IsOpeningSymbol(const AToken: TPascalToken): Boolean;
begin
  Result := AToken.IsSymbol('(') or AToken.IsSymbol('[');
end;

/// <summary>Kopfzeile eines Blocks als Text, z. B. "if Assigned(FTheme)".</summary>
function HeaderText(const ATokens: TArray<TPascalToken>; AFirst, ALast, AMaxLength: Integer): string;
var
  mIndex: Integer;
  mToken: TPascalToken;
  mGlue, mAfterName: Boolean;
begin
  Result := '';
  mGlue := True;
  mAfterName := False;
  for mIndex := AFirst to ALast do
  begin
    mToken := ATokens[mIndex];
    if IsTrivia(mToken) then
    begin
      Continue;
    end;
    if mToken.IsKeyword('then') or mToken.IsKeyword('do') or mToken.IsKeyword('of') then
    begin
      Break;
    end;
    // Kein Leerzeichen nach ( [ . und vor ) ] , . ; sowie zwischen Name und Aufrufklammer.
    if not (mGlue or IsClosingSymbol(mToken) or mAfterName and IsOpeningSymbol(mToken)) then
    begin
      Result := Result + ' ';
    end;
    Result := Result + mToken.Text;
    mGlue := IsOpeningSymbol(mToken) or mToken.IsSymbol('.');
    mAfterName := mToken.Kind = TPascalTokenKind.Identifier;
    if Length(Result) > AMaxLength then
    begin
      Exit(TrimRight(Copy(Result, 1, AMaxLength)) + '…');
    end;
  end;
end;

/// <summary>True, wenn AOffset in einem der Blöcke liegt.</summary>
function InAnyBlock(ABlocks: TList<TSyntaxNode>; AOffset: Integer): Boolean;
var
  mBlock: TSyntaxNode;
begin
  for mBlock in ABlocks do
  begin
    if (mBlock.StartOffset <= AOffset) and (AOffset < mBlock.EndOffset) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Knoten, dessen Kommas und Semikolons keine Argumente trennen und der mit dem Token AIndex beginnt: eine
/// anonyme Methode oder die Typargumente hinter einem Namen; nil sonst. Ob „&lt;“ Typargumente öffnet oder vergleicht,
/// hat der Parser entschieden.</summary>
function ClosedNodeAt(ATree: TSyntaxTree; const ATokens: TArray<TPascalToken>; AIndex: Integer): TSyntaxNode;
var
  mStart, mBefore: Integer;
begin
  Result := nil;
  mStart := ATokens[AIndex].Offset;
  if ATokens[AIndex].IsKeyword('procedure') or ATokens[AIndex].IsKeyword('function') then
  begin
    Result := ATree.Root.Search(
      function(ANode: TSyntaxNode): TSyntaxSearchStep
      begin
        Result := TSyntaxSearchStep.Descend;
        if (ANode.Kind = TSyntaxKind.AnonymousMethod) and (ANode.StartOffset = mStart) then
        begin
          Result := TSyntaxSearchStep.Found;
        end;
      end);
  end
  else if ATokens[AIndex].IsSymbol('<') then
  begin
    mBefore := PreviousCode(ATokens, AIndex);
    mBefore := ATokens[mBefore].Offset + Length(ATokens[mBefore].Text);
    Result := ATree.Root.Search(
      function(ANode: TSyntaxNode): TSyntaxSearchStep
      begin
        Result := TSyntaxSearchStep.Descend;
        if (ANode.Kind = TSyntaxKind.MemberAccess) and (ANode.ChildCount > 0) and
          (ANode.Children[0].EndOffset = mBefore) and (ANode.EndOffset > mStart) then
        begin
          Result := TSyntaxSearchStep.Found;
        end;
      end);
  end;
end;

/// <summary>Letztes Token des Knotens ab AIndex, der als Ganzes zu einem Argument gehört (ClosedNodeAt); AIndex ohne
/// einen solchen.</summary>
function LastOfClosedNode(ATree: TSyntaxTree; const ATokens: TArray<TPascalToken>; AIndex: Integer): Integer;
var
  mNode: TSyntaxNode;
begin
  Result := AIndex;
  mNode := ClosedNodeAt(ATree, ATokens, AIndex);
  if mNode = nil then
  begin
    Exit;
  end;
  while (Result < High(ATokens)) and (ATokens[Result + 1].Offset < mNode.EndOffset) do
  begin
    Inc(Result);
  end;
end;

/// <summary>Anfänge der Argumente hinter der Klammer AOpen bis zur passenden Klammer.</summary>
function ArgumentStarts(ATree: TSyntaxTree; AOpen: Integer): TArray<Integer>;
var
  mTokens: TArray<TPascalToken>;
  mScan, mDepth: Integer;
begin
  Result := nil;
  mTokens := ATree.Tokens;
  mDepth := 0;
  mScan := NextCodeAfter(mTokens, AOpen);
  if (mScan <= High(mTokens)) and not mTokens[mScan].IsSymbol(')') then
  begin
    Result := [mScan];
  end;
  while (mScan <= High(mTokens)) and (mDepth >= 0) and not ((mDepth = 0) and mTokens[mScan].IsSymbol(';')) do
  begin
    if IsOpeningSymbol(mTokens[mScan]) then
    begin
      Inc(mDepth);
    end
    else if mTokens[mScan].IsSymbol(')') or mTokens[mScan].IsSymbol(']') then
    begin
      Dec(mDepth);
    end
    else if (mDepth = 0) and mTokens[mScan].IsSymbol(',') then
    begin
      Result := Result + [NextCodeAfter(mTokens, mScan)];
    end;
    mScan := NextCodeAfter(mTokens, LastOfClosedNode(ATree, mTokens, mScan));
  end;
end;

/// <summary>Signatur für ACount Argumente: die Überladung der Namensauflösung wie im Hover (nach den Typen aller
/// Argumente), sonst die erste mit mindestens ACount Parametern. Compiler-Routinen (Assigned(P), Inc(X) ...) haben
/// nichtssagende Parameternamen und zählen nicht (#880).</summary>
function ChooseSignature(const AHelp: TSignatureHelp; ACount: Integer; out ASignature: TSignature): Boolean;
var
  mIndex: Integer;
begin
  ASignature := Default(TSignature);
  if AHelp.Intrinsic then
  begin
    Exit(False);
  end;
  if (AHelp.Resolved >= 0) and (AHelp.Resolved <= High(AHelp.Signatures)) and
    (Length(AHelp.Signatures[AHelp.Resolved].Parameters) >= ACount) then
  begin
    ASignature := AHelp.Signatures[AHelp.Resolved];
    Exit(True);
  end;
  for mIndex := 0 to High(AHelp.Signatures) do
  begin
    if Length(AHelp.Signatures[mIndex].Parameters) >= ACount then
    begin
      ASignature := AHelp.Signatures[mIndex];
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>True, wenn das Argument ab AStart schon wie der Parameter AName heißt (auch Self.Name, FName, AName).
/// </summary>
function NamedLikeParameter(const ATokens: TArray<TPascalToken>; AStart: Integer; const AName: string): Boolean;
var
  mLast: Integer;
  mText: string;
begin
  mLast := NameChainEnd(ATokens, AStart, High(ATokens));
  mText := TTextNames.WithoutAmpersand(ATokens[mLast].Text);
  Result := (ATokens[mLast].Kind = TPascalTokenKind.Identifier) and (SameText(mText, AName) or
    SameText(mText, 'F' + AName) or SameText(mText, 'A' + AName));
end;

/// <summary>Name des Parameters AIndex der Signatur.</summary>
function SignatureParameter(const ASignature: TSignature; AIndex: Integer): string;
var
  mParameter: TSignatureParameter;
begin
  mParameter := ASignature.Parameters[AIndex];
  Result := ParameterName(Copy(ASignature.Text, mParameter.StartIndex + 1, mParameter.EndIndex -
    mParameter.StartIndex));
end;

/// <summary>Hinweise mit den Parameternamen der Signatur vor den Argumenten ab AStarts.</summary>
procedure AddArgumentHints(AList: TList<TInlayHint>; const ATokens: TArray<TPascalToken>;
  const AStarts: TArray<Integer>; const ASignature: TSignature);
var
  mArgument: Integer;
  mName: string;
  mHint: TInlayHint;
begin
  for mArgument := 0 to High(AStarts) do
  begin
    if AStarts[mArgument] > High(ATokens) then
    begin
      Continue;
    end;
    mName := SignatureParameter(ASignature, mArgument);
    if (mName = '') or NamedLikeParameter(ATokens, AStarts[mArgument], mName) then
    begin
      Continue;
    end;
    mHint := Default(TInlayHint);
    mHint.Position := ATokens[AStarts[mArgument]].StartPos;
    mHint.Text := mName + ':';
    mHint.Kind := cKindParameter;
    mHint.PaddingRight := True;
    AList.Add(mHint);
  end;
end;

/// <summary>Klammer eines Aufrufs hinter dem Bezeichner AIndex in ARange; -1 ohne.</summary>
function CallOpen(const ATokens: TArray<TPascalToken>; AIndex: Integer; const ARange: TTextRange): Integer;
begin
  Result := -1;
  if ATokens[AIndex].Kind = TPascalTokenKind.Identifier then
  begin
    Result := NextCodeAfter(ATokens, AIndex);
  end;
  if (Result < 0) or (Result > High(ATokens)) or not ATokens[Result].IsSymbol('(') or
    not ARange.Encloses(ATokens[Result].EndPos) then
  begin
    Result := -1;
  end;
end;

{ TInlayHintSource }

class function TInlayHintSource.Create(AResolver: TNameResolver; const AIndex: ISymbolIndex; ATree: TSyntaxTree;
  const ATreeText, AFileName: string; const AReadText: TDocumentReadText): TInlayHintSource;
begin
  Result.Resolver := AResolver;
  Result.Index := AIndex;
  Result.Tree := ATree;
  Result.TreeText := ATreeText;
  Result.FileName := AFileName;
  Result.ReadText := AReadText;
end;

/// <summary>Hinweise vor den Argumenten des Aufrufs mit der Klammer AOpen.</summary>
procedure AddCallHints(AList: TList<TInlayHint>; const ASource: TInlayHintSource; AOpen: Integer);
var
  mTokens: TArray<TPascalToken>;
  mStarts: TArray<Integer>;
  mSignature: TSignature;
begin
  mTokens := ASource.Tree.Tokens;
  mStarts := ArgumentStarts(ASource.Tree, AOpen);
  if (mStarts <> nil) and ChooseSignature(TSignatureHelps.HelpAt(
    TSignatureHelpRequest.Create(ASource.Resolver, ASource.Index, ASource.Tree, ASource.TreeText, ASource.FileName,
    ASource.ReadText), mTokens[AOpen].EndPos), Length(mStarts), mSignature) then
  begin
    AddArgumentHints(AList, mTokens, mStarts, mSignature);
  end;
end;

/// <summary>Inlay-Hinweise aus ASettings; die Marke „braucht kein Self“ (#686) hängt an der Umwandlung, nicht an
/// inlayHints.</summary>
function SettingsOf(const ASettings: TServerSettings): TInlayHintSettings;
begin
  Result := TInlayHintSettings.From(ASettings);
  Result.MethodWithoutSelf := TRefactoringSection.From(ASettings).MethodKind and
    TRefactoringSection.From(ASettings).MethodKindMarker;
end;

{ TLspInlayHints }

constructor TLspInlayHints.Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc;
  const AIndex: ISymbolIndex;
  const AReadText: TDocumentReadText; const ASettings: TLspSettingsFunc);
begin
  Create(AStore, ASourceOf, AIndex, AReadText, ASettings, nil);
end;

function TLspInlayHints.GetNamespaces: TArray<string>;
begin
  Result := TSharedNamespaces.Read(FNamespaces);
end;

procedure TLspInlayHints.SetNamespaces(const AValue: TArray<string>);
begin
  TSharedNamespaces.Write(FNamespaces, AValue);
end;

class function TLspInlayHints.DefinesPrefix: string;
begin
  Result := cTexts[TInlayHintsText.Defines].Text;
end;

function TLspInlayHints.Handle(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
var
  mCancellation: IPascalCancellation;
  mUri: string;
  mRangeValue: TJSONValue;
  mDocument: ITextDocument;
  mTree: TSyntaxTree;
  mShared: ISharedSyntaxTree;
  mResolver: TNameResolver;
  mSettings: TInlayHintSettings;
  mMinLines: Integer;
  mSource: TInlayHintSource;
begin
  if not ((AParams is TJSONObject) and TJSONObject(AParams).TryGetValue<string>('textDocument.uri', mUri) and
    TJSONObject(AParams).TryGetValue<TJSONValue>('range', mRangeValue)) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
      cTexts[TInlayHintsText.FieldsTextDocumentUriAndRange].Text);
  end;
  if not FStore.TryGet(mUri, mDocument) then
  begin
    Exit(TJSONNull.Create);
  end;
  if Assigned(FSettings) then
  begin
    mSettings := SettingsOf(FSettings(mUri));
  end
  else
  begin
    mSettings := TInlayHintSettings.Default;
  end;
  // Mindestlänge des Plugins (#620).
  if TJSONObject(AParams).TryGetValue<Integer>(cMinLinesParam, mMinLines) and (mMinLines > 0) then
  begin
    mSettings.EndMarkerMinLines := mMinLines;
  end;
  mCancellation := TRequestCancellation.Create(ACancellation);
  mShared := TSyntaxTreeCache.Get(mDocument, FSourceOf, mCancellation);
  mTree := mShared.Tree;
  ACancellation.ThrowIfCancellationRequested;
  mResolver := TNameResolver.Create(FIndex, FEnsureUnit);
  try
    mResolver.Namespaces := Namespaces;
    mSource := TInlayHintSource.Create(mResolver, FIndex, mTree, mDocument.Text, TDocumentUris.ToPath(mUri), FReadText);
    mSource.MethodMarkers := FMethodMarkers;
    Result := ToJson(Collect(mSource, TLspPositions.ReadRange(mRangeValue), mSettings, mShared.Processed));
  finally
    mResolver.Free;
  end;
end;

procedure TLspInlayHints.Attach(const ARegistrar: IJsonRpcRegistrar);
begin
  ARegistrar.RegisterConcurrentRequest(cMethod, Handle);
end;

class function TLspInlayHints.ParameterNames(const ASource: TInlayHintSource;
  const ARange: TTextRange): TArray<TInlayHint>;
var
  mTokens: TArray<TPascalToken>;
  mBlocks: TList<TSyntaxNode>;
  mIndex, mOpen: Integer;
  mList: TList<TInlayHint>;
begin
  mTokens := ASource.Tree.Tokens;
  mBlocks := TList<TSyntaxNode>.Create;
  mList := TList<TInlayHint>.Create;
  try
    // Nur Anweisungen: Köpfe von Routinen haben auch Bezeichner vor "(".
    mBlocks.AddRange(TSyntaxNodes.OfKinds(ASource.Tree.Root, [TSyntaxKind.Block]));
    for mIndex := 0 to High(mTokens) - 1 do
    begin
      mOpen := CallOpen(mTokens, mIndex, ARange);
      if (mOpen >= 0) and InAnyBlock(mBlocks, mTokens[mIndex].Offset) then
      begin
        AddCallHints(mList, ASource, mOpen);
      end;
    end;
    Result := mList.ToArray;
  finally
    mList.Free;
    mBlocks.Free;
  end;
end;

class function TLspInlayHints.InferredTypes(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName: string;
  const ARange: TTextRange): TArray<TInlayHint>;
var
  mFound: TInferredType;
  mHint: TInlayHint;
  mList: TList<TInlayHint>;
begin
  mList := TList<TInlayHint>.Create;
  try
    for mFound in TInferredTypes.Find(AResolver, ATree, AFileName, ARange) do
    begin
      mHint := Default(TInlayHint);
      mHint.Position := mFound.NameEnd;
      mHint.Text := ': ' + mFound.TypeName;
      mHint.Kind := cKindType;
      mList.Add(mHint);
    end;
    Result := mList.ToArray;
  finally
    mList.Free;
  end;
end;

/// <summary>Token "end" am Ende von ANode (bei Routinen das des Rumpfs); -1 ohne.</summary>
function BlockEndToken(const ATokens: TArray<TPascalToken>; ANode: TSyntaxNode): Integer;
var
  mBody: TSyntaxNode;
begin
  mBody := ANode;
  if ANode.Kind = TSyntaxKind.RoutineDecl then
  begin
    mBody := ANode.FindChild(TSyntaxKind.Block);
  end;
  if mBody = nil then
  begin
    Exit(-1);
  end;
  Result := TokenFrom(ATokens, mBody.EndOffset) - 1;
  while (Result >= 0) and (IsTrivia(ATokens[Result]) or ATokens[Result].IsSymbol(';')) do
  begin
    Dec(Result);
  end;
  if (Result >= 0) and not ATokens[Result].IsKeyword('end') then
  begin
    Result := -1;
  end;
end;

/// <summary>Woran ein try-Block endet: try (finally) bzw. try (except).</summary>
function TryLabel(ANode: TSyntaxNode): string;
begin
  if ANode.FindChild(TSyntaxKind.FinallyBlock) <> nil then
  begin
    Result := 'try (finally)';
  end
  else if ANode.FindChild(TSyntaxKind.ExceptBlock) <> nil then
  begin
    Result := 'try (except)';
  end
  else
  begin
    Result := 'try';
  end;
end;

/// <summary>Beschriftung der Endmarke von ANode, dessen end bei AEndToken steht.</summary>
function EndLabel(const ATokens: TArray<TPascalToken>; ANode: TSyntaxNode; AEndToken: Integer): string;
begin
  case ANode.Kind of
    TSyntaxKind.RoutineDecl, TSyntaxKind.TypeDecl:
      Result := ANode.Name;
    TSyntaxKind.TryStatement:
      Result := TryLabel(ANode);
  else
    Result := HeaderText(ATokens, TokenFrom(ATokens, ANode.StartOffset), AEndToken,
      TLspInlayHints.cMaxEndLabelLength);
  end;
end;

/// <summary>Endmarke für ANode in ARange; False, wenn keine hingehört.</summary>
function TryEndMarker(const ATokens: TArray<TPascalToken>; ANode: TSyntaxNode; const ARange: TTextRange;
  out AHint: TInlayHint): Boolean;
var
  mEndToken, mNext: Integer;
  mText: string;
begin
  AHint := Default(TInlayHint);
  mEndToken := BlockEndToken(ATokens, ANode);
  if mEndToken < 0 then
  begin
    Exit(False);
  end;
  mText := EndLabel(ATokens, ANode, mEndToken);
  AHint.Position := ATokens[mEndToken].EndPos;
  mNext := NextCodeAfter(ATokens, mEndToken);
  if (mNext <= High(ATokens)) and (ATokens[mNext].IsSymbol(';') or ATokens[mNext].IsSymbol('.')) and
    (ATokens[mNext].StartPos.Line = ATokens[mEndToken].EndPos.Line) then
  begin
    AHint.Position := ATokens[mNext].EndPos;
    mEndToken := mNext;
  end;
  // Steht hinter dem end schon ein Kommentar, sagt der genug.
  mNext := mEndToken + 1;
  Result := (mText <> '') and ARange.Encloses(AHint.Position) and not ((mNext <= High(ATokens)) and
    (ATokens[mNext].Kind = TPascalTokenKind.Comment) and (ATokens[mNext].StartPos.Line = AHint.Position.Line));
  AHint.Text := '// ' + mText;
  AHint.PaddingLeft := True;
  AHint.BlockStart := ANode.StartPos;
  AHint.HasBlockStart := True;
end;

/// <summary>Text einer Direktive hinter {$ bzw. (*$, groß geschrieben; False bei anderen Token.</summary>
function DirectiveBody(const AToken: TPascalToken; out AText: string): Boolean;
begin
  AText := UpperCase(AToken.Text);
  Result := AToken.Kind = TPascalTokenKind.Directive;
  if Result and AText.StartsWith('{$') then
  begin
    AText := Copy(AText, 3, MaxInt);
  end
  else if Result and AText.StartsWith('(*$') then
  begin
    AText := Copy(AText, 4, MaxInt);
  end
  else
  begin
    Result := False;
  end;
end;

/// <summary>Trägt alle Bezeichner in AText ab AIndex in AWords ein.</summary>
procedure AddWords(AWords: TDictionary<string, Boolean>; const AText: string; AIndex: Integer);
var
  mIndex, mEnd: Integer;
begin
  mIndex := AIndex;
  while mIndex <= Length(AText) do
  begin
    if TTextChars.IsIdentStart(AText[mIndex]) then
    begin
      mEnd := TTextChars.IdentEnd(AText, mIndex);
      AWords.AddOrSetValue(Copy(AText, mIndex, mEnd - mIndex), True);
      mIndex := mEnd;
    end
    else
    begin
      Inc(mIndex);
    end;
  end;
end;

/// <summary>Bezeichner in den Bedingungen ($IFDEF, $IFNDEF, $IF, $ELSEIF) der Datei, groß geschrieben.</summary>
function ConditionWords(ATree: TSyntaxTree): TDictionary<string, Boolean>;
var
  mToken: TPascalToken;
  mText: string;
  mIndex: Integer;
begin
  Result := TDictionary<string, Boolean>.Create;
  for mToken in ATree.Tokens do
  begin
    if not DirectiveBody(mToken, mText) then
    begin
      Continue;
    end;
    mIndex := TTextChars.IdentEnd(mText, 1);
    if MatchStr(Copy(mText, 1, mIndex - 1), ['IFDEF', 'IFNDEF', 'IF', 'ELSEIF']) then
    begin
      AddWords(Result, mText, mIndex);
    end;
  end;
end;

/// <summary>Symbole, die die Include-Datei an ARootPos setzt und eine Bedingung prüft (AUsed); Stand nach der
/// Datei: ein späteres $UNDEF dort nimmt das Symbol wieder heraus.</summary>
function DefinedNames(const AProcessed: TPreprocessorResult; AUsed: TDictionary<string, Boolean>;
  const ARootPos: TTextPosition): TArray<string>;
var
  mSite: TDefineSite;
  mIndex: Integer;
begin
  Result := nil;
  for mSite in AProcessed.DefineSites do
  begin
    if (mSite.FileIndex = 0) or (mSite.RootPos <> ARootPos) or not AUsed.ContainsKey(UpperCase(mSite.Name)) then
    begin
      Continue;
    end;
    mIndex := IndexText(mSite.Name, Result);
    if mSite.Undefine and (mIndex >= 0) then
    begin
      Delete(Result, mIndex, 1);
    end
    else if not mSite.Undefine and (mIndex < 0) then
    begin
      Result := Result + [mSite.Name];
    end;
  end;
end;

/// <summary>Hinweis hinter der Include-Direktive AToken mit den Symbolen ANames.</summary>
function DefinesHint(const AToken: TPascalToken; const ANames: TArray<string>; const AIncludeName: string): TInlayHint;
begin
  Result := Default(TInlayHint);
  Result.Position := AToken.EndPos;
  Result.Text := TLspInlayHints.DefinesPrefix + string.Join(', ', ANames);
  if Length(Result.Text) > TLspInlayHints.cMaxLabelLength then
  begin
    Result.Text := Copy(Result.Text, 1, TLspInlayHints.cMaxLabelLength - 1) + '…';
  end;
  Result.PaddingLeft := True;
  Result.Defines := ANames;
  Result.IncludeFile := ExtractFileName(StringReplace(Trim(AIncludeName), '''', '', [rfReplaceAll]));
end;

class function TLspInlayHints.EndMarkers(ATree: TSyntaxTree; const ARange: TTextRange;
  AMinLines: Integer): TArray<TInlayHint>;
var
  mNodes: TList<TSyntaxNode>;
  mNode: TSyntaxNode;
  mHint: TInlayHint;
  mList: TList<TInlayHint>;
begin
  mNodes := TList<TSyntaxNode>.Create;
  mList := TList<TInlayHint>.Create;
  try
    mNodes.AddRange(TSyntaxNodes.OfKinds(ATree.Root, [TSyntaxKind.RoutineDecl, TSyntaxKind.TypeDecl, TSyntaxKind.IfStatement,
      TSyntaxKind.WhileStatement, TSyntaxKind.ForStatement, TSyntaxKind.ForInStatement, TSyntaxKind.WithStatement,
      TSyntaxKind.CaseStatement, TSyntaxKind.TryStatement]));
    for mNode in mNodes do
    begin
      if (mNode.EndPos.Line - mNode.StartPos.Line + 1 >= AMinLines) and TryEndMarker(ATree.Tokens, mNode, ARange,
        mHint) then
      begin
        mList.Add(mHint);
      end;
    end;
    Result := mList.ToArray;
  finally
    mList.Free;
    mNodes.Free;
  end;
end;

/// <summary>Liegt ANode im Wert einer Konstanten (const-Abschnitt oder Inline-Konstante)?</summary>
function InConstant(ANode: TSyntaxNode): Boolean;
var
  mNode: TSyntaxNode;
begin
  mNode := ANode.Parent;
  while (mNode <> nil) and not (mNode.Kind in [TSyntaxKind.ConstDecl, TSyntaxKind.InlineConst]) do
  begin
    mNode := mNode.Parent;
  end;
  Result := mNode <> nil;
end;

/// <summary>Ein Literal aus genau einem ^X: der Parser schreibt es als #Code (#862).</summary>
function IsCaretLiteral(ANode: TSyntaxNode; const ATreeText: string): Boolean;
begin
  Result := (ANode.EndOffset - ANode.StartOffset = 2) and (ANode.StartOffset < Length(ATreeText)) and
    (ATreeText[ANode.StartOffset + 1] = '^') and ANode.Name.StartsWith('#');
end;

class function TLspInlayHints.IncludeDefines(ATree: TSyntaxTree; const AProcessed: TPreprocessorResult;
  const ARange: TTextRange): TArray<TInlayHint>;
var
  mUsed: TDictionary<string, Boolean>;
  mToken: TPascalToken;
  mNames: TArray<string>;
  mIncludeName: string;
begin
  Result := nil;
  if Length(AProcessed.DefineSites) = 0 then
  begin
    Exit;
  end;
  mUsed := ConditionWords(ATree);
  try
    for mToken in ATree.Tokens do
    begin
      if (mToken.Kind <> TPascalTokenKind.Directive) or not ARange.Encloses(mToken.StartPos) or
        not TPascalPreprocessor.IncludeFileOf(mToken.Text, mIncludeName) then
      begin
        Continue;
      end;
      mNames := DefinedNames(AProcessed, mUsed, mToken.StartPos);
      if Length(mNames) > 0 then
      begin
        Result := Result + [DefinesHint(mToken, mNames, mIncludeName)];
      end;
    end;
  finally
    mUsed.Free;
  end;
end;

class function TLspInlayHints.ControlChars(ATree: TSyntaxTree; const ATreeText: string;
  const ARange: TTextRange): TArray<TInlayHint>;
var
  mLiterals: TList<TSyntaxNode>;
  mNode: TSyntaxNode;
  mHint: TInlayHint;
begin
  Result := nil;
  mLiterals := TList<TSyntaxNode>.Create;
  try
    mLiterals.AddRange(TSyntaxNodes.OfKinds(ATree.Root, [TSyntaxKind.Literal]));
    for mNode in mLiterals do
    begin
      if not IsCaretLiteral(mNode, ATreeText) or not ARange.Encloses(mNode.StartPos) or not InConstant(mNode) then
      begin
        Continue;
      end;
      mHint := Default(TInlayHint);
      mHint.Position := mNode.EndPos;
      mHint.Text := mNode.Name;
      mHint.PaddingLeft := True;
      mHint.ControlChar := True;
      mHint.CharCode := StrToIntDef(Copy(mNode.Name, 2, MaxInt), 0);
      Result := Result + [mHint];
    end;
  finally
    mLiterals.Free;
  end;
end;

function CompareHints(const A, B: TInlayHint): Integer;
begin
  Result := TTextPosition.Compare(A.Position, B.Position);
end;

/// <summary>AReadText für die Marken; ohne AReadText findet der Leser nichts. Eigene Routine, damit die anonyme Methode
/// nur den Parameter einfängt.</summary>
function DocumentReader(const AReadText: TDocumentReadText): TDocumentReadText;
begin
  Result :=
    function(const AName: string; out AText: string): Boolean
    begin
      AText := '';
      Result := Assigned(AReadText) and AReadText(AName, AText);
    end;
end;

class function TLspInlayHints.MethodMarkerHints(const ASource: TInlayHintSource;
  const ARange: TTextRange): TArray<TInlayHint>;
var
  mReadDocument: TDocumentReadText;
  mPositions: TArray<TTextPosition>;
  mPosition: TTextPosition;
  mHint: TInlayHint;
begin
  Result := nil;
  if not Assigned(ASource.MethodMarkers) or (ASource.Resolver = nil) then
  begin
    Exit;
  end;
  mReadDocument := DocumentReader(ASource.ReadText);
  mPositions := ASource.MethodMarkers(ASource.Resolver, ASource.Tree, ASource.TreeText, ASource.FileName, ARange,
    mReadDocument);
  for mPosition in mPositions do
  begin
    mHint := Default(TInlayHint);
    mHint.Position := mPosition;
    // Text für Clients; das Plugin beschriftet die Marke selbst in der Sprache der IDE.
    mHint.Text := cMethodWithoutSelfText;
    mHint.PaddingLeft := True;
    mHint.MethodWithoutSelf := True;
    Result := Result + [mHint];
  end;
end;

class function TLspInlayHints.Collect(const ASource: TInlayHintSource; const ARange: TTextRange;
  const ASettings: TInlayHintSettings): TArray<TInlayHint>;
begin
  Result := Collect(ASource, ARange, ASettings, Default(TPreprocessorResult));
end;

/// <summary>Zusatzdaten des Hinweises für das Plugin ("data"); nil ohne.</summary>
function HintData(const AHint: TInlayHint): TJSONObject;
var
  mDefines: TJSONArray;
  mName: string;
begin
  Result := nil;
  // Blockanfang für den Sprung per Klick (#620).
  if AHint.HasBlockStart then
  begin
    Result := TJSONObject.Create(TJSONPair.Create('blockStart', TLspPositions.PositionToJson(AHint.BlockStart)));
  end
  // Symbole hinter {$I} (#860), für das Plugin getrennt von Endmarken.
  else if Length(AHint.Defines) > 0 then
  begin
    mDefines := TJSONArray.Create;
    for mName in AHint.Defines do
    begin
      mDefines.Add(mName);
    end;
    Result := TJSONObject.Create(TJSONPair.Create('includeDefines',
      TJSONObject.Create.AddPair('file', AHint.IncludeFile).AddPair('names', mDefines)));
  end
  // Code eines Steuerzeichens (#862), für das Plugin getrennt von Endmarken.
  else if AHint.ControlChar then
  begin
    Result := TJSONObject.Create(TJSONPair.Create('controlChar',
      TJSONObject.Create(TJSONPair.Create('code', TJSONNumber.Create(AHint.CharCode)))));
  end
  // Methode ohne Self (#686): Das Plugin beschriftet die Marke in der Sprache der IDE.
  else if AHint.MethodWithoutSelf then
  begin
    Result := TJSONObject.Create(TJSONPair.Create('methodWithoutSelf', TJSONBool.Create(True)));
  end;
end;

class function TLspInlayHints.Collect(const ASource: TInlayHintSource; const ARange: TTextRange;
  const ASettings: TInlayHintSettings; const AProcessed: TPreprocessorResult): TArray<TInlayHint>;
var
  mList: TList<TInlayHint>;
begin
  mList := TList<TInlayHint>.Create(TComparer<TInlayHint>.Construct(CompareHints));
  try
    if ASettings.ParameterNames then
    begin
      mList.AddRange(ParameterNames(ASource, ARange));
    end;
    if ASettings.InferredTypes then
    begin
      mList.AddRange(InferredTypes(ASource.Resolver, ASource.Tree, ASource.FileName, ARange));
    end;
    if ASettings.EndMarkers then
    begin
      mList.AddRange(EndMarkers(ASource.Tree, ARange, ASettings.EndMarkerMinLines));
    end;
    if ASettings.IncludeDefines then
    begin
      mList.AddRange(IncludeDefines(ASource.Tree, AProcessed, ARange));
    end;
    if ASettings.ControlChars then
    begin
      mList.AddRange(ControlChars(ASource.Tree, ASource.TreeText, ARange));
    end;
    if ASettings.MethodWithoutSelf then
    begin
      mList.AddRange(MethodMarkerHints(ASource, ARange));
    end;
    mList.Sort;
    Result := mList.ToArray;
  finally
    mList.Free;
  end;
end;

class function TLspInlayHints.ToJson(const AHints: TArray<TInlayHint>): TJSONArray;
var
  mHint: TInlayHint;
  mEntry, mData: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mHint in AHints do
  begin
    mEntry := TJSONObject.Create;
    Result.AddElement(mEntry);
    mEntry.AddPair('position', TLspPositions.PositionToJson(mHint.Position));
    mEntry.AddPair('label', mHint.Text);
    if mHint.Kind <> 0 then
    begin
      mEntry.AddPair('kind', TJSONNumber.Create(mHint.Kind));
    end;
    if mHint.PaddingLeft then
    begin
      mEntry.AddPair('paddingLeft', TJSONBool.Create(True));
    end;
    if mHint.PaddingRight then
    begin
      mEntry.AddPair('paddingRight', TJSONBool.Create(True));
    end;
    mData := HintData(mHint);
    if mData <> nil then
    begin
      mEntry.AddPair('data', mData);
    end;
  end;
end;

initialization
  TAtlasTextTables.Add('Lsp.Adapters.InlayHints', cTexts);

end.
