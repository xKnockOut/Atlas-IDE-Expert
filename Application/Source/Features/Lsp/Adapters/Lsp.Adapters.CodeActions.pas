/// <summary>textDocument/codeAction (#42): Korrekturen und Unterdrückungen zu Regeltreffern, try/finally um
/// Create-Zuweisungen, fehlende Methodenrümpfe und die Quellaktionen aus Editing.</summary>
/// <remarks>
/// Die Aktionen an Klasse, Anweisung, uses und Deklarationen steuert der Host über ILspSourceActions bei (aus
/// Editing); hier nur Protokoll und Regelaufruf.
///
/// Für editor.codeActionsOnSave (#182) gibt es source.organizeImports (uses
/// aufräumen, sortieren über "sortUses") und source.fixAll (alle als sicher
/// markierten Korrekturen). Beide kommen nur, wenn der Client sie über
/// context.only ausdrücklich anfragt. Ebenso source.removeUnusedImports (#284);
/// "fehlende Unit ergänzen" und "ins implementation verschieben" kommen mit den
/// übrigen Korrekturen, sobald SourceActions sie liefert. Weitere Aktionen
/// mit Dateioperationen (Testunit anlegen, #274) kommen über ExtraActions.
/// Die Aktionen schreibt Atlas.Common.CodeActions.Json.</remarks>
unit Lsp.Adapters.CodeActions;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.CodeActions.Contract,
  Atlas.Common.Configuration.Contract,
  Lsp.Contract,
  Lsp.Contract.Editor;

type
  /// <summary>Aktionen in Formulardateien, z. B. binär gespeicherte in Text umwandeln (#122).</summary>
  TFormActionsFunc = reference to function(const AUri, AText: string; const ARange: TTextRange): TArray<TCodeAction>;
  /// <summary>Formatstil für AUri (#43), etwa für die Einrückung von try/finally (#42).</summary>
  TCodeActionStyleProvider = TFormatStyleFunc;
  /// <summary>Einstellungen "refactoring" für AUri, etwa tryFinally und classActions (#42).</summary>
  TCodeActionRefactoringProvider = TLspRefactoringFunc;

  /// <summary>Weitere Aktionen als fertige LSP-CodeActions, etwa mit Dateioperationen (#274). Der
  /// Aufrufer übernimmt die Objekte.</summary>
  TExtraActionsFunc = reference to function(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>;

  TLspCodeActions = class(TNoRefCountObject, IJsonRpcFeature)
  public const
    cMethod = 'textDocument/codeAction';
    /// <summary>So lange wartet die Glühbirne auf einen laufenden Lauf der Prüfregeln am selben Text (#1761).
    /// </summary>
    cRuleWaitMs = 1500;
    /// <summary>So lange wartet eine ausdrücklich aufgerufene Anfrage (context.triggerKind 1, Alt+Enter, Korrektur
    /// eines Befunds) auf den Lauf der Prüfregeln am selben Text; unter der Wartezeit des Plugins.</summary>
    cInvokedRuleWaitMs = 4500;
  private
    /// <summary>Quelle der Symbole je Datei (Projekt); nil = Vordefinitionen.</summary>
    FSourceOf: TPascalSourceFunc;
    FStore: IDocumentStore;
    FRules: ILspRuleActions;
    FSourceActions: ILspSourceActions;
    FFormActions: TFormActionsFunc;
    FFormatStyleFor: TCodeActionStyleProvider;
    FRefactoringFor: TCodeActionRefactoringProvider;
    FExtraActions: TExtraActionsFunc;
    FReadText: TDocumentReadText;
    /// <summary>Code-Aktionen aus dem Formular-Rückruf (Formulardatei zu AUri) als JSON-Array; leer ohne Rückruf. Der
    /// Aufrufer übernimmt das Array.</summary>
    function FormFileActions(const AUri, AText: string; const ARange: TTextRange): TJSONArray;
    /// <summary>Beantwortet textDocument/codeAction (Arbeitsthread): liest URI, Bereich und context.only aus AParams
    /// und liefert die Aktionen als JSON-Array.</summary>
    function HandleCodeAction(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
    /// <summary>Sammelt die Aktionen für AUri im Bereich ARange, gefiltert nach AOnly (leer: alle); AInvoked, wenn der
    /// Benutzer sie ausdrücklich angefordert hat.</summary>
    function Collect(const AUri: string; const ARange: TTextRange; const AOnly: TArray<string>; AInvoked: Boolean;
      const ACancellation: IJsonRpcCancellationToken): TJSONArray;
  public
    /// <summary>ARules nil = ohne Prüfregeln: keine Treffer, keine Aktionen zu Treffern.</summary>
    constructor Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc; const ARules: ILspRuleActions);
    /// <summary>Registriert textDocument/codeAction am Dispatcher als nebenläufige Anfrage.</summary>
    procedure Attach(const ARegistrar: IJsonRpcRegistrar);
    /// <summary>Capability für initialize. Der Aufrufer übernimmt das Objekt.</summary>
    class function Capability: TJSONObject; static;
    /// <summary>True, wenn AKind unter einer der angefragten Arten liegt (LSP "only"); leeres AOnly = alle.</summary>
    class function KindRequested(const AKind: string; const AOnly: TArray<string>): Boolean; static;
    /// <summary>Alle Code-Aktionen an ARange im geöffneten Dokument AUri wie textDocument/codeAction ohne "only",
    /// ohne Abbruch (MCP-Werkzeug refactor, #2150); leer, wenn das Dokument nicht geöffnet ist. Der Aufrufer übernimmt
    /// das Array.</summary>
    function ActionsAt(const AUri: string; const ARange: TTextRange): TJSONArray;
    /// <summary>Aktionen an Klasse, Anweisung, uses und Deklarationen; ohne Zuweisung nur die der Prüfregeln und
    /// ExtraActions.</summary>
    property SourceActions: ILspSourceActions read FSourceActions write FSourceActions;
    /// <summary>Ohne Zuweisung gilt der Standard-Formatstil.</summary>
    property FormatStyleFor: TCodeActionStyleProvider read FFormatStyleFor write FFormatStyleFor;
    /// <summary>Ohne Zuweisung gelten die Vorgaben (try/finally und Klassen-Aktionen an).</summary>
    property RefactoringFor: TCodeActionRefactoringProvider read FRefactoringFor write FRefactoringFor;
    /// <summary>Aktionen in .dfm/.fmx; ohne Zuweisung keine.</summary>
    property FormActions: TFormActionsFunc read FFormActions write FFormActions;
    /// <summary>Weitere Aktionen in Units (Testunit anlegen und wechseln, #274/#189); ohne Zuweisung keine.</summary>
    property ExtraActions: TExtraActionsFunc read FExtraActions write FExtraActions;
    /// <summary>Texte anderer Dateien, die eine Aktion mit ändert: Enthalten sie Konfliktmarken, entfällt die Aktion;
    /// ohne Zuweisung zählt nur der Text der Datei selbst.</summary>
    property ReadText: TDocumentReadText read FReadText write FReadText;
  end;

implementation

uses
  System.Generics.Collections,
  System.Diagnostics,
  System.StrUtils,
  Atlas.Common.JsonRpc.PendingRequests,
  Atlas.Common.JsonRpc.CurrentRequest,
  Atlas.Common.JsonRpc.Positions,
  Atlas.Common.Index.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Documents.ConflictGuard,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Dfm.Parser,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Json,
  Atlas.Text.PathKeys,
  Atlas.Common.CodeActions.Json,
  Atlas.Common.Semantics.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TLspCodeActionsText = (FieldsTextDocumentUriAndRange, CopyFindingAsPrompt);

const
  cTexts: array[TLspCodeActionsText] of TAtlasText = (
    (De: 'Felder "textDocument.uri" und "range" fehlen in '; En: 'Fields "textDocument.uri" and "range" missing in '),
    (De: 'Befund %s als Auftrag für KI-Assistenten kopieren'; En: 'Copy finding %s as task for an AI assistant'));

{$SCOPEDENUMS OFF}

type
  /// <summary>Sperre für Aktionen an ungelösten Merge-Konflikten: Der Baum kennt nur die eigene Fassung, ein ersetzter
  /// Bereich löschte die andere samt Marken.</summary>
  TActionConflicts = record
  private
    FFileName: string;
    FAreas: TArray<TTextRange>;
    FReadText: TDocumentReadText;
  public
    /// <summary>Sperre für Aktionen in der Datei AUri mit dem Text AText; AReadText liest andere Dateien (nil: sie
    /// zählen nicht).</summary>
    constructor Create(const AUri, AText: string; const AReadText: TDocumentReadText);
    /// <summary>Ändert die Aktion AAction (LSP) einen Konfliktblock der Datei oder eine andere Datei mit
    /// Konfliktmarken?</summary>
    function Forbid(AAction: TJSONObject): Boolean;
  end;

{ TActionConflicts }

constructor TActionConflicts.Create(const AUri, AText: string; const AReadText: TDocumentReadText);
begin
  FFileName := TDocumentUris.ToPath(AUri);
  FAreas := TConflictGuard.Areas(AText);
  FReadText := AReadText;
end;

function TActionConflicts.Forbid(AAction: TJSONObject): Boolean;
var
  mFile: TFileTextEdits;
  mReason: string;
begin
  Result := False;
  for mFile in TCodeActionsJson.FileEdits(TJsonRead.Obj(AAction, 'edit')) do
  begin
    if TPathKeys.Same(mFile.FileName, FFileName) then
    begin
      Result := TConflictGuard.Touches(FAreas, mFile.Edits);
    end
    else
    begin
      Result := Assigned(FReadText) and TConflictGuard.BlocksAny([mFile.FileName], FReadText, mReason);
    end;
    if Result then
    begin
      Exit;
    end;
  end;
end;

{ TLspCodeActions }

class function TLspCodeActions.KindRequested(const AKind: string; const AOnly: TArray<string>): Boolean;
var
  mOnly: string;
begin
  Result := AOnly = nil;
  // "source" umfasst "source.fixAll", aber nicht "sourceX".
  for mOnly in AOnly do
  begin
    if SameText(AKind, mOnly) or StartsText(mOnly + '.', AKind) then
    begin
      Result := True;
    end;
  end;
end;

constructor TLspCodeActions.Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc;
  const ARules: ILspRuleActions);
begin
  inherited Create;
  FSourceOf := ASourceOf;
  FStore := AStore;
  FRules := ARules;
end;

/// <summary>Hängt AAction an AResult an; verbietet AConflicts sie, gibt sie sie frei.</summary>
procedure AddUnlessForbidden(AResult: TJSONArray; const AConflicts: TActionConflicts; AAction: TJSONObject);
begin
  if AConflicts.Forbid(AAction) then
  begin
    AAction.Free;
  end
  else
  begin
    AResult.AddElement(AAction);
  end;
end;

function TLspCodeActions.FormFileActions(const AUri, AText: string; const ARange: TTextRange): TJSONArray;
var
  mAction: TCodeAction;
  mConflicts: TActionConflicts;
begin
  Result := TJSONArray.Create;
  if Assigned(FFormActions) then
  begin
    mConflicts := TActionConflicts.Create(AUri, AText, FReadText);
    for mAction in FFormActions(AUri, AText, ARange) do
    begin
      AddUnlessForbidden(Result, mConflicts, TCodeActionsJson.ActionToJson(AUri, mAction));
    end;
  end;
end;

procedure TLspCodeActions.Attach(const ARegistrar: IJsonRpcRegistrar);
begin
  ARegistrar.RegisterConcurrentRequest(cMethod, HandleCodeAction);
end;

class function TLspCodeActions.Capability: TJSONObject;
var
  mKinds: TJSONArray;
begin
  mKinds := TJSONArray.Create;
  mKinds.Add(cQuickFixKind);
  mKinds.Add(cRewriteKind);
  mKinds.Add(cExtractKind);
  mKinds.Add(cOrganizeImportsKind);
  mKinds.Add(cFixAllKind);
  mKinds.Add(cRemoveUnusedKind);
  Result := TJSONObject.Create;
  Result.AddPair('codeActionKinds', mKinds);
end;


type
  /// <summary>Sammelt die Aktionen einer Anfrage in einer Unit.</summary>
  TCodeActionBuilder = class
  private
    FOwner: TLspCodeActions;
    FUri: string;
    FRange: TTextRange;
    FDocument: ITextDocument;
    FText: string;
    FTree: TSyntaxTree;
    /// <summary>Prüfregeln der Datei; nil ohne.</summary>
    FRules: ILspDocumentRuleActions;
    FFindings: TArray<TRuleFinding>;
    FWantsEditing: Boolean;
    FWantsOrganize: Boolean;
    FWantsFixAll: Boolean;
    /// <summary>Ausdrücklich aufgerufen (context.triggerKind 1): wartet länger auf die Prüfregeln und rechnet selbst,
    /// wenn noch kein Lauf am Text rechnet.</summary>
    FInvoked: Boolean;
    FWantsRemoveUnused: Boolean;
    /// <summary>Der Bereich berührt eine uses-Liste: dort entstehen nur uses-, Regel- und Quell-Aktionen.</summary>
    FInUses: Boolean;
    FConflicts: TActionConflicts;
    FResult: TJSONArray;
    /// <summary>Abbruchsignal der Anfrage; beendet nur das Warten auf einen laufenden Lauf.</summary>
    FCancellation: IJsonRpcCancellationToken;
    procedure ReadWanted(const AOnly: TArray<string>);
    /// <summary>Aktionen am Code (Klasse, Anweisung, Deklaration, Umbauten): angefragt und nicht in einer uses-Liste.
    /// </summary>
    function WantsCode: Boolean;
    /// <summary>Treffer der Prüfregeln: aus dem Memo bei gleichem Text, sonst selbst gerechnet und abgelegt.
    /// </summary>
    function RuleFindings: TArray<TRuleFinding>;
    procedure CollectFindings;
    function Style: TFormatStyle;
    function Refactoring: TRefactoringSettings;
    /// <summary>Aktion im Ergebnis; entfällt, wenn sie einen Merge-Konflikt anfasst, außer sie löst ihn auf
    /// (merge-conflict-marker).</summary>
    procedure Add(const AAction: TCodeAction); overload;
    procedure Add(const AActions: TArray<TCodeAction>); overload;
    procedure AddRuleActions(const ARefactoring: TRefactoringSettings; const AStyle: TFormatStyle);
    function RuleOffersFreeField: Boolean;
    /// <summary>Index aus dem Umfeld der Prüfregeln; nil ohne.</summary>
    function Index: ISymbolIndex;
    /// <summary>Stelle der Anfrage für die Aktionen aus SourceActions.</summary>
    function Site: TCodeActionSite;
    procedure AddPromptActions;
    procedure AddSourceActions;
    procedure AddExtraActions;
    /// <summary>Aktionen an der Stelle, die der Client bei jeder Cursorbewegung anfragt: Regeln, Klasse, Felder,
    /// Prompt.</summary>
    procedure AddEditingActions(const ASite: TCodeActionSite);
  public
    constructor Create(AOwner: TLspCodeActions; const AUri: string; const ARange: TTextRange;
      const ADocument: ITextDocument; ATree: TSyntaxTree);
    /// <summary>Alle Aktionen; ACancellation wird geprüft, bevor das Ergebnis entsteht. Der Aufrufer übernimmt es.
    /// </summary>
    function Build(const AOnly: TArray<string>; const ACancellation: IJsonRpcCancellationToken): TJSONArray;
  end;

{ TCodeActionBuilder }

function TCodeActionBuilder.WantsCode: Boolean;
begin
  // In der uses-Liste entsteht keine dieser Aktionen; sie liefen aber über die ganze Unit (Felder, Umbauten, große
  // Units: Sekunden) und ließen „Alle ungenutzten entfernen“ im Hover ins Zeitlimit laufen.
  Result := FWantsEditing and not FInUses;
end;

constructor TCodeActionBuilder.Create(AOwner: TLspCodeActions; const AUri: string; const ARange: TTextRange;
  const ADocument: ITextDocument; ATree: TSyntaxTree);
begin
  inherited Create;
  FOwner := AOwner;
  FUri := AUri;
  FRange := ARange;
  FDocument := ADocument;
  FText := ADocument.Text;
  FTree := ATree;
  FConflicts := TActionConflicts.Create(AUri, FText, AOwner.FReadText);
end;

procedure TCodeActionBuilder.ReadWanted(const AOnly: TArray<string>);
begin
  FWantsEditing := TLspCodeActions.KindRequested(cQuickFixKind, AOnly) or TLspCodeActions.KindRequested(cRewriteKind, AOnly)
    or TLspCodeActions.KindRequested(cExtractKind, AOnly);
  // source.* nur auf ausdrückliche Anfrage, nicht bei jeder Cursorbewegung.
  FWantsOrganize := (AOnly <> nil) and TLspCodeActions.KindRequested(cOrganizeImportsKind, AOnly);
  FWantsFixAll := (AOnly <> nil) and TLspCodeActions.KindRequested(cFixAllKind, AOnly);
  FWantsRemoveUnused := (AOnly <> nil) and TLspCodeActions.KindRequested(cRemoveUnusedKind, AOnly);
end;

/// <summary>Warten auf einen fremden Lauf endet nach AWaitMs oder mit dem Signal von ACancellation.</summary>
function WaitCancelled(const ACancellation: IJsonRpcCancellationToken; AWaitMs: Int64): TRuleCancelled;
var
  mClock: TStopwatch;
begin
  mClock := TStopwatch.StartNew;
  Result :=
    function: Boolean
    begin
      Result := (mClock.ElapsedMilliseconds >= AWaitMs) or
        ((ACancellation <> nil) and ACancellation.IsCancellationRequested);
    end;
end;

function TCodeActionBuilder.RuleFindings: TArray<TRuleFinding>;
var
  mPastTimeout: IJsonRpcCancellationToken;
  mPrevious: Pointer;
begin
  // Die Treffer der Diagnose am selben Text wiederverwenden (2.0-stable): Die Glühbirne fragt bei jeder
  // Cursorbewegung. Läuft die Diagnose gerade, wartet die Glühbirne höchstens cRuleWaitMs auf sie (#1761); danach
  // zeigt sie die übrigen Aktionen ohne die der Regeln, statt ins Zeitlimit zu laufen. Einen eigenen Lauf aller
  // Regeln startet sie nicht (#2008): Er dauerte in großen Units Sekunden (27.000 Zeilen rund 9 s), und die Diagnose
  // prüft nach jeder Änderung ohnehin und legt ab. Selbst gerechnet wird nur bei ausdrücklicher Anfrage
  // (source.fixAll beim Speichern, FInvoked); der Lauf läuft dann über das Zeitlimit hinaus zu Ende und legt ab, auch
  // tiefe Aufrufe (EnsureUnit) brechen nicht ab.
  mPastTimeout := TJsonRpcPastTimeout.Create(FCancellation);
  mPrevious := TJsonRpcCurrentRequest.Enter(mPastTimeout);
  try
    try
      // Ausdrücklich aufgerufen (Korrektur eines Befunds direkt nach der vorigen): Der Text ist neu, die Diagnose
      // dazu läuft oft noch nicht oder länger als cRuleWaitMs; ohne Treffer meldete das Plugin „keine Korrektur“.
      if FWantsFixAll or FInvoked then
      begin
        Result := FRules.SharedRuleFindings(FDocument);
      end
      else if not FRules.CachedRuleFindings(FDocument, Result) then
      begin
        Result := nil;
      end;
    except
      on ERuleCheckCancelled do
      begin
        if FCancellation <> nil then
        begin
          FCancellation.ThrowIfCancellationRequested;
        end;
        Result := nil;
      end;
    end;
  finally
    TJsonRpcCurrentRequest.Leave(mPrevious);
  end;
end;

procedure TCodeActionBuilder.CollectFindings;
begin
  FFindings := nil;
  if FOwner.FRules = nil then
  begin
    Exit;
  end;
  if FInvoked then
  begin
    FRules := FOwner.FRules.ForDocument(FUri, WaitCancelled(FCancellation, TLspCodeActions.cInvokedRuleWaitMs));
  end
  else
  begin
    FRules := FOwner.FRules.ForDocument(FUri, WaitCancelled(FCancellation, TLspCodeActions.cRuleWaitMs));
  end;
  // Syntaxfehler mit der Korrektur des Parsers (#1022), auch ohne Umfeld der Prüfregeln; Schweregrad und Abschalten
  // wie in den Diagnosen. Die Regeltreffer im selben Regelkontext wie in den Diagnosen (#1112).
  FFindings := FRules.SyntaxFindings(FDocument) + RuleFindings;
end;

function TCodeActionBuilder.Style: TFormatStyle;
begin
  if Assigned(FOwner.FFormatStyleFor) then
  begin
    Result := FOwner.FFormatStyleFor(FUri);
  end
  else
  begin
    Result := TFormatStyle.Default;
  end;
end;

function TCodeActionBuilder.Refactoring: TRefactoringSettings;
begin
  if Assigned(FOwner.FRefactoringFor) then
  begin
    Result := FOwner.FRefactoringFor(FUri);
  end
  else
  begin
    Result := TRefactoringSettings.Default;
  end;
end;

procedure TCodeActionBuilder.Add(const AAction: TCodeAction);
begin
  if AAction.RuleId = TConflictGuard.cResolvingRuleId then
  begin
    FResult.AddElement(TCodeActionsJson.ActionToJson(FUri, AAction));
  end
  else
  begin
    AddUnlessForbidden(FResult, FConflicts, TCodeActionsJson.ActionToJson(FUri, AAction));
  end;
end;

procedure TCodeActionBuilder.Add(const AActions: TArray<TCodeAction>);
var
  mAction: TCodeAction;
begin
  for mAction in AActions do
  begin
    Add(mAction);
  end;
end;

procedure TCodeActionBuilder.AddRuleActions(const ARefactoring: TRefactoringSettings; const AStyle: TFormatStyle);
begin
  if FRules <> nil then
  begin
    Add(FRules.Fixes(FFindings, FDocument, FRange, AStyle, ARefactoring.TryFinally));
  end;
end;

function TCodeActionBuilder.RuleOffersFreeField: Boolean;
var
  mFinding: TRuleFinding;
begin
  Result := False;
  for mFinding in FFindings do
  begin
    if (mFinding.RuleId = 'field-not-freed') and (mFinding.Range.StartPos.Line = FRange.StartPos.Line) then
    begin
      Exit(True);
    end;
  end;
end;

function TCodeActionBuilder.Index: ISymbolIndex;
begin
  Result := nil;
  if FRules <> nil then
  begin
    Result := FRules.Index;
  end;
end;

function TCodeActionBuilder.Site: TCodeActionSite;
begin
  Result := Default(TCodeActionSite);
  Result.Uri := FUri;
  Result.Text := FText;
  Result.Tree := TSyntaxTree.HandleOf(FTree);
  Result.Range := FRange;
  // Ohne Prüfregeln ohne Index.
  Result.Index := Index;
  Result.Style := Style;
  Result.Refactoring := Refactoring;
  Result.RuleFreesField := RuleOffersFreeField;
  Result.WantsEditing := FWantsEditing;
  Result.WantsRemoveUnused := FWantsRemoveUnused;
end;

procedure TCodeActionBuilder.AddPromptActions;
var
  mFinding: TRuleFinding;
  mAction: TCodeAction;
begin
  for mFinding in FFindings do
  begin
    if (mFinding.Range.StartPos.Line <= FRange.EndPos.Line) and
      (mFinding.Range.EndPos.Line >= FRange.StartPos.Line) then
    begin
      mAction := Default(TCodeAction);
      mAction.Title := cTexts[TLspCodeActionsText.CopyFindingAsPrompt].Fmt([mFinding.RuleId]);
      mAction.Kind := cQuickFixKind;
      mAction.Command := cCopyTextCommand;
      mAction.CommandArguments := [FRules.Prompt(mFinding, TDocumentUris.ToPath(FUri), FText)];
      Add(mAction);
    end;
  end;
end;

procedure TCodeActionBuilder.AddSourceActions;
var
  mAction: TCodeAction;
begin
  if FWantsOrganize and (FOwner.FSourceActions <> nil) and FOwner.FSourceActions.OrganizeImports(Site, mAction) then
  begin
    Add(mAction);
  end;
  if FWantsFixAll and (FRules <> nil) and FRules.FixAll(FFindings, mAction) then
  begin
    Add(mAction);
  end;
end;

procedure TCodeActionBuilder.AddExtraActions;
var
  mExtra: TJSONObject;
begin
  if Assigned(FOwner.FExtraActions) then
  begin
    for mExtra in FOwner.FExtraActions(FUri, FRange) do
    begin
      AddUnlessForbidden(FResult, FConflicts, mExtra);
    end;
  end;
end;

procedure TCodeActionBuilder.AddEditingActions(const ASite: TCodeActionSite);
begin
  // Unbekannter Name (#3566): zuerst dieselben Anlege-Aktionen wie in der Vervollständigung, danach Unterdrücken
  // und KI-Auftrag.
  if WantsCode and (FOwner.FSourceActions <> nil) then
  begin
    Add(FOwner.FSourceActions.Unknowns(ASite));
  end;
  AddRuleActions(ASite.Refactoring, ASite.Style);
  // Klassen-Aktionen (#42) und Felder im Destruktor freigeben (#666).
  if WantsCode and (FOwner.FSourceActions <> nil) then
  begin
    Add(FOwner.FSourceActions.Structure(ASite));
  end;
  // Befund als Auftrag für KI-Assistenten kopieren (#158, #2570): den Text kopiert der Client (Befehl
  // atlas.copyText); derselbe Text wie im Fenster „Atlas-Prüfung“ und in explain_finding.
  AddPromptActions;
end;

function TCodeActionBuilder.Build(const AOnly: TArray<string>;
  const ACancellation: IJsonRpcCancellationToken): TJSONArray;
var
  mSources: ILspSourceActions;
  mSite: TCodeActionSite;
  mCompletion: TCodeAction;
  mHasCompletion: Boolean;
  mUsesActions: TArray<TCodeAction>;
begin
  ReadWanted(AOnly);
  FCancellation := ACancellation;
  ACancellation.ThrowIfCancellationRequested;
  FInUses := (FTree <> nil) and TPascalUses.TouchesClause(FTree.Tokens, FRange);
  CollectFindings;
  mSources := FOwner.FSourceActions;
  mSite := Site;
  mHasCompletion := WantsCode and (mSources <> nil) and mSources.MissingBodies(mSite, mCompletion);
  mUsesActions := nil;
  if mSources <> nil then
  begin
    mUsesActions := mSources.UsesActions(mSite);
  end;
  ACancellation.ThrowIfCancellationRequested;
  // Erst jetzt anlegen: Ein Abbruch oben soll kein Objekt zurücklassen.
  FResult := TJSONArray.Create;
  try
    if FWantsEditing then
    begin
      AddEditingActions(mSite);
    end;
    if mHasCompletion then
    begin
      Add(mCompletion);
    end;
    // Zuweisung tauschen und String-Literale (#312).
    if WantsCode and (mSources <> nil) then
    begin
      Add(mSources.Statements(mSite));
    end;
    Add(mUsesActions);
    // Dokumentationskommentar erzeugen bzw. an die Signatur anpassen (#88) und Klassenmitglieder ordnen (#89).
    if WantsCode and (mSources <> nil) then
    begin
      Add(mSources.Declarations(mSite));
    end;
    AddSourceActions;
    if WantsCode then
    begin
      AddExtraActions;
    end;
  except
    FreeAndNil(FResult);
    raise;
  end;
  Result := FResult;
end;

function OnlyKinds(AParams: TJSONObject): TArray<string>;
begin
  Result := TJsonRead.Strings(TJsonRead.Obj(AParams, 'context'), 'only');
end;

/// <summary>context.triggerKind 1 (Invoked): der Nutzer hat die Aktionen ausdrücklich angefordert; 2 (Automatic)
/// und ohne Angabe: Glühbirne bei Cursorbewegung.</summary>
function Invoked(AParams: TJSONObject): Boolean;
begin
  Result := TJsonRead.IntOr(TJsonRead.Obj(AParams, 'context'), 'triggerKind', 0) = 1;
end;

function TLspCodeActions.HandleCodeAction(const AParams: TJSONValue;
  const ACancellation: IJsonRpcCancellationToken): TJSONValue;
var
  mUri: string;
  mRangeValue: TJSONValue;
begin
  if not ((AParams is TJSONObject) and TJSONObject(AParams).TryGetValue<string>('textDocument.uri', mUri) and
    TJSONObject(AParams).TryGetValue<TJSONValue>('range', mRangeValue)) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
      cTexts[TLspCodeActionsText.FieldsTextDocumentUriAndRange].Text + cMethod);
  end;
  Result := Collect(mUri, TLspPositions.ReadRange(mRangeValue), OnlyKinds(TJSONObject(AParams)),
    Invoked(TJSONObject(AParams)), ACancellation);
end;

function TLspCodeActions.Collect(const AUri: string; const ARange: TTextRange; const AOnly: TArray<string>;
  AInvoked: Boolean; const ACancellation: IJsonRpcCancellationToken): TJSONArray;
var
  mDocument: ITextDocument;
  mShared: ISharedSyntaxTree;
  mBuilder: TCodeActionBuilder;
begin
  if not FStore.TryGet(AUri, mDocument) then
  begin
    Exit(TJSONArray.Create);
  end;
  if TDfmParser.IsFormFile(TDocumentUris.ToPath(AUri)) then
  begin
    Exit(FormFileActions(AUri, mDocument.Text, ARange));
  end;
  mShared := TSyntaxTreeCache.Get(mDocument, FSourceOf);
  mBuilder := TCodeActionBuilder.Create(Self, AUri, ARange, mDocument, mShared.Tree);
  try
    mBuilder.FInvoked := AInvoked;
    Result := mBuilder.Build(AOnly, ACancellation);
  finally
    mBuilder.Free;
  end;
end;

function TLspCodeActions.ActionsAt(const AUri: string; const ARange: TTextRange): TJSONArray;
var
  mNever: IJsonRpcCancellationToken;
begin
  // Ohne Anfrage gibt es kein Abbruchsignal; der Builder prüft trotzdem eins.
  mNever := TJsonRpcCancellation.Create;
  Result := Collect(AUri, ARange, nil, False, mNever);
end;

initialization
  TAtlasTextTables.Add('Lsp.Adapters.CodeActions', cTexts);

end.
