/// <summary>Regel declaration-invalid: Deklaration, die der Compiler ablehnt.</summary>
/// <remarks>
/// Deklarationen, die der Compiler ablehnt und die keine andere Regel abdeckt
/// (#1380, Gruppe Compiler vorab, aus dem dcc-Abgleich Tests/Compilermeldungen):
///   declaration-invalid  packed vor einem Typnamen statt vor array, record,
///                        object, class, set oder file (wie E2006), eine
///                        Funktion mit dem Ergebnistyp file (wie E2024), ein
///                        virtueller Konstruktor in einem object-Typ (wie
///                        E2062), eine Property ohne read und write in einem
///                        Interface oder im Abschnitt automated (wie E2128)
///                        und zwei Konstruktoren einer Klasse mit denselben
///                        Parametertypen, wenn das Projekt C++-Dateien erzeugt
///                        (wie W1029).
///
/// Die Regel liest den Syntaxbaum aus den aktiven Zweigen und die Token davor.
/// W1029 meldet dcc nur mit C++-Ausgabe (-J…, DCC_CBuilderOutput in der .dproj,
/// Cm.W1029 mit -JPHNE); ohne Projekt oder ohne diese Einstellung bleibt die
/// Prüfung still. dispinterface-Properties brauchen kein read und write. Hinter
/// packed bleiben string und file still (packed string[n], packed file of).
/// </remarks>
unit Rules.Internals.Builtin.InvalidDeclarations;

interface

uses
  Rules.Contract,
  Rules.Internals.Registry;

const
  cDeclarationInvalidRuleId = 'declaration-invalid';

type
  TDeclarationInvalidRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Erzeugt das Projekt mit dem Text ADproj C++-Dateien (DCC_CBuilderOutput außer None, -J… in
    /// DCC_AdditionalSwitches)? Dann meldet dcc W1029.</summary>
    class function CppOutput(const ADproj: string): Boolean; static;
  end;

/// <summary>Trägt die Regel TDeclarationInvalidRule in ARegistry ein.</summary>
procedure RegisterInvalidDeclarationRules(const ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.TokenCursor,
  Rules.Internals.Trees;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TInvalidDeclarationsText = (Title, PackedType, FileResult, VirtualObjectConstructor, PropertyAccess,
    AutomatedAccess, SameConstructors);

const
  cTexts: array[TInvalidDeclarationsText] of TAtlasText = (
    (De: 'Deklaration, die der Compiler ablehnt'; En: 'Declaration the compiler rejects'),
    (De: 'packed gilt nur für array, record, object, class, set und file, nicht für %s (wie E2006).';
     En: 'packed applies only to array, record, object, class, set and file, not to %s (like E2006).'),
    (De: '%s kann keine Datei liefern; der Ergebnistyp file ist nicht erlaubt (wie E2024).';
     En: '%s cannot return a file; the result type file is not allowed (like E2024).'),
    (De: 'Der Konstruktor %s eines object-Typs darf nicht virtual sein (wie E2062).';
     En: 'The constructor %s of an object type must not be virtual (like E2062).'),
    (De: 'Die Property %s braucht read oder write; ein Interface kennt keine Property ohne Zugriff (wie E2128).';
     En: 'The property %s needs read or write; an interface knows no property without access (like E2128).'),
    (De: 'Die Property %s im Abschnitt automated braucht read oder write (wie E2128).';
     En: 'The property %s in the automated section needs read or write (like E2128).'),
    (De: 'Die Konstruktoren %s und %s haben dieselben Parametertypen; aus C++ ist %s nicht erreichbar (wie W1029).';
     En: 'The constructors %s and %s have the same parameter types; %s is not reachable from C++ (like W1029).'));

{$SCOPEDENUMS OFF}

/// <summary>Bezeichner oder Schlüsselwort mit Text AWord (ohne Groß-/Kleinschreibung)?</summary>
function IsWord(const AToken: TPascalToken; const AWord: string): Boolean;
begin
  Result := (AToken.Kind in [TPascalTokenKind.Identifier, TPascalTokenKind.Keyword]) and SameText(AToken.Text, AWord);
end;

/// <summary>Werte des Elements ATag in der .dproj ADproj, in der Reihenfolge des Textes.</summary>
function ElementValues(const ADproj, ATag: string): TArray<string>;
var
  mOpen, mClose: string;
  mStart, mStop: Integer;
begin
  Result := nil;
  mOpen := '<' + ATag + '>';
  mClose := '</' + ATag + '>';
  mStart := Pos(mOpen, ADproj);
  while mStart > 0 do
  begin
    mStart := mStart + Length(mOpen);
    mStop := PosEx(mClose, ADproj, mStart);
    if mStop = 0 then
    begin
      Break;
    end;
    Result := Result + [Trim(Copy(ADproj, mStart, mStop - mStart))];
    mStart := PosEx(mOpen, ADproj, mStop);
  end;
end;

{ TDeclarationInvalidRule }

function TDeclarationInvalidRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cDeclarationInvalidRuleId, TRuleSeverity.Error,
    cTexts[TInvalidDeclarationsText.Title].Text);
end;

type
  /// <summary>Ein Lauf von TDeclarationInvalidRule über eine Unit: Kontext, Bericht und der gemeinsame
  /// Zustand der Prüfschritte. Check legt ihn an und ruft Run.</summary>
  TDeclarationInvalidScan = record
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FTokens: TArray<TPascalToken>;
    FCppKnown, FCpp: Boolean;
    function TokenRange(AIndex: Integer): TTextRange;
    function NodeRange(ANode: TSyntaxNode): TTextRange;
    function FirstCode(ANode: TSyntaxNode): Integer;
    function HasDirective(AHeader: TSyntaxNode; const AName: string; out ADirective: TSyntaxNode): Boolean;
    function IsConstructor(AHeader: TSyntaxNode): Boolean;
    procedure CheckPacked(AReference: TSyntaxNode);
    procedure CheckResult(AHeader: TSyntaxNode);
    procedure CheckObject(AObject: TSyntaxNode);
    function HasAccessor(AProperty: TSyntaxNode): Boolean;
    function NameToken(ANode: TSyntaxNode): Integer;
    procedure CheckProperties(AType: TSyntaxNode; AInterface: Boolean);
    function CodeText(ANode: TSyntaxNode): string;
    function IsModifier(const AToken: TPascalToken): Boolean;
    function ParameterKey(AHeader: TSyntaxNode): string;
    function CppProject: Boolean;
    procedure CheckConstructor(AHeader: TSyntaxNode; const AKey: string; const AHeaders: TArray<TSyntaxNode>;
      const AKeys: TArray<string>);
    procedure CheckConstructors(AClass: TSyntaxNode);
    procedure Visit(ARoot: TSyntaxNode);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    procedure Run;
  end;

{ TDeclarationInvalidScan }

constructor TDeclarationInvalidScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  FContext := AContext;
  FReport := AReport;
end;

function TDeclarationInvalidScan.TokenRange(AIndex: Integer): TTextRange;
begin
  Result := TTextRange.Create(FTokens[AIndex].StartPos, FTokens[AIndex].EndPos);
end;

function TDeclarationInvalidScan.NodeRange(ANode: TSyntaxNode): TTextRange;
begin
  Result := TTextRange.Create(ANode.StartPos, ANode.EndPos);
end;

/// <summary>Erstes Code-Token von ANode; Length(Tokens) ohne.</summary>
function TDeclarationInvalidScan.FirstCode(ANode: TSyntaxNode): Integer;
begin
  Result := FContext.Tree.FirstTokenFrom(ANode.StartOffset);
  while (Result < Length(FTokens)) and IsTrivia(FTokens[Result]) do
  begin
    Inc(Result);
  end;
end;

function TDeclarationInvalidScan.HasDirective(AHeader: TSyntaxNode; const AName: string;
  out ADirective: TSyntaxNode): Boolean;
var
  mIndex: Integer;
begin
  for mIndex := 0 to AHeader.ChildCount - 1 do
  begin
    if (AHeader[mIndex].Kind = TSyntaxKind.Directive) and SameText(AHeader[mIndex].Name, AName) then
    begin
      ADirective := AHeader[mIndex];
      Exit(True);
    end;
  end;
  ADirective := nil;
  Result := False;
end;

/// <summary>Konstruktor (nicht class constructor)?</summary>
function TDeclarationInvalidScan.IsConstructor(AHeader: TSyntaxNode): Boolean;
var
  mFirst: Integer;
begin
  mFirst := FirstCode(AHeader);
  Result := (mFirst < Length(FTokens)) and IsWord(FTokens[mFirst], 'constructor');
end;

/// <summary>E2006: packed vor einem Typnamen (packed Integer).</summary>
procedure TDeclarationInvalidScan.CheckPacked(AReference: TSyntaxNode);
var
  mBefore: Integer;
begin
  if MatchText(AReference.Name, ['string', 'file']) then
  begin
    Exit;
  end;
  mBefore := PreviousCode(FTokens, FirstCode(AReference));
  if (mBefore >= 0) and IsWord(FTokens[mBefore], 'packed') then
  begin
    FReport.Add(TokenRange(mBefore), cTexts[TInvalidDeclarationsText.PackedType].Fmt([AReference.Name]),
      TRuleConfidence.High);
  end;
end;

/// <summary>E2024: function … : file.</summary>
procedure TDeclarationInvalidScan.CheckResult(AHeader: TSyntaxNode);
var
  mIndex: Integer;
begin
  for mIndex := 0 to AHeader.ChildCount - 1 do
  begin
    if (AHeader[mIndex].Kind = TSyntaxKind.TypeReference) and SameText(AHeader[mIndex].Name, 'file') then
    begin
      FReport.Add(NodeRange(AHeader[mIndex]), cTexts[TInvalidDeclarationsText.FileResult].Fmt([AHeader.Name]),
        TRuleConfidence.High);
    end;
  end;
end;

/// <summary>E2062: virtueller Konstruktor in einem object-Typ.</summary>
procedure TDeclarationInvalidScan.CheckObject(AObject: TSyntaxNode);
var
  mIndex: Integer;
  mVirtual: TSyntaxNode;
begin
  for mIndex := 0 to AObject.ChildCount - 1 do
  begin
    if (AObject[mIndex].Kind = TSyntaxKind.RoutineHeader) and IsConstructor(AObject[mIndex]) and
      HasDirective(AObject[mIndex], 'virtual', mVirtual) then
    begin
      FReport.Add(NodeRange(mVirtual),
        cTexts[TInvalidDeclarationsText.VirtualObjectConstructor].Fmt([AObject[mIndex].Name]), TRuleConfidence.High);
    end;
  end;
end;

/// <summary>Steht read, write oder index in der Property AProperty?</summary>
function TDeclarationInvalidScan.HasAccessor(AProperty: TSyntaxNode): Boolean;
var
  mIndex: Integer;
begin
  mIndex := FirstCode(AProperty);
  while (mIndex < Length(FTokens)) and (FTokens[mIndex].Offset < AProperty.EndOffset) do
  begin
    if IsWord(FTokens[mIndex], 'read') or IsWord(FTokens[mIndex], 'write') or IsWord(FTokens[mIndex], 'index') then
    begin
      Exit(True);
    end;
    Inc(mIndex);
  end;
  Result := False;
end;

/// <summary>Token des Namens von ANode (Property, Methode); erstes Code-Token ohne.</summary>
function TDeclarationInvalidScan.NameToken(ANode: TSyntaxNode): Integer;
begin
  Result := FirstCode(ANode);
  while (Result < Length(FTokens)) and (FTokens[Result].Offset < ANode.EndOffset) and
    not ((FTokens[Result].Kind = TPascalTokenKind.Identifier) and SameText(FTokens[Result].Text, ANode.Name)) do
  begin
    Inc(Result);
  end;
  if (Result >= Length(FTokens)) or (FTokens[Result].Offset >= ANode.EndOffset) then
  begin
    Result := FirstCode(ANode);
  end;
end;

/// <summary>E2128: Property ohne read und write in einem Interface (nicht dispinterface) bzw. im Abschnitt
/// automated einer Klasse.</summary>
procedure TDeclarationInvalidScan.CheckProperties(AType: TSyntaxNode; AInterface: Boolean);
var
  mIndex, mFirst: Integer;
  mAutomated: Boolean;
  mChild: TSyntaxNode;
begin
  if AInterface then
  begin
    mFirst := FirstCode(AType);
    if (mFirst < Length(FTokens)) and IsWord(FTokens[mFirst], 'dispinterface') then
    begin
      Exit;
    end;
  end;
  mAutomated := False;
  for mIndex := 0 to AType.ChildCount - 1 do
  begin
    mChild := AType[mIndex];
    if mChild.Kind = TSyntaxKind.Visibility then
    begin
      mAutomated := SameText(mChild.Name, 'automated');
    end
    else if (mChild.Kind = TSyntaxKind.PropertyDecl) and (AInterface or mAutomated) and
      not HasAccessor(mChild) then
    begin
      if AInterface then
      begin
        FReport.Add(TokenRange(NameToken(mChild)), cTexts[TInvalidDeclarationsText.PropertyAccess].Fmt([mChild.Name]),
          TRuleConfidence.High);
      end
      else
      begin
        FReport.Add(TokenRange(NameToken(mChild)),
          cTexts[TInvalidDeclarationsText.AutomatedAccess].Fmt([mChild.Name]), TRuleConfidence.High);
      end;
    end;
  end;
end;

/// <summary>Text der Token von ANode in Kleinbuchstaben, ohne Leerraum und Kommentare.</summary>
function TDeclarationInvalidScan.CodeText(ANode: TSyntaxNode): string;
var
  mIndex: Integer;
begin
  Result := '';
  mIndex := FirstCode(ANode);
  while (mIndex < Length(FTokens)) and (FTokens[mIndex].Offset < ANode.EndOffset) do
  begin
    if not IsTrivia(FTokens[mIndex]) then
    begin
      Result := Result + LowerCase(FTokens[mIndex].Text);
    end;
    Inc(mIndex);
  end;
end;

function TDeclarationInvalidScan.IsModifier(const AToken: TPascalToken): Boolean;
begin
  Result := (AToken.Kind in [TPascalTokenKind.Identifier, TPascalTokenKind.Keyword]) and
    MatchText(AToken.Text, ['const', 'var', 'out', 'constref']);
end;

/// <summary>Parametertypen von AHeader wie "const:integer;var:string;var:string"; je Name ein Eintrag.</summary>
function TDeclarationInvalidScan.ParameterKey(AHeader: TSyntaxNode): string;
var
  mParams, mParam: TSyntaxNode;
  mIndex, mName, mBefore: Integer;
  mModifier, mType: string;
begin
  Result := '';
  mParams := AHeader.FindChild(TSyntaxKind.Parameters);
  if mParams = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mParams.ChildCount - 1 do
  begin
    mParam := mParams[mIndex];
    if mParam.Kind <> TSyntaxKind.Parameter then
    begin
      Continue;
    end;
    // Der Modifizierer steht vor dem Namen; je nach Knoten gehört er schon zum Parameter.
    mModifier := '';
    mBefore := FirstCode(mParam);
    if (mBefore < Length(FTokens)) and not IsModifier(FTokens[mBefore]) then
    begin
      mBefore := PreviousCode(FTokens, mBefore);
    end;
    if (mBefore >= 0) and (mBefore < Length(FTokens)) and IsModifier(FTokens[mBefore]) then
    begin
      mModifier := LowerCase(FTokens[mBefore].Text);
    end;
    mType := '';
    if mParam.ChildCount > 0 then
    begin
      mType := CodeText(mParam[0]);
    end;
    for mName := 0 to High(mParam.Name.Split([','])) do
    begin
      Result := Result + mModifier + ':' + mType + ';';
    end;
  end;
end;

function TDeclarationInvalidScan.CppProject: Boolean;
var
  mFileName, mText: string;
begin
  if not FCppKnown then
  begin
    FCppKnown := True;
    FCpp := (FContext.Units <> nil) and FContext.Units.ReadProject(mFileName, mText) and
      TDeclarationInvalidRule.CppOutput(mText);
  end;
  Result := FCpp;
end;

/// <summary>W1029 am Konstruktor AHeader, wenn ein früherer anderen Namens (AHeaders, Schlüssel AKeys) dieselben
/// Parametertypen AKey hat.</summary>
procedure TDeclarationInvalidScan.CheckConstructor(AHeader: TSyntaxNode; const AKey: string;
  const AHeaders: TArray<TSyntaxNode>;
  const AKeys: TArray<string>);
var
  mEarlier: Integer;
begin
  for mEarlier := 0 to High(AHeaders) do
  begin
    if (AKeys[mEarlier] = AKey) and not SameText(AHeaders[mEarlier].Name, AHeader.Name) then
    begin
      if CppProject then
      begin
        FReport.Add(TokenRange(NameToken(AHeader)),
          cTexts[TInvalidDeclarationsText.SameConstructors].Fmt([AHeaders[mEarlier].Name, AHeader.Name,
          AHeader.Name]), TRuleConfidence.High);
      end;
      Exit;
    end;
  end;
end;

/// <summary>W1029: zwei Konstruktoren der Klasse mit denselben Parametertypen.</summary>
procedure TDeclarationInvalidScan.CheckConstructors(AClass: TSyntaxNode);
var
  mIndex: Integer;
  mHeaders: TArray<TSyntaxNode>;
  mKeys: TArray<string>;
  mKey: string;
begin
  mHeaders := nil;
  mKeys := nil;
  for mIndex := 0 to AClass.ChildCount - 1 do
  begin
    if (AClass[mIndex].Kind = TSyntaxKind.RoutineHeader) and IsConstructor(AClass[mIndex]) then
    begin
      mKey := ParameterKey(AClass[mIndex]);
      CheckConstructor(AClass[mIndex], mKey, mHeaders, mKeys);
      mHeaders := mHeaders + [AClass[mIndex]];
      mKeys := mKeys + [mKey];
    end;
  end;
end;

// Iterativ (tiefe Bäume sprengen den Stapel nicht): nur Deklarationen, keine Anweisungen.
procedure TDeclarationInvalidScan.Visit(ARoot: TSyntaxNode);
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoot);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      case mNode.Kind of
        TSyntaxKind.TypeReference:
          CheckPacked(mNode);
        TSyntaxKind.RoutineHeader:
          CheckResult(mNode);
        TSyntaxKind.ObjectType:
          CheckObject(mNode);
        TSyntaxKind.InterfaceType:
          CheckProperties(mNode, True);
        TSyntaxKind.ClassType:
          begin
            CheckProperties(mNode, False);
            CheckConstructors(mNode);
          end;
      else
        // Übrige Arten: nichts zu tun.
      end;
      if mNode.Kind in [TSyntaxKind.Block, TSyntaxKind.AsmBlock] then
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

procedure TDeclarationInvalidScan.Run;
begin
  if (FContext.Tree = nil) or (FContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  FTokens := FContext.Tree.Tokens;
  FCppKnown := False;
  FCpp := False;
  Visit(FContext.Tree.Root);
end;

procedure TDeclarationInvalidRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TDeclarationInvalidScan;
begin
  mScan := TDeclarationInvalidScan.Create(AContext, AReport);
  mScan.Run;
end;

class function TDeclarationInvalidRule.CppOutput(const ADproj: string): Boolean;
var
  mValue, mSwitch: string;
begin
  for mValue in ElementValues(ADproj, 'DCC_CBuilderOutput') do
  begin
    if (mValue <> '') and not SameText(mValue, 'None') then
    begin
      Exit(True);
    end;
  end;
  for mValue in ElementValues(ADproj, 'DCC_AdditionalSwitches') do
  begin
    for mSwitch in mValue.Split([' ', #9]) do
    begin
      if StartsText('-J', mSwitch) then
      begin
        Exit(True);
      end;
    end;
  end;
  Result := False;
end;

procedure RegisterInvalidDeclarationRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TDeclarationInvalidRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.InvalidDeclarations', cTexts);

end.
