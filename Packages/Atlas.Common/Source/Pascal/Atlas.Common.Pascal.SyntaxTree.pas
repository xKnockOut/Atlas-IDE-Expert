/// <summary>Syntaxbaum des Parsers: Knoten mit Art, Namen, Bereich und Kindern, auch für fehlerhaften Code
/// vollständig.</summary>
/// <remarks>
/// Jeder Knoten kennt Art, Namen (bei Deklarationen, Bezeichnern und Literalen), Bereich im Quelltext und seine
/// Kinder. Der Baum ist auch für fehlerhaften Code vollständig; übersprungene Token stehen in Knoten der Art Error,
/// Fehler in Diagnostics. Parameter tragen ihren Modifizierer (const, var, out, constref) in Modifier; die
/// Datenflussanalyse braucht ihn für Aufrufe (#143). Depth liefert die größte Tiefe des Baums; rekursive Auswertungen
/// wie die Prüfregeln prüfen damit, ob der Stapel reicht (#1094). Walk, Depth und das Freigeben laufen iterativ und
/// brauchen auch bei tiefen Bäumen keinen Stapel ; Läufer sollen Walk nutzen statt eigener Rekursion.</remarks>
unit Atlas.Common.Pascal.SyntaxTree;

interface

{$SCOPEDENUMS ON}

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract;

type
  TSyntaxKind = (
    // Datei und Abschnitte
    UnitFile, ProgramFile, LibraryFile, PackageFile,
    InterfaceSection, ImplementationSection, InitializationSection, FinalizationSection,
    UsesClause, UsedUnit,
    // Deklarationsabschnitte
    TypeSection, TypeDecl, ConstSection, ConstDecl, VarSection, VarDecl, LabelSection, ExportsClause,
    GenericParams, Attribute,
    // Typen
    ClassType, ObjectType, RecordType, InterfaceType, HelperType, ClassOfType, ForwardType,
    EnumType, SetType, ArrayType, PointerType, ProcedureType, FileType, SubrangeType, TypeReference,
    VariantPart,
    // Mitglieder
    Visibility, Field, PropertyDecl, RoutineHeader,
    // Routinen
    RoutineDecl, Parameters, Parameter, Directive,
    // Anweisungen
    Block, AsmBlock, AssignStatement, CallStatement, IfStatement, CaseStatement, CaseItem, CaseElse,
    ForStatement, ForInStatement, WhileStatement, RepeatStatement, WithStatement,
    TryStatement, ExceptBlock, ExceptionHandler, FinallyBlock, RaiseStatement, GotoStatement,
    LabeledStatement, InlineVar, InlineConst, EmptyStatement,
    // Ausdrücke
    Identifier, Literal, MemberAccess, Call, IndexAccess, Dereference, AddressOf, GenericArgs,
    SetConstructor, BinaryExpr, UnaryExpr, ParenExpr, InheritedExpr, AnonymousMethod, RangeExpr,
    /// <summary>Bedingter Ausdruck if A then B else C (ab Delphi 13).</summary>
    IfExpr,
    // Fehlerbehandlung
    Error,
    /// <summary>Weitere Fassung einer Routine in einem ausschließenden Zweig der bedingten Übersetzung (#3136):
    /// Kopf und/oder lokale Deklarationen und Rumpf; Name = Zweigpfad (TConditionalBranches). Die erste Fassung
    /// steht wie ohne Bedingung direkt an der Routine.</summary>
    BranchVariant);

  /// <summary>Menge von Knotenarten, etwa für TSyntaxNodes.Enclosing.</summary>
  TSyntaxKinds = set of TSyntaxKind;

  /// <summary>Modifizierer eines Parameters; None ohne Angabe (Wertparameter).</summary>
  TParameterModifier = (None, ConstParam, VarParam, OutParam, ConstRefParam);

  TSyntaxNode = class;

  /// <summary>Besuch eines Knotens für TSyntaxNode.Walk; False = Kinder nicht besuchen.</summary>
  TSyntaxNodeVisit = reference to function(ANode: TSyntaxNode): Boolean;

  /// <summary>Antwort eines Besuchs in TSyntaxNode.Search: in die Kinder gehen, sie auslassen oder mit diesem
  /// Knoten als Treffer aufhören.</summary>
  TSyntaxSearchStep = (Descend, Skip, Found);

  /// <summary>Besuch eines Knotens für TSyntaxNode.Search.</summary>
  TSyntaxNodeSearch = reference to function(ANode: TSyntaxNode): TSyntaxSearchStep;

  /// <summary>Eintrag eines eigenen Stapels für Läufe, die einen Knoten nach seinen Kindern prüfen
  /// (Post-Order): Done = die Kinder sind schon durchlaufen.</summary>
  TSyntaxPostOrderEntry = record
    Node: TSyntaxNode;
    Done: Boolean;
    /// <summary>Eintrag für ANode; ADone: Kinder schon durchlaufen.</summary>
    class function Create(ANode: TSyntaxNode; ADone: Boolean): TSyntaxPostOrderEntry; static;
  end;

  TSyntaxNode = class
  private
    FKind: TSyntaxKind;
    // Steht hinter FKind in dessen Auffüllbytes und vergrößert den Knoten nicht.
    FModifier: TParameterModifier;
    // Ebenso in den Auffüllbytes.
    FDescending: Boolean;
    // Ebenso.
    FAbsolute: Boolean;
    FName: string;
    FParent: TSyntaxNode;
    FChildren: TObjectList<TSyntaxNode>;
    FStartPos: TTextPosition;
    FEndPos: TTextPosition;
    FStartOffset: Integer;
    FEndOffset: Integer;
    /// <summary>Kind an Stelle AIndex (ab 0); ohne Bereichsprüfung über die Liste.</summary>
    function GetChild(AIndex: Integer): TSyntaxNode;
    /// <summary>Zahl der Kinder; 0 ohne Kinderliste.</summary>
    function GetChildCount: Integer;
    /// <summary>Legt alle Kinder auf APending und löst sie vom Knoten, ohne sie freizugeben.</summary>
    procedure DetachChildren(APending: TStack<TSyntaxNode>);
  public
    /// <summary>Knoten der Art AKind ohne Namen, Kinder und Bereich.</summary>
    constructor Create(AKind: TSyntaxKind);
    destructor Destroy; override;
    /// <summary>Hängt ANode als letztes Kind an und übernimmt es.</summary>
    procedure Add(ANode: TSyntaxNode);
    /// <summary>Nimmt ANode aus den Kindern, ohne es freizugeben.</summary>
    procedure Extract(ANode: TSyntaxNode);
    /// <summary>Erstes Kind der Art, sonst nil.</summary>
    function FindChild(AKind: TSyntaxKind): TSyntaxNode;
    /// <summary>Routinenkopf einer Methodenzuordnung "procedure IFoo.Bar = MyBar;" (#849): kein eigenes
    /// Mitglied; das Ziel steht als Identifier unter der Direktive "resolution".</summary>
    function IsMethodResolution: Boolean;
    /// <summary>Ziel einer Methodenzuordnung (MyBar bei "procedure IFoo.Bar = MyBar;"); '' sonst oder ohne Ziel.
    /// </summary>
    function ResolutionTarget: string;
    /// <summary>Qualifizierter Name der Typdeklarationen über diesem Knoten (TAussen.TInnen), Self
    /// eingeschlossen; '' außerhalb eines Typs.</summary>
    function EnclosingTypeName: string;
    /// <summary>Setzt den Bereich im Quelltext.</summary>
    procedure SetRange(const AStartPos, AEndPos: TTextPosition; AStartOffset, AEndOffset: Integer);
    /// <summary>Besucht diesen Knoten und, wenn AVisit True liefert, alle Kinder in Baumreihenfolge
    ///. Iterativ: auch für sehr tiefe Bäume ohne Stapelbedarf.</summary>
    procedure Walk(const AVisit: TSyntaxNodeVisit);
    /// <summary>Wie Walk, hört aber beim ersten Knoten auf, für den AVisit Found liefert, und gibt ihn zurück;
    /// nil ohne Treffer. Iterativ wie Walk.</summary>
    function Search(const AVisit: TSyntaxNodeSearch): TSyntaxNode;
    /// <summary>Alle Knoten unter ARoot (samt ARoot) in der Reihenfolge von Walk, über einen eigenen Stapel:
    /// Ausdrucksketten können sehr tief sein. nil ohne ARoot.</summary>
    class function PreOrder(ARoot: TSyntaxNode): TArray<TSyntaxNode>; static;
    /// <summary>Ist der Knoten der Bezeichner AName (ohne Beachtung der Groß-/Kleinschreibung) und nicht das
    /// Mitglied hinter einem Punkt (bei X.AName zählt nur X)?</summary>
    function IsIdentifierUse(const AName: string): Boolean;
    /// <summary>Alle Bezeichner AName (IsIdentifierUse) unter ARoot samt ARoot in der Reihenfolge von Walk, auch in
    /// verschachtelten Routinen; nil ohne ARoot.</summary>
    class function IdentifierUses(ARoot: TSyntaxNode; const AName: string): TArray<TSyntaxNode>; static;
    /// <summary>Wie IdentifierUses, aber ohne verschachtelte Routinen (RoutineDecl unter ARoot): deren lokale
    /// Namen können AName verdecken.</summary>
    class function IdentifierUsesOutsideNested(ARoot: TSyntaxNode; const AName: string): TArray<TSyntaxNode>;
      static;
    /// <summary>Kommt der Bezeichner AName (IsIdentifierUse) in einer Routine vor, die direkt in ARoutine
    /// verschachtelt ist? False ohne ARoutine.</summary>
    class function UsedInNestedRoutine(ARoutine: TSyntaxNode; const AName: string): Boolean; static;
    /// <summary>Art des Knotens.</summary>
    property Kind: TSyntaxKind read FKind write FKind;
    /// <summary>Nur bei Parameter: const, var, out oder constref.</summary>
    property Modifier: TParameterModifier read FModifier write FModifier;
    /// <summary>Nur bei ForStatement: downto statt to.</summary>
    property Descending: Boolean read FDescending write FDescending;
    /// <summary>Nur bei VarDecl: Y: T absolute X; das zweite Kind ist dann das Ziel, kein Startwert (#3135).
    /// </summary>
    property IsAbsolute: Boolean read FAbsolute write FAbsolute;
    /// <summary>Name bei Deklarationen, Text bei Bezeichnern, Literalen und Operatoren.</summary>
    property Name: string read FName write FName;
    /// <summary>Elternknoten; nil bei der Wurzel und bei Knoten, die noch nicht eingehängt sind.</summary>
    property Parent: TSyntaxNode read FParent;
    /// <summary>Zahl der Kinder.</summary>
    property ChildCount: Integer read GetChildCount;
    /// <summary>Kind an Stelle AIndex (ab 0); gehört dem Knoten.</summary>
    property Children[AIndex: Integer]: TSyntaxNode read GetChild; default;
    /// <summary>Anfang im Quelltext (Zeile und Spalte ab 0).</summary>
    property StartPos: TTextPosition read FStartPos;
    /// <summary>Ende im Quelltext, hinter dem letzten Zeichen.</summary>
    property EndPos: TTextPosition read FEndPos;
    /// <summary>Anfang als Offset in den Text (ab 0).</summary>
    property StartOffset: Integer read FStartOffset;
    /// <summary>Ende als Offset hinter dem letzten Zeichen; EndOffset - StartOffset ist die Länge.</summary>
    property EndOffset: Integer read FEndOffset;
  end;

  /// <summary>Syntaxfehler. Message endet mit „(wie Code).“, wenn der Compiler denselben Fehler meldet
  /// (#1022).</summary>
  TSyntaxDiagnostic = record
    Message: string;
    StartPos: TTextPosition;
    EndPos: TTextPosition;
    /// <summary>Code der Compilermeldung (E2029 …); '' ohne.</summary>
    Code: string;
    /// <summary>Titel der Korrektur; '' = keine.</summary>
    FixTitle: string;
    FixEdits: TArray<TTextEdit>;
    /// <summary>Korrektur ohne Rückfrage anwendbar (source.fixAll).</summary>
    FixSafe: Boolean;
    /// <summary>Meldung der Prüfungen am fertigen Baum (Pascal.SyntaxChecks): Der Baum ist an der Stelle
    /// vollständig, Regeln dürfen ihm dort trauen.</summary>
    TreeIntact: Boolean;
    /// <summary>Ungelöster Merge-Konflikt (#1892): StartPos bis EndPos umfassen den ganzen Block, der Baum enthält
    /// dessen eigene Fassung. Als Befund meldet ihn die Regel merge-conflict-marker, nicht syntax.</summary>
    Conflict: Boolean;
  end;

  /// <summary>Ergebnis des Parsers. Besitzt alle Knoten.</summary>
  TSyntaxTree = class
  private
    FRoot: TSyntaxNode;
    FTokens: TArray<TPascalToken>;
    FDiagnostics: TArray<TSyntaxDiagnostic>;
    FPlatform: string;
    FIncludeRanges: TArray<TTextRange>;
    FInactiveRanges: TArray<TTextRange>;
    // 0 = noch nicht bestimmt.
    FDepth: Integer;
    FDeepest: TSyntaxNode;
    /// <summary>Abgeleitete Daten anderer Schichten (Derived); unter System.TMonitor(Self).</summary>
    FDerived: IInterface;
    /// <summary>Handle des Baums für Verträge (Handle); im Konstruktor angelegt, im Destruktor gelöst.</summary>
    FHandle: IPascalSyntaxTree;
    /// <summary>TypeDecl-Knoten nach Namen ohne Typparameter (groß), je Name in Baumreihenfolge; nil, solange
    /// TypeDeclsNamed nicht gefragt wurde. Einmal gebaut, danach nur gelesen; unter System.TMonitor(Self).</summary>
    FTypeDecls: TObjectDictionary<string, TList<TSyntaxNode>>;
    /// <summary>Bestimmt Depth und Deepest iterativ und merkt sie; bei gleicher Tiefe gewinnt der erste Knoten in
    /// Baumreihenfolge.</summary>
    procedure Measure;
    /// <summary>Baut die Tabelle der TypeDecl-Knoten nach Namen ohne Typparameter für TypeDeclsNamed.</summary>
    procedure IndexTypeDecls;
  public
    /// <summary>Baum mit Wurzel ARoot (übernommen und mit dem Baum freigegeben), allen Token ATokens und den
    /// Syntaxfehlern ADiagnostics; legt den Handle an.</summary>
    constructor Create(ARoot: TSyntaxNode; const ATokens: TArray<TPascalToken>;
      const ADiagnostics: TArray<TSyntaxDiagnostic>);
    destructor Destroy; override;
    /// <summary>Größte Zahl von Knoten auf einem Weg von der Wurzel zu einem Blatt (Wurzel allein = 1).
    /// Iterativ bestimmt und gemerkt; auch für sehr tiefe Bäume sicher.</summary>
    function Depth: Integer;
    /// <summary>Der erste Knoten in Baumreihenfolge, der so tief liegt wie Depth; nil ohne Wurzel. Bei einer
    /// langen Kette wie 1 - 1 - … - 1 ist das ihr erstes Glied.</summary>
    function Deepest: TSyntaxNode;
    /// <summary>Steht das Token ATokenIndex in einem Steuerzeichen wie ^C (#862)? Dann ist der Bezeichner C
    /// kein Name, sondern Teil eines Literals.</summary>
    function IsControlCharPart(ATokenIndex: Integer): Boolean;
    /// <summary>Erstes Token mit Offset >= AOffset, binär gesucht; Length(Tokens), wenn es keines gibt.</summary>
    function FirstTokenFrom(AOffset: Integer): Integer;
    /// <summary>Erstes Token in ATokens (nach Offset sortiert, z. B. Tokens oder nur die Code-Token) mit
    /// Offset >= AOffset, binär gesucht; Length(ATokens), wenn es keines gibt (#1342).</summary>
    class function FirstTokenOf(const ATokens: TArray<TPascalToken>; AOffset: Integer): Integer; static;
    /// <summary>Codezeilen der Token mit Offset von AStartOffset bis vor AEndOffset: Zeilen mit mindestens einem
    /// Token, das kein Kommentar (auch keine XML-Doku) und keine Direktive ist, und nicht in einem der Knoten ASkips
    /// liegt; Leerzeilen zählen nicht. Ein Token über mehrere Zeilen (mehrzeiliger String) zählt jede. Dieselbe
    /// Zählung für metric-method-length, metric-unit-length und „Unit aufteilen“ (#4158).</summary>
    function CodeLines(AStartOffset, AEndOffset: Integer; const ASkips: TArray<TSyntaxNode>): Integer;
    /// <summary>Codezeilen der Datei bis zum Ende der Wurzel (abschließendes end.) wie CodeLines; 0 ohne Wurzel. Das
    /// misst metric-unit-length, und „Unit aufteilen“ vergleicht es mit derselben Grenze (#4158).</summary>
    function UnitCodeLines: Integer;
    /// <summary>Bereiche der ungelösten Merge-Konflikte in Dateireihenfolge (#1892); nil ohne. Dort steht im Baum die
    /// eigene Fassung.</summary>
    function ConflictRanges: TArray<TTextRange>;
    /// <summary>Bezeichner, auf dem APosition steht oder direkt hinter dem sie steht (Cursor am Wortende); -1 ohne
    /// Bezeichner und für C in ^C (#862). Binär gesucht (#1323).</summary>
    function IdentifierAt(const APosition: TTextPosition): Integer;
    /// <summary>Innerster Knoten, dessen Bereich AOffset enthält; die Wurzel, wenn kein Kind ihn enthält. Namen sind
    /// keine eigenen Knoten: Für den Namen einer Typangabe ist das die TypeReference, für den Namen eines Parameters
    /// der Parameter.</summary>
    function InnermostAt(AOffset: Integer): TSyntaxNode;
    /// <summary>Einmal je Baum abgeleitete Daten, etwa die extrahierte Unit der Namensauflösung (#1761): Der erste
    /// Aufruf legt sie mit AFactory an, alle weiteren teilen sie; sie leben so lange wie der Baum. Threadsicher.
    /// Vorher extrahierte jeder Anbieter einer Code-Aktion die ganze Unit neu.</summary>
    function Derived(const AFactory: TFunc<IInterface>): IInterface;
    /// <summary>Alle TypeDecl-Knoten, deren Name ohne Typparameter wie AName ohne Typparameter heißt (ohne
    /// Groß-/Kleinschreibung), in Baumreihenfolge wie bei Root.Search. Die Tabelle entsteht beim ersten Aufruf
    /// einmal je Baum (threadsicher): Regeln, die je Methode nach einem Typ der Datei suchten, liefen sonst je
    /// Methode über den ganzen Baum. Aufrufer prüfen den genauen Namen selbst.</summary>
    function TypeDeclsNamed(const AName: string): TArray<TSyntaxNode>;
    /// <summary>Handle für ATree, über das der Baum durch Verträge geht (IPascalSyntaxTree im Pascal-Contract);
    /// nil ohne Baum. Jeder Baum hat genau einen Handle: Zwei Handles sind gleich, wenn ihre Bäume gleich sind.
    /// </summary>
    class function HandleOf(ATree: TSyntaxTree): IPascalSyntaxTree; static;
    /// <summary>Baum hinter AHandle; nil ohne Handle, bei einem fremden Handle oder wenn der Baum schon
    /// freigegeben ist.</summary>
    class function FromHandle(const AHandle: IPascalSyntaxTree): TSyntaxTree; static;
    /// <summary>Wurzel des Baums (Knoten der Datei); gehört dem Baum.</summary>
    property Root: TSyntaxNode read FRoot;
    /// <summary>Alle Token einschließlich Kommentaren und Direktiven.</summary>
    property Tokens: TArray<TPascalToken> read FTokens;
    /// <summary>Syntaxfehler des Parsers und der Prüfungen am Baum.</summary>
    property Diagnostics: TArray<TSyntaxDiagnostic> read FDiagnostics;
    /// <summary>Zielplattform, für die der Baum gelesen wurde ("Win32", "Win64" …, #1380); setzt
    /// ParseActive des Parsers aus den Symbolen. '' = unbekannt (Parse ohne Symbole, Baum aller Zweige):
    /// Regeln, die nur auf einer Plattform gelten, schweigen dann.</summary>
    property Platform: string read FPlatform write FPlatform;
    /// <summary>Bereiche der aufgelösten {$I} der Datei (#3139): Dort stehen Knoten aus der eingebundenen Datei;
    /// Befunde an diesen Stellen gehören zu ihr. Setzt ParseActive; nil ohne.</summary>
    property IncludeRanges: TArray<TTextRange> read FIncludeRanges write FIncludeRanges;
    /// <summary>Inaktive Zweige der bedingten Kompilierung in der Datei: Tokens enthält auch deren Token, Root nicht.
    /// Setzt ParseActive; nil ohne.</summary>
    property InactiveRanges: TArray<TTextRange> read FInactiveRanges write FInactiveRanges;
  end;

/// <summary>Name einer Knotenart, z. B. für Tests und Protokolle.</summary>
function SyntaxKindName(AKind: TSyntaxKind): string;

implementation

uses
  System.Math,
  System.TypInfo,
  Atlas.Common.Pascal.TokenCursor;

type
  /// <summary>Handle eines Baums. Besitzt den Baum nicht; der Baum setzt FTree bei seiner Freigabe auf nil.</summary>
  TSyntaxTreeHandle = class(TInterfacedObject, IPascalSyntaxTree)
  private
    FTree: TSyntaxTree;
  public
    constructor Create(ATree: TSyntaxTree);
  end;

{ TSyntaxTreeHandle }

constructor TSyntaxTreeHandle.Create(ATree: TSyntaxTree);
begin
  inherited Create;
  FTree := ATree;
end;

function SyntaxKindName(AKind: TSyntaxKind): string;
begin
  Result := GetEnumName(TypeInfo(TSyntaxKind), Ord(AKind));
end;

{ TSyntaxPostOrderEntry }

class function TSyntaxPostOrderEntry.Create(ANode: TSyntaxNode; ADone: Boolean): TSyntaxPostOrderEntry;
begin
  Result.Node := ANode;
  Result.Done := ADone;
end;

{ TSyntaxNode }

constructor TSyntaxNode.Create(AKind: TSyntaxKind);
begin
  inherited Create;
  FKind := AKind;
end;

destructor TSyntaxNode.Destroy;
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
begin
  // Iterativ statt rekursiv: Lange Ketten wie 1+1+...+1 ergeben sehr tiefe
  // Bäume, die rekursiv den Stapel sprengen würden.
  if (FChildren <> nil) and (FChildren.Count > 0) then
  begin
    mPending := TStack<TSyntaxNode>.Create;
    try
      DetachChildren(mPending);
      while mPending.Count > 0 do
      begin
        mNode := mPending.Pop;
        mNode.DetachChildren(mPending);
        mNode.Free;
      end;
    finally
      mPending.Free;
    end;
  end;
  FChildren.Free;
  inherited;
end;

function TSyntaxNode.GetChildCount: Integer;
begin
  if FChildren = nil then
  begin
    Result := 0;
  end
  else
  begin
    Result := FChildren.Count;
  end;
end;

function TSyntaxNode.GetChild(AIndex: Integer): TSyntaxNode;
begin
  Result := FChildren[AIndex];
end;

procedure TSyntaxNode.DetachChildren(APending: TStack<TSyntaxNode>);
var
  mIndex: Integer;
begin
  if FChildren = nil then
  begin
    Exit;
  end;
  FChildren.OwnsObjects := False;
  for mIndex := 0 to FChildren.Count - 1 do
  begin
    APending.Push(FChildren[mIndex]);
  end;
  FChildren.Clear;
end;

procedure TSyntaxNode.Add(ANode: TSyntaxNode);
begin
  if FChildren = nil then
  begin
    FChildren := TObjectList<TSyntaxNode>.Create(True);
  end;
  ANode.FParent := Self;
  FChildren.Add(ANode);
end;

procedure TSyntaxNode.Extract(ANode: TSyntaxNode);
begin
  if FChildren <> nil then
  begin
    FChildren.Extract(ANode);
  end;
  ANode.FParent := nil;
end;

function TSyntaxNode.FindChild(AKind: TSyntaxKind): TSyntaxNode;
var
  mIndex: Integer;
begin
  for mIndex := 0 to ChildCount - 1 do
  begin
    if Children[mIndex].Kind = AKind then
    begin
      Exit(Children[mIndex]);
    end;
  end;
  Result := nil;
end;

function TSyntaxNode.IsMethodResolution: Boolean;
var
  mIndex: Integer;
begin
  for mIndex := 0 to ChildCount - 1 do
  begin
    if (Children[mIndex].Kind = TSyntaxKind.Directive) and (Children[mIndex].Name = 'resolution') then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TSyntaxNode.ResolutionTarget: string;
var
  mIndex: Integer;
  mClause: TSyntaxNode;
begin
  for mIndex := 0 to ChildCount - 1 do
  begin
    mClause := Children[mIndex];
    if (mClause.Kind = TSyntaxKind.Directive) and (mClause.Name = 'resolution') then
    begin
      if (mClause.ChildCount > 0) and (mClause[0].Kind = TSyntaxKind.Identifier) then
      begin
        Exit(mClause[0].Name);
      end;
      Break;
    end;
  end;
  Result := '';
end;

function TSyntaxNode.EnclosingTypeName: string;
var
  mNode: TSyntaxNode;
begin
  Result := '';
  mNode := Self;
  while mNode <> nil do
  begin
    if mNode.Kind = TSyntaxKind.TypeDecl then
    begin
      if Result = '' then
      begin
        Result := mNode.Name;
      end
      else
      begin
        Result := mNode.Name + '.' + Result;
      end;
    end;
    mNode := mNode.Parent;
  end;
end;

procedure TSyntaxNode.SetRange(const AStartPos, AEndPos: TTextPosition; AStartOffset, AEndOffset: Integer);
begin
  FStartPos := AStartPos;
  FEndPos := AEndPos;
  FStartOffset := AStartOffset;
  FEndOffset := AEndOffset;
end;

procedure TSyntaxNode.Walk(const AVisit: TSyntaxNodeVisit);
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht): Ketten wie 1 - 1 - … - 1 ergeben Bäume, die so tief sind wie die
  // Kette lang; rekursiv kostete jede Ebene einen Stapelrahmen je Läufer. Die Kinder kommen in umgekehrter Reihenfolge
  // auf den Stapel, damit die Reihenfolge der Besuche die der Rekursion bleibt.
  if not AVisit(Self) or (ChildCount = 0) then
  begin
    Exit;
  end;
  mPending := TStack<TSyntaxNode>.Create;
  try
    for mIndex := ChildCount - 1 downto 0 do
    begin
      mPending.Push(Children[mIndex]);
    end;
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if not AVisit(mNode) then
      begin
        Continue;
      end;
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode.Children[mIndex]);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

function TSyntaxNode.Search(const AVisit: TSyntaxNodeSearch): TSyntaxNode;
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  Result := nil;
  case AVisit(Self) of
    TSyntaxSearchStep.Found:
      Exit(Self);
    TSyntaxSearchStep.Skip:
      Exit;
  end;
  if ChildCount = 0 then
  begin
    Exit;
  end;
  mPending := TStack<TSyntaxNode>.Create;
  try
    for mIndex := ChildCount - 1 downto 0 do
    begin
      mPending.Push(Children[mIndex]);
    end;
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      case AVisit(mNode) of
        TSyntaxSearchStep.Found:
          Exit(mNode);
        TSyntaxSearchStep.Descend:
          for mIndex := mNode.ChildCount - 1 downto 0 do
          begin
            mPending.Push(mNode.Children[mIndex]);
          end;
      end;
    end;
  finally
    mPending.Free;
  end;
end;

class function TSyntaxNode.PreOrder(ARoot: TSyntaxNode): TArray<TSyntaxNode>;
var
  mPending: TStack<TSyntaxNode>;
  mNodes: TList<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  Result := nil;
  if ARoot = nil then
  begin
    Exit;
  end;
  mPending := TStack<TSyntaxNode>.Create;
  mNodes := TList<TSyntaxNode>.Create;
  try
    mPending.Push(ARoot);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      mNodes.Add(mNode);
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode.Children[mIndex]);
      end;
    end;
    Result := mNodes.ToArray;
  finally
    mNodes.Free;
    mPending.Free;
  end;
end;

function TSyntaxNode.IsIdentifierUse(const AName: string): Boolean;
begin
  Result := (FKind = TSyntaxKind.Identifier) and SameText(FName, AName) and
    not ((FParent <> nil) and (FParent.Kind = TSyntaxKind.MemberAccess) and (FParent.Children[0] <> Self));
end;

/// <summary>Bezeichner AName unter ARoot samt ARoot; ANested: auch in verschachtelten Routinen.</summary>
function CollectIdentifierUses(ARoot: TSyntaxNode; const AName: string; ANested: Boolean): TArray<TSyntaxNode>;
var
  mPending: TStack<TSyntaxNode>;
  mFound: TList<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  Result := nil;
  if ARoot = nil then
  begin
    Exit;
  end;
  mPending := TStack<TSyntaxNode>.Create;
  mFound := TList<TSyntaxNode>.Create;
  try
    mPending.Push(ARoot);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if mNode.IsIdentifierUse(AName) then
      begin
        mFound.Add(mNode);
      end;
      if ANested or (mNode = ARoot) or (mNode.Kind <> TSyntaxKind.RoutineDecl) then
      begin
        for mIndex := mNode.ChildCount - 1 downto 0 do
        begin
          mPending.Push(mNode.Children[mIndex]);
        end;
      end;
    end;
    Result := mFound.ToArray;
  finally
    mFound.Free;
    mPending.Free;
  end;
end;

class function TSyntaxNode.IdentifierUses(ARoot: TSyntaxNode; const AName: string): TArray<TSyntaxNode>;
begin
  Result := CollectIdentifierUses(ARoot, AName, True);
end;

class function TSyntaxNode.IdentifierUsesOutsideNested(ARoot: TSyntaxNode; const AName: string): TArray<TSyntaxNode>;
begin
  Result := CollectIdentifierUses(ARoot, AName, False);
end;

class function TSyntaxNode.UsedInNestedRoutine(ARoutine: TSyntaxNode; const AName: string): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  if ARoutine = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to ARoutine.ChildCount - 1 do
  begin
    if (ARoutine.Children[mIndex].Kind = TSyntaxKind.RoutineDecl) and
      (IdentifierUses(ARoutine.Children[mIndex], AName) <> nil) then
    begin
      Exit(True);
    end;
  end;
end;

{ TSyntaxTree }

constructor TSyntaxTree.Create(ARoot: TSyntaxNode; const ATokens: TArray<TPascalToken>;
  const ADiagnostics: TArray<TSyntaxDiagnostic>);
begin
  inherited Create;
  FRoot := ARoot;
  FTokens := ATokens;
  FDiagnostics := ADiagnostics;
  FHandle := TSyntaxTreeHandle.Create(Self);
end;

destructor TSyntaxTree.Destroy;
begin
  // Wer den Handle länger hält als den Baum, bekommt über FromHandle nil statt eines freigegebenen Baums.
  if FHandle <> nil then
  begin
    TSyntaxTreeHandle(FHandle as TObject).FTree := nil;
  end;
  FHandle := nil;
  FDerived := nil;
  FTypeDecls.Free;
  FRoot.Free;
  inherited;
end;

function TSyntaxTree.Depth: Integer;
begin
  if (FDepth = 0) and (FRoot <> nil) then
  begin
    Measure;
  end;
  Result := FDepth;
end;

function TSyntaxTree.Deepest: TSyntaxNode;
begin
  if (FDepth = 0) and (FRoot <> nil) then
  begin
    Measure;
  end;
  Result := FDeepest;
end;

function TSyntaxTree.IsControlCharPart(ATokenIndex: Integer): Boolean;
var
  mNode: TSyntaxNode;
  mOffset, mIndex: Integer;
  mFound: Boolean;
begin
  Result := False;
  if (ATokenIndex < 1) or (ATokenIndex > High(FTokens)) or not FTokens[ATokenIndex - 1].IsSymbol('^') or
    (FTokens[ATokenIndex].Offset <> FTokens[ATokenIndex - 1].Offset + 1) then
  begin
    Exit;
  end;
  // Innerster Knoten über dem Token: ein Literal nur bei ^C, ein Zeigertyp ^T bleibt TypeReference.
  mOffset := FTokens[ATokenIndex].Offset;
  mNode := FRoot;
  repeat
    if mNode.Kind = TSyntaxKind.Literal then
    begin
      Exit(True);
    end;
    mFound := False;
    for mIndex := 0 to mNode.ChildCount - 1 do
    begin
      if (mNode[mIndex].StartOffset <= mOffset) and (mOffset < mNode[mIndex].EndOffset) then
      begin
        mNode := mNode[mIndex];
        mFound := True;
        Break;
      end;
    end;
  until not mFound;
end;

function TSyntaxTree.FirstTokenFrom(AOffset: Integer): Integer;
begin
  Result := FirstTokenOf(FTokens, AOffset);
end;

class function TSyntaxTree.FirstTokenOf(const ATokens: TArray<TPascalToken>; AOffset: Integer): Integer;
begin
  Result := TokenFrom(ATokens, AOffset);
end;

/// <summary>AToken ist Code: kein Kommentar, keine Direktive, nicht in einem der Knoten ASkips.</summary>
function IsCodeToken(const AToken: TPascalToken; const ASkips: TArray<TSyntaxNode>): Boolean;
var
  mSkip: TSyntaxNode;
begin
  Result := not (AToken.Kind in [TPascalTokenKind.Comment, TPascalTokenKind.Directive]);
  for mSkip in ASkips do
  begin
    if Result and (AToken.Offset >= mSkip.StartOffset) and (AToken.Offset < mSkip.EndOffset) then
    begin
      Result := False;
    end;
  end;
end;

function TSyntaxTree.ConflictRanges: TArray<TTextRange>;
var
  mDiagnostic: TSyntaxDiagnostic;
begin
  Result := nil;
  for mDiagnostic in FDiagnostics do
  begin
    if mDiagnostic.Conflict then
    begin
      Result := Result + [TTextRange.Create(mDiagnostic.StartPos, mDiagnostic.EndPos)];
    end;
  end;
end;

function TSyntaxTree.UnitCodeLines: Integer;
begin
  Result := 0;
  if FRoot <> nil then
  begin
    Result := CodeLines(0, FRoot.EndOffset, nil);
  end;
end;

function TSyntaxTree.CodeLines(AStartOffset, AEndOffset: Integer; const ASkips: TArray<TSyntaxNode>): Integer;
var
  mIndex, mLast: Integer;
begin
  Result := 0;
  // Token sind nach Offset sortiert: Jede Zeile zählt einmal, auch wenn mehrere Token auf ihr stehen.
  mLast := -1;
  mIndex := FirstTokenFrom(AStartOffset);
  while (mIndex < Length(FTokens)) and (FTokens[mIndex].Offset < AEndOffset) do
  begin
    if IsCodeToken(FTokens[mIndex], ASkips) and (FTokens[mIndex].EndPos.Line > mLast) then
    begin
      Inc(Result, FTokens[mIndex].EndPos.Line - Max(mLast + 1, FTokens[mIndex].StartPos.Line) + 1);
      mLast := FTokens[mIndex].EndPos.Line;
    end;
    Inc(mIndex);
  end;
end;

type
  TDepthEntry = record
    Node: TSyntaxNode;
    Depth: Integer;
  end;

function DepthEntry(ANode: TSyntaxNode; ADepth: Integer): TDepthEntry;
begin
  Result.Node := ANode;
  Result.Depth := ADepth;
end;

procedure TSyntaxTree.Measure;
var
  mPending: TStack<TDepthEntry>;
  mItem: TDepthEntry;
  mIndex, mFound: Integer;
  mBottom: TSyntaxNode;
begin
  mFound := 0;
  mBottom := nil;
  mPending := TStack<TDepthEntry>.Create;
  try
    mPending.Push(DepthEntry(FRoot, 1));
    while mPending.Count > 0 do
    begin
      mItem := mPending.Pop;
      if mItem.Depth > mFound then
      begin
        mFound := mItem.Depth;
        mBottom := mItem.Node;
      end;
      // Rückwärts auf den Stapel: Bei gleicher Tiefe gewinnt der erste Knoten in Baumreihenfolge.
      for mIndex := mItem.Node.ChildCount - 1 downto 0 do
      begin
        mPending.Push(DepthEntry(mItem.Node[mIndex], mItem.Depth + 1));
      end;
    end;
  finally
    mPending.Free;
  end;
  // Gleichzeitige Aufrufe aus mehreren Threads rechnen dieselben Werte; das Merken ist unkritisch. FDepth zuletzt,
  // weil es anzeigt, dass gemessen ist.
  FDeepest := mBottom;
  FDepth := mFound;
end;

function TSyntaxTree.IdentifierAt(const APosition: TTextPosition): Integer;
var
  mLow, mHigh, mMiddle: Integer;
begin
  // Die Token folgen ohne Überlappung aufeinander, ihre Enden steigen also mit: Vor dem ersten Token, das nicht vor
  // APosition endet, berührt keines APosition. Eine Suche ab Dateianfang, die jedes Token kopiert, machte
  // Regeln, die für jedes Element großer Konstanten-Arrays fragen, quadratisch (#1323).
  mLow := 0;
  mHigh := Length(FTokens);
  while mLow < mHigh do
  begin
    mMiddle := (mLow + mHigh) div 2;
    if TTextPosition.Compare(FTokens[mMiddle].EndPos, APosition) < 0 then
    begin
      mLow := mMiddle + 1;
    end
    else
    begin
      mHigh := mMiddle;
    end;
  end;
  // Höchstens zwei Kandidaten: das Token, das vor APosition endet, und das, das dort beginnt; der frühere gewinnt.
  while (mLow <= High(FTokens)) and (TTextPosition.Compare(FTokens[mLow].StartPos, APosition) <= 0) do
  begin
    if FTokens[mLow].Kind = TPascalTokenKind.Identifier then
    begin
      if IsControlCharPart(mLow) then
      begin
        Exit(-1);
      end;
      Exit(mLow);
    end;
    Inc(mLow);
  end;
  Result := -1;
end;

function TSyntaxTree.InnermostAt(AOffset: Integer): TSyntaxNode;
var
  mIndex: Integer;
  mDeeper: Boolean;
begin
  Result := FRoot;
  repeat
    mDeeper := False;
    for mIndex := 0 to Result.ChildCount - 1 do
    begin
      if (Result[mIndex].StartOffset <= AOffset) and (AOffset < Result[mIndex].EndOffset) then
      begin
        Result := Result[mIndex];
        mDeeper := True;
        Break;
      end;
    end;
  until not mDeeper;
end;

class function TSyntaxTree.HandleOf(ATree: TSyntaxTree): IPascalSyntaxTree;
begin
  Result := nil;
  if ATree <> nil then
  begin
    Result := ATree.FHandle;
  end;
end;

class function TSyntaxTree.FromHandle(const AHandle: IPascalSyntaxTree): TSyntaxTree;
var
  mObject: TObject;
begin
  // Prüfregeln fragen den Baum sehr oft (TRuleContext.Tree): Der Weg über das Objekt hinter dem Handle zählt keine
  // Referenzen, anders als Supports.
  Result := nil;
  if AHandle = nil then
  begin
    Exit;
  end;
  mObject := AHandle as TObject;
  if mObject is TSyntaxTreeHandle then
  begin
    Result := TSyntaxTreeHandle(mObject).FTree;
  end;
end;

/// <summary>Schlüssel für TypeDeclsNamed: Name vor den Typparametern, groß.</summary>
function TypeDeclKey(const AName: string): string;
var
  mOpen: Integer;
begin
  Result := AName;
  mOpen := Pos('<', Result);
  if mOpen > 0 then
  begin
    Result := Copy(Result, 1, mOpen - 1);
  end;
  Result := UpperCase(Trim(Result));
end;

procedure TSyntaxTree.IndexTypeDecls;
var
  mTable: TObjectDictionary<string, TList<TSyntaxNode>>;
  mNode: TSyntaxNode;
  mList: TList<TSyntaxNode>;
  mKey: string;
begin
  mTable := TObjectDictionary<string, TList<TSyntaxNode>>.Create([doOwnsValues]);
  if FRoot <> nil then
  begin
    for mNode in TSyntaxNode.PreOrder(FRoot) do
    begin
      if mNode.Kind = TSyntaxKind.TypeDecl then
      begin
        mKey := TypeDeclKey(mNode.Name);
        if not mTable.TryGetValue(mKey, mList) then
        begin
          mList := TList<TSyntaxNode>.Create;
          mTable.Add(mKey, mList);
        end;
        mList.Add(mNode);
      end;
    end;
  end;
  FTypeDecls := mTable;
end;

function TSyntaxTree.TypeDeclsNamed(const AName: string): TArray<TSyntaxNode>;
var
  mList: TList<TSyntaxNode>;
begin
  Result := nil;
  System.TMonitor.Enter(Self);
  try
    if FTypeDecls = nil then
    begin
      IndexTypeDecls;
    end;
    if FTypeDecls.TryGetValue(TypeDeclKey(AName), mList) then
    begin
      Result := mList.ToArray;
    end;
  finally
    System.TMonitor.Exit(Self);
  end;
end;

function TSyntaxTree.Derived(const AFactory: TFunc<IInterface>): IInterface;
begin
  System.TMonitor.Enter(Self);
  try
    if FDerived = nil then
    begin
      FDerived := AFactory();
    end;
    Result := FDerived;
  finally
    System.TMonitor.Exit(Self);
  end;
end;

end.
