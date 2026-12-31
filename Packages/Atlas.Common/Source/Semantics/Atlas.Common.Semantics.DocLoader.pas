/// <summary>Lädt die XMLDoc eines Symbols samt inheritdoc und Doku über dem Rumpf.</summary>
/// <remarks>
/// XMLDoc eines Symbols samt Auflösung (#654, #2426): ///-Kommentar über der
/// Deklaration, &lt;inheritdoc/&gt; über Vorfahren, Interfaces oder cref, und bei
/// Methoden eines Typs die Doku über dem Rumpf. Ohne Doku an der Deklaration ist
/// sie die Doku (BodyFile, BodyLine gesetzt), sonst die Anmerkung zur Umsetzung.
/// Gemeinsam für Hover, Parameterhilfe, Detailpanel und Doku-Browser (Lsp), get_declaration
/// (Mcp) und die Prüfregel zu inheritdoc. Jede Datei wird je Loader nur einmal gelesen und geparst.</remarks>
unit Atlas.Common.Semantics.DocLoader;

interface

uses
  System.SysUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Pascal.XmlDoc,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.SourceFiles,
  Atlas.Common.Documents.Contract;

type
  TDocLoader = class
  public const
    /// <summary>Höchstens so viele Stufen inheritdoc hintereinander.</summary>
    cMaxInheritDepth = 8;
  private
    FResolver: TNameResolver;
    /// <summary>Text, Zeilen und Baum je Datei (#2426), einmal je Loader gelesen und geparst.</summary>
    FFiles: TSourceFileCache;
    /// <summary>Zeilen der Datei AFileName aus dem Dateicache; False, wenn sie nicht lesbar ist (ALines dann
    /// nil).</summary>
    function LinesOf(const AFileName: string; out ALines: TArray<string>): Boolean;
    /// <summary>Text und Syntaxbaum der Datei AFileName aus dem Dateicache; False, wenn sie nicht lesbar ist. Der Baum
    /// gehört dem Cache.</summary>
    function TreeOf(const AFileName: string; out AText: string; out ATree: TSyntaxTree): Boolean;
    /// <summary>XML-Doku über der Deklaration von ASymbol; inheritdoc wird aufgelöst (ADepth: bisherige Tiefe). Leer
    /// ohne Datei oder Kommentar.</summary>
    function DocOf(const ASymbol: TResolvedSymbol; ADepth: Integer): TXmlDoc;
    /// <summary>Typ, zu dem ASymbol gehört: ein Typ ist sein eigener Träger, ein Mitglied gehört zu seinem Container.
    /// False, wenn er nicht auflöst.</summary>
    function OwnerOf(const ASymbol: TResolvedSymbol; out AOwner: TResolvedSymbol): Boolean;
    /// <summary>Basistypen von AOwner: zuerst der Vorfahr, dann die implementierten Interfaces; bei einem Helfer nur
    /// dessen Vorfahr-Helfer.</summary>
    function BasesOf(const AOwner: TResolvedSymbol): TArray<TResolvedSymbol>;
    /// <summary>Doku des Mitglieds AName (bei '' des Typs selbst) im nächsten Vorfahren bzw. Interface von
    /// AOwner, das eine hat; ohne AClassBases nur aus Interfaces. ASource ist das Symbol, dessen Doku es ist.
    /// </summary>
    function BaseDoc(const AOwner: TResolvedSymbol; const AName: string; AClassBases: Boolean; ADepth: Integer;
      out ASource: TResolvedSymbol): TXmlDoc;
    /// <summary>Doku desselben Mitglieds (bei Typen: des Typs) aus den Basistypen; leer jenseits der Tiefengrenze oder
    /// ohne Träger.</summary>
    function AncestorDoc(const ASymbol: TResolvedSymbol; ADepth: Integer): TXmlDoc;
    /// <summary>Löst das inheritdoc in ADoc auf: über cref, sonst aus den Basistypen, und setzt die eigenen Teile
    /// darüber.</summary>
    function Resolve(const ASymbol: TResolvedSymbol; const ADoc: TXmlDoc; ADepth: Integer): TXmlDoc;
    /// <summary>XML-Doku über dem Rumpf der Methode ASymbol im implementation-Teil derselben Datei; leer, wenn es keine
    /// gibt.</summary>
    function BodyDoc(const ASymbol: TResolvedSymbol): TXmlDoc;
    /// <summary>Doku der Deklaration ADecl mit der Doku am Rumpf als Hinweis zur Umsetzung; ist ADecl leer, nur die
    /// Rumpf-Doku.</summary>
    function WithBody(const ASymbol: TResolvedSymbol; const ADecl: TXmlDoc): TXmlDoc;
  public
    /// <summary>AResolver löst Vorfahren und cref auf, AReadText liest die Dateien (der Loader gibt beide
    /// nicht frei).</summary>
    constructor Create(AResolver: TNameResolver; const AReadText: TDocumentReadText);
    destructor Destroy; override;
    /// <summary>Kommentar über ALine (0-basiert) in ALines. Ist ASymbol gefunden und steht &lt;inheritdoc/&gt;
    /// im Kommentar, kommt die Doku des Vorfahren bzw. des cref-Ziels dazu. Mit AAtBody kommt bei Methoden
    /// die Doku über dem Rumpf dazu: ohne eigene Doku an der Deklaration als Doku (BodyFile, BodyLine
    /// gesetzt), sonst als Anmerkung zur Umsetzung.</summary>
    function Load(const ASymbol: TResolvedSymbol; const ALines: TArray<string>; ALine: Integer;
      AAtBody: Boolean): TXmlDoc;
    /// <summary>Doku, die &lt;inheritdoc/&gt; am Mitglied AName des Typs AOwner (bei AName = '' am Typ selbst)
    /// erben würde (#2427): die des nächsten Vorfahren bzw. Interfaces mit Doku, inheritdoc dort aufgelöst. Ohne
    /// AClassBases nur aus Interfaces (Methode ohne override). ASource ist das Symbol, von dem sie stammt; leer
    /// ohne.</summary>
    function InheritedDoc(const AOwner: TResolvedSymbol; const AName: string; AClassBases: Boolean;
      out ASource: TResolvedSymbol): TXmlDoc;
  end;

implementation

uses
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Signatures,
  Atlas.Common.Pascal.BodyDoc;

/// <summary>Methode eines Typs (auch Klassenroutine); freie Routinen behalten ihr Verhalten.</summary>
function IsTypeMethod(const ASymbol: TResolvedSymbol): Boolean;
begin
  Result := ((ASymbol.SymbolKind = TIndexSymbolKind.Method) or (ASymbol.SymbolKind = TIndexSymbolKind.Constructor_))
    and (ASymbol.Container <> '');
end;

/// <summary>Parametertypen aus dem Kopf der Deklaration (Name bei ASymbol.SelectionRange) in AText mit den
/// Token ATokens.</summary>
function DeclParamTypes(const AText: string; const ATokens: TArray<TPascalToken>;
  const ASymbol: TResolvedSymbol): TArray<string>;
var
  mIndex: Integer;
  mHeader: TSignatureHeader;
begin
  Result := nil;
  for mIndex := 0 to High(ATokens) do
  begin
    if ATokens[mIndex].StartPos = ASymbol.SelectionRange.StartPos then
    begin
      if TPascalSignatures.ReadHeader(AText, ATokens, mIndex, mHeader) then
      begin
        Result := mHeader.ParamTypes;
      end;
      Exit;
    end;
  end;
end;

{ TDocLoader }

constructor TDocLoader.Create(AResolver: TNameResolver; const AReadText: TDocumentReadText);
begin
  inherited Create;
  FResolver := AResolver;
  FFiles := TSourceFileCache.Create(AReadText);
end;

destructor TDocLoader.Destroy;
begin
  FFiles.Free;
  inherited;
end;

function TDocLoader.LinesOf(const AFileName: string; out ALines: TArray<string>): Boolean;
var
  mText: string;
begin
  ALines := nil;
  Result := FFiles.Text(AFileName, mText);
  if Result then
  begin
    ALines := FFiles.Lines(AFileName);
  end;
end;

function TDocLoader.TreeOf(const AFileName: string; out AText: string; out ATree: TSyntaxTree): Boolean;
begin
  ATree := nil;
  Result := FFiles.Text(AFileName, AText);
  if Result then
  begin
    ATree := FFiles.Tree(AFileName);
  end;
end;

function TDocLoader.DocOf(const ASymbol: TResolvedSymbol; ADepth: Integer): TXmlDoc;
var
  mLines: TArray<string>;
begin
  Result := Default(TXmlDoc);
  if (ASymbol.FileName = '') or not LinesOf(ASymbol.FileName, mLines) then
  begin
    Exit;
  end;
  Result := TXmlDoc.Parse(TXmlDoc.CommentAbove(mLines, ASymbol.Range.StartPos.Line));
  if Result.InheritDoc then
  begin
    Result := Resolve(ASymbol, Result, ADepth);
  end;
end;

function TDocLoader.OwnerOf(const ASymbol: TResolvedSymbol; out AOwner: TResolvedSymbol): Boolean;
var
  mOwnerUnit: TUnitIndex;
begin
  // Ein Typ ist sein eigener Träger, ein Member gehört zum Typ ASymbol.Container.
  if ASymbol.Container = '' then
  begin
    AOwner := ASymbol;
    Result := ASymbol.IsType;
  end
  else
  begin
    Result := FResolver.DeclaringUnit(ASymbol, mOwnerUnit) and
      FResolver.ResolveTypeFrom(mOwnerUnit, ASymbol.Container, AOwner);
  end;
end;

function TDocLoader.BasesOf(const AOwner: TResolvedSymbol): TArray<TResolvedSymbol>;
var
  mTypeUnit: TUnitIndex;
  mBase: TResolvedSymbol;
  mIndex: Integer;
begin
  // Vorfahr zuerst, dann die implementierten Interfaces.
  Result := nil;
  // Helfer: nur der Vorfahr-Helfer (#848); der Zieltyp am Ende von Ancestors ist kein Vorfahr.
  if AOwner.SymbolKind = TIndexSymbolKind.HelperType then
  begin
    if FResolver.Queries.HelperParent(AOwner, mBase) then
    begin
      Result := [mBase];
    end;
    Exit;
  end;
  if FResolver.AncestorOf(AOwner, mBase) then
  begin
    Result := Result + [mBase];
  end;
  if not FResolver.DeclaringUnit(AOwner, mTypeUnit) then
  begin
    Exit;
  end;
  for mIndex := 1 to High(AOwner.Ancestors) do
  begin
    if FResolver.ResolveTypeFrom(mTypeUnit, AOwner.Ancestors[mIndex], mBase) then
    begin
      Result := Result + [mBase];
    end;
  end;
end;

function TDocLoader.BaseDoc(const AOwner: TResolvedSymbol; const AName: string; AClassBases: Boolean;
  ADepth: Integer; out ASource: TResolvedSymbol): TXmlDoc;
var
  mBase, mCandidate: TResolvedSymbol;
begin
  Result := Default(TXmlDoc);
  ASource := Default(TResolvedSymbol);
  for mBase in BasesOf(AOwner) do
  begin
    if not AClassBases and (mBase.SymbolKind <> TIndexSymbolKind.InterfaceType) then
    begin
      Continue;
    end;
    mCandidate := mBase;
    if (AName <> '') and not FResolver.DeclaredMember(mBase, AName, mCandidate) then
    begin
      Continue;
    end;
    Result := DocOf(mCandidate, ADepth + 1);
    // Ohne eigene Doku dort weiter oben suchen.
    if Result.IsEmpty then
    begin
      Result := AncestorDoc(mCandidate, ADepth + 1);
    end;
    if not Result.IsEmpty then
    begin
      ASource := mCandidate;
      Exit;
    end;
  end;
end;

function TDocLoader.AncestorDoc(const ASymbol: TResolvedSymbol; ADepth: Integer): TXmlDoc;
var
  mOwner, mSource: TResolvedSymbol;
  mName: string;
begin
  Result := Default(TXmlDoc);
  if (ADepth > cMaxInheritDepth) or not OwnerOf(ASymbol, mOwner) then
  begin
    Exit;
  end;
  mName := '';
  if ASymbol.Container <> '' then
  begin
    mName := ASymbol.Name;
  end;
  Result := BaseDoc(mOwner, mName, True, ADepth, mSource);
end;

function TDocLoader.Resolve(const ASymbol: TResolvedSymbol; const ADoc: TXmlDoc;
  ADepth: Integer): TXmlDoc;
var
  mFromUnit: TUnitIndex;
  mTarget: TResolvedSymbol;
  mBase: TXmlDoc;
begin
  mBase := Default(TXmlDoc);
  if ADepth <= cMaxInheritDepth then
  begin
    if ADoc.InheritCref <> '' then
    begin
      if FResolver.DeclaringUnit(ASymbol, mFromUnit) and
        FResolver.LocateCref(mFromUnit, ASymbol.Container, ADoc.InheritCref, mTarget) then
      begin
        mBase := DocOf(mTarget, ADepth + 1);
      end;
    end
    else
    begin
      mBase := AncestorDoc(ASymbol, ADepth);
    end;
  end;
  Result := ADoc.Inherit(mBase);
end;

function TDocLoader.BodyDoc(const ASymbol: TResolvedSymbol): TXmlDoc;
var
  mText, mComment: string;
  mTree: TSyntaxTree;
  mLine: Integer;
begin
  // Der Rumpf steht in der Unit der Deklaration; ein Baum dient Kopf und Rumpfsuche.
  Result := Default(TXmlDoc);
  if (ASymbol.FileName = '') or not TreeOf(ASymbol.FileName, mText, mTree) then
  begin
    Exit;
  end;
  mComment := TBodyDoc.Find(mTree, mText, ASymbol.Container + '.' + ASymbol.Name,
    DeclParamTypes(mText, mTree.Tokens, ASymbol), mLine);
  if mComment = '' then
  begin
    Exit;
  end;
  Result := TXmlDoc.Parse(mComment);
  if Result.InheritDoc then
  begin
    Result := Resolve(ASymbol, Result, 0);
  end;
  Result.BodyFile := ASymbol.FileName;
  Result.BodyLine := mLine;
end;

function TDocLoader.WithBody(const ASymbol: TResolvedSymbol; const ADecl: TXmlDoc): TXmlDoc;
var
  mBody: TXmlDoc;
begin
  mBody := BodyDoc(ASymbol);
  if ADecl.IsEmpty then
  begin
    Exit(mBody);
  end;
  Result := ADecl.WithImplementationNote(mBody);
end;

function TDocLoader.Load(const ASymbol: TResolvedSymbol; const ALines: TArray<string>; ALine: Integer;
  AAtBody: Boolean): TXmlDoc;
var
  mAtBody: Boolean;
begin
  Result := TXmlDoc.Parse(TXmlDoc.CommentAbove(ALines, ALine));
  mAtBody := AAtBody and IsTypeMethod(ASymbol);
  if not (Result.InheritDoc or mAtBody) or not ASymbol.Found then
  begin
    Exit;
  end;
  // Erst inheritdoc der Deklaration auflösen, dann die Anmerkung vom Rumpf anhängen.
  if Result.InheritDoc then
  begin
    Result := Resolve(ASymbol, Result, 0);
  end;
  if mAtBody then
  begin
    Result := WithBody(ASymbol, Result);
  end;
end;

function TDocLoader.InheritedDoc(const AOwner: TResolvedSymbol; const AName: string; AClassBases: Boolean;
  out ASource: TResolvedSymbol): TXmlDoc;
begin
  Result := BaseDoc(AOwner, AName, AClassBases, 0, ASource);
end;

end.
