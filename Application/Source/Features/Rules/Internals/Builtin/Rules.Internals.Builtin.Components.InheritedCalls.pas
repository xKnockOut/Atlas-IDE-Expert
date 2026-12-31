/// <summary>Prüfregeln zu inherited-Aufrufen für alle Klassen.</summary>
/// <remarks>
/// Prüfregeln zu inherited-Aufrufen für alle Klassen (Teil von Rules.Internals.Builtin.Components, dort
/// registriert): missing-inherited, message-handler-without-inherited, inherited-order, inherited-wrong-method.
/// </remarks>
unit Rules.Internals.Builtin.Components.InheritedCalls;

interface

uses
  System.SysUtils,
  Rules.Contract;

type
  TMissingInheritedRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Vorgabe der Option methods.</summary>
    class function DefaultMethods: TArray<string>; static;
  end;

  TMessageHandlerWithoutInheritedRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Vorgabe der Option swallow: WM_ERASEBKGND.</summary>
    class function DefaultSwallow: TArray<string>; static;
    /// <summary>Folge für die Meldung: was ohne inherited bei der Nachricht AMessage wegfällt.</summary>
    class function Consequence(const AMessage: string): string; static;
  end;

  TInheritedOrderRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

  TInheritedWrongMethodRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Erlaubt die Option allowed (Paare "Methode&gt;geerbte Methode", Muster mit * und ?) den Aufruf
    /// inherited AInherited in AMethod?</summary>
    class function Allowed(const APairs: TArray<string>; const AMethod, AInherited: string): Boolean; static;
  end;


implementation

uses
  System.StrUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  Atlas.Text.Glob,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Index.Contract,
  Rules.Internals.Derived,
  Atlas.Common.Configuration.RuleOptions,
  Rules.Internals.Builtin.Inheritance,
  Atlas.Text.Lines,
  Rules.Internals.Builtin.Components.Model,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Atlas.Common.Severity.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TComponentsInheritedCallsText = (CtorTitle, NeverFreed, NeverCreated, AfterConstruction, Insert, MessageTitle,
    DefaultHandling, NoInherited, InsertAtStart, OrderTitle, MoveToEnd, MoveToStart, BeforeFree, BeforeInherited,
    OtherTitle, CallInherited, OtherMethod, Consequence0, Consequence1, Consequence2, Consequence3, Consequence4,
    Consequence5, Consequence6, Consequence7, Consequence8);

const
  cTexts: array[TComponentsInheritedCallsText] of TAtlasText = (
    (De: 'Konstruktor oder Destruktor ohne inherited'; En: 'Constructor or destructor without inherited'),
    (De: '%s ruft inherited nicht auf; die Felder von %s werden nie freigegeben.';
     En: '%s does not call inherited; the fields of %s are never freed.'),
    (De: '%s ruft inherited nicht auf; die Felder von %s werden nie angelegt.';
     En: '%s does not call inherited; the fields of %s are never created.'),
    (De: '%s ruft inherited nicht auf; die Arbeit von %s nach dem Erzeugen entfällt.';
     En: '%s does not call inherited; the work of %s after construction is skipped.'),
    (De: '"%s" einfügen'; En: 'Insert "%s"'),
    (De: 'Message-Handler ohne inherited'; En: 'Message handler without inherited'),
    (De: 'die Standardbehandlung von Windows bzw. der VCL entfällt';
     En: 'the default handling of Windows or the VCL is skipped'),
    (De: '%s ruft inherited nicht auf; %s.'; En: '%s does not call inherited; %s.'),
    (De: '"inherited;" am Anfang einfügen'; En: 'Insert "inherited;" at the start'),
    (De: 'inherited an der falschen Stelle'; En: 'inherited in the wrong place'),
    (De: 'inherited an das Ende des Destruktors verschieben'; En: 'Move inherited to the end of the destructor'),
    (De: 'inherited an den Anfang des Konstruktors verschieben'; En: 'Move inherited to the start of the constructor'),
    (De: 'inherited vor dem Freigeben von %s; der Vorfahr ist dann schon abgebaut, %s darf beim Freigeben ' +
       'nichts mehr von ihm brauchen.';
     En: 'inherited before freeing %s; the ancestor is already torn down then, so %s must not need anything ' +
       'from it while being freed.'),
    (De: '%s greift vor inherited auf %s aus %s zu; der Vorfahr ist noch nicht angelegt.';
     En: '%s accesses %s from %s before inherited; the ancestor is not created yet.'),
    (De: 'inherited ruft eine andere Methode'; En: 'inherited calls a different method'),
    (De: 'inherited %s aufrufen'; En: 'Call inherited %s'),
    (De: '%s ruft inherited %s auf; gemeint ist vermutlich inherited %s.';
     En: '%s calls inherited %s; probably inherited %s is meant.'),
    (De: 'die VCL passt Ausrichtung und Anker nicht mehr an'; En: 'the VCL no longer adjusts alignment and anchors'),
    (De: 'das Fenster schließt nicht mehr'; En: 'the window no longer closes'),
    (De: 'die VCL zeichnet das Steuerelement nicht mehr'; En: 'the VCL no longer paints the control'),
    (De: 'Tastatureingaben erreichen die Standardbehandlung nicht mehr';
     En: 'keyboard input no longer reaches the default handling'),
    (De: 'die Fokusbehandlung der VCL entfällt'; En: 'the focus handling of the VCL is skipped'),
    (De: 'Mausereignisse wie OnClick und OnMouseDown entfallen';
     En: 'mouse events such as OnClick and OnMouseDown are lost'),
    (De: 'die VCL räumt das Fenster nicht mehr auf'; En: 'the VCL no longer cleans up the window'),
    (De: 'Schrift und Skalierung passen sich nicht mehr an'; En: 'font and scaling no longer adapt'),
    (De: 'die Standardbehandlung der VCL entfällt'; En: 'the default handling of the VCL is skipped'));

{$SCOPEDENUMS OFF}

{ TMissingInheritedRule }

function TMissingInheritedRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('missing-inherited', TRuleSeverity.Warning,
    cTexts[TComponentsInheritedCallsText.CtorTitle].Text);
end;

class function TMissingInheritedRule.DefaultMethods: TArray<string>;
begin
  Result := ['Create', 'Destroy', 'AfterConstruction', 'BeforeDestruction'];
end;

/// <summary>Kopf der Methode AName in der Klassendeklaration, sonst nil.</summary>
function ClassHeader(const AClass: TClassInfo; const AName: string): TSyntaxNode;
var
  mIndex: Integer;
begin
  for mIndex := 0 to AClass.Body.ChildCount - 1 do
  begin
    if (AClass.Body[mIndex].Kind = TSyntaxKind.RoutineHeader) and SameText(AClass.Body[mIndex].Name, AName) then
    begin
      Exit(AClass.Body[mIndex]);
    end;
  end;
  Result := nil;
end;

/// <summary>Legt ein Vorfahr von AName (bis TObject) eigene Felder im Konstruktor an?</summary>
function AncestorConstructs(AModel: TComponentModel; const AName: string): Boolean;
var
  mName: string;
  mDepth: Integer;
begin
  Result := False;
  mName := AName;
  mDepth := 0;
  while not Result and (mName <> '') and not SameText(mName, 'TObject') and (mDepth < 64) do
  begin
    Result := MatchText(mName, cComponentBases) or MatchText(mName, cConstructorBases) or
      AModel.Ancestry.HasConstructor(mName);
    mName := AModel.Ancestry.ParentOf(mName);
    Inc(mDepth);
  end;
end;

/// <summary>Ist ATarget ein Bezeichner oder Self.Bezeichner?</summary>
function IsOwnTarget(ATarget: TSyntaxNode): Boolean;
begin
  Result := (ATarget.Kind = TSyntaxKind.Identifier) or ((ATarget.Kind = TSyntaxKind.MemberAccess) and
    (ATarget.ChildCount = 1) and (ATarget[0].Kind = TSyntaxKind.Identifier) and SameText(ATarget[0].Name, 'Self'));
end;

/// <summary>Ruft die Anweisung AStatement einen Konstruktor aus AConstructors oder AncestorConstructors auf
/// (Create(nil), Self.Create(nil), CreateNew)?</summary>
function CallsConstructor(AStatement: TSyntaxNode; const AConstructors: TArray<string>): Boolean;
var
  mTarget: TSyntaxNode;
begin
  Result := False;
  if (AStatement.Kind <> TSyntaxKind.CallStatement) or (AStatement.ChildCount = 0) then
  begin
    Exit;
  end;
  mTarget := AStatement[0];
  if (mTarget.Kind = TSyntaxKind.Call) and (mTarget.ChildCount > 0) then
  begin
    mTarget := mTarget[0];
  end;
  Result := IsOwnTarget(mTarget) and (MatchText(mTarget.Name, AConstructors) or
    MatchText(mTarget.Name, cAncestorConstructors));
end;

/// <summary>Ruft der Rumpf ARoot einen anderen Konstruktor derselben Klasse auf oder CreateNew?</summary>
function CallsOwnConstructor(ARoot: TSyntaxNode; const AConstructors: TArray<string>): Boolean;
var
  mNode: TSyntaxNode;
  mChild: Integer;
  mPending: TStack<TSyntaxNode>;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  Result := False;
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoot);
    while not Result and (mPending.Count > 0) do
    begin
      mNode := mPending.Pop;
      if mNode.Kind = TSyntaxKind.AnonymousMethod then
      begin
        Continue;
      end;
      Result := CallsConstructor(mNode, AConstructors);
      for mChild := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mChild]);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

/// <summary>Namen der Konstruktoren, die die Klasse AClass deklariert.</summary>
function ConstructorNames(AModel: TComponentModel; const AClass: TClassInfo): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to AClass.Body.ChildCount - 1 do
  begin
    if (AClass.Body[mIndex].Kind = TSyntaxKind.RoutineHeader) and
      StartsText('constructor', TrimLeft(AModel.NodeText(AClass.Body[mIndex]))) then
    begin
      Result := Result + [AClass.Body[mIndex].Name];
    end;
  end;
end;

/// <summary>Meldung für AMethodName ohne inherited: was vom Vorfahren AParent ausbleibt.</summary>
function InheritedMessage(const AMethodName, AParent: string; AAtEnd, AIsConstructor: Boolean): string;
begin
  if AAtEnd then
  begin
    Result := cTexts[TComponentsInheritedCallsText.NeverFreed].Fmt([AMethodName, AParent]);
  end
  else if AIsConstructor then
  begin
    Result := cTexts[TComponentsInheritedCallsText.NeverCreated].Fmt([AMethodName, AParent]);
  end
  else
  begin
    Result := cTexts[TComponentsInheritedCallsText.AfterConstruction].Fmt([AMethodName, AParent]);
  end;
end;

/// <summary>Meldet AMessage am Namen von AMethod, mit Korrektur AStatement am Anfang bzw. (AAtEnd) am Ende.
/// </summary>
procedure ReportInherited(AModel: TComponentModel; const AMethod: TMethodImpl; const AMessage, AStatement: string;
  AAtEnd: Boolean; const AReport: IRuleReport);
var
  mToken: TPascalToken;
  mEdit: TTextEdit;
  mInserted: Boolean;
begin
  if not AModel.NameToken(AMethod, mToken) then
  begin
    Exit;
  end;
  if AAtEnd then
  begin
    mInserted := AModel.InsertBeforeEnd(AMethod.Block, AStatement, mEdit);
  end
  else
  begin
    mInserted := AModel.InsertAfterBegin(AMethod.Block, AStatement, mEdit);
  end;
  if mInserted then
  begin
    AReport.Add(TTextRange.Create(mToken.StartPos, mToken.EndPos), AMessage, TRuleConfidence.High,
      [TRuleFix.Create(cTexts[TComponentsInheritedCallsText.Insert].Fmt([AStatement]), [mEdit])]);
  end
  else
  begin
    AReport.Add(TTextRange.Create(mToken.StartPos, mToken.EndPos), AMessage, TRuleConfidence.High);
  end;
end;

type
  /// <summary>Ein Lauf von missing-inherited über die Klassen einer Datei.</summary>
  TMissingInheritedCheck = class
  private
    FModel: TComponentModel;
    FReport: IRuleReport;
    FMethods: TArray<string>;
    FInfo: TClassInfo;
    FParent: string;
    FConstructors: TArray<string>;
    function Wanted(const AMethod: TMethodImpl; const ASource: string): Boolean;
    function Statement(const AMethod: TMethodImpl; AIsConstructor: Boolean): string;
    procedure CheckMethod(const AMethod: TMethodImpl);
  public
    constructor Create(AModel: TComponentModel; const AReport: IRuleReport; const AMethods: TArray<string>);
    procedure CheckClass(const AInfo: TClassInfo);
  end;

{ TMissingInheritedCheck }

constructor TMissingInheritedCheck.Create(AModel: TComponentModel; const AReport: IRuleReport;
  const AMethods: TArray<string>);
begin
  inherited Create;
  FModel := AModel;
  FReport := AReport;
  FMethods := AMethods;
end;

/// <summary>Prüft die Regel AMethod (Quelltext des Kopfs ASource) überhaupt: Konstruktoren aus der Option, die
/// keinen eigenen Konstruktor aufrufen und einen Vorfahren mit Konstruktor haben; sonst überschriebene Methoden
/// aus der Option, bei Komponenten ohne die von component-missing-inherited.</summary>
function TMissingInheritedCheck.Wanted(const AMethod: TMethodImpl; const ASource: string): Boolean;
begin
  if StartsText('constructor', ASource) then
  begin
    Result := (MatchText(AMethod.MethodName, FMethods) or (MatchText('Create', FMethods) and
      StartsText('Create', AMethod.MethodName))) and not CallsOwnConstructor(AMethod.Block, FConstructors) and
      AncestorConstructs(FModel, FParent);
  end
  else
  begin
    // Komponenten: Destroy meldet component-missing-inherited (keine Doppelmeldung).
    Result := MatchText(AMethod.MethodName, FMethods) and FModel.DeclaredWith(FInfo, AMethod.MethodName, 'override') and
      not (FModel.IsComponent(FInfo.Name) and MatchText(AMethod.MethodName, cInheritedMethods));
  end;
end;

/// <summary>inherited; reicht die Parameter weiter. Ein eigener Konstruktor mit Parametern ohne override ruft den
/// des Vorfahren ohne Argumente.</summary>
function TMissingInheritedCheck.Statement(const AMethod: TMethodImpl; AIsConstructor: Boolean): string;
var
  mHeader: TSyntaxNode;
begin
  Result := 'inherited;';
  mHeader := ClassHeader(FInfo, AMethod.MethodName);
  if AIsConstructor and not FModel.DeclaredWith(FInfo, AMethod.MethodName, 'override') and (mHeader <> nil) and
    (Pos('(', FModel.NodeText(mHeader)) > 0) then
  begin
    Result := 'inherited Create;';
  end;
end;

procedure TMissingInheritedCheck.CheckMethod(const AMethod: TMethodImpl);
var
  mSource: string;
  mIsConstructor, mAtEnd: Boolean;
begin
  if not SameText(AMethod.ClassName, FInfo.Name) or FModel.HasToken(AMethod.Block, ['inherited']) then
  begin
    Exit;
  end;
  mSource := TrimLeft(FModel.NodeText(AMethod.Decl));
  // Klassenkonstruktoren und Klassenmethoden haben kein inherited der Instanz.
  if StartsText('class ', mSource) or not Wanted(AMethod, mSource) then
  begin
    Exit;
  end;
  mIsConstructor := StartsText('constructor', mSource);
  mAtEnd := SameText(AMethod.MethodName, 'Destroy') or SameText(AMethod.MethodName, 'BeforeDestruction') or
    StartsText('destructor', mSource);
  ReportInherited(FModel, AMethod, InheritedMessage(AMethod.MethodName, FParent, mAtEnd, mIsConstructor),
    Statement(AMethod, mIsConstructor), mAtEnd, FReport);
end;

procedure TMissingInheritedCheck.CheckClass(const AInfo: TClassInfo);
var
  mMethod: TMethodImpl;
begin
  FInfo := AInfo;
  FParent := DeclaredParent(AInfo);
  // Ohne Vorfahr erbt die Klasse von TObject: dort gibt es nichts aufzurufen.
  if (FParent = '') or SameText(FParent, 'TObject') then
  begin
    Exit;
  end;
  FConstructors := ConstructorNames(FModel, AInfo);
  for mMethod in FModel.Methods do
  begin
    CheckMethod(mMethod);
  end;
end;

procedure TMissingInheritedRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mModel: TComponentModel;
  mCache: IRuleDerivedCache;
  mCheck: TMissingInheritedCheck;
  mInfo: TClassInfo;
begin
  mCache := TRuleDerived.Open(AContext);
  if not PrepareModel(mCache, AContext, mModel) then
  begin
    Exit;
  end;
  mCheck := TMissingInheritedCheck.Create(mModel, AReport, TRuleOptions.Strings(AContext.Options, 'methods',
    DefaultMethods));
  try
    for mInfo in mModel.Classes do
    begin
      mCheck.CheckClass(mInfo);
    end;
  finally
    mCheck.Free;
  end;
end;

{ TMessageHandlerWithoutInheritedRule }

function TMessageHandlerWithoutInheritedRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('message-handler-without-inherited', TRuleSeverity.Warning,
    cTexts[TComponentsInheritedCallsText.MessageTitle].Text);
end;

class function TMessageHandlerWithoutInheritedRule.DefaultSwallow: TArray<string>;
begin
  Result := ['WM_ERASEBKGND'];
end;

const
  // Nachrichten (Komma-Liste, * am Ende: Präfix) und was ohne inherited bei ihnen wegfällt; erste passende Zeile
  // gilt.
  cConsequenceMessages: array[0..8] of string = ('WM_SIZE,WM_WINDOWPOSCHANGED,WM_WINDOWPOSCHANGING',
    'WM_CLOSE,WM_QUERYENDSESSION', 'WM_PAINT,WM_NCPAINT,WM_PRINTCLIENT',
    'WM_KEYDOWN,WM_KEYUP,WM_CHAR,WM_SYSKEYDOWN,WM_SYSCHAR,CM_DIALOGKEY,CM_DIALOGCHAR,CM_WANTSPECIALKEY',
    'WM_SETFOCUS,WM_KILLFOCUS,CM_ENTER,CM_EXIT',
    'WM_LBUTTON*,WM_RBUTTON*,WM_MBUTTON*,WM_MOUSEMOVE,WM_MOUSEWHEEL,CM_MOUSEENTER,CM_MOUSELEAVE',
    'WM_DESTROY,WM_NCDESTROY', 'WM_DPICHANGED,CM_PARENTFONTCHANGED,CM_FONTCHANGED,CM_STYLECHANGED', 'CM_*');
  cConsequenceTexts: array[0..8] of TComponentsInheritedCallsText = (TComponentsInheritedCallsText.Consequence0,
    TComponentsInheritedCallsText.Consequence1, TComponentsInheritedCallsText.Consequence2,
    TComponentsInheritedCallsText.Consequence3, TComponentsInheritedCallsText.Consequence4,
    TComponentsInheritedCallsText.Consequence5, TComponentsInheritedCallsText.Consequence6,
    TComponentsInheritedCallsText.Consequence7, TComponentsInheritedCallsText.Consequence8);

/// <summary>Passt der Nachrichtenname AName zu einem Eintrag der Komma-Liste AList (* am Ende: Präfix)?</summary>
function MatchesMessage(const AName, AList: string): Boolean;
var
  mEntry: string;
begin
  Result := False;
  for mEntry in AList.Split([',']) do
  begin
    if EndsStr('*', mEntry) then
    begin
      Result := Result or StartsStr(Copy(mEntry, 1, Length(mEntry) - 1), AName);
    end
    else
    begin
      Result := Result or (AName = mEntry);
    end;
  end;
end;

class function TMessageHandlerWithoutInheritedRule.Consequence(const AMessage: string): string;
var
  mName: string;
  mIndex: Integer;
begin
  mName := UpperCase(Copy(AMessage, LastDelimiter('.', AMessage) + 1, MaxInt));
  Result := '';
  for mIndex := 0 to High(cConsequenceMessages) do
  begin
    if (Result = '') and MatchesMessage(mName, cConsequenceMessages[mIndex]) then
    begin
      Result := cTexts[cConsequenceTexts[mIndex]].Text;
    end;
  end;
  if Result = '' then
  begin
    Result := cTexts[TComponentsInheritedCallsText.DefaultHandling].Text;
  end;
end;

/// <summary>Setzt der Rumpf ABlock "Msg.Result := …"? Dann beantwortet der Handler die Nachricht bewusst selbst
/// (MA_NOACTIVATE, HTCLIENT).</summary>
function AnswersItself(const AContext: TRuleContext; ABlock: TSyntaxNode): Boolean;
var
  mCode, mTokens: TArray<TPascalToken>;
  mIndex: Integer;
begin
  mCode := nil;
  // Nur die Token des Blocks, binär angesprungen statt die ganze Datei je Handler (#1323).
  mTokens := AContext.Tree.Tokens;
  mIndex := AContext.Tree.FirstTokenFrom(ABlock.StartOffset);
  while (mIndex <= High(mTokens)) and (mTokens[mIndex].Offset < ABlock.EndOffset) do
  begin
    if not (mTokens[mIndex].Kind in [TPascalTokenKind.Comment, TPascalTokenKind.Directive]) then
    begin
      mCode := mCode + [mTokens[mIndex]];
    end;
    Inc(mIndex);
  end;
  Result := False;
  for mIndex := 1 to High(mCode) - 1 do
  begin
    Result := Result or (mCode[mIndex - 1].IsSymbol('.') and SameText(mCode[mIndex].Text, 'Result') and
      mCode[mIndex + 1].IsSymbol(':='));
  end;
end;

type
  /// <summary>Ein Lauf von message-handler-without-inherited über die Klassen einer Datei.</summary>
  TMessageHandlerCheck = class
  private
    FContext: TRuleContext;
    FModel: TComponentModel;
    FReport: IRuleReport;
    FSwallow: TArray<string>;
    function MessageOf(AHeader: TSyntaxNode; out AName: string): Boolean;
    function LacksInherited(const AInfo: TClassInfo; AHeader: TSyntaxNode; const AMessageName: string;
      out AMethod: TMethodImpl): Boolean;
    procedure CheckHeader(const AInfo: TClassInfo; AHeader: TSyntaxNode);
  public
    constructor Create(const AContext: TRuleContext; AModel: TComponentModel; const AReport: IRuleReport);
    procedure CheckClass(const AInfo: TClassInfo);
  end;

{ TMessageHandlerCheck }

constructor TMessageHandlerCheck.Create(const AContext: TRuleContext; AModel: TComponentModel;
  const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FModel := AModel;
  FReport := AReport;
  FSwallow := TRuleOptions.Strings(AContext.Options, 'swallow', TMessageHandlerWithoutInheritedRule.DefaultSwallow);
end;

/// <summary>Nachricht des Handlers AHeader ("message WM_X"); False ohne message oder bei einer eigenen Nachricht
/// der Unit (WM_ATLAS_X = WM_APP + 1, auch direkt als message WM_APP + 1), die Windows und VCL nicht kennen (#1371).
/// </summary>
function TMessageHandlerCheck.MessageOf(AHeader: TSyntaxNode; out AName: string): Boolean;
var
  mMatch: TMatch;
begin
  AName := '';
  mMatch := TRegEx.Match(FModel.NodeText(AHeader), '\bmessage\s+([\w.]+)', [roIgnoreCase]);
  Result := mMatch.Success;
  if Result then
  begin
    AName := mMatch.Groups[1].Value;
    Result := not MatchText(Copy(AName, LastDelimiter('.', AName) + 1, MaxInt), ['WM_APP', 'WM_USER']) and
      not TRegEx.IsMatch(FContext.Text, '\b' + TRegEx.Escape(AName) + '\s*=\s*(WM_APP|WM_USER)\b',
      [roIgnoreCase]);
  end;
end;

/// <summary>Hat der Handler AHeader einen Rumpf ohne inherited, DefaultHandler &amp; Co., der Msg.Result nicht
/// selbst setzt, und steht AMessageName nicht in swallow?</summary>
function TMessageHandlerCheck.LacksInherited(const AInfo: TClassInfo; AHeader: TSyntaxNode;
  const AMessageName: string; out AMethod: TMethodImpl): Boolean;
begin
  Result := not MatchText(Copy(AMessageName, LastDelimiter('.', AMessageName) + 1, MaxInt), FSwallow) and
    FModel.FindMethod(AInfo.Name, AHeader.Name, AMethod) and (AMethod.Block <> nil);
  Result := Result and
    not FModel.HasToken(AMethod.Block, ['inherited', 'DefaultHandler', 'DefWindowProc', 'CallWindowProc']) and
    not AnswersItself(FContext, AMethod.Block);
end;

procedure TMessageHandlerCheck.CheckHeader(const AInfo: TClassInfo; AHeader: TSyntaxNode);
var
  mMethod: TMethodImpl;
  mToken: TPascalToken;
  mEdit: TTextEdit;
  mMessageName, mText: string;
begin
  if (AHeader.Kind <> TSyntaxKind.RoutineHeader) or not MessageOf(AHeader, mMessageName) or
    not LacksInherited(AInfo, AHeader, mMessageName, mMethod) or not FModel.NameToken(mMethod, mToken) then
  begin
    Exit;
  end;
  mText := cTexts[TComponentsInheritedCallsText.NoInherited].Fmt([mMethod.MethodName,
    TMessageHandlerWithoutInheritedRule.Consequence(mMessageName)]);
  if FModel.InsertAfterBegin(mMethod.Block, 'inherited;', mEdit) then
  begin
    FReport.Add(TTextRange.Create(mToken.StartPos, mToken.EndPos), mText, TRuleConfidence.Medium,
      [TRuleFix.Create(cTexts[TComponentsInheritedCallsText.InsertAtStart].Text, [mEdit])]);
  end
  else
  begin
    FReport.Add(TTextRange.Create(mToken.StartPos, mToken.EndPos), mText, TRuleConfidence.Medium);
  end;
end;

procedure TMessageHandlerCheck.CheckClass(const AInfo: TClassInfo);
var
  mParent: string;
  mIndex: Integer;
begin
  // Ohne Vorfahr behandelt TObject.DefaultHandler nichts.
  mParent := DeclaredParent(AInfo);
  if (mParent = '') or SameText(mParent, 'TObject') then
  begin
    Exit;
  end;
  for mIndex := 0 to AInfo.Body.ChildCount - 1 do
  begin
    CheckHeader(AInfo, AInfo.Body[mIndex]);
  end;
end;

procedure TMessageHandlerWithoutInheritedRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mModel: TComponentModel;
  mCache: IRuleDerivedCache;
  mCheck: TMessageHandlerCheck;
  mInfo: TClassInfo;
begin
  mCache := TRuleDerived.Open(AContext);
  if not ContainsText(AContext.Text, 'message') or not PrepareModel(mCache, AContext, mModel) then
  begin
    Exit;
  end;
  mCheck := TMessageHandlerCheck.Create(AContext, mModel, AReport);
  try
    for mInfo in mModel.Classes do
    begin
      mCheck.CheckClass(mInfo);
    end;
  finally
    mCheck.Free;
  end;
end;

{ TInheritedOrderRule }

function TInheritedOrderRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('inherited-order', TRuleSeverity.Warning,
    cTexts[TComponentsInheritedCallsText.OrderTitle].Text);
end;

/// <summary>Ist AStatement ein Aufruf von inherited (inherited; inherited Name; inherited Name(…))?</summary>
function IsInheritedCall(AStatement: TSyntaxNode; out AName: string): Boolean;
var
  mNode: TSyntaxNode;
begin
  Result := False;
  AName := '';
  if (AStatement.Kind <> TSyntaxKind.CallStatement) or (AStatement.ChildCount <> 1) then
  begin
    Exit;
  end;
  mNode := AStatement[0];
  if (mNode.Kind = TSyntaxKind.Call) and (mNode.ChildCount > 0) then
  begin
    mNode := mNode[0];
  end;
  if mNode.Kind <> TSyntaxKind.InheritedExpr then
  begin
    Exit;
  end;
  AName := mNode.Name;
  Result := True;
end;

/// <summary>Namen der Felder, Properties und Methoden der Klasse selbst.</summary>
function OwnMembers(const AClass: TClassInfo): TArray<string>;
var
  mIndex: Integer;
begin
  Result := OwnFields(AClass);
  for mIndex := 0 to AClass.Body.ChildCount - 1 do
  begin
    if AClass.Body[mIndex].Kind in [TSyntaxKind.PropertyDecl, TSyntaxKind.RoutineHeader] then
    begin
      Result := Result + [AClass.Body[mIndex].Name];
    end;
  end;
end;

/// <summary>Bezeichner F bzw. Self.F als Ziel einer Freigabe: F.Free, F.DisposeOf, F.Destroy, FreeAndNil(F).</summary>
function FreedName(ANode: TSyntaxNode): string;
var
  mTarget: TSyntaxNode;
begin
  Result := '';
  mTarget := nil;
  if (ANode.Kind = TSyntaxKind.MemberAccess) and MatchText(ANode.Name, ['Free', 'DisposeOf', 'Destroy']) and
    (ANode.ChildCount = 1) then
  begin
    mTarget := ANode[0];
  end
  else if (ANode.Kind = TSyntaxKind.Call) and MatchText(ANode.Name, ['FreeAndNil', 'Dispose', 'FreeMem']) and
    (ANode.ChildCount = 2) then
  begin
    mTarget := ANode[1];
  end;
  if mTarget = nil then
  begin
    Exit;
  end;
  if (mTarget.Kind = TSyntaxKind.MemberAccess) and (mTarget.ChildCount = 1) and
    (mTarget[0].Kind = TSyntaxKind.Identifier) and SameText(mTarget[0].Name, 'Self') then
  begin
    Exit(mTarget.Name);
  end;
  if mTarget.Kind = TSyntaxKind.Identifier then
  begin
    Result := mTarget.Name;
  end;
end;

/// <summary>Erstes freigegebenes eigenes Feld in ANode, '' ohne.</summary>
function FirstFreedField(ANode: TSyntaxNode; const AFields: TArray<string>): string;
var
  mIndex: Integer;
  mNode: TSyntaxNode;
  mPending: TStack<TSyntaxNode>;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ANode);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      Result := FreedName(mNode);
      if (Result <> '') and MatchText(Result, AFields) then
      begin
        Exit;
      end;
      if mNode.Kind = TSyntaxKind.AnonymousMethod then
      begin
        Continue;
      end;
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mIndex]);
      end;
    end;
    Result := '';
  finally
    mPending.Free;
  end;
end;

/// <summary>Erstes eigenes Feld aus AFields, das eine Anweisung von ABlock ab AFirst freigibt; '' ohne.</summary>
function FreedFrom(ABlock: TSyntaxNode; AFirst: Integer; const AFields: TArray<string>): string;
var
  mIndex: Integer;
begin
  Result := '';
  mIndex := AFirst;
  while (Result = '') and (mIndex < ABlock.ChildCount) do
  begin
    Result := FirstFreedField(ABlock[mIndex], AFields);
    Inc(mIndex);
  end;
end;

/// <summary>Bezeichner F oder Self.F, der kein Aufrufziel ist; '' sonst.</summary>
function AccessedName(ANode: TSyntaxNode): string;
begin
  Result := '';
  if (ANode.Kind = TSyntaxKind.Identifier) and not ((ANode.Parent <> nil) and
    (ANode.Parent.Kind = TSyntaxKind.Call) and (ANode.Parent[0] = ANode)) then
  begin
    Result := ANode.Name;
  end
  else if (ANode.Kind = TSyntaxKind.MemberAccess) and (ANode.ChildCount = 1) and
    (ANode[0].Kind = TSyntaxKind.Identifier) and SameText(ANode[0].Name, 'Self') then
  begin
    Result := ANode.Name;
  end;
end;

type
  /// <summary>Ein Lauf von TInheritedOrderRule über eine Unit: Kontext, Bericht und der gemeinsame
  /// Zustand der Prüfschritte. Check legt ihn an und ruft Run.</summary>
  TInheritedOrderScan = record
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FModel: TComponentModel;
    FLines: TArray<string>;
    function FindClassInfo(const AName: string; out AInfo: TClassInfo): Boolean;
    function WaitsInDestructor(const AClassName: string): Boolean;
    function OwnLines(AStatement: TSyntaxNode): Boolean;
    function MoveFix(ABlock, AStatement: TSyntaxNode; AToEnd: Boolean; out AFix: TRuleFix): Boolean;
    function AncestorDestroys(const AClassName: string): Boolean;
    procedure CheckDestructor(const AMethod: TMethodImpl; const AInfo: TClassInfo);
    function FirstInheritedAccess(ARoot: TSyntaxNode; const AParent: string; const AExcluded: TArray<string>;
      out AName, AOwner: string): TSyntaxNode;
    function ArgumentsUseLocals(ARoot: TSyntaxNode; const ALocals: TArray<string>): Boolean;
    procedure CheckConstructor(const AMethod: TMethodImpl; const AInfo: TClassInfo);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    procedure Run;
  end;

{ TInheritedOrderScan }

constructor TInheritedOrderScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  FContext := AContext;
  FReport := AReport;
end;

function TInheritedOrderScan.FindClassInfo(const AName: string; out AInfo: TClassInfo): Boolean;
var
  mInfo: TClassInfo;
begin
  for mInfo in FModel.Classes do
  begin
    if SameText(mInfo.Name, AName) then
    begin
      AInfo := mInfo;
      Exit(True);
    end;
  end;
  Result := False;
end;

// Wartet der Destruktor eines Vorfahren auf etwas (TThread.Destroy beendet und erwartet den Thread)?
function TInheritedOrderScan.WaitsInDestructor(const AClassName: string): Boolean;
var
  mName: string;
  mDepth: Integer;
begin
  mName := AClassName;
  for mDepth := 0 to 63 do
  begin
    if ContainsText(mName, 'Thread') then
    begin
      Exit(True);
    end;
    if (mName = '') or SameText(mName, 'TObject') then
    begin
      Break;
    end;
    mName := FModel.Ancestry.ParentOf(mName);
  end;
  Result := False;
end;

// Steht AStatement allein in seinen Zeilen (höchstens mit ";")?
function TInheritedOrderScan.OwnLines(AStatement: TSyntaxNode): Boolean;
begin
  Result := (AStatement.EndPos.Line <= High(FLines)) and
    (Trim(Copy(FLines[AStatement.StartPos.Line], 1, AStatement.StartPos.Character)) = '') and
    MatchText(Trim(Copy(FLines[AStatement.EndPos.Line], AStatement.EndPos.Character + 1, MaxInt)), ['', ';']);
end;

// inherited ans Ende bzw. an den Anfang: Zeilen der Anweisung entfernen, Text neu einfügen.
function TInheritedOrderScan.MoveFix(ABlock, AStatement: TSyntaxNode; AToEnd: Boolean; out AFix: TRuleFix): Boolean;
var
  mInsert, mRemove: TTextEdit;
  mText: string;
begin
  Result := False;
  if not OwnLines(AStatement) then
  begin
    Exit;
  end;
  mText := FModel.NodeText(AStatement) + ';';
  if AToEnd then
  begin
    Result := FModel.InsertBeforeEnd(ABlock, mText, mInsert);
  end
  else
  begin
    Result := FModel.InsertAfterBegin(ABlock, mText, mInsert);
  end;
  if not Result then
  begin
    Exit;
  end;
  mRemove := TTextEdit.Create(TTextRange.Create(AStatement.StartPos.Line, 0, AStatement.EndPos.Line + 1, 0), '');
  if AToEnd then
  begin
    AFix := TRuleFix.Create(cTexts[TComponentsInheritedCallsText.MoveToEnd].Text, [mRemove, mInsert]);
  end
  else
  begin
    AFix := TRuleFix.Create(cTexts[TComponentsInheritedCallsText.MoveToStart].Text, [mInsert, mRemove]);
  end;
end;

// Baut ein Vorfahr in seinem Destruktor etwas ab? Ohne Destruktor in der ganzen Kette (bis TObject) ist die
// Reihenfolge gleich; ein unbekannter Vorfahr zählt wie einer mit Destruktor.
function TInheritedOrderScan.AncestorDestroys(const AClassName: string): Boolean;
var
  mName: string;
  mDepth: Integer;
begin
  mName := FModel.Ancestry.ParentOf(AClassName);
  for mDepth := 0 to 63 do
  begin
    if (mName = '') or MatchText(mName, cComponentBases) or MatchText(mName, cConstructorBases) or
      FModel.Ancestry.HasDestructor(mName) then
    begin
      Exit(True);
    end;
    if SameText(mName, 'TObject') then
    begin
      Exit(False);
    end;
    mName := FModel.Ancestry.ParentOf(mName);
  end;
  Result := True;
end;

procedure TInheritedOrderScan.CheckDestructor(const AMethod: TMethodImpl; const AInfo: TClassInfo);
var
  mIndex: Integer;
  mStatement: TSyntaxNode;
  mName, mField: string;
  mFix: TRuleFix;
  mFixes: TArray<TRuleFix>;
begin
  if WaitsInDestructor(AInfo.Name) or not AncestorDestroys(AInfo.Name) then
  begin
    Exit;
  end;
  for mIndex := 0 to AMethod.Block.ChildCount - 1 do
  begin
    mStatement := AMethod.Block[mIndex];
    if not IsInheritedCall(mStatement, mName) then
    begin
      Continue;
    end;
    mField := '';
    if (mName = '') or SameText(mName, AMethod.MethodName) then
    begin
      mField := FreedFrom(AMethod.Block, mIndex + 1, OwnFields(AInfo));
    end;
    if mField <> '' then
    begin
      mFixes := nil;
      if MoveFix(AMethod.Block, mStatement, True, mFix) then
      begin
        mFixes := [mFix];
      end;
      FReport.Add(TTextRange.Create(mStatement.StartPos, mStatement.EndPos),
        cTexts[TComponentsInheritedCallsText.BeforeFree].Fmt([mField, mField]), TRuleConfidence.Medium, mFixes);
    end;
    Exit;
  end;
end;

// Erstes geerbtes Feld bzw. erste geerbte Property in ANode (F, Self.F); nil ohne.
function TInheritedOrderScan.FirstInheritedAccess(ARoot: TSyntaxNode; const AParent: string;
  const AExcluded: TArray<string>;
  out AName, AOwner: string): TSyntaxNode;
var
  mIndex: Integer;
  mName, mUnresolved: string;
  mMember: TIndexSymbol;
  mNode: TSyntaxNode;
  mPending: TStack<TSyntaxNode>;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  Result := nil;
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoot);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if mNode.Kind = TSyntaxKind.AnonymousMethod then
      begin
        Continue;
      end;
      mName := AccessedName(mNode);
      if (mName <> '') and not SameText(mName, 'Self') and not MatchText(mName, AExcluded) and
        FModel.Ancestry.FindMember(AParent, mName, mMember, mUnresolved) and
        (mMember.Kind in [TIndexSymbolKind.Field, TIndexSymbolKind.Property_]) then
      begin
        AName := mName;
        AOwner := mMember.Container;
        Exit(mNode);
      end;
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mIndex]);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

// Verwenden die Argumente von inherited Create(…) lokale Variablen, die die Anweisungen davor setzen?
function TInheritedOrderScan.ArgumentsUseLocals(ARoot: TSyntaxNode; const ALocals: TArray<string>): Boolean;
var
  mIndex: Integer;
  mNode: TSyntaxNode;
  mPending: TStack<TSyntaxNode>;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  Result := False;
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoot);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if (mNode.Kind = TSyntaxKind.Identifier) and MatchText(mNode.Name, ALocals) then
      begin
        Exit(True);
      end;
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mIndex]);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

procedure TInheritedOrderScan.CheckConstructor(const AMethod: TMethodImpl; const AInfo: TClassInfo);
var
  mIndex, mEarlier: Integer;
  mStatement, mAccess: TSyntaxNode;
  mName, mMember, mOwner, mParent: string;
  mLocals, mExcluded: TArray<string>;
  mFix: TRuleFix;
  mFixes: TArray<TRuleFix>;
begin
  mParent := DeclaredParent(AInfo);
  if (mParent = '') or SameText(mParent, 'TObject') or FModel.HasToken(AMethod.Block, ['with']) then
  begin
    Exit;
  end;
  mLocals := MethodLocalNames(AMethod);
  mExcluded := mLocals + OwnMembers(AInfo);
  for mIndex := 0 to AMethod.Block.ChildCount - 1 do
  begin
    mStatement := AMethod.Block[mIndex];
    if not IsInheritedCall(mStatement, mName) then
    begin
      Continue;
    end;
    for mEarlier := 0 to mIndex - 1 do
    begin
      mAccess := FirstInheritedAccess(AMethod.Block[mEarlier], mParent, mExcluded, mMember, mOwner);
      if mAccess = nil then
      begin
        Continue;
      end;
      mFixes := nil;
      if not ArgumentsUseLocals(mStatement, mLocals) and MoveFix(AMethod.Block, mStatement, False, mFix) then
      begin
        mFixes := [mFix];
      end;
      FReport.Add(TTextRange.Create(mAccess.StartPos, mAccess.EndPos),
        cTexts[TComponentsInheritedCallsText.BeforeInherited].Fmt(
        [AMethod.MethodName, mMember, mOwner]), TRuleConfidence.Medium, mFixes);
      Exit;
    end;
    Exit;
  end;
end;

procedure TInheritedOrderScan.Run;
var
  mCache: IRuleDerivedCache;
  mLineBreak: string;
  mMethod: TMethodImpl;
  mInfo: TClassInfo;
  mSource: string;
begin
  mCache := TRuleDerived.Open(FContext);
  if not PrepareModel(mCache, FContext, FModel) or not ContainsText(FContext.Text, 'inherited') then
  begin
    Exit;
  end;
  FLines := TTextLines.SplitLines(FContext.Text, mLineBreak);
  for mMethod in FModel.Methods do
  begin
    if not FindClassInfo(mMethod.ClassName, mInfo) then
    begin
      Continue;
    end;
    mSource := TrimLeft(FModel.NodeText(mMethod.Decl));
    if StartsText('destructor', mSource) then
    begin
      CheckDestructor(mMethod, mInfo);
    end
    else if StartsText('constructor', mSource) then
    begin
      CheckConstructor(mMethod, mInfo);
    end;
  end;
end;

procedure TInheritedOrderRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TInheritedOrderScan;
begin
  mScan := TInheritedOrderScan.Create(AContext, AReport);
  mScan.Run;
end;

{ TInheritedWrongMethodRule }

function TInheritedWrongMethodRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('inherited-wrong-method', TRuleSeverity.Warning,
    cTexts[TComponentsInheritedCallsText.OtherTitle].Text);
end;

class function TInheritedWrongMethodRule.Allowed(const APairs: TArray<string>;
  const AMethod, AInherited: string): Boolean;
var
  mPair: string;
  mSeparator: Integer;
begin
  for mPair in APairs do
  begin
    mSeparator := Pos('>', mPair);
    if (mSeparator > 0) and TTextGlob.Matches(Trim(Copy(mPair, 1, mSeparator - 1)), AMethod) and
      TTextGlob.Matches(Trim(Copy(mPair, mSeparator + 1, MaxInt)), AInherited) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Anzahl der Parameter im Kopf der Methode (A, B: Integer zählt zwei).</summary>
function ParameterCount(const AMethod: TMethodImpl): Integer;
var
  mHeader: TSyntaxNode;
begin
  Result := 0;
  mHeader := AMethod.Decl.FindChild(TSyntaxKind.RoutineHeader);
  if mHeader <> nil then
  begin
    Result := Length(SectionNames(mHeader.FindChild(TSyntaxKind.Parameters)));
  end;
end;

/// <summary>Meldet inherited ACall in AMethod; mit gleicher Zahl an Argumenten wie Parametern passt der eigene
/// Name als Korrektur.</summary>
procedure ReportWrongCall(const AMethod: TMethodImpl; ACall: TSyntaxNode; const AReport: IRuleReport);
var
  mArguments: Integer;
  mFixes: TArray<TRuleFix>;
begin
  mFixes := nil;
  mArguments := 0;
  if ACall.Parent.Kind = TSyntaxKind.Call then
  begin
    mArguments := ACall.Parent.ChildCount - 1;
  end;
  if mArguments = ParameterCount(AMethod) then
  begin
    mFixes := [TRuleFix.Create(cTexts[TComponentsInheritedCallsText.CallInherited].Fmt([AMethod.MethodName]),
      [TTextEdit.Create(TTextRange.Create(ACall.StartPos, ACall.EndPos), 'inherited ' + AMethod.MethodName)])];
  end;
  AReport.Add(TTextRange.Create(ACall.StartPos, ACall.EndPos),
    cTexts[TComponentsInheritedCallsText.OtherMethod].Fmt(
    [AMethod.MethodName, ACall.Name, AMethod.MethodName]), TRuleConfidence.High, mFixes);
end;

procedure TInheritedWrongMethodRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mModel: TComponentModel;
  mCache: IRuleDerivedCache;
  mPairs: TArray<string>;

  function FindClassInfo(const AName: string; out AInfo: TClassInfo): Boolean;
  var
    mInfo: TClassInfo;
  begin
    for mInfo in mModel.Classes do
    begin
      if SameText(mInfo.Name, AName) then
      begin
        AInfo := mInfo;
        Exit(True);
      end;
    end;
    Result := False;
  end;

  // Aufrufe inherited Name bzw. inherited Name(…) als Anweisung oder mit Klammern; nur sie sind sicher Methoden
  // (inherited Caption ohne Klammern kann eine Property sein).
  procedure CollectCalls(ARoot: TSyntaxNode; var ACalls: TArray<TSyntaxNode>; var ASameName: Boolean;
    const AMethodName: string);
  var
    mIndex: Integer;
    mNode: TSyntaxNode;
    mPending: TStack<TSyntaxNode>;
  begin
    // Iterativ (tiefe Bäume sprengen den Stapel nicht).
    mPending := TStack<TSyntaxNode>.Create;
    try
      mPending.Push(ARoot);
      while mPending.Count > 0 do
      begin
        mNode := mPending.Pop;
        if mNode.Kind = TSyntaxKind.InheritedExpr then
        begin
          if (mNode.Name = '') or SameText(mNode.Name, AMethodName) then
          begin
            ASameName := True;
          end
          else if (mNode.Parent <> nil) and ((mNode.Parent.Kind = TSyntaxKind.CallStatement) or
            ((mNode.Parent.Kind = TSyntaxKind.Call) and (mNode.Parent[0] = mNode))) then
          begin
            ACalls := ACalls + [mNode];
          end;
        end;
        if mNode.Kind = TSyntaxKind.AnonymousMethod then
        begin
          Continue;
        end;
        for mIndex := mNode.ChildCount - 1 downto 0 do
        begin
          mPending.Push(mNode[mIndex]);
        end;
      end;
    finally
      mPending.Free;
    end;
  end;

  // Die Klasse ersetzt die gerufene Methode selbst, ohne den Vorfahren aufzurufen (sortierte Menge: das eigene Insert
  // ist gesperrt, Add fügt über inherited Insert an der sortierten Stelle ein). Dann umgeht inherited sie bewusst;
  // ruft die eigene Fassung dagegen inherited auf, überspringt der Aufruf ihre Ergänzung und bleibt verdächtig.
  function BypassesOwn(const AClassName, ACalled: string): Boolean;
  var
    mOwn: TMethodImpl;
    mIgnored: TArray<TSyntaxNode>;
    mCallsItself: Boolean;
  begin
    Result := False;
    for mOwn in mModel.Methods do
    begin
      if SameText(mOwn.ClassName, AClassName) and SameText(mOwn.MethodName, ACalled) and (mOwn.Block <> nil) then
      begin
        mIgnored := nil;
        mCallsItself := False;
        CollectCalls(mOwn.Block, mIgnored, mCallsItself, ACalled);
        if mCallsItself then
        begin
          Exit(False);
        end;
        Result := True;
      end;
    end;
  end;

var
  mMethod: TMethodImpl;
  mInfo: TClassInfo;
  mCalls: TArray<TSyntaxNode>;
  mCall: TSyntaxNode;
  mSameName: Boolean;
  mSource: string;
begin
  mCache := TRuleDerived.Open(AContext);
  if not PrepareModel(mCache, AContext, mModel) or not ContainsText(AContext.Text, 'inherited') then
  begin
    Exit;
  end;
  mPairs := TRuleOptions.Strings(AContext.Options, 'allowed', nil);
  for mMethod in mModel.Methods do
  begin
    // Konstruktoren dürfen jeden geerbten Konstruktor aufrufen (inherited Create(nil)).
    mSource := TrimLeft(mModel.NodeText(mMethod.Decl));
    if StartsText('constructor', mSource) or StartsText('class ', mSource) or
      not FindClassInfo(mMethod.ClassName, mInfo) or not mModel.DeclaredWith(mInfo, mMethod.MethodName, 'override') then
    begin
      Continue;
    end;
    mCalls := nil;
    mSameName := False;
    CollectCalls(mMethod.Block, mCalls, mSameName, mMethod.MethodName);
    // Ruft die Methode auch sich selbst im Vorfahren auf, ist der andere Aufruf gewollt.
    if mSameName then
    begin
      Continue;
    end;
    for mCall in mCalls do
    begin
      if not BypassesOwn(mMethod.ClassName, mCall.Name) and not Allowed(mPairs, mMethod.MethodName, mCall.Name) then
      begin
        ReportWrongCall(mMethod, mCall, AReport);
      end;
    end;
  end;
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Components.InheritedCalls', cTexts);

end.
