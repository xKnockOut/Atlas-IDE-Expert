/// <summary>Code-Vervollständigung (textDocument/completion, completionItem/resolve): Anfragen, Zwischenspeicher der
/// Dateien und die Benachrichtigungen des Plugins dazu.</summary>
/// <remarks>
/// Code-Vervollständigung (textDocument/completion), Grundstufe:
///   - nach "A.B." die Mitglieder des Typs von A.B samt geerbter, bei Units deren interface-Symbole,
///   - in uses die bekannten Units,
///   - sonst alle sichtbaren Namen (lokal, eigene Klasse, eigene Unit, Units aus uses).
/// Ausgewählt wird unscharf (#229, TFuzzyMatch: Teilfolgen, Kürzel, Wortanfänge) oder mit
/// completion.matching = prefix nur nach dem Anfang. Unscharf sortiert die Punktzahl,
/// bei Gleichstand der nächste Gültigkeitsbereich; isIncomplete lässt den Editor bei
/// jedem Tastendruck neu fragen, filterText verhindert, dass er Treffer verwirft.
/// Ab zwei getippten Zeichen kommen Symbole aus noch nicht eingebundenen Units dazu (#180),
/// Projekt-Units vor Bibliotheken; additionalTextEdits trägt die Unit beim Annehmen ins uses ein.
/// Typauflösung mit Überladungen, Generics, Class Helpern, with, var X := … und Sichtbarkeit liefert der
/// NameResolver (#263); private und strict private fremder Klassen bzw. Units und protected außerhalb von
/// Nachfahren erscheinen nicht.
///
/// Kontexte ohne Typauflösung (#31):
///   - nach "inherited " nur Methoden und Konstruktoren der Vorfahren,
///   - nach "class(", "is", "is not", "as" und nach ":" in Deklarationen (auch inline var) nur Typen,
///   - in "property Name: T read/write " nur Felder und Methoden mit passender Signatur (Quelle
///     Editing.Internals.Completion.Properties an TCompletionSlot.PropertyAccess),
///   - nach "override " im Klassenrumpf die überschreibbaren Methoden der Vorfahren (OverrideItems),
///   - Schlüsselwörter passend zur Stelle (Anweisung, Deklaration, Klassenrumpf), sobald etwas getippt ist.
/// In Kommentaren und Strings (auch mehrzeiligen ''' ab Delphi 12) wird nichts vorgeschlagen.
///
/// Geschwindigkeit (#616): Ist schon etwas getippt, baut der Resolver nur Kandidaten, deren Name passt
/// (NameFilter). isIncomplete kommt nur, wenn die Liste wirklich unvollständig ist (gekürzt, oder Importe
/// fehlen noch, weil zu wenig getippt ist); sonst filtert der Editor selbst weiter. Schickt der Client einen
/// partialResultToken, kommen die Einträge gestaffelt: eigener Gültigkeitsbereich, Units aus uses, zuletzt
/// Importe aus nicht eingebundenen Units ($/progress mit CompletionItem[], der Rest in der Antwort).
///
/// Postfix-Vorlagen (#188): Hinter "Ausdruck." kommen nach den Mitgliedern Kürzel wie for, tryf,
/// ifa und fmt, die den Ausdruck ersetzen (textEdit ab Ausdrucksbeginn, filterText "Ausdruck.Kürzel"),
/// sofern der Typ bekannt ist und passt.
///
/// Die Fälle der Anfrage stehen in Lsp.Internals.Completion.Cases, die allgemeine Liste in
/// Lsp.Internals.Completion.Lists, Rückrufe und Schalter in Lsp.Internals.Completion.Hooks.</remarks>
unit Lsp.Adapters.Completion;

interface

{$SCOPEDENUMS ON}

uses
  System.JSON,
  System.Diagnostics,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Lsp.Internals.FormCache,
  Atlas.Common.Completion.Request,
  Atlas.Common.Completion.Answer,
  Lsp.Internals.CompletionCollector,
  Lsp.Internals.Completion.Names,
  Lsp.Internals.Completion.Postfix,
  Lsp.Internals.Completion.Hooks,
  Lsp.Internals.Completion.Cases,
  Lsp.Contract.Editor,
  Atlas.Common.Completion.Contract;

type
  // Typen der Teil-Units der Vervollständigung; hier weiter unter ihrem Namen, damit Aufrufer ohne Änderung
  // übersetzen. Die gemeinsamen Werte (Eintrag, Kontext, Anfrage) stehen in Atlas.Common.Completion.
  TPostfixOptions = Lsp.Internals.Completion.Postfix.TPostfixOptions;
  TCompletionNamingFunc = Lsp.Internals.Completion.Names.TCompletionNamingFunc;
  TCompletionNotifyProc = Lsp.Internals.Completion.Hooks.TCompletionNotifyProc;
  TCompletionLogProc = Lsp.Internals.Completion.Hooks.TCompletionLogProc;
  TCompletionHooks = Lsp.Internals.Completion.Hooks.TCompletionHooks;
  TCompletionSettingsFunc = Lsp.Internals.Completion.Hooks.TCompletionSettingsFunc;
  TCompletionEnabledFunc = Lsp.Internals.Completion.Hooks.TCompletionEnabledFunc;
  TCompletionIdeTypesFunc = Lsp.Internals.Completion.Hooks.TCompletionIdeTypesFunc;
  TCompletionUnitFilesFunc = Lsp.Internals.Completion.Hooks.TCompletionUnitFilesFunc;
  TCompletionLibraryNamesFunc = Lsp.Internals.Completion.Hooks.TCompletionLibraryNamesFunc;

  TLspCompletion = class(TNoRefCountObject, IJsonRpcFeature)
  public const
    cMethod = 'textDocument/completion';
    cResolveMethod = 'completionItem/resolve';
    /// <summary>Eigene Postfix-Vorlagen vom Plugin (#188).</summary>
    cPostfixTemplatesMethod = 'atlas/postfixTemplates';
    cMaxItems = cCompletionMaxItems;
    /// <summary>Höchstzahl der Vorschläge aus nicht eingebundenen Units.</summary>
    cMaxImportItems = cCompletionMaxImportItems;
  private
    FStore: IDocumentStore;
    FIndex: ISymbolIndex;
    FEnsureUnit: TEnsureUnitFunc;
    FHooks: TCompletionHooks;
    // Zuletzt für completionItem/resolve gelesene Datei (#616): Beim Blättern in der Liste fragt Atlas oft
    // nacheinander Symbole derselben großen Bibliotheks-Unit nach.
    FCacheLock: TObject;
    FCacheFile: string;
    FCacheStamp: TDateTime;
    FCacheText: string;
    // Auszüge der Formulardateien; eigene Sperre.
    FForms: TFormSnapshotCache;
    // Fälle von textDocument/completion in fester Reihenfolge: ohne und mit Syntaxbaum.
    FTextCases: TArray<TCompletionCase>;
    FTreeCases: TArray<TCompletionCase>;
    // Quellen anderer Features an ihren Stellen in den Fällen; angemeldet von der Komposition.
    FSources: TCompletionSources;
    /// <summary>Übernimmt die eigenen Postfix-Vorlagen aus der Benachrichtigung des Plugins (#188) und ersetzt die
    /// bisherigen.</summary>
    procedure HandlePostfixTemplates(const AParams: TJSONValue);
    /// <summary>Text von AFileName: geöffnete Dokumente im Stand des Editors, sonst der Zwischenspeicher, solange die
    /// Datei unverändert ist; False, wenn nicht lesbar.</summary>
    function ReadCached(const AFileName: string; out AText: string): Boolean;
    /// <summary>Beantwortet textDocument/completion (Arbeitsthread): Vorschlagsliste an der Position aus AParams;
    /// JSON-null für unbekannte Dokumente.</summary>
    function Handle(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
    /// <summary>Antwort für ADocument an APosition; AParams (darf nil sein) liefert Auslöser und
    /// partialResultToken.</summary>
    function CompleteDocument(const ADocument: ITextDocument; const AUri: string; const APosition: TTextPosition;
      const AParams: TJSONObject; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
    /// <summary>Antwort im Aufbau mit Formularen, Rückrufen und partialResultToken aus AParams (darf nil sein).
    /// </summary>
    function NewAnswer(const AParams: TJSONObject; const ACancellation: IJsonRpcCancellationToken):
      TLspCompletionAnswer;
    /// <summary>Die Fälle mit Baum und Resolver und die Liste daraus; ARequest hat den Baum schon.</summary>
    function TreeAnswer(ARequest: TCompletionRequest; AAnswer: TLspCompletionAnswer;
      const AWatch: TStopwatch): TJSONValue;
    /// <summary>Beantwortet completionItem/resolve: ergänzt den Eintrag aus AParams um Details und Dokumentation aus
    /// seinem data-Feld.</summary>
    function HandleResolve(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
  public
    /// <summary>Vervollständigung über AStore und AIndex; AEnsureUnit lädt fehlende Units nach. Legt die Rückrufe
    /// (Hooks) an und gibt sie im Destruktor frei.</summary>
    constructor Create(const AStore: IDocumentStore; const AIndex: ISymbolIndex;
      const AEnsureUnit: TEnsureUnitFunc); overload;
    /// <summary>Wie oben mit AEnsureUnit = nil.</summary>
    constructor Create(const AStore: IDocumentStore; const AIndex: ISymbolIndex); overload;
    destructor Destroy; override;
    /// <summary>Registriert textDocument/completion, completionItem/resolve und die Benachrichtigungen des Plugins am
    /// Dispatcher.</summary>
    procedure Attach(const ARegistrar: IJsonRpcRegistrar);
    /// <summary>Direktiven und Symbole mit Herkunft (#102): Schalter "directives" aus ASettingsFor, Symbole aus
    /// ADirectivesFor.</summary>
    procedure UseDirectives(const ASettingsFor: TLspSettingsFunc; const ADirectivesFor: TLspDirectiveSourceFunc);
    /// <summary>CompletionList für eine Momentaufnahme außerhalb des Dokumentspeichers, etwa mit eingefügtem
    /// Ausdruck (#538); ohne Auslöser und ohne Staffelung.</summary>
    function Complete(const ADocument: ITextDocument; const AUri: string; const APosition: TTextPosition;
      const ACancellation: IJsonRpcCancellationToken): TJSONValue;
    /// <summary>Complete als Rückruf, für Ausdrücke in den Debug-Dialogen (#538). Gilt, solange das Objekt
    /// lebt.</summary>
    function CompleteFunc: TLspCompletionFunc;
    /// <summary>Fehlende Interface-Methoden der Klasse an APosition in AText als Einträge, alle auf einmal (#466,
    /// „Interface implementieren“ im Erzeugen-Menü), mit Namespaces, Dateien lesen und Einstellungen der Hooks.
    /// False ohne Index oder ohne fehlende Methoden.</summary>
    function InterfaceItemsAt(const AUri, AText: string; const APosition: TTextPosition;
      out AItems: TArray<TCompletionItem>): Boolean;
    /// <summary>completionProvider mit den Auslösern Punkt, $ und /.</summary>
    class function Capability: TJSONObject; static;
    /// <summary>Meldet der Client textDocument.completion.completionItem.snippetSupport?</summary>
    class function ClientSupportsSnippets(const AInitializeParams: TJSONObject): Boolean; static;
    /// <summary>Zeigt der Client Markdown in documentation (documentationFormat, #31)?</summary>
    class function ClientPrefersMarkdown(const AInitializeParams: TJSONObject): Boolean; static;
    /// <summary>Präfix der Namensvorschläge für AKind (#452), aus den Namen in AIndex.</summary>
    class function NamingPrefix(const AIndex: ISymbolIndex; AKind: TNamingKind): string; static;
    /// <summary>CompletionList des LSP. Der Aufrufer übernimmt das Objekt.</summary>
    class function ToJson(const AItems: TCompletionItems): TJSONObject; overload; static;
    /// <summary>CompletionItem[]; AFirstSort: sortText des ersten Eintrags (bei Teilergebnissen fortlaufend).</summary>
    class function ToJson(const AItems: TArray<TCompletionItem>; AFirstSort: Integer): TJSONArray; overload; static;
    /// <summary>Rückrufe und Schalter, die die Komposition setzt (Einstellungen je Dokument, Lesen, Melden,
    /// Namensräume, eigene Postfix-Vorlagen).</summary>
    property Hooks: TCompletionHooks read FHooks;
    /// <summary>Quellen anderer Features (etwa Editing); die Komposition meldet sie vor der ersten Anfrage an.
    /// </summary>
    property Sources: TCompletionSources read FSources;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Lsp.Internals.Completion.Forms,
  System.SysUtils,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Projects.Contract.UnitLookup,
  Atlas.Common.JsonRpc.Positions,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Pascal.SyntaxTree,
  Lsp.Internals.Completion.Declarations,
  Lsp.Internals.Documentation,
  Lsp.Internals.CompletionJson,
  Lsp.Internals.CompletionSyntax,
  Atlas.Common.Semantics.RequestCancellation,
  Lsp.Internals.Completion.Details,
  Lsp.Internals.Completion.HiddenMembers,
  Lsp.Internals.DirectiveContexts,
  Atlas.Common.Diagnostics.RequestScope,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Json,
  Atlas.Common.Completion.Settings,
  Atlas.Text.PathKeys,
  Atlas.Common.Semantics.Hints.Settings;

type
  /// <summary>Texte der Vervollständigung in beiden Sprachen (#1458).</summary>
  TCompletionText = (MissingPosition, MissingItem, Timing);

const
  cTexts: array[TCompletionText] of TAtlasText = (
    (De: 'Felder "textDocument.uri" und "position" fehlen'; En: 'Fields "textDocument.uri" and "position" missing'),
    (De: 'CompletionItem fehlt in '; En: 'CompletionItem missing in '),
    (De: 'completion: %d Einträge (%d vorab), unvollständig %s, Baum %d ms, gesamt %d ms';
     En: 'completion: %d items (%d in advance), incomplete %s, tree %d ms, total %d ms'));

/// <summary>Gebundene Typparameter (#450) aus data.bindings von AData.</summary>
function BindingsOf(AData: TJSONObject): TArray<string>;
begin
  Result := TJsonRead.Strings(AData, 'bindings');
end;

/// <summary>Datei und Position aus data von AItem; False ohne.</summary>
function SymbolOf(AItem: TJSONObject; out AData: TJSONObject; out AFileName: string;
  out APosition: TTextPosition): Boolean;
begin
  AData := nil;
  APosition := TTextPosition.Create(0, 0);
  Result := AItem.GetValue('data') is TJSONObject;
  if Result then
  begin
    AData := TJSONObject(AItem.GetValue('data'));
    Result := AData.TryGetValue<string>('file', AFileName) and AData.TryGetValue<Integer>('line', APosition.Line)
      and AData.TryGetValue<Integer>('character', APosition.Character);
  end;
end;

/// <summary>Unit-Dateien des Dokuments AUri über AUnitFilesFor (#4019), erst im uses-Abschnitt abgefragt; nil ohne
/// Rückruf.</summary>
function UnitFilesOf(const AUnitFilesFor: TCompletionUnitFilesFunc; const AUri: string): TUnitFilesFunc;
begin
  Result := nil;
  if Assigned(AUnitFilesFor) then
  begin
    Result :=
      function: TArray<TUnitFileEntry>
      begin
        Result := AUnitFilesFor(AUri);
      end;
  end;
end;

/// <summary>Namensindex der Bibliothek zum Dokument AUri über ALibraryNamesFor (#4020), erst bei den
/// Import-Vorschlägen abgefragt; nil ohne Rückruf.</summary>
function LibraryNamesOf(const ALibraryNamesFor: TCompletionLibraryNamesFunc; const AUri: string): TLibraryNamesFunc;
begin
  Result := nil;
  if Assigned(ALibraryNamesFor) then
  begin
    Result :=
      function: TLibraryNames
      begin
        Result := ALibraryNamesFor(AUri);
      end;
  end;
end;

{ TLspCompletion }

constructor TLspCompletion.Create(const AStore: IDocumentStore; const AIndex: ISymbolIndex;
  const AEnsureUnit: TEnsureUnitFunc);
begin
  inherited Create;
  FStore := AStore;
  FIndex := AIndex;
  FEnsureUnit := AEnsureUnit;
  FHooks := TCompletionHooks.Create;
  FCacheLock := TObject.Create;
  FForms := TFormSnapshotCache.Create;
  FTextCases := TCompletionCases.TextCases;
  FTreeCases := TCompletionCases.TreeCases;
  FSources := TCompletionSources.Create;
end;

constructor TLspCompletion.Create(const AStore: IDocumentStore; const AIndex: ISymbolIndex);
begin
  Create(AStore, AIndex, nil);
end;

destructor TLspCompletion.Destroy;
begin
  FSources.Free;
  FForms.Free;
  FCacheLock.Free;
  FHooks.Free;
  inherited;
end;

procedure TLspCompletion.HandlePostfixTemplates(const AParams: TJSONValue);
begin
  FHooks.SetCustomPostfix(TCompletionPostfix.ParseTemplates(AParams));
end;

function TLspCompletion.ReadCached(const AFileName: string; out AText: string): Boolean;
var
  mDocument: ITextDocument;
  mStamp: TDateTime;
begin
  // Geöffnete Dateien immer im Stand des Editors; sonst gilt der Zwischenspeicher, solange die Datei
  // unverändert ist.
  if ((FStore <> nil) and FStore.TryGet(TDocumentUris.FromPath(AFileName), mDocument)) or
    not FileAge(AFileName, mStamp) then
  begin
    Exit(FHooks.ReadText(AFileName, AText));
  end;
  System.TMonitor.Enter(FCacheLock);
  try
    if TPathKeys.Same(FCacheFile, AFileName) and (FCacheStamp = mStamp) then
    begin
      AText := FCacheText;
      Exit(True);
    end;
  finally
    System.TMonitor.Exit(FCacheLock);
  end;
  Result := FHooks.ReadText(AFileName, AText);
  if Result then
  begin
    System.TMonitor.Enter(FCacheLock);
    try
      FCacheFile := AFileName;
      FCacheStamp := mStamp;
      FCacheText := AText;
    finally
      System.TMonitor.Exit(FCacheLock);
    end;
  end;
end;

function TLspCompletion.Handle(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
var
  mUri: string;
  mPosition: TJSONValue;
  mDocument: ITextDocument;
begin
  if not ((AParams is TJSONObject) and TJSONObject(AParams).TryGetValue<string>('textDocument.uri', mUri) and
    TJSONObject(AParams).TryGetValue<TJSONValue>('position', mPosition)) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TCompletionText.MissingPosition].Text);
  end;
  if not FStore.TryGet(mUri, mDocument) then
  begin
    TRequestDiagnostics.Reason('documentNotOpen');
    Exit(TJSONNull.Create);
  end;
  Result := CompleteDocument(mDocument, mUri, TLspPositions.ReadPosition(mPosition), TJSONObject(AParams),
    ACancellation);
end;

function TLspCompletion.CompleteDocument(const ADocument: ITextDocument; const AUri: string;
  const APosition: TTextPosition; const AParams: TJSONObject; const ACancellation: IJsonRpcCancellationToken):
  TJSONValue;
var
  mWatch: TStopwatch;
  mCancellation: IPascalCancellation;
  mTrigger: string;
  mRequest: TCompletionRequest;
  mAnswer: TLspCompletionAnswer;
  mShared: ISharedSyntaxTree;
begin
  mWatch := TStopwatch.StartNew;
  mCancellation := TRequestCancellation.Create(ACancellation);
  // Eine Anfrage für alle Fälle: Text, Datei, Position und was je Dokument gilt.
  mRequest := TCompletionRequest.Create(ADocument, TDocumentUris.ToPath(AUri), APosition);
  mAnswer := NewAnswer(AParams, ACancellation);
  try
    mRequest.Uri := AUri;
    mRequest.Index := FIndex;
    mRequest.ReadText := FHooks.ReadText;
    mRequest.SnippetSupport := FHooks.SnippetSupport;
    if Assigned(FHooks.IdeTypesFor) then
    begin
      mRequest.IdeTypes := FHooks.IdeTypesFor();
    end;
    mRequest.UnitFiles := UnitFilesOf(FHooks.UnitFilesFor, AUri);
    mRequest.LibraryNames := LibraryNamesOf(FHooks.LibraryNamesFor, AUri);
    mTrigger := '';
    if AParams <> nil then
    begin
      AParams.TryGetValue<string>('context.triggerCharacter', mTrigger);
    end;
    mRequest.Trigger := mTrigger;
    if TCompletionCases.Run(FTextCases, mRequest, mAnswer) then
    begin
      Exit(ToJson(mAnswer.Exclusive));
    end;
    mShared := TSyntaxTreeCache.Get(ADocument, mCancellation);
    mRequest.Tree := mShared.Tree;
    ACancellation.ThrowIfCancellationRequested;
    Result := TreeAnswer(mRequest, mAnswer, mWatch);
  finally
    mAnswer.Free;
    mRequest.Free;
  end;
end;

function TLspCompletion.NewAnswer(const AParams: TJSONObject; const ACancellation: IJsonRpcCancellationToken):
  TLspCompletionAnswer;
begin
  Result := TLspCompletionAnswer.Create;
  Result.Hooks := FHooks;
  Result.Sources := FSources;
  Result.Cancellation := ACancellation;
  // Formulare über den Zwischenspeicher der Instanz.
  Result.Forms := TCompletionForms.Cached(FStore, FHooks.ReadText, FForms);
  if Assigned(FHooks.Notify) and (AParams <> nil) and (AParams.GetValue('partialResultToken') is TJSONString) then
  begin
    Result.Token := TJSONString(AParams.GetValue('partialResultToken')).Value;
  end;
end;

/// <summary>hints.xmlDocAtBody (#2426) für AFileName; ohne Einstellungen die Vorgabe.</summary>
function XmlDocAtBodyOf(AHooks: TCompletionHooks; const AFileName: string): Boolean;
begin
  Result := THintSettings.Default.XmlDocAtBody;
  if Assigned(AHooks.ServerSettingsFor) then
  begin
    Result := THintSettings.From(AHooks.ServerSettingsFor(TDocumentUris.FromPath(AFileName))).XmlDocAtBody;
  end;
end;

function TLspCompletion.TreeAnswer(ARequest: TCompletionRequest; AAnswer: TLspCompletionAnswer;
  const AWatch: TStopwatch): TJSONValue;
var
  mParseMs: Int64;
  mResolver: TNameResolver;
  mItems: TArray<TCompletionItem>;
  mCount: Integer;
begin
  mParseMs := AWatch.ElapsedMilliseconds;
  TRequestDiagnostics.Note('treeMs', Integer(mParseMs));
  TRequestDiagnostics.Note('syntaxErr', Length(ARequest.Tree.Diagnostics));
  mResolver := TNameResolver.Create(FIndex, FEnsureUnit);
  try
    ARequest.Namespaces := FHooks.Namespaces;
    mResolver.Namespaces := ARequest.Namespaces;
    ARequest.Resolver := mResolver;
    // Den Baum einmal auswerten für alle Teile der Anfrage.
    mResolver.PinTree(ARequest.Tree, ARequest.FileName);
    try
      ARequest.Settings := FHooks.SettingsOf(ARequest.Uri);
      ARequest.Matching := FHooks.MatchingOf(ARequest.Uri);
      ARequest.XmlDocAtBody := XmlDocAtBodyOf(FHooks, ARequest.FileName);
      if TCompletionCases.Run(FTreeCases, ARequest, AAnswer) then
      begin
        Exit(ToJson(AAnswer.Exclusive));
      end;
      // Hinweise oben, die vorab gesendeten Einträge nur ohne Staffelung in der Antwort.
      mItems := AAnswer.Hints;
      if AAnswer.Token = '' then
      begin
        mItems := mItems + AAnswer.Prefetched;
      end;
      mItems := mItems + AAnswer.Body + AAnswer.Tail;
      // Vorab als $/progress gesendete Einträge zählen mit (#616).
      mCount := AAnswer.SentCount + Length(mItems);
      Result := CompletionListToJson(mItems, AAnswer.Incomplete, AAnswer.SentCount);
      // Passende, nur wegen der Sichtbarkeit fehlende Mitglieder (#2108) als Zusatz zur Liste.
      TCompletionHiddenMembers.WriteJson(Result as TJSONObject, AAnswer.Hidden);
      // Hinweis bei unvollständigem Code (#457): Syntaxfehler vor dem Cursor in der aktuellen Routine.
      if ARequest.Settings.SyntaxNotice then
      begin
        TCompletionSyntax.WriteJson(Result as TJSONObject, TCompletionSyntax.Assess(ARequest.Tree, ARequest.Text,
          ARequest.Position, mCount));
      end;
    finally
      mResolver.UnpinTree;
    end;
  finally
    mResolver.Free;
  end;
  TRequestDiagnostics.ResultCount(mCount);
  if mCount = 0 then
  begin
    TRequestDiagnostics.DefaultReason('noCandidates');
  end;
  if Assigned(FHooks.Log) then
  begin
    FHooks.Log(Format(cTexts[TCompletionText.Timing].Text, [mCount, AAnswer.SentCount,
      BoolToStr(AAnswer.Incomplete, True), mParseMs, AWatch.ElapsedMilliseconds]));
  end;
end;

function TLspCompletion.HandleResolve(const AParams: TJSONValue;
  const ACancellation: IJsonRpcCancellationToken): TJSONValue;
var
  mItem, mData, mDetails: TJSONObject;
  mDocumentation: TJSONValue;
  mFileName, mText: string;
  mPosition: TTextPosition;
begin
  if not (AParams is TJSONObject) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TCompletionText.MissingItem].Text +
      cResolveMethod);
  end;
  // Antwort ist der Eintrag selbst, ergänzt um Details; ohne data unverändert.
  mItem := TJSONObject(AParams.Clone);
  Result := mItem;
  // Anlege-Einträge (#3567): Die Vorschau der neuen Deklaration steht schon in data.
  if (mItem.GetValue('data') is TJSONObject) and
    TCompletionDetails.FromPreview(TJSONObject(mItem.GetValue('data')), mDetails) then
  begin
    mItem.RemovePair('detail').Free;
    mItem.AddPair('detail', mDetails.GetValue<string>('declaration'));
    TJSONObject(mItem.GetValue('data')).AddPair('atlas', mDetails);
    Exit;
  end;
  if not Assigned(FHooks.ReadText) or not SymbolOf(mItem, mData, mFileName, mPosition) or
    not ReadCached(mFileName, mText) then
  begin
    Exit;
  end;
  mDetails := TCompletionDetails.Details(FIndex, mFileName, mText, mPosition, ReadCached,
    XmlDocAtBodyOf(FHooks, mFileName));
  // Gebundene Typparameter (#450): "procedure Add(const Value: T)" wird zu "... Value: TKunde)".
  TCompletionDetails.Bind(mDetails, BindingsOf(mData));
  // Für Atlas (Detailpanel) strukturiert in data.atlas; für andere Clients detail und documentation.
  if mDetails.TryGetValue<string>('declaration', mText) then
  begin
    mItem.RemovePair('detail').Free;
    mItem.AddPair('detail', mText);
  end;
  // Doku als Klartext oder Markdown, je nach documentationFormat des Clients (#31).
  mDocumentation := TCompletionDetails.ResolveDocumentation(mDetails, FHooks.DocumentationMarkdown);
  if mDocumentation <> nil then
  begin
    mItem.AddPair('documentation', mDocumentation);
  end;
  mDetails.RemovePair('documentationMarkdown').Free;
  if Assigned(FHooks.ServerSettingsFor) then
  begin
    mDetails.AddPair('xmlDoc', TLspDocumentation.HintsJson(THintSettings.From(
      FHooks.ServerSettingsFor(TDocumentUris.FromPath(mFileName)))));
  end;
  mData.AddPair('atlas', mDetails);
end;

procedure TLspCompletion.UseDirectives(const ASettingsFor: TLspSettingsFunc;
  const ADirectivesFor: TLspDirectiveSourceFunc);
begin
  FHooks.SymbolsFor := TDirectiveContexts.ConditionalFor(ASettingsFor, ADirectivesFor);
end;

procedure TLspCompletion.Attach(const ARegistrar: IJsonRpcRegistrar);
begin
  ARegistrar.RegisterConcurrentRequest(cMethod, Handle);
  ARegistrar.RegisterConcurrentRequest(cResolveMethod, HandleResolve);
  ARegistrar.RegisterNotification(cPostfixTemplatesMethod, HandlePostfixTemplates);
end;

function TLspCompletion.CompleteFunc: TLspCompletionFunc;
begin
  Result := Complete;
end;

function TLspCompletion.InterfaceItemsAt(const AUri, AText: string; const APosition: TTextPosition;
  out AItems: TArray<TCompletionItem>): Boolean;
var
  mTree: TSyntaxTree;
  mResolver: TNameResolver;
  mSettings: TCompletionSettings;
  mBatch: Boolean;
  mRequest: TCompletionRequest;
begin
  AItems := nil;
  if FIndex = nil then
  begin
    Exit(False);
  end;
  mSettings := TCompletionSettings.Default;
  if Assigned(FHooks.SettingsFor) then
  begin
    mSettings := FHooks.SettingsFor(AUri);
  end;
  // Über den Cache: TSyntaxTreeCacheTests.NoParserCallsOutsideCache.
  mTree := TSyntaxTreeCache.ParseFile(TDocumentUris.ToPath(AUri), AText);
  mResolver := nil;
  mRequest := nil;
  try
    mResolver := TNameResolver.Create(FIndex);
    mResolver.Namespaces := FHooks.Namespaces;
    mRequest := TCompletionRequest.Create(AText, TDocumentUris.ToPath(AUri), APosition);
    mRequest.Tree := mTree;
    mRequest.Resolver := mResolver;
    mRequest.ReadText := FHooks.ReadText;
    mRequest.Settings := mSettings;
    Result := TCompletionDeclarations.InterfaceItems(mRequest, AItems, mBatch) and mBatch;
  finally
    mRequest.Free;
    mResolver.Free;
    mTree.Free;
  end;
  if not Result then
  begin
    AItems := nil;
  end;
end;

function TLspCompletion.Complete(const ADocument: ITextDocument; const AUri: string; const APosition: TTextPosition;
  const ACancellation: IJsonRpcCancellationToken): TJSONValue;
begin
  Result := CompleteDocument(ADocument, AUri, APosition, nil, ACancellation);
end;

class function TLspCompletion.Capability: TJSONObject;
var
  mTriggers: TJSONArray;
begin
  mTriggers := TJSONArray.Create;
  mTriggers.Add('.');
  // {$ startet die Vervollständigung von Direktiven (#102).
  mTriggers.Add('$');
  // "/" am Zeilenanfang listet die Schnellbefehle (#293).
  mTriggers.Add('/');
  Result := TJSONObject.Create;
  Result.AddPair('triggerCharacters', mTriggers);
  // Details für das Detailpanel von Atlas erst für den gewählten Eintrag (#405, #424).
  Result.AddPair('resolveProvider', TJSONBool.Create(True));
end;

class function TLspCompletion.ClientPrefersMarkdown(const AInitializeParams: TJSONObject): Boolean;
begin
  Result := TCompletionDetails.ClientPrefersMarkdown(AInitializeParams);
end;

class function TLspCompletion.NamingPrefix(const AIndex: ISymbolIndex; AKind: TNamingKind): string;
begin
  Result := TCompletionNames.NamingPrefix(AIndex, AKind);
end;

class function TLspCompletion.ClientSupportsSnippets(const AInitializeParams: TJSONObject): Boolean;
var
  mValue: Boolean;
begin
  Result := (AInitializeParams <> nil) and AInitializeParams.TryGetValue<Boolean>(
    'capabilities.textDocument.completion.completionItem.snippetSupport', mValue) and mValue;
end;

class function TLspCompletion.ToJson(const AItems: TCompletionItems): TJSONObject;
begin
  Result := CompletionListToJson(AItems.Items, AItems.Incomplete, 0);
end;

class function TLspCompletion.ToJson(const AItems: TArray<TCompletionItem>; AFirstSort: Integer): TJSONArray;
begin
  Result := CompletionItemsToJson(AItems, AFirstSort);
end;

initialization
  TAtlasTextTables.Add('Lsp.Adapters.Completion', cTexts);

end.
