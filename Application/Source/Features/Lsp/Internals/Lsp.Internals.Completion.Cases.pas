/// <summary>Die Fälle von textDocument/completion in fester Reihenfolge: zuerst die ohne Syntaxbaum (Schnellbefehle,
/// Direktiven, Strings, Wertdarstellungen), dann die mit Baum und Namensauflösung.</summary>
/// <remarks>
/// Die Fälle von textDocument/completion in fester Reihenfolge: ohne Syntaxbaum
/// (Schnellbefehle, Direktiven, Feldnamen in Strings, Wertdarstellungen) und mit Baum und Resolver (Angebote
/// oben in der Liste, exklusive Listen, die allgemeine Liste, Code-Vorlagen, Deklarieren). Teil der
/// Vervollständigung (Lsp.Adapters.Completion).</remarks>
unit Lsp.Internals.Completion.Cases;

interface

{$SCOPEDENUMS ON}

uses
  Atlas.Common.Completion.Request,
  Atlas.Common.Completion.Answer,
  Lsp.Internals.Completion.Forms,
  Lsp.Internals.Completion.Postfix,
  Lsp.Internals.Completion.Hooks,
  Atlas.Common.Completion.Contract;

type
  /// <summary>Antwort im Aufbau mit den Teilen, die nur die Fälle des Sprachservers brauchen: Postfix-Vorlagen,
  /// Formulare, Rückrufe und die angemeldeten Quellen anderer Features.</summary>
  TLspCompletionAnswer = class(TCompletionAnswer)
  public
    /// <summary>Postfix-Vorlagen des Dokuments (#188), gesetzt vor der allgemeinen Liste.</summary>
    Postfix: TPostfixOptions;
    Forms: TCompletionFormFunc;
    /// <summary>Rückrufe und Schalter der Vervollständigung; gehört der TLspCompletion.</summary>
    Hooks: TCompletionHooks;
    /// <summary>Angemeldete Quellen je Stelle; gehören der TLspCompletion.</summary>
    Sources: TCompletionSources;
  end;

  /// <summary>Ein Fall von textDocument/completion; die Reihenfolge legen TextCases und TreeCases fest.
  /// </summary>
  TCompletionCase = reference to function(ARequest: TCompletionRequest; AAnswer: TLspCompletionAnswer): TCompletionOutcome;

  TCompletionCases = class
  public
    /// <summary>Fälle ohne Syntaxbaum, in dieser Reihenfolge: Schnellbefehle (#293), Direktiven (#102), Feld- und
    /// Parameternamen im String-Literal (#461), Platzhalter in Wertdarstellungen (#854).</summary>
    class function TextCases: TArray<TCompletionCase>; static;
    /// <summary>Fälle mit Baum und Resolver, in der Reihenfolge der Auswertung.</summary>
    class function TreeCases: TArray<TCompletionCase>; static;
    /// <summary>Läuft ACases der Reihe nach, bis einer antwortet; True dann.</summary>
    class function Run(const ACases: TArray<TCompletionCase>; ARequest: TCompletionRequest;
      AAnswer: TLspCompletionAnswer): Boolean; static;
    /// <summary>"Sender." in einem Ereignisbehandler mit "Sender: TObject" (#480): Ist die Methode im Formular
    /// Komponenten zugewiesen, die Mitglieder des nächsten gemeinsamen Vorfahren ihrer Typen. Jeder Eintrag
    /// ersetzt "Sender.Na" (TextEdit) durch die Umwandlung nach Settings.SenderCast und den Namen. False ohne
    /// Zuweisung im Formular (über AForms), bei bereits umgewandeltem Sender oder wenn der gemeinsame Typ TObject
    /// ist.</summary>
    class function SenderItems(ARequest: TCompletionRequest; const AForms: TCompletionFormFunc;
      out AItems: TCompletionItems): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.CodeActions.Contract,
  Atlas.Common.Pascal.DocComments,
  Atlas.Common.Localization.Texts,
  Lsp.Internals.ConditionalSymbols,
  Lsp.Internals.CompletionJson,
  Lsp.Internals.CompletionDebugDisplay,
  Lsp.Internals.Completion.Values,
  Lsp.Internals.Completion.Declarations,
  Lsp.Internals.Completion.Names,
  Lsp.Internals.Completion.Methods,
  Lsp.Internals.Completion.Guard,
  Lsp.Internals.Completion.Directives,
  Lsp.Internals.Completion.TypeGuards,
  Lsp.Internals.Completion.FormatSpecifiers,
  Atlas.Common.Pascal.FormatRoutines,
  Lsp.Internals.Completion.Lists;

type
  /// <summary>Texte der Fälle in beiden Sprachen (#1458).</summary>
  TCasesText = (ResolveWith);

const
  cTexts: array[TCasesText] of TAtlasText = (
    (De: 'with auflösen'; En: 'Resolve with'));

/// <summary>Answered, wenn AFound; sonst Next.</summary>
function AnsweredIf(AFound: Boolean): TCompletionOutcome;
begin
  Result := TCompletionOutcome.Next;
  if AFound then
  begin
    Result := TCompletionOutcome.Answered;
  end;
end;

/// <summary>AItems ohne die Schlüsselwörter aus AddKeywords (#31).</summary>
function WithoutKeywords(const AItems: TArray<TCompletionItem>): TArray<TCompletionItem>;
var
  mItem: TCompletionItem;
  mCount: Integer;
begin
  // Einmal anlegen statt je Eintrag anhängen, wie WithoutNames.
  Result := nil;
  SetLength(Result, Length(AItems));
  mCount := 0;
  for mItem in AItems do
  begin
    if mItem.Kind <> cKindKeyword then
    begin
      Result[mCount] := mItem;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

/// <summary>AItems ohne die Namen aus ANames (#448: vorab bestimmte Einträge).</summary>
function WithoutNames(const AItems, ANames: TArray<TCompletionItem>): TArray<TCompletionItem>;
var
  mNames: TDictionary<string, Boolean>;
  mItem: TCompletionItem;
  mCount: Integer;
begin
  if Length(ANames) = 0 then
  begin
    Exit(AItems);
  end;
  mNames := TDictionary<string, Boolean>.Create;
  try
    for mItem in ANames do
    begin
      mNames.AddOrSetValue(LowerCase(mItem.Name), True);
    end;
    Result := nil;
    SetLength(Result, Length(AItems));
    mCount := 0;
    for mItem in AItems do
    begin
      if not mNames.ContainsKey(LowerCase(mItem.Name)) then
      begin
        Result[mCount] := mItem;
        Inc(mCount);
      end;
    end;
    SetLength(Result, mCount);
  finally
    mNames.Free;
  end;
end;

/// <summary>Index des Tokens, auf dem APosition steht; Length(ATokens) dahinter.</summary>
function TokenAt(const ATokens: TArray<TPascalToken>; const APosition: TTextPosition): Integer;
begin
  Result := 0;
  while (Result <= High(ATokens)) and (TTextPosition.Compare(ATokens[Result].EndPos, APosition) < 0) do
  begin
    Inc(Result);
  end;
end;

/// <summary>„with auflösen“ (#50) als Eintrag, wenn der Cursor auf dem Wort with steht: die Hauptänderung
/// entfernt das Wort (eine Zeile, mit dem Cursor), der Rest der Anweisung kommt als Zusatzänderung.</summary>
function WithItem(ARequest: TCompletionRequest; const AWithFor: TCompletionWithFunc;
  out AItem: TCompletionItem): Boolean;
var
  mToken: TPascalToken;
  mIndex: Integer;
  mEdits: TArray<TTextEdit>;
  mEdit: TTextEdit;
begin
  AItem := Default(TCompletionItem);
  Result := False;
  mIndex := TokenAt(ARequest.Tree.Tokens, ARequest.Position);
  if mIndex > High(ARequest.Tree.Tokens) then
  begin
    Exit;
  end;
  mToken := ARequest.Tree.Tokens[mIndex];
  if not mToken.IsKeyword('with') or (TTextPosition.Compare(mToken.StartPos, ARequest.Position) > 0) or
    not AWithFor(ARequest, mEdits) then
  begin
    Exit;
  end;
  AItem.Name := cTexts[TCasesText.ResolveWith].Text;
  AItem.Kind := cKindSnippet;
  AItem.Detail := 'Atlas';
  AItem.Fits := True;
  AItem.Pinned := True;
  AItem.Action := 'with';
  AItem.HasTextEdit := True;
  AItem.TextEdit := TTextEdit.Create(TTextRange.Create(mToken.StartPos, mToken.EndPos), '');
  for mEdit in mEdits do
  begin
    if (mEdit.Range.StartPos.Line = mToken.StartPos.Line) and
      (mEdit.Range.StartPos.Character = mToken.StartPos.Character) then
    begin
      AItem.AdditionalEdits := AItem.AdditionalEdits + [TTextEdit.Create(TTextRange.Create(mToken.EndPos,
        mEdit.Range.EndPos), mEdit.NewText)];
      Result := True;
    end
    else
    begin
      AItem.AdditionalEdits := AItem.AdditionalEdits + [mEdit];
    end;
  end;
end;

/// <summary>„Parameter abgleichen“ (#88) als Eintrag, wenn der Cursor in einem ///-Block über einer Routine
/// steht, deren Signatur nicht mehr zum Block passt: An der Cursorstelle ändert sich nichts, fehlende
/// &lt;param&gt; und markierte überzählige kommen als Zusatzänderungen.</summary>
function DocParamsItem(ARequest: TCompletionRequest; out AItem: TCompletionItem): Boolean;
var
  mAction: TCodeAction;
begin
  AItem := Default(TCompletionItem);
  Result := TDocComments.AdjustBlock(ARequest.Text, ARequest.Tree, ARequest.Position.Line, mAction);
  if not Result then
  begin
    Exit;
  end;
  AItem.Name := mAction.Title;
  AItem.Kind := cKindSnippet;
  AItem.Detail := 'Atlas';
  AItem.Fits := True;
  AItem.Pinned := True;
  AItem.Action := 'docParams';
  AItem.HasTextEdit := True;
  AItem.TextEdit := TTextEdit.Create(TTextRange.Create(ARequest.Position, ARequest.Position), '');
  AItem.AdditionalEdits := mAction.Edits;
end;

/// <summary>Sendet AItems als $/progress und zählt sie zu den gesendeten.</summary>
procedure SendProgress(AAnswer: TLspCompletionAnswer; const AItems: TArray<TCompletionItem>);
var
  mParams: TJSONObject;
begin
  mParams := TJSONObject.Create;
  mParams.AddPair('token', AAnswer.Token);
  mParams.AddPair('value', CompletionItemsToJson(AItems, AAnswer.SentCount));
  Inc(AAnswer.SentCount, Length(AItems));
  AAnswer.Hooks.Notify('$/progress', mParams);
end;

/// <summary>Teilergebnisse als $/progress (#616); zwischen den Stufen bricht eine veraltete Anfrage ab.</summary>
function PartialSender(AAnswer: TLspCompletionAnswer): TCompletionPartialProc;
begin
  Result :=
    procedure(const AItems: TArray<TCompletionItem>)
    var
      mItems: TArray<TCompletionItem>;
    begin
      AAnswer.Cancellation.ThrowIfCancellationRequested;
      // Die vorab bestimmten Einträge kamen schon (#448).
      mItems := WithoutNames(AItems, AAnswer.Prefetched);
      if Length(mItems) > 0 then
      begin
        SendProgress(AAnswer, mItems);
      end;
    end;
end;

{ Fälle ohne Syntaxbaum }

function DirectiveCase(ARequest: TCompletionRequest; AAnswer: TLspCompletionAnswer): TCompletionOutcome;
var
  mContext: TConditionalContext;
begin
  mContext := TConditionalContext.Default;
  if Assigned(AAnswer.Hooks.SymbolsFor) then
  begin
    mContext := AAnswer.Hooks.SymbolsFor(ARequest.Uri);
  end;
  Result := AnsweredIf(TCompletionDirectives.SymbolItems(ARequest, mContext, AAnswer.Exclusive) or
    TCompletionDirectives.DirectiveItems(ARequest, AAnswer.Exclusive));
  // Abgeschaltet (directives.completion): in der Direktive gar nichts, auch nicht die übrige Liste.
  if (Result = TCompletionOutcome.Answered) and not mContext.CompletionEnabled then
  begin
    AAnswer.Exclusive := Default(TCompletionItems);
  end;
end;

function DataNameCase(ARequest: TCompletionRequest; AAnswer: TLspCompletionAnswer): TCompletionOutcome;
begin
  Result := AnsweredIf(TCompletionForms.DataNameItems(ARequest, AAnswer.Exclusive));
end;

/// <summary>Platzhalter in Wertdarstellungen (#854): in // atlas-debug: bzw. [AtlasDebugDisplay] nur die
/// Mitglieder des Typs.</summary>
function DebugDisplayCase(ARequest: TCompletionRequest; AAnswer: TLspCompletionAnswer): TCompletionOutcome;
begin
  Result := AnsweredIf(TCompletionDebugDisplay.Items(ARequest, AAnswer.Exclusive));
end;

{ Fälle mit Baum und Resolver }

/// <summary>„Parameter abgleichen“ (#88): Strg+Leer in einem ///-Block, dessen Routine andere Parameter hat; dann
/// nur dieses Angebot (die Tags liefert das Plugin selbst).</summary>
function DocParamsCase(ARequest: TCompletionRequest; AAnswer: TLspCompletionAnswer): TCompletionOutcome;
var
  mItem: TCompletionItem;
begin
  Result := TCompletionOutcome.Next;
  if (not Assigned(AAnswer.Hooks.DocCommentsFor) or AAnswer.Hooks.DocCommentsFor(ARequest.Uri)) and
    DocParamsItem(ARequest, mItem) then
  begin
    Result := AAnswer.AnswerWith(mItem);
  end;
end;

/// <summary>String als resourcestring auslagern (#473): Strg+Leer im String-Literal; sonst bietet die Liste dort
/// nichts.</summary>
function ResourceStringCase(ARequest: TCompletionRequest; AAnswer: TLspCompletionAnswer): TCompletionOutcome;
begin
  Result := AnsweredIf(TCompletionDeclarations.ResourceStringItems(ARequest, AAnswer.Hooks.SnippetSupport,
    AAnswer.Exclusive));
end;

/// <summary>Platzhalter in Format-Strings (#2579): nach "%" im Formatstring einer Formatroutine nur die
/// passenden Platzhalter. Mit dem Auslöser "%" an anderer Stelle gar nichts (der Editor fragt nur in Strings).
/// </summary>
function FormatSpecifierCase(ARequest: TCompletionRequest; AAnswer: TLspCompletionAnswer): TCompletionOutcome;
var
  mRoutines: TArray<TFormatRoutine>;
begin
  mRoutines := nil;
  if Assigned(AAnswer.Hooks.FormatRoutinesFor) then
  begin
    mRoutines := AAnswer.Hooks.FormatRoutinesFor(ARequest.Uri);
  end;
  Result := AnsweredIf(TCompletionFormatSpecifiers.Items(ARequest, mRoutines, AAnswer.Exclusive) or
    (ARequest.Trigger = '%'));
end;

/// <summary>Freigabe absichern (#489): Das Plugin fragt nach dem ";" bzw. dem Zeilenende (#10) hinter einem
/// übernommenen Konstruktor mit diesem Auslöser; dann gibt es nur dieses Angebot oder nichts.</summary>
function GuardCase(ARequest: TCompletionRequest; AAnswer: TLspCompletionAnswer): TCompletionOutcome;
begin
  Result := TCompletionOutcome.Next;
  if (ARequest.Trigger <> ';') and (ARequest.Trigger <> #10) then
  begin
    Exit;
  end;
  if not (ARequest.Settings.OfferTryFinally and TCompletionGuard.GuardItems(ARequest, ARequest.Trigger = #10,
    AAnswer.Exclusive)) then
  begin
    AAnswer.Exclusive := Default(TCompletionItems);
  end;
  Result := TCompletionOutcome.Answered;
end;

/// <summary>Freigabe absichern beim Tippen von "try" (#3254): Absicherung oben in der Liste, die übrige Liste
/// bleibt.</summary>
function TypedTryCase(ARequest: TCompletionRequest; AAnswer: TLspCompletionAnswer): TCompletionOutcome;
var
  mItems: TCompletionItems;
begin
  Result := TCompletionOutcome.Next;
  if ARequest.Settings.OfferTryFinally and TCompletionGuard.TypedTryItems(ARequest, mItems) then
  begin
    AAnswer.Hints := AAnswer.Hints + mItems.Items;
  end;
end;

/// <summary>Anonyme Methoden (#468): Erwartet das Argument einen Methodenreferenztyp, nach "(" nur das Gerüst
/// (dort gibt es keine unbekannte Methode anzulegen), mit Strg+Leer ganz oben in der Liste.</summary>
function AnonymousCase(ARequest: TCompletionRequest; AAnswer: TLspCompletionAnswer): TCompletionOutcome;
var
  mItem: TCompletionItem;
begin
  Result := TCompletionOutcome.Next;
  if not TCompletionMethods.AnonymousItem(ARequest, AAnswer.Hooks.SnippetSupport, AAnswer.Hooks.NamingFor,
    mItem) then
  begin
    Exit;
  end;
  if ARequest.Trigger = '(' then
  begin
    Exit(AAnswer.AnswerWith(mItem));
  end;
  AAnswer.Hints := AAnswer.Hints + [mItem];
end;

/// <summary>with auflösen (#50): auf dem Wort with oben in der Liste, die übrige Liste bleibt.</summary>
function WithCase(ARequest: TCompletionRequest; AAnswer: TLspCompletionAnswer): TCompletionOutcome;
var
  mItem: TCompletionItem;
begin
  Result := TCompletionOutcome.Next;
  if Assigned(AAnswer.Hooks.WithFor) and WithItem(ARequest, AAnswer.Hooks.WithFor, mItem) then
  begin
    AAnswer.Hints := AAnswer.Hints + [mItem];
  end;
end;

/// <summary>Alle Felder zuweisen (#491): hinter "Ausdruck." am Anweisungsanfang ganz oben, die übrige Liste
/// bleibt.</summary>
function AssignAllCase(ARequest: TCompletionRequest; AAnswer: TLspCompletionAnswer): TCompletionOutcome;
var
  mItem: TCompletionItem;
begin
  Result := TCompletionOutcome.Next;
  if TCompletionValues.AssignAllItem(ARequest, AAnswer.Hooks.SnippetSupport, mItem) then
  begin
    AAnswer.Hints := AAnswer.Hints + [mItem];
  end;
end;

/// <summary>Namensvorschläge (#452): an der Namensposition einer Deklaration mit bekanntem Typ nur die Namen.
/// </summary>
function NameCase(ARequest: TCompletionRequest; AAnswer: TLspCompletionAnswer): TCompletionOutcome;
begin
  Result := AnsweredIf(TCompletionNames.NameItems(ARequest, AAnswer.Hooks.NamingFor, AAnswer.Exclusive));
end;

/// <summary>Methoden überschreiben (#443) vor der allgemeinen Vervollständigung.</summary>
function OverrideCase(ARequest: TCompletionRequest; AAnswer: TLspCompletionAnswer): TCompletionOutcome;
begin
  Result := AnsweredIf(TCompletionDeclarations.OverrideItems(ARequest, AAnswer.Exclusive));
end;

/// <summary>Ereignis-Zuweisung (#444).</summary>
function EventCase(ARequest: TCompletionRequest; AAnswer: TLspCompletionAnswer): TCompletionOutcome;
begin
  Result := AnsweredIf(TCompletionMethods.EventItems(ARequest, AAnswer.Exclusive));
end;

/// <summary>Interface implementieren (#466): auf leerer Zeile der Klasse nur die fehlenden Methoden mit
/// Kontrollkästchen; bei angefangenem Wort ein Hinweis oben in der normalen Liste.</summary>
function InterfaceCase(ARequest: TCompletionRequest; AAnswer: TLspCompletionAnswer): TCompletionOutcome;
var
  mItems: TArray<TCompletionItem>;
  mBatch: Boolean;
begin
  Result := TCompletionOutcome.Next;
  if not TCompletionDeclarations.InterfaceItems(ARequest, mItems, mBatch) then
  begin
    Exit;
  end;
  if mBatch then
  begin
    AAnswer.Exclusive := Default(TCompletionItems);
    AAnswer.Exclusive.Items := mItems;
    Exit(TCompletionOutcome.Answered);
  end;
  AAnswer.Hints := mItems;
end;

/// <summary>Aufzählungen und Mengen (#448): im Mengenkonstruktor nur dessen Werte; sonst die Werte des erwarteten
/// Aufzählungstyps vorab und vor der übrigen Liste. Atlas fragt bei "[" mit triggerCharacter: ohne Menge nichts.
/// </summary>
function EnumCase(ARequest: TCompletionRequest; AAnswer: TLspCompletionAnswer): TCompletionOutcome;
var
  mItems: TArray<TCompletionItem>;
  mSetMode: Boolean;
begin
  Result := TCompletionOutcome.Next;
  if TCompletionValues.EnumItems(ARequest, mItems, mSetMode) then
  begin
    AAnswer.Prefetched := mItems;
  end;
  if mSetMode or (ARequest.Trigger = '[') then
  begin
    AAnswer.Exclusive := Default(TCompletionItems);
    if mSetMode then
    begin
      AAnswer.Exclusive.Items := AAnswer.Prefetched;
    end;
    Result := TCompletionOutcome.Answered;
  end;
end;

/// <summary>Komponenten aus dem Formular (#455) wie die Aufzählungswerte vorab und vor der übrigen Liste.
/// </summary>
function ComponentCase(ARequest: TCompletionRequest; AAnswer: TLspCompletionAnswer): TCompletionOutcome;
var
  mItems: TArray<TCompletionItem>;
begin
  Result := TCompletionOutcome.Next;
  if TCompletionForms.ComponentItems(ARequest, AAnswer.Forms, mItems) then
  begin
    AAnswer.Prefetched := AAnswer.Prefetched + mItems;
  end;
end;

/// <summary>Nach einer Typprüfung (#2107): die Mitglieder, die nur der geprüfte Typ hat, wie die
/// Aufzählungswerte vorab und vor der übrigen Liste.</summary>
function TypeGuardCase(ARequest: TCompletionRequest; AAnswer: TLspCompletionAnswer): TCompletionOutcome;
var
  mItems: TArray<TCompletionItem>;
begin
  Result := TCompletionOutcome.Next;
  if TCompletionTypeGuards.MemberItems(ARequest, mItems) then
  begin
    AAnswer.Prefetched := AAnswer.Prefetched + mItems;
  end;
end;

/// <summary>Nach "X is " bzw. "X as " (#2107): die Typen, Nachfahren des Typs von X markiert. Exklusiv, weil
/// erst die ganze Liste geprüft wird.</summary>
function DescendantCase(ARequest: TCompletionRequest; AAnswer: TLspCompletionAnswer): TCompletionOutcome;
begin
  Result := AnsweredIf(TCompletionTypeGuards.DescendantItems(ARequest, AAnswer.Exclusive));
end;

/// <summary>Enthält AItems Mitglieder nach einer Typprüfung?</summary>
function HasNarrowed(const AItems: TArray<TCompletionItem>): Boolean;
var
  mItem: TCompletionItem;
begin
  for mItem in AItems do
  begin
    if mItem.Narrowed <> '' then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Postfix-Vorlagen je Dokument; gestaffelt (#616), wenn der Client einen partialResultToken
/// mitschickt: Teilergebnisse als $/progress mit CompletionItem[], die vorab bestimmten Einträge zuerst, der
/// Rest in der Antwort.</summary>
function PostfixCase(ARequest: TCompletionRequest; AAnswer: TLspCompletionAnswer): TCompletionOutcome;
begin
  Result := TCompletionOutcome.Next;
  AAnswer.Postfix := AAnswer.Hooks.PostfixOf(ARequest.Uri);
  // Gilt auch für das Deklarieren unbekannter Namen (Quelle an TCompletionSlot.Declare).
  ARequest.InlineVar := AAnswer.Postfix.InlineVar;
  if AAnswer.Token = '' then
  begin
    Exit;
  end;
  AAnswer.Partial := PartialSender(AAnswer);
  if Length(AAnswer.Prefetched) > 0 then
  begin
    SendProgress(AAnswer, AAnswer.Prefetched);
  end;
end;

/// <summary>Sender mit Typumwandlung (#480): statt der Mitglieder von TObject die des zugewiesenen
/// Komponententyps.</summary>
function SenderCase(ARequest: TCompletionRequest; AAnswer: TLspCompletionAnswer): TCompletionOutcome;
begin
  // Eine is-Prüfung auf Sender (#2107) sagt mehr als das Formular.
  if HasNarrowed(AAnswer.Prefetched) then
  begin
    Exit(TCompletionOutcome.Next);
  end;
  Result := AnsweredIf(TCompletionCases.SenderItems(ARequest, AAnswer.Forms, AAnswer.Exclusive));
end;

/// <summary>Die allgemeine Liste ohne die vorab bestimmten Namen; Schlüsselwörter abschaltbar (#31,
/// completion.keywords).</summary>
function ListCase(ARequest: TCompletionRequest; AAnswer: TLspCompletionAnswer): TCompletionOutcome;
var
  mCollected: TCompletionItems;
begin
  Result := TCompletionOutcome.Next;
  mCollected := TCompletionLists.Collect(ARequest, AAnswer.Postfix, AAnswer.Partial);
  AAnswer.Body := WithoutNames(mCollected.Items, AAnswer.Prefetched);
  if not ARequest.Settings.Keywords then
  begin
    AAnswer.Body := WithoutKeywords(AAnswer.Body);
  end;
  AAnswer.Incomplete := mCollected.Incomplete;
  AAnswer.Hidden := mCollected.Hidden;
end;

/// <summary>Hängt ACase an ACases an.</summary>
procedure AddCase(var ACases: TArray<TCompletionCase>; const ACase: TCompletionCase);
begin
  SetLength(ACases, Length(ACases) + 1);
  ACases[High(ACases)] := ACase;
end;

/// <summary>Fall an ASlot: die dort angemeldeten Quellen der Reihe nach.</summary>
function SlotCase(ASlot: TCompletionSlot): TCompletionCase;
begin
  Result :=
    function(ARequest: TCompletionRequest; AAnswer: TLspCompletionAnswer): TCompletionOutcome
    begin
      Result := TCompletionOutcome.Next;
      if AAnswer.Sources <> nil then
      begin
        Result := AAnswer.Sources.Run(ASlot, ARequest, AAnswer);
      end;
    end;
end;

{ TCompletionCases }

class function TCompletionCases.TextCases: TArray<TCompletionCase>;
begin
  Result := nil;
  AddCase(Result, SlotCase(TCompletionSlot.Slash));
  AddCase(Result, DirectiveCase);
  AddCase(Result, DataNameCase);
  AddCase(Result, DebugDisplayCase);
end;

class function TCompletionCases.TreeCases: TArray<TCompletionCase>;
begin
  Result := nil;
  AddCase(Result, DocParamsCase);
  AddCase(Result, FormatSpecifierCase);
  AddCase(Result, ResourceStringCase);
  AddCase(Result, GuardCase);
  AddCase(Result, TypedTryCase);
  AddCase(Result, AnonymousCase);
  AddCase(Result, SlotCase(TCompletionSlot.CreateMethod));
  AddCase(Result, WithCase);
  AddCase(Result, AssignAllCase);
  AddCase(Result, NameCase);
  AddCase(Result, OverrideCase);
  AddCase(Result, SlotCase(TCompletionSlot.PropertyAccess));
  AddCase(Result, EventCase);
  AddCase(Result, InterfaceCase);
  AddCase(Result, EnumCase);
  AddCase(Result, ComponentCase);
  AddCase(Result, TypeGuardCase);
  AddCase(Result, DescendantCase);
  AddCase(Result, PostfixCase);
  AddCase(Result, SenderCase);
  AddCase(Result, ListCase);
  AddCase(Result, SlotCase(TCompletionSlot.ContextSnippets));
  AddCase(Result, SlotCase(TCompletionSlot.Declare));
end;

class function TCompletionCases.Run(const ACases: TArray<TCompletionCase>; ARequest: TCompletionRequest;
  AAnswer: TLspCompletionAnswer): Boolean;
var
  mStep: TCompletionCase;
begin
  for mStep in ACases do
  begin
    if mStep(ARequest, AAnswer) = TCompletionOutcome.Answered then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TCompletionCases.SenderItems(ARequest: TCompletionRequest; const AForms: TCompletionFormFunc;
  out AItems: TCompletionItems): Boolean;
var
  mSite: TSenderSite;
  mRequest: TCompletionRequest;
  mPostfix: TPostfixOptions;
begin
  AItems := Default(TCompletionItems);
  Result := TCompletionForms.SenderSite(ARequest, AForms, mSite);
  if not Result then
  begin
    Exit;
  end;
  // Mitglieder wie bei "Sender: <Typ>": den umgeschriebenen Text neu zerlegen; die Position bleibt gleich.
  mRequest := TCompletionRequest.Create(mSite.PatchedText, ARequest.FileName, ARequest.Position);
  try
    mRequest.Tree := TSyntaxTreeCache.ParseFile(ARequest.FileName, mSite.PatchedText, ARequest.SourceOf);
    try
      mRequest.Resolver := ARequest.Resolver;
      mRequest.Index := ARequest.Index;
      mRequest.Matching := ARequest.Matching;
      mPostfix := TPostfixOptions.Default;
      mPostfix.Enabled := False;
      AItems := TCompletionLists.Collect(mRequest, mPostfix, nil);
    finally
      mRequest.Tree.Free;
    end;
  finally
    mRequest.Free;
  end;
  TCompletionForms.ApplySender(mSite, ARequest.Position, AItems);
end;

initialization
  TAtlasTextTables.Add('Lsp.Internals.Completion.Cases', cTexts);

end.
