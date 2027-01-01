/// <summary>Hover (textDocument/hover): Deklaration und XML-Dokumentation des Symbols unter dem Cursor als Markdown
/// bzw. Klartext, dazu Direktiven und bedingte Symbole.</summary>
/// <remarks>Den Inhalt sammelt TLspHoverLookup (Lsp.Internals.Hover.Lookup), die
/// Darstellungen liefert THoverInfo (Lsp.Internals.Hover.Info): als Markdown
/// in contents, als Klartext für Clients ohne Markdown und strukturiert mit den
/// Fundorten der cref-Verweise in atlas.documentation.
///
/// Clients ohne Markdown (RAD Studio meldet hover.contentFormat ["plaintext"])
/// bekommen denselben Inhalt als Klartext (#175).
///
/// Für den Atlas-Tooltip (#588) kommen Art, Herkunft, Fundort, Typverweise in der
/// Deklaration und die Vererbungskette dazu (Lsp.Internals.HoverTypes). Ist die
/// Datei nicht geöffnet, liest der Hover sie selbst: So fragt das Plugin einen
/// angeklickten Typ über seinen Fundort ab.
///
/// In FieldByName('…'), FindField('…') und ParamByName('…') meldet der Hover
/// einen Namen, den die Datenmenge laut Formulardatei nicht kennt, als Hinweis
/// „Feld nicht gefunden in qryOrders“ (#461); keine Diagnose.
///
/// Begründungen (// WHY: …, #1123) des Symbols bzw. der Unit kommen aus dem
/// Index (TRationaleSelection.OfSymbol) und erscheinen nach der XMLDoc, gefiltert nach
/// hints.rationale und hints.rationaleMarkers; im Atlas-Tooltip als Abschnitte
/// "rationale" der strukturierten Doku mit anklickbaren ADR- und Issue-Verweisen.
///
/// Wird der Name neu zugewiesen (#712), nennt atlas.reassigned das Ziel
/// (locals, valueParams …), die Zahl der Zuweisungen und ihre Zeilen; das
/// Plugin zeigt das unter der Unterstreichung.
///
/// Über einem Unit-Namen (#1921) kommt der Inhalt der Unit dazu, ausgewählt nach
/// hints.unitContents (Lsp.Internals.Hover.UnitContents).
///
/// Über Routinen (Deklaration und Aufruf) nennt die Zeile „Wirkungen: …“ (#3928, hints.effects), ob die
/// Routine blockiert, auf die VCL zugreift oder Threads startet, mit Link zur ersten Stelle
/// (Atlas.Common.Semantics.EffectAnalysis); die Rümpfe hält FEffectCache über Anfragen hinweg.</remarks>
unit Lsp.Adapters.Hover;

interface

uses
  Atlas.Common.Semantics.Reassigned,
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.PublishedMembersCache,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.RaiseAnalysis,
  Lsp.Internals.ConditionalSymbols,
  Atlas.Common.Semantics.Rationale,
  Atlas.Common.Semantics.Contract,
  Lsp.Internals.Hover.Info,
  Lsp.Contract.Editor;

type
  /// <summary>Delphi-Version des Dokuments AUri (z. B. "23.0"); '' = unbekannt.</summary>
  THoverVersionProvider = reference to function(const AUri: string): string;
  /// <summary>Einstellungen der Begründungen für das Dokument AUri (#1123).</summary>
  THoverRationaleProvider = reference to function(const AUri: string): TRationaleOptions;
  /// <summary>Inhalt eines Hovers, siehe Lsp.Internals.Hover.Info.</summary>
  THoverInfo = Lsp.Internals.Hover.Info.THoverInfo;
  /// <summary>Namensauflösung, Index und Lesen anderer Dateien für InfoAt.</summary>
  THoverSource = Lsp.Internals.Hover.Info.THoverSource;

  TLspHover = class(TNoRefCountObject, INamespaceFeature)
  public const
    cMethod = 'textDocument/hover';
  private
    /// <summary>Quelle der Symbole je Datei (Projekt); nil = Vordefinitionen.</summary>
    FSourceOf: TPascalSourceFunc;
    FStore: IDocumentStore;
    FIndex: ISymbolIndex;
    FEnsureUnit: TEnsureUnitFunc;
    FReadText: TDocumentReadText;
    FNamespaces: TArray<string>;
    FVersionProvider: THoverVersionProvider;
    FSettingsFor: TLspSettingsFunc;
    FSymbolsFor: TConditionalContextFunc;
    FRationaleFor: THoverRationaleProvider;
    FMarkdown: Boolean;
    /// <summary>Rümpfe für „Kann auslösen“ (#2598) über Anfragen hinweg.</summary>
    FRaiseCache: TRaiseCache;
    /// <summary>Rümpfe für „Wirkungen“ (#3928) über Anfragen hinweg.</summary>
    FEffectCache: THoverEffectCache;
    /// <summary>published-Mitglieder je Klasse über Anfragen hinweg (VCL-Klassen kosten sonst je Hover rund 1 s).
    /// </summary>
    FMemberCache: TPublishedMembersCache;
    /// <summary>Beantwortet textDocument/hover (Arbeitsthread): Inhalt an der Position aus AParams; JSON-null, wenn das
    /// Dokument nicht offen ist oder nichts gefunden wird.</summary>
    function HandleHover(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
    /// <summary>Baum des geöffneten Dokuments AUri samt Text: geteilt (AShared) oder eigens geparst (AOwnTree, gibt der
    /// Aufrufer frei); nil für unbekannte Dokumente.</summary>
    function OpenTree(const AUri: string; const ACancellation: IPascalCancellation; out AText: string;
      out AShared: ISharedSyntaxTree; out AOwnTree: TSyntaxTree): TSyntaxTree;
    /// <summary>Antwort für APosition: zuerst Direktiven und bedingte Symbole, dann unbekannte Feld- und
    /// Parameternamen, sonst das Symbol; JSON-null ohne Inhalt.</summary>
    function AnswerAt(const AUri, AText: string; ATree: TSyntaxTree; const APosition: TTextPosition;
      const ACancellation: IJsonRpcCancellationToken): TJSONValue;
    /// <summary>Hover über einer Compiler-Direktive oder einem bedingten Symbol (#102) mit Zustand und Herkunft als
    /// Markdown; False an anderen Stellen.</summary>
    function DirectiveHover(const AUri, AText: string; ATree: TSyntaxTree; const APosition: TTextPosition;
      const ADelphiVersion: string; out AMarkdown: string): Boolean;
    /// <summary>Inhalt zum Symbol an APosition mit eigener Namensauflösung und den Hinweis-Einstellungen von
    /// AUri.</summary>
    function SymbolInfo(const AUri, AText: string; ATree: TSyntaxTree; const APosition: TTextPosition;
      const ADelphiVersion: string): THoverInfo;
    /// <summary>Wendet die Einstellungen von AUri auf AInfo an (published-Mitglieder, Begründungen usw.
    /// abschaltbar).</summary>
    procedure ApplySettings(const AUri: string; var AInfo: THoverInfo);
    /// <summary>Antwortobjekt: mit Markdown contents als MarkupContent und Teile für den Atlas-Tooltip, sonst Klartext
    /// ohne range wie DelphiLSP.</summary>
    function InfoAnswer(const AUri: string; const AInfo: THoverInfo): TJSONObject;
  private
    /// <summary>Unter TSharedNamespaces gelesen und ersetzt: Die Komposition setzt sie
    /// beim Laden eines Projekts, Anfragen lesen sie in Worker-Threads.</summary>
    function GetNamespaces: TArray<string>;
    /// <summary>Ersetzt die Namespaces unter TSharedNamespaces; laufende Anfragen behalten ihren gelesenen
    /// Stand.</summary>
    procedure SetNamespaces(const AValue: TArray<string>);
  public
    /// <summary>Hover über AStore und AIndex; AReadText liest andere Dateien, AEnsureUnit lädt fehlende Units nach.
    /// Antwortet zunächst mit Markdown.</summary>
    constructor Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc; const AIndex: ISymbolIndex;
      const AReadText: TDocumentReadText;
      const AEnsureUnit: TEnsureUnitFunc); overload;
    /// <summary>Wie oben mit AEnsureUnit = nil.</summary>
    constructor Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc; const AIndex: ISymbolIndex;
      const AReadText: TDocumentReadText); overload;
    destructor Destroy; override;
    /// <summary>Registriert textDocument/hover als nebenläufige Anfrage.</summary>
    procedure Attach(const ARegistrar: IJsonRpcRegistrar);
    /// <summary>Direktiven und Symbole mit Herkunft (#102): Schalter "directives" aus ASettingsFor, Symbole aus
    /// ADirectivesFor.</summary>
    procedure UseDirectives(const ASettingsFor: TLspSettingsFunc; const ADirectivesFor: TLspDirectiveSourceFunc);
    /// <summary>Hover-Inhalt an APosition; ATreeText ist der Text von ATree.</summary>
    class function InfoAt(const ASource: THoverSource; ATree: TSyntaxTree; const ATreeText, AFileName: string;
      const APosition: TTextPosition; const ADelphiVersion: string): THoverInfo; overload; static;
    /// <summary>Wie oben mit ADelphiVersion = ''.</summary>
    class function InfoAt(const ASource: THoverSource; ATree: TSyntaxTree; const ATreeText, AFileName: string;
      const APosition: TTextPosition): THoverInfo; overload; static;
    /// <summary>False, wenn der Client in initialize nur Klartext für Hover meldet.</summary>
    class function ClientSupportsMarkdown(const AInitializeParams: TJSONObject): Boolean; static;
    /// <summary>„Feld nicht gefunden in qryOrders“ (#461), wenn APosition im Namen eines FieldByName-, FindField-
    /// oder ParamByName-Aufrufs steht, die Formulardatei Namen für die Datenmenge kennt und dieser nicht dabei ist.
    /// </summary>
    class function DataNameHint(const AIndex: ISymbolIndex; const AText, AFileName: string;
      const APosition: TTextPosition;
      const AReadText: TDocumentReadText; out AHint: string): Boolean; static;
    /// <summary>Teile des Hovers für den Atlas-Tooltip (#442): Doku strukturiert in documentation (#654) und
    /// als Klartext in documentationText, Hinweis als Klartext.</summary>
    class function AtlasJson(const AInfo: THoverInfo): TJSONObject; static;
    /// <summary>Trägt in AInfo ein, ob der Name an APosition neu zugewiesen wird (#712).</summary>
    class procedure AddReassigned(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName, AText: string;
      const APosition: TTextPosition; var AInfo: THoverInfo); static;
    /// <summary>Ausschnitt der Neu-Zuweisung für ein Symbol der Art AKind (THoverInfo.Kind) in Zeile ALine: lokale
    /// Namen, Parameter und unbekannte Art nur aus der Routine an der Stelle, Felder über die ganze Datei.
    /// False: Die Art kann nicht neu zugewiesen werden (Typ, Routine, Konstante, Property).</summary>
    class function ReassignedScope(const AKind: string; ALine: Integer; out AScope: TReassignedScope): Boolean; static;
    /// <summary>Antwort als Markdown (Vorgabe) oder als Klartext.</summary>
    property Markdown: Boolean read FMarkdown write FMarkdown;
    /// <summary>Unit-Namespaces des Projekts (DCC_Namespace) für die Namensauflösung.</summary>
    property Namespaces: TArray<string> read GetNamespaces write SetNamespaces;
    /// <summary>Für den Release-Namen der DocWiki-Links; ohne Provider gilt die neueste Version.</summary>
    property VersionProvider: THoverVersionProvider read FVersionProvider write FVersionProvider;
    /// <summary>Anzeige von XMLDoc (#654) als atlas.xmlDoc; ohne Provider fehlt das Feld.</summary>
    property SettingsFor: TLspSettingsFunc read FSettingsFor write FSettingsFor;
    /// <summary>Symbole des Dokuments und Schalter directives.hover (#102); ohne Provider an, ohne Projekt.
    /// </summary>
    property SymbolsFor: TConditionalContextFunc read FSymbolsFor write FSymbolsFor;
    /// <summary>Begründungen (#1123); ohne Provider die Vorgaben ohne ADR-Ordner.</summary>
    property RationaleFor: THoverRationaleProvider read FRationaleFor write FRationaleFor;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.Diagnostics,
  Atlas.Common.Semantics.Namespaces,
  Atlas.Common.Documents.Uris,
  Atlas.Common.JsonRpc.Positions,
  Lsp.Internals.CompilerDirectives,
  Lsp.Internals.KeywordReference,
  Lsp.Internals.Hover.Lookup,
  Atlas.Common.Diagnostics.RequestScope,
  Atlas.Common.Semantics.RequestCancellation,
  Atlas.Common.Dfm.DataFieldNames,
  Lsp.Internals.Reassigned,
  Lsp.Internals.Hover.UnitContents,
  Lsp.Internals.DirectiveContexts,
  Lsp.Internals.Documentation,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Semantics.Hints.Settings;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  THoverText = (FieldsTextDocumentUriAndPosition, ParameterNotFoundIn, FieldNotFoundIn);

const
  cTexts: array[THoverText] of TAtlasText = (
    (De: 'Felder "textDocument.uri" und "position" fehlen in ';
     En: 'Fields "textDocument.uri" and "position" missing in '),
    (De: 'Parameter nicht gefunden in %s'; En: 'Parameter not found in %s'),
    (De: 'Feld nicht gefunden in %s'; En: 'Field not found in %s'));

{$SCOPEDENUMS OFF}

const
  cSectionBreak = #10#10'---'#10#10;

/// <summary>Antwort mit AMarkdown als Inhalt.</summary>
function MarkdownAnswer(const AMarkdown: string): TJSONObject;
var
  mContents: TJSONObject;
begin
  mContents := TJSONObject.Create;
  mContents.AddPair('kind', 'markdown');
  mContents.AddPair('value', AMarkdown);
  Result := TJSONObject.Create;
  Result.AddPair('contents', mContents);
end;

/// <summary>Bedingtes Symbol an APosition und Wert der Bedingung mit Teilwerten (#847), Bedingung zuerst.</summary>
function SymbolHover(const AText: string; const APosition: TTextPosition; const ASymbols: TConditionalContext;
  out AMarkdown: string): Boolean;
var
  mCondition: string;
begin
  Result := TConditionalSymbols.Hover(AText, APosition, ASymbols, AMarkdown);
  if TConditionalSymbols.ConditionHover(AText, APosition, ASymbols, mCondition) then
  begin
    if Result then
    begin
      AMarkdown := mCondition + cSectionBreak + AMarkdown;
    end
    else
    begin
      AMarkdown := mCondition;
    end;
    Result := True;
  end;
end;

/// <summary>Werte von textDocument.uri und position; Fehler der Anfrage, wenn eins fehlt.</summary>
procedure ReadParams(const AParams: TJSONValue; out AUri: string; out APosition: TTextPosition);
var
  mPosition: TJSONValue;
begin
  if not ((AParams is TJSONObject) and TJSONObject(AParams).TryGetValue<string>('textDocument.uri', AUri) and
    TJSONObject(AParams).TryGetValue<TJSONValue>('position', mPosition)) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
      cTexts[THoverText.FieldsTextDocumentUriAndPosition].Text + TLspHover.cMethod);
  end;
  APosition := TLspPositions.ReadPosition(mPosition);
end;

{ TLspHover }

constructor TLspHover.Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc;
  const AIndex: ISymbolIndex;
  const AReadText: TDocumentReadText; const AEnsureUnit: TEnsureUnitFunc);
begin
  inherited Create;
  FSourceOf := ASourceOf;
  FStore := AStore;
  FIndex := AIndex;
  FReadText := AReadText;
  FEnsureUnit := AEnsureUnit;
  FMarkdown := True;
  FRaiseCache := TRaiseCache.Create;
  FEffectCache := THoverEffectCache.Create;
  FMemberCache := TPublishedMembersCache.Create;
end;

constructor TLspHover.Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc;
  const AIndex: ISymbolIndex;
  const AReadText: TDocumentReadText);
begin
  Create(AStore, ASourceOf, AIndex, AReadText, nil);
end;

destructor TLspHover.Destroy;
begin
  FMemberCache.Free;
  FEffectCache.Free;
  FRaiseCache.Free;
  inherited Destroy;
end;

function TLspHover.GetNamespaces: TArray<string>;
begin
  Result := TSharedNamespaces.Read(FNamespaces);
end;

procedure TLspHover.SetNamespaces(const AValue: TArray<string>);
begin
  TSharedNamespaces.Write(FNamespaces, AValue);
end;

function TLspHover.HandleHover(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
var
  mCancellation: IPascalCancellation;
  mUri, mText: string;
  mPosition: TTextPosition;
  mTree, mOwnTree: TSyntaxTree;
  mShared: ISharedSyntaxTree;
begin
  ReadParams(AParams, mUri, mPosition);
  // Erst in einer Variablen halten: Bei Übergabe als const würde das Objekt nie freigegeben.
  mCancellation := TRequestCancellation.Create(ACancellation);
  mTree := OpenTree(mUri, mCancellation, mText, mShared, mOwnTree);
  if mTree = nil then
  begin
    TRequestDiagnostics.Reason('documentNotOpen');
    Exit(TJSONNull.Create);
  end;
  try
    Result := AnswerAt(mUri, mText, mTree, mPosition, ACancellation);
  finally
    mOwnTree.Free;
  end;
end;

function TLspHover.OpenTree(const AUri: string; const ACancellation: IPascalCancellation; out AText: string;
  out AShared: ISharedSyntaxTree; out AOwnTree: TSyntaxTree): TSyntaxTree;
var
  mDocument: ITextDocument;
  mWatch: TStopwatch;
begin
  Result := nil;
  AShared := nil;
  AOwnTree := nil;
  if FStore.TryGet(AUri, mDocument) then
  begin
    AText := mDocument.Text;
    // Wartet, wenn ein anderer Thread dieselbe Version gerade parst (#647).
    mWatch := TStopwatch.StartNew;
    AShared := TSyntaxTreeCache.Get(mDocument, FSourceOf, ACancellation);
    TRequestDiagnostics.Note('treeMs', Integer(mWatch.ElapsedMilliseconds));
    // Der Baum lebt, solange der Aufrufer AShared hält.
    Result := AShared.Tree;
  end
  // Nicht geöffnete Datei (Typ aus dem Atlas-Tooltip angeklickt, #588): selbst lesen.
  else if Assigned(FReadText) and FReadText(TDocumentUris.ToPath(AUri), AText) then
  begin
    AOwnTree := TSyntaxTreeCache.ParseFile(TDocumentUris.ToPath(AUri), AText, FSourceOf, ACancellation);
    Result := AOwnTree;
  end;
end;

function TLspHover.AnswerAt(const AUri, AText: string; ATree: TSyntaxTree; const APosition: TTextPosition;
  const ACancellation: IJsonRpcCancellationToken): TJSONValue;
var
  mDelphiVersion, mMarkdown: string;
  mInfo: THoverInfo;
begin
  TRequestDiagnostics.Note('syntaxErr', Length(ATree.Diagnostics));
  mDelphiVersion := '';
  if Assigned(FVersionProvider) then
  begin
    mDelphiVersion := FVersionProvider(AUri);
  end;
  ACancellation.ThrowIfCancellationRequested;
  // Direktiven und bedingte Symbole, dann unbekannte Feld- und Parameternamen (#461).
  if DirectiveHover(AUri, AText, ATree, APosition, mDelphiVersion, mMarkdown) or
    DataNameHint(FIndex, AText, TDocumentUris.ToPath(AUri), APosition, FReadText, mMarkdown) then
  begin
    Exit(MarkdownAnswer(mMarkdown));
  end;
  mInfo := SymbolInfo(AUri, AText, ATree, APosition, mDelphiVersion);
  if mInfo.Found then
  begin
    Result := InfoAnswer(AUri, mInfo);
  end
  // Seltene Schlüsselwörter und Direktiven (#187), wenn kein Symbol so heißt.
  else if TKeywordReference.HoverAt(AText, APosition, mDelphiVersion, mMarkdown) then
  begin
    Result := MarkdownAnswer(mMarkdown);
  end
  else
  begin
    TRequestDiagnostics.DefaultReason('noSymbol');
    Result := TJSONNull.Create;
  end;
end;

function TLspHover.DirectiveHover(const AUri, AText: string; ATree: TSyntaxTree; const APosition: TTextPosition;
  const ADelphiVersion: string; out AMarkdown: string): Boolean;
var
  mSymbols: TConditionalContext;
  mSymbol: string;
  mHasDirective: Boolean;
begin
  // Compiler-Direktiven wie {$R+} oder {$WARN …} und bedingte Symbole mit Zustand und Herkunft (#102).
  AMarkdown := '';
  mSymbols := TConditionalContext.Default;
  if Assigned(FSymbolsFor) then
  begin
    mSymbols := FSymbolsFor(AUri);
  end;
  Result := False;
  if not mSymbols.HoverEnabled then
  begin
    Exit;
  end;
  Result := SymbolHover(AText, APosition, mSymbols, mSymbol);
  mHasDirective := TCompilerDirectives.HoverAt(ATree, APosition, ADelphiVersion, AMarkdown);
  if Result and mHasDirective then
  begin
    AMarkdown := mSymbol + cSectionBreak + AMarkdown;
  end
  else if Result then
  begin
    AMarkdown := mSymbol;
  end;
  Result := Result or mHasDirective;
end;

function TLspHover.SymbolInfo(const AUri, AText: string; ATree: TSyntaxTree; const APosition: TTextPosition;
  const ADelphiVersion: string): THoverInfo;
var
  mResolver: TNameResolver;
  mSource: THoverSource;
  mHints: THintSettings;
begin
  mResolver := TNameResolver.Create(FIndex, FEnsureUnit);
  try
    mResolver.Namespaces := Namespaces;
    mSource := THoverSource.Create(mResolver, FIndex, FReadText);
    mSource.SourceOf := FSourceOf;
    if Assigned(FSettingsFor) then
    begin
      mHints := THintSettings.From(FSettingsFor(AUri));
      mSource.XmlDocAtBody := mHints.XmlDocAtBody;
      mSource.GenericBindings := mHints.GenericBindings;
      mSource.EventBindings := mHints.EventBindings;
      mSource.TypeMembers := mHints.TypeMembers;
      mSource.Raises := mHints.Raises;
      mSource.RaisesDepth := mHints.RaisesDepth;
      mSource.Effects := mHints.Effects;
    end;
    mSource.RaiseCache := FRaiseCache;
    mSource.EffectCache := FEffectCache;
    mSource.MemberCache := FMemberCache;
    Result := InfoAt(mSource, ATree, AText, TDocumentUris.ToPath(AUri),
      APosition, ADelphiVersion);
    // Wie oft der Name geschrieben wird, für die Unterstreichung im Plugin (#712).
    if Result.Found then
    begin
      AddReassigned(mResolver, ATree, TDocumentUris.ToPath(AUri), AText, APosition, Result);
    end;
  finally
    mResolver.Free;
  end;
  ApplySettings(AUri, Result);
end;

procedure TLspHover.ApplySettings(const AUri: string; var AInfo: THoverInfo);
var
  mRationale: TRationaleOptions;
  mHints: THintSettings;
begin
  mHints := THintSettings.Default;
  if Assigned(FSettingsFor) then
  begin
    mHints := THintSettings.From(FSettingsFor(AUri));
  end;
  // published-Mitglieder abschaltbar (hints.publishedMembers, #110).
  if not mHints.PublishedMembers then
  begin
    AInfo.Members := '';
    AInfo.PublishedItems := nil;
    AInfo.DefaultProperty := '';
  end;
  // Inhalt der Unit nach hints.unitContents (#1921).
  AInfo.UnitContents := TLspHoverUnitContents.Select(AInfo.UnitContents.Entries,
    TLspHoverUnitContents.ModeOf(mHints.UnitContents));
  // Begründungen nach hints.rationale, hints.rationaleMarkers und hints.adrFolder (#1123).
  mRationale := TRationaleOptions.Default;
  if Assigned(FRationaleFor) then
  begin
    mRationale := FRationaleFor(AUri);
  end;
  AInfo.Rationale := TRationaleSelection.Select(AInfo.Rationale, mRationale);
  if Length(AInfo.Rationale) > 0 then
  begin
    AInfo.AdrFiles := TRationaleSelection.AdrFiles(mRationale.AdrFolder);
  end;
end;

function TLspHover.InfoAnswer(const AUri: string; const AInfo: THoverInfo): TJSONObject;
var
  mAtlas: TJSONObject;
begin
  if FMarkdown then
  begin
    Result := MarkdownAnswer(AInfo.ToMarkdown);
  end
  else
  begin
    // Klartext als einfacher String und ohne "range", genau wie DelphiLSP
    // antwortet. RAD Studio zeigt den Hover benutzerdefinierter Server trotzdem
    // nicht als Tooltip an; dafür braucht es ein IDE-Plugin (#175).
    Result := TJSONObject.Create;
    Result.AddPair('contents', AInfo.ToPlainText);
  end;
  // Für den Atlas-Tooltip (#442, #588) die Teile einzeln; andere Clients ignorieren das Feld.
  mAtlas := AInfo.ToAtlasJson;
  if Assigned(FSettingsFor) then
  begin
    mAtlas.AddPair('xmlDoc', TLspDocumentation.HintsJson(THintSettings.From(FSettingsFor(AUri))));
  end;
  Result.AddPair('atlas', mAtlas);
end;

procedure TLspHover.UseDirectives(const ASettingsFor: TLspSettingsFunc;
  const ADirectivesFor: TLspDirectiveSourceFunc);
begin
  FSymbolsFor := TDirectiveContexts.ConditionalFor(ASettingsFor, ADirectivesFor);
end;

procedure TLspHover.Attach(const ARegistrar: IJsonRpcRegistrar);
begin
  ARegistrar.RegisterConcurrentRequest(cMethod, HandleHover);
end;

class function TLspHover.InfoAt(const ASource: THoverSource; ATree: TSyntaxTree; const ATreeText,
  AFileName: string; const APosition: TTextPosition; const ADelphiVersion: string): THoverInfo;
begin
  Result := TLspHoverLookup.InfoAt(ASource, ATree, ATreeText, AFileName, APosition, ADelphiVersion);
end;

class function TLspHover.InfoAt(const ASource: THoverSource; ATree: TSyntaxTree; const ATreeText,
  AFileName: string; const APosition: TTextPosition): THoverInfo;
begin
  Result := InfoAt(ASource, ATree, ATreeText, AFileName, APosition, '');
end;

class function TLspHover.ClientSupportsMarkdown(const AInitializeParams: TJSONObject): Boolean;
var
  mFormats: TJSONArray;
  mItem: TJSONValue;
begin
  // Ohne Angabe bleibt es bei Markdown, wie bisher.
  if (AInitializeParams = nil) or
    not AInitializeParams.TryGetValue<TJSONArray>('capabilities.textDocument.hover.contentFormat', mFormats) or
    (mFormats.Count = 0) then
  begin
    Exit(True);
  end;
  for mItem in mFormats do
  begin
    if SameText(mItem.Value, 'markdown') then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TLspHover.DataNameHint(const AIndex: ISymbolIndex; const AText, AFileName: string;
  const APosition: TTextPosition; const AReadText: TDocumentReadText; out AHint: string): Boolean;
var
  mLines: TArray<string>;
  mCall: TDataNameCall;
  mSql: string;
  mNames: TArray<TDataName>;
  mFound: Boolean;
begin
  AHint := '';
  Result := False;
  mLines := AText.Split([#10]);
  if (APosition.Line < 0) or (APosition.Line > High(mLines)) or not Assigned(AReadText) or
    not TDataFieldNames.CallAt(mLines[APosition.Line].TrimRight([#13]), APosition.Character, mCall) or
    (mCall.Content = '') then
  begin
    Exit;
  end;
  mNames := TDataFieldNames.Lookup(TDataLookupSource.Create(AText, AFileName, AIndex,
    function(const AName: string; out AContent: string): Boolean
    begin
      Result := AReadText(AName, AContent);
    end), mCall, mSql, mFound);
  // Ohne bekannte Namen (select * ohne Schema) lässt sich nichts sagen.
  if not mFound or (Length(mNames) = 0) or TDataFieldNames.Contains(mNames, mCall.Content) then
  begin
    Exit;
  end;
  if mCall.Kind = TDataNameKind.Param then
  begin
    AHint := cTexts[THoverText.ParameterNotFoundIn].Fmt([mCall.DisplayName]);
  end
  else
  begin
    AHint := cTexts[THoverText.FieldNotFoundIn].Fmt([mCall.DisplayName]);
  end;
  Result := True;
end;

class function TLspHover.AtlasJson(const AInfo: THoverInfo): TJSONObject;
begin
  Result := AInfo.ToAtlasJson;
end;

class function TLspHover.ReassignedScope(const AKind: string; ALine: Integer;
  out AScope: TReassignedScope): Boolean;
begin
  AScope := TReassignedScope.Whole;
  if AKind = 'field' then
  begin
    AScope.Targets := [TReassignedTarget.Fields];
    Exit(True);
  end;
  Result := (AKind = 'variable') or (AKind = '');
  if Result then
  begin
    // Lokale Namen und Parameter: nur Routinen, die in die Zeile reichen. Globale Variablen verfolgt die Analyse
    // nicht. Unbekannte Art (Default, nicht aufgelöste Namen) ebenso: Die ganze Datei kostete dort Sekunden.
    AScope.Targets := AScope.Targets - [TReassignedTarget.Fields];
    AScope.FirstLine := ALine;
    AScope.LastLine := ALine;
  end;
end;

class procedure TLspHover.AddReassigned(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName,
  AText: string; const APosition: TTextPosition; var AInfo: THoverInfo);
var
  mSymbol: TReassignedSymbol;
  mScope: TReassignedScope;
begin
  // Nur so viel rechnen, wie die Art des Symbols braucht: Die ganze Datei mit Namensauflösung kostete in großen
  // Units bei jedem Hover Sekunden.
  if not ReassignedScope(AInfo.Kind, APosition.Line, mScope) or
    not TReassigned.SymbolAt(TLspReassigned.Analyze(AResolver, ATree, AFileName, AText, mScope, nil), APosition,
    mSymbol) or not mSymbol.IsReassigned then
  begin
    Exit;
  end;
  AInfo.ReassignedTarget := TReassigned.cTargetNames[mSymbol.Target];
  AInfo.ReassignedWrites := mSymbol.WriteCount;
  AInfo.ReassignedLines := mSymbol.WriteLines;
end;

initialization
  TAtlasTextTables.Add('Lsp.Adapters.Hover', cTexts);

end.
