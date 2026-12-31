/// <summary>Schreibt beim Aufteilen einer Unit (#2154) die Texte der Ausgangsunit und der neuen Units.</summary>
/// <remarks>
/// Unit aufteilen nach Zusammenhang (#2154, Stufe 2): schreibt die Texte der Units zu einem Vorschlag bzw. einer
/// durchgerechneten Zuordnung (TUnitSplitter.Evaluate). Die Gruppe, die den Namen behält, wird zum neuen Text der
/// Ausgangsunit, jede andere Gruppe mit Mitgliedern zu einer neuen Unit.
///
/// - Jeder Teil oberster Ebene (Atlas.Common.Pascal.DeclarationParts) geht samt dem Text davor (Kommentare,
///   Attribute) in die Unit seiner Gruppe, in der Reihenfolge des Quelltexts. Schlüsselwörter der Abschnitte
///   (type, const, resourcestring, var, threadvar) setzt der Schreiber neu: Teile, die im Original im selben
///   Abschnitt stehen und hintereinander bleiben, teilen sich ein Schlüsselwort (Vorwärtsdeklarationen bleiben so
///   im selben type-Abschnitt).
/// - Deklarationen aus dem implementation-Teil, die eine andere Gruppe verwendet (ToInterface), kommen ins
///   interface: Typen, Konstanten und Variablen ganz, Routinen mit ihrem Kopf (der Rumpf bleibt im
///   implementation-Teil).
/// - uses: Jede Unit übernimmt die uses der Ausgangsunit im selben Abschnitt (wörtlich, mit Bedingungen) und
///   ergänzt die anderen Gruppen nach TUnitSplitUse (interface oder implementation). Holt eine Unit Deklarationen
///   aus dem implementation-Teil ins interface, wandern die uses des implementation-Teils mit, die eine dieser
///   Deklarationen braucht (ADeclares: deklariert die Unit einen der Bezeichner). Ohne ADeclares oder bei
///   Direktiven in der Liste wandern bei einer neuen Unit alle, bei der Ausgangsunit keine.
/// - Direktiven zwischen Deklarationen ({$R *.dfm}, {$I …}) und Text am Ende eines Abschnitts bleiben in der
///   Ausgangsunit. Schalter, die bis zum nächsten gelten ({$SCOPEDENUMS ON}, {$M+}, {$WARN …}), stehen zusätzlich
///   vor der Deklaration, die in eine andere Unit geht; initialization und finalization gehen mit ihrer Gruppe.
///   Bedingte Übersetzung zwischen Deklarationen ({$IFDEF} um ganze Teile) lehnt der Schreiber ab, weil sich die
///   Klammern nicht teilen lassen.
/// - Neue Units beginnen mit "unit Name;" und den Direktiven aus dem Kopf der Ausgangsunit; Zeilenenden wie
///   dort.</remarks>
unit Atlas.Common.Architecture.UnitSplit.Writer;

interface

uses
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Architecture.UnitSplit;

type
  /// <summary>Deklariert die Unit AUnitName den Bezeichner AIdentifier (im interface)? Bei einer unbekannten Unit
  /// (etwa aus der RTL ohne Quelltext) True, damit sie im Zweifel mitwandert.</summary>
  TUnitSplitDeclares = reference to function(const AUnitName, AIdentifier: string): Boolean;

  /// <summary>Eine geschriebene Unit.</summary>
  TUnitSplitFile = record
    UnitName: string;
    /// <summary>Neuer Text der Ausgangsunit (sonst eine neue Unit).</summary>
    Keeps: Boolean;
    Text: string;
    /// <summary>Namen, die im interface der Ausgangsunit standen und jetzt hier deklariert sind (für die uses der
    /// Units, die die Ausgangsunit einbinden).</summary>
    Declared: TArray<string>;
  end;

  TUnitSplitWriter = class
  public
    /// <summary>Texte aller Units zu AProposal für die Unit mit Text AText und Baum ATree; die Ausgangsunit zuerst.
    /// False mit AReason, wenn sich die Unit so nicht teilen lässt (kein interface, bedingte Übersetzung zwischen
    /// Deklarationen, Zyklus im interface, ungültige oder doppelte Namen).</summary>
    class function Write(const AText: string; ATree: TSyntaxTree; const AProposal: TUnitSplitProposal;
      out AFiles: TArray<TUnitSplitFile>; out AReason: string): Boolean; overload; static;
    /// <summary>Wie oben; ADeclares entscheidet, welche uses des implementation-Teils mit Deklarationen ins
    /// interface wandern.</summary>
    class function Write(const AText: string; ATree: TSyntaxTree; const AProposal: TUnitSplitProposal;
      const ADeclares: TUnitSplitDeclares; out AFiles: TArray<TUnitSplitFile>; out AReason: string): Boolean;
      overload; static;
    /// <summary>Gültiger Unit-Name: Bezeichner, durch Punkte getrennt.</summary>
    class function IsUnitName(const AName: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.DeclarationParts,
  Atlas.Common.Localization.Texts;

type
{$SCOPEDENUMS ON}
  TUnitSplitWriterText = (NotAUnit, Conditional, Cycle, BadName, DuplicateName, KeeperRenamed);
{$SCOPEDENUMS OFF}

const
  /// <summary>Name eines Schalters, dessen Wert bis zum nächsten seiner Art gilt: ein Buchstabe mit +, - oder
  /// Zahl, {$WARN …} mit der Warnung, sonst eines der Wörter.</summary>
  cSwitchPattern = '(?<=^\{\$|^\(\*\$)([A-Z](?=[+\-\d])|WARN\s+\w+|(SCOPEDENUMS|TYPEINFO|METHODINFO|RTTI|' +
    'WARNINGS|HINTS|RANGECHECKS|OVERFLOWCHECKS|WRITEABLECONST|POINTERMATH|MINENUMSIZE|ALIGN|OPTIMIZATION|' +
    'BOOLEVAL|INLINE|EXTENDEDSYNTAX|TYPEDADDRESS|STACKFRAMES|VARPROPSETTER|EXCESSPRECISION|ZEROBASEDSTRINGS)\b)';
  cTexts: array[TUnitSplitWriterText] of TAtlasText = (
    (De: 'Die Datei ist keine Unit mit interface- und implementation-Teil.';
    En: 'The file is not a unit with an interface and an implementation section.'),
    (De: 'Bedingte Übersetzung zwischen Deklarationen (Zeile %d) lässt sich nicht aufteilen.';
    En: 'Conditional compilation between declarations (line %d) cannot be split.'),
    (De: '%s liegt auf einem Zyklus aus uses im interface.'; En: '%s is on a cycle of uses in the interface.'),
    (De: '„%s“ ist kein gültiger Unit-Name.'; En: '“%s” is not a valid unit name.'),
    (De: 'Der Unit-Name %s kommt mehrfach vor.'; En: 'The unit name %s occurs more than once.'),
    (De: 'Die Gruppe, die bleibt, muss %s heißen.'; En: 'The group that stays must be named %s.'));

type
  /// <summary>Stück Text einer Unit: ein Teil samt Text davor.</summary>
  TSplitChunk = record
    Text: string;
    /// <summary>Schlüsselwort des Abschnitts ('' bei Routinen und loser Text).</summary>
    Keyword: string;
    /// <summary>Anfang des Abschnitts im Original; -1 ohne.</summary>
    Section: Integer;
    /// <summary>Kein Leerzeilen-Abstand zum vorigen Stück desselben Abschnitts (Konstanten, Variablen).</summary>
    Tight: Boolean;
  end;

  /// <summary>Stand eines Compilerschalters, der bis zum nächsten seiner Art gilt.</summary>
  TSplitSwitch = record
    /// <summary>Name des Schalters ohne seinen Wert, groß geschrieben: SCOPEDENUMS, WARN SYMBOL_PLATFORM, M.
    /// </summary>
    Key: string;
    /// <summary>Direktive wie im Quelltext.</summary>
    Text: string;
  end;

  TSplitUnitParts = record
    /// <summary>Schalter, die in dieser Unit schon stehen.</summary>
    Switches: TArray<TSplitSwitch>;
    InterfaceChunks: TArray<TSplitChunk>;
    ImplementationChunks: TArray<TSplitChunk>;
    Tail: string;
    /// <summary>Bezeichner (klein) in Deklarationen, die aus dem implementation-Teil ins interface kommen.</summary>
    Moved: TArray<string>;
    /// <summary>Namen der Teile aus dem interface der Ausgangsunit.</summary>
    Declared: TArray<string>;
  end;

  TSplitSection = record
    StartOffset: Integer;
    EndOffset: Integer;
    Keyword: string;
  end;

  /// <summary>Ein Lauf von Write.</summary>
  TSplitWriterRun = class
  private
    FText: string;
    FTree: TSyntaxTree;
    FProposal: TUnitSplitProposal;
    FTokens: TArray<TPascalToken>;
    FParts: TArray<TDeclarationPart>;
    FSections: TArray<TSplitSection>;
    FGroupOf: TDictionary<string, Integer>;
    FExported: TDictionary<string, Boolean>;
    FUnits: TArray<TSplitUnitParts>;
    /// <summary>Schalter an der gelesenen Stelle der Ausgangsunit.</summary>
    FSwitches: TArray<TSplitSwitch>;
    FKeeper: Integer;
    FBreak: string;
    FIntf: TSyntaxNode;
    FImpl: TSyntaxNode;
    FReason: string;
    FDeclares: TUnitSplitDeclares;
    function Check: Boolean;
    procedure NoteMoved(AGroup, AFrom, ATo: Integer);
    function UsesItems(AUses: TSyntaxNode): TArray<string>;
    function HasTrivia(AUses: TSyntaxNode): Boolean;
    function MovedUses(AGroup: Integer; out AAll: Boolean): TArray<string>;
    function RenderUses(AGroup: Integer; out AImplementation: string): string;
    procedure CollectSections(ASection: TSyntaxNode);
    function SectionOf(AOffset: Integer): Integer;
    function IsSectionKeyword(AOffset: Integer): Boolean;
    function GroupOfPart(const APart: TDeclarationPart): Integer;
    function GapText(AFrom, ATo: Integer; out ADirectives: string): string;
    function BodyStart(ASection: TSyntaxNode): Integer;
    function BodyEnd: Integer;
    function FinalEnd: Integer;
    procedure AddChunk(AGroup: Integer; AInterface: Boolean; const AChunk: TSplitChunk);
    procedure AddLoose(AInterface: Boolean; const AText: string);
    /// <summary>Schreibt die Schalter, die an der Stelle gelten und in der Unit AGroup noch fehlen.</summary>
    procedure AddSwitches(AGroup: Integer; AInterface: Boolean);
    procedure AddPart(const APart: TDeclarationPart; const ALeading: string);
    function Region(AFrom, ATo: Integer; AInterface: Boolean): Boolean;
    procedure AddTail;
    /// <summary>Gruppe je Mitglied und die Namen, die ins interface kommen.</summary>
    procedure IndexGroups;
    /// <summary>Die Dateien: zuerst die Ausgangsunit, dann die Gruppen mit Mitgliedern.</summary>
    function Files: TArray<TUnitSplitFile>;
    function UsesText(AUses: TSyntaxNode; const AExtra: TArray<string>): string;
    function MergedUses(AFirst, ASecond: TSyntaxNode; const AExtra: TArray<string>): string;
    function ExtraUses(AGroup: Integer; AInterface: Boolean): TArray<string>;
    function HeaderDirectives: string;
    function Render(AGroup: Integer): string;
    function RenderChunks(const AChunks: TArray<TSplitChunk>): string;
  public
    constructor Create(const AText: string; ATree: TSyntaxTree; const AProposal: TUnitSplitProposal;
      const ADeclares: TUnitSplitDeclares);
    destructor Destroy; override;
    function Run(out AFiles: TArray<TUnitSplitFile>): Boolean;
    property Reason: string read FReason;
  end;

function TokenEnd(const AToken: TPascalToken): Integer;
begin
  Result := AToken.Offset + Length(AToken.Text);
end;

/// <summary>{$IF…}, {$IFDEF}, {$ELSE}, {$ENDIF} usw.</summary>
function IsConditional(const AToken: TPascalToken): Boolean;
var
  mText: string;
begin
  mText := UpperCase(AToken.Text);
  if StartsStr('{$', mText) then
  begin
    mText := Copy(mText, 3, MaxInt);
  end
  else if StartsStr('(*$', mText) then
  begin
    mText := Copy(mText, 4, MaxInt);
  end;
  Result := StartsStr('IF', mText) or StartsStr('ELSE', mText) or StartsStr('ENDIF', mText);
end;

/// <summary>Schalter hinter ADirective; False bei Direktiven ohne bleibende Wirkung ({$R *.dfm}, {$I …}).</summary>
function SwitchOf(const ADirective: string; out ASwitch: TSplitSwitch): Boolean;
var
  mMatch: TMatch;
begin
  ASwitch.Text := ADirective;
  mMatch := TRegEx.Match(ADirective, cSwitchPattern, [TRegExOption.roIgnoreCase]);
  Result := mMatch.Success;
  ASwitch.Key := UpperCase(mMatch.Value);
end;

/// <summary>Setzt ASwitch in AList: ersetzt den Eintrag gleichen Namens oder hängt an.</summary>
procedure SetSwitch(var AList: TArray<TSplitSwitch>; const ASwitch: TSplitSwitch);
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(AList) do
  begin
    if AList[mIndex].Key = ASwitch.Key then
    begin
      AList[mIndex] := ASwitch;
      Exit;
    end;
  end;
  AList := AList + [ASwitch];
end;

/// <summary>Muss ASwitch noch in die Unit mit den Schaltern AList? Nein, wenn er dort so steht oder nur den
/// Anfangszustand {$SCOPEDENUMS OFF} herstellt.</summary>
function IsMissing(const AList: TArray<TSplitSwitch>; const ASwitch: TSplitSwitch): Boolean;
var
  mEntry: TSplitSwitch;
begin
  for mEntry in AList do
  begin
    if mEntry.Key = ASwitch.Key then
    begin
      Exit(not SameText(mEntry.Text, ASwitch.Text));
    end;
  end;
  Result := not ContainsText(ASwitch.Text, 'SCOPEDENUMS OFF');
end;

/// <summary>Führende Leerzeilen weg (Einrückung der ersten Zeile bleibt), Leerraum am Ende weg.</summary>
function TrimBlankLines(const AText: string): string;
var
  mFirst, mBreak: Integer;
begin
  mFirst := 1;
  while (mFirst <= Length(AText)) and CharInSet(AText[mFirst], [' ', #9, #13, #10]) do
  begin
    Inc(mFirst);
  end;
  if mFirst > Length(AText) then
  begin
    Exit('');
  end;
  mBreak := mFirst - 1;
  while (mBreak >= 1) and not CharInSet(AText[mBreak], [#13, #10]) do
  begin
    Dec(mBreak);
  end;
  Result := TrimRight(Copy(AText, mBreak + 1, MaxInt));
end;

{ TSplitWriterRun }

constructor TSplitWriterRun.Create(const AText: string; ATree: TSyntaxTree; const AProposal: TUnitSplitProposal;
  const ADeclares: TUnitSplitDeclares);
begin
  inherited Create;
  FDeclares := ADeclares;
  FText := AText;
  FTree := ATree;
  FProposal := AProposal;
  FGroupOf := TDictionary<string, Integer>.Create;
  FExported := TDictionary<string, Boolean>.Create;
  FBreak := #10;
  if Pos(#13#10, AText) > 0 then
  begin
    FBreak := #13#10;
  end;
end;

destructor TSplitWriterRun.Destroy;
begin
  FExported.Free;
  FGroupOf.Free;
  inherited Destroy;
end;

function TSplitWriterRun.Check: Boolean;
var
  mGroup: Integer;
  mNames: TDictionary<string, Boolean>;
  mName: string;
begin
  Result := False;
  FKeeper := -1;
  mNames := TDictionary<string, Boolean>.Create;
  try
    for mGroup := 0 to High(FProposal.Groups) do
    begin
      if FProposal.Groups[mGroup].Keeps then
      begin
        FKeeper := mGroup;
      end;
      if (Length(FProposal.Groups[mGroup].Members) = 0) and not FProposal.Groups[mGroup].Keeps then
      begin
        Continue;
      end;
      mName := FProposal.Groups[mGroup].UnitName;
      if not TUnitSplitWriter.IsUnitName(mName) then
      begin
        FReason := cTexts[TUnitSplitWriterText.BadName].Fmt([mName]);
        Exit;
      end;
      if not mNames.TryAdd(LowerCase(mName), True) then
      begin
        FReason := cTexts[TUnitSplitWriterText.DuplicateName].Fmt([mName]);
        Exit;
      end;
      if FProposal.Groups[mGroup].OnCycle then
      begin
        FReason := cTexts[TUnitSplitWriterText.Cycle].Fmt([mName]);
        Exit;
      end;
    end;
  finally
    mNames.Free;
  end;
  if (FKeeper < 0) or not SameText(FProposal.Groups[FKeeper].UnitName, FProposal.UnitName) then
  begin
    FReason := cTexts[TUnitSplitWriterText.KeeperRenamed].Fmt([FProposal.UnitName]);
    Exit;
  end;
  Result := True;
end;

procedure TSplitWriterRun.CollectSections(ASection: TSyntaxNode);
var
  mIndex, mToken: Integer;
  mChild: TSyntaxNode;
  mItem: TSplitSection;
begin
  for mIndex := 0 to ASection.ChildCount - 1 do
  begin
    mChild := ASection[mIndex];
    if mChild.Kind in [TSyntaxKind.TypeSection, TSyntaxKind.ConstSection, TSyntaxKind.VarSection] then
    begin
      mToken := FTree.FirstTokenFrom(mChild.StartOffset);
      mItem.StartOffset := mChild.StartOffset;
      mItem.EndOffset := mChild.EndOffset;
      mItem.Keyword := '';
      if (mToken >= 0) and (mToken <= High(FTokens)) and (FTokens[mToken].Offset = mChild.StartOffset) then
      begin
        mItem.Keyword := LowerCase(FTokens[mToken].Text);
      end;
      FSections := FSections + [mItem];
    end;
  end;
end;

function TSplitWriterRun.SectionOf(AOffset: Integer): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FSections) do
  begin
    if (AOffset >= FSections[mIndex].StartOffset) and (AOffset < FSections[mIndex].EndOffset) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function TSplitWriterRun.IsSectionKeyword(AOffset: Integer): Boolean;
var
  mSection: TSplitSection;
begin
  for mSection in FSections do
  begin
    if mSection.StartOffset = AOffset then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TSplitWriterRun.GroupOfPart(const APart: TDeclarationPart): Integer;
begin
  if not FGroupOf.TryGetValue(LowerCase(APart.Owner), Result) then
  begin
    Result := FKeeper;
  end;
end;

function TSplitWriterRun.GapText(AFrom, ATo: Integer; out ADirectives: string): string;
var
  mIndex, mCopied: Integer;
  mToken: TPascalToken;
  mSwitch: TSplitSwitch;
begin
  // Text zwischen AFrom und ATo ohne Schlüsselwörter der Abschnitte; Direktiven gesondert in ADirectives.
  Result := '';
  ADirectives := '';
  mCopied := AFrom;
  mIndex := FTree.FirstTokenFrom(AFrom);
  while (mIndex >= 0) and (mIndex <= High(FTokens)) and (FTokens[mIndex].Offset < ATo) do
  begin
    mToken := FTokens[mIndex];
    if (mToken.Kind = TPascalTokenKind.Directive) or IsSectionKeyword(mToken.Offset) then
    begin
      if (mToken.Kind = TPascalTokenKind.Directive) and IsConditional(mToken) and (FReason = '') then
      begin
        FReason := cTexts[TUnitSplitWriterText.Conditional].Fmt([mToken.StartPos.Line + 1]);
      end;
      if mToken.Kind = TPascalTokenKind.Directive then
      begin
        ADirectives := ADirectives + mToken.Text + FBreak;
        if SwitchOf(mToken.Text, mSwitch) then
        begin
          SetSwitch(FSwitches, mSwitch);
        end;
      end;
      Result := Result + Copy(FText, mCopied + 1, mToken.Offset - mCopied);
      mCopied := TokenEnd(mToken);
    end;
    Inc(mIndex);
  end;
  if mCopied < ATo then
  begin
    Result := Result + Copy(FText, mCopied + 1, ATo - mCopied);
  end;
end;

function TSplitWriterRun.BodyStart(ASection: TSyntaxNode): Integer;
var
  mUses: TSyntaxNode;
  mToken: Integer;
begin
  mUses := ASection.FindChild(TSyntaxKind.UsesClause);
  if mUses <> nil then
  begin
    Exit(mUses.EndOffset);
  end;
  mToken := FTree.FirstTokenFrom(ASection.StartOffset);
  Result := TokenEnd(FTokens[mToken]);
end;

function TSplitWriterRun.BodyEnd: Integer;
var
  mIndex: Integer;
begin
  // Anfang von initialization bzw. begin, sonst das abschließende end.
  for mIndex := 0 to FTree.Root.ChildCount - 1 do
  begin
    if FTree.Root[mIndex].Kind = TSyntaxKind.InitializationSection then
    begin
      Exit(FTree.Root[mIndex].StartOffset);
    end;
  end;
  Result := FinalEnd;
end;

function TSplitWriterRun.FinalEnd: Integer;
var
  mIndex: Integer;
begin
  for mIndex := High(FTokens) downto 0 do
  begin
    if FTokens[mIndex].IsKeyword('end') then
    begin
      Exit(FTokens[mIndex].Offset);
    end;
  end;
  Result := Length(FText);
end;

procedure TSplitWriterRun.AddChunk(AGroup: Integer; AInterface: Boolean; const AChunk: TSplitChunk);
begin
  if AChunk.Text = '' then
  begin
    Exit;
  end;
  if AInterface then
  begin
    FUnits[AGroup].InterfaceChunks := FUnits[AGroup].InterfaceChunks + [AChunk];
  end
  else
  begin
    FUnits[AGroup].ImplementationChunks := FUnits[AGroup].ImplementationChunks + [AChunk];
  end;
end;

procedure TSplitWriterRun.AddLoose(AInterface: Boolean; const AText: string);
var
  mChunk: TSplitChunk;
begin
  mChunk := Default(TSplitChunk);
  mChunk.Text := TrimBlankLines(AText);
  mChunk.Section := -1;
  AddChunk(FKeeper, AInterface, mChunk);
end;

procedure TSplitWriterRun.AddSwitches(AGroup: Integer; AInterface: Boolean);
var
  mSwitch: TSplitSwitch;
  mChunk: TSplitChunk;
begin
  mChunk := Default(TSplitChunk);
  mChunk.Section := -1;
  for mSwitch in FSwitches do
  begin
    if IsMissing(FUnits[AGroup].Switches, mSwitch) then
    begin
      mChunk.Text := mChunk.Text + mSwitch.Text + FBreak;
      SetSwitch(FUnits[AGroup].Switches, mSwitch);
    end;
  end;
  mChunk.Text := TrimBlankLines(mChunk.Text);
  AddChunk(AGroup, AInterface, mChunk);
end;

procedure TSplitWriterRun.AddPart(const APart: TDeclarationPart; const ALeading: string);
var
  mChunk, mHeader: TSplitChunk;
  mGroup, mSection: Integer;
  mToInterface: Boolean;
begin
  mGroup := GroupOfPart(APart);
  mSection := SectionOf(APart.DeclOffset);
  mChunk := Default(TSplitChunk);
  mChunk.Text := TrimBlankLines(ALeading + Copy(FText, APart.StartOffset + 1, APart.EndOffset - APart.StartOffset));
  mChunk.Section := mSection;
  if mSection >= 0 then
  begin
    mChunk.Keyword := FSections[mSection].Keyword;
  end;
  mChunk.Tight := APart.Kind in [TDeclarationPartKind.Constant, TDeclarationPartKind.Variable];
  // Methodenrümpfe (TFoo.Bar) bleiben im implementation-Teil; ins interface kommt ihre Klasse.
  mToInterface := not APart.InInterface and FExported.ContainsKey(LowerCase(APart.Owner)) and
    ((APart.Kind <> TDeclarationPartKind.Routine) or SameText(APart.Name, APart.Owner));
  if APart.InInterface then
  begin
    FUnits[mGroup].Declared := FUnits[mGroup].Declared + APart.Names;
  end;
  // Die Ausgangsunit behält ihre Direktiven an Ort und Stelle.
  if mGroup <> FKeeper then
  begin
    AddSwitches(mGroup, APart.InInterface or mToInterface);
  end;
  if not mToInterface then
  begin
    AddChunk(mGroup, APart.InInterface, mChunk);
  end
  else if APart.Kind = TDeclarationPartKind.Routine then
  begin
    // Kopf ins interface, Rumpf bleibt.
    mHeader := Default(TSplitChunk);
    mHeader.Section := -1;
    mHeader.Text := '  ' + Trim(Copy(FText, APart.DeclOffset + 1, APart.HeaderEndOffset - APart.DeclOffset));
    if not EndsStr(';', mHeader.Text) then
    begin
      mHeader.Text := mHeader.Text + ';';
    end;
    AddChunk(mGroup, True, mHeader);
    AddChunk(mGroup, False, mChunk);
    NoteMoved(mGroup, APart.DeclOffset, APart.HeaderEndOffset);
  end
  else
  begin
    AddChunk(mGroup, True, mChunk);
    NoteMoved(mGroup, APart.DeclOffset, APart.EndOffset);
  end;
end;

function TSplitWriterRun.Region(AFrom, ATo: Integer; AInterface: Boolean): Boolean;
var
  mPart: TDeclarationPart;
  mCursor: Integer;
  mLeading, mDirectives: string;
begin
  mCursor := AFrom;
  for mPart in FParts do
  begin
    if (mPart.DeclOffset < AFrom) or (mPart.DeclOffset >= ATo) or (mPart.Kind = TDeclarationPartKind.Section) then
    begin
      Continue;
    end;
    mLeading := GapText(mCursor, mPart.StartOffset, mDirectives);
    if mDirectives <> '' then
    begin
      AddLoose(AInterface, mDirectives);
    end;
    AddPart(mPart, mLeading);
    mCursor := mPart.EndOffset;
  end;
  mLeading := GapText(mCursor, ATo, mDirectives);
  AddLoose(AInterface, mLeading + mDirectives);
  Result := FReason = '';
end;

procedure TSplitWriterRun.AddTail;
var
  mPart: TDeclarationPart;
  mStart, mGroup: Integer;
begin
  // initialization/finalization: Text bis vor das abschließende end, in die Gruppe des Teils.
  for mPart in FParts do
  begin
    if mPart.Kind = TDeclarationPartKind.Section then
    begin
      mGroup := GroupOfPart(mPart);
      mStart := BodyEnd;
      FUnits[mGroup].Tail := TrimBlankLines(Copy(FText, mStart + 1, FinalEnd - mStart));
      Exit;
    end;
  end;
end;

function TSplitWriterRun.UsesText(AUses: TSyntaxNode; const AExtra: TArray<string>): string;
var
  mName: string;
begin
  if AUses = nil then
  begin
    if Length(AExtra) = 0 then
    begin
      Exit('');
    end;
    Result := 'uses' + FBreak + '  ' + string.Join(',' + FBreak + '  ', AExtra) + ';';
    Exit;
  end;
  Result := Copy(FText, AUses.StartOffset + 1, AUses.EndOffset - AUses.StartOffset);
  if Length(AExtra) = 0 then
  begin
    Exit;
  end;
  // Vor das abschließende Semikolon.
  Result := TrimRight(Copy(Result, 1, Length(Result) - 1));
  for mName in AExtra do
  begin
    Result := Result + ',' + FBreak + '  ' + mName;
  end;
  Result := Result + ';';
end;

function TSplitWriterRun.MergedUses(AFirst, ASecond: TSyntaxNode; const AExtra: TArray<string>): string;
var
  mName: string;
  mItemsStart: Integer;
begin
  // Die Einträge von ASecond (nach dem Schlüsselwort bis vor das Semikolon, wörtlich) hinter die von AFirst.
  if ASecond = nil then
  begin
    Exit(UsesText(AFirst, AExtra));
  end;
  if AFirst = nil then
  begin
    Exit(UsesText(ASecond, AExtra));
  end;
  mItemsStart := TokenEnd(FTokens[FTree.FirstTokenFrom(ASecond.StartOffset)]);
  Result := UsesText(AFirst, nil);
  Result := TrimRight(Copy(Result, 1, Length(Result) - 1)) + ',' +
    TrimRight(Copy(FText, mItemsStart + 1, ASecond.EndOffset - 1 - mItemsStart));
  for mName in AExtra do
  begin
    Result := Result + ',' + FBreak + '  ' + mName;
  end;
  Result := Result + ';';
end;

function TSplitWriterRun.ExtraUses(AGroup: Integer; AInterface: Boolean): TArray<string>;
var
  mUse: TUnitSplitUse;
begin
  Result := nil;
  for mUse in FProposal.Groups[AGroup].Uses_ do
  begin
    if mUse.InInterface = AInterface then
    begin
      Result := Result + [FProposal.Groups[mUse.Target].UnitName];
    end;
  end;
end;

function TSplitWriterRun.HeaderDirectives: string;
var
  mToken: TPascalToken;
begin
  Result := '';
  for mToken in FTokens do
  begin
    if mToken.Offset >= FIntf.StartOffset then
    begin
      Break;
    end;
    if mToken.Kind = TPascalTokenKind.Directive then
    begin
      Result := Result + mToken.Text + FBreak;
    end;
  end;
end;

function TSplitWriterRun.RenderChunks(const AChunks: TArray<TSplitChunk>): string;
var
  mIndex, mSection: Integer;
begin
  Result := '';
  mSection := -2;
  for mIndex := 0 to High(AChunks) do
  begin
    if (AChunks[mIndex].Section <> mSection) or (AChunks[mIndex].Section < 0) then
    begin
      if Result <> '' then
      begin
        Result := Result + FBreak;
      end;
      if AChunks[mIndex].Keyword <> '' then
      begin
        Result := Result + AChunks[mIndex].Keyword + FBreak;
      end;
    end
    else if not (AChunks[mIndex].Tight and AChunks[mIndex - 1].Tight) then
    begin
      Result := Result + FBreak;
    end;
    mSection := AChunks[mIndex].Section;
    Result := Result + AChunks[mIndex].Text + FBreak;
  end;
end;

procedure TSplitWriterRun.NoteMoved(AGroup, AFrom, ATo: Integer);
var
  mIndex: Integer;
  mName: string;
begin
  mIndex := FTree.FirstTokenFrom(AFrom);
  while (mIndex >= 0) and (mIndex <= High(FTokens)) and (FTokens[mIndex].Offset < ATo) do
  begin
    if FTokens[mIndex].Kind = TPascalTokenKind.Identifier then
    begin
      mName := LowerCase(FTokens[mIndex].Text);
      if IndexStr(mName, FUnits[AGroup].Moved) < 0 then
      begin
        FUnits[AGroup].Moved := FUnits[AGroup].Moved + [mName];
      end;
    end;
    Inc(mIndex);
  end;
end;

function TSplitWriterRun.UsesItems(AUses: TSyntaxNode): TArray<string>;
var
  mIndex: Integer;
  mItem: TSyntaxNode;
begin
  Result := nil;
  if AUses = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to AUses.ChildCount - 1 do
  begin
    mItem := AUses[mIndex];
    if (mItem.Kind = TSyntaxKind.UsedUnit) and (mItem.Name <> '') then
    begin
      Result := Result + [Copy(FText, mItem.StartOffset + 1, mItem.EndOffset - mItem.StartOffset)];
    end;
  end;
end;

function TSplitWriterRun.HasTrivia(AUses: TSyntaxNode): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  if AUses = nil then
  begin
    Exit;
  end;
  mIndex := FTree.FirstTokenFrom(AUses.StartOffset);
  while (mIndex >= 0) and (mIndex <= High(FTokens)) and (FTokens[mIndex].Offset < AUses.EndOffset) do
  begin
    if FTokens[mIndex].Kind in [TPascalTokenKind.Directive, TPascalTokenKind.Comment] then
    begin
      Exit(True);
    end;
    Inc(mIndex);
  end;
end;

function TSplitWriterRun.MovedUses(AGroup: Integer; out AAll: Boolean): TArray<string>;
var
  mImpl: TSyntaxNode;
  mIndex: Integer;
  mItem, mName: string;
begin
  Result := nil;
  AAll := False;
  mImpl := FImpl.FindChild(TSyntaxKind.UsesClause);
  if (mImpl = nil) or (Length(FUnits[AGroup].Moved) = 0) then
  begin
    Exit;
  end;
  if not Assigned(FDeclares) or HasTrivia(mImpl) then
  begin
    AAll := AGroup <> FKeeper;
    Exit;
  end;
  for mIndex := 0 to mImpl.ChildCount - 1 do
  begin
    if (mImpl[mIndex].Kind <> TSyntaxKind.UsedUnit) or (mImpl[mIndex].Name = '') then
    begin
      Continue;
    end;
    mItem := Copy(FText, mImpl[mIndex].StartOffset + 1, mImpl[mIndex].EndOffset - mImpl[mIndex].StartOffset);
    for mName in FUnits[AGroup].Moved do
    begin
      if FDeclares(mImpl[mIndex].Name, mName) then
      begin
        Result := Result + [mItem];
        Break;
      end;
    end;
  end;
end;

function TSplitWriterRun.RenderUses(AGroup: Integer; out AImplementation: string): string;
var
  mIntf, mImpl: TSyntaxNode;
  mMoved, mRest: TArray<string>;
  mAll: Boolean;
  mItem: string;
begin
  mIntf := FIntf.FindChild(TSyntaxKind.UsesClause);
  mImpl := FImpl.FindChild(TSyntaxKind.UsesClause);
  mMoved := MovedUses(AGroup, mAll);
  if mAll then
  begin
    Result := MergedUses(mIntf, mImpl, ExtraUses(AGroup, True));
    AImplementation := UsesText(nil, ExtraUses(AGroup, False));
    Exit;
  end;
  Result := UsesText(mIntf, mMoved + ExtraUses(AGroup, True));
  if Length(mMoved) = 0 then
  begin
    AImplementation := UsesText(mImpl, ExtraUses(AGroup, False));
    Exit;
  end;
  mRest := nil;
  for mItem in UsesItems(mImpl) do
  begin
    if IndexStr(mItem, mMoved) < 0 then
    begin
      mRest := mRest + [mItem];
    end;
  end;
  AImplementation := UsesText(nil, mRest + ExtraUses(AGroup, False));
end;

function TSplitWriterRun.Render(AGroup: Integer): string;
var
  mUses, mImplUses, mChunks: string;
begin
  if AGroup = FKeeper then
  begin
    Result := TrimRight(Copy(FText, 1, FIntf.StartOffset)) + FBreak + FBreak;
  end
  else
  begin
    Result := 'unit ' + FProposal.Groups[AGroup].UnitName + ';' + FBreak + FBreak;
    if HeaderDirectives <> '' then
    begin
      Result := Result + HeaderDirectives + FBreak;
    end;
  end;
  Result := Result + 'interface' + FBreak + FBreak;
  mUses := RenderUses(AGroup, mImplUses);
  if mUses <> '' then
  begin
    Result := Result + mUses + FBreak + FBreak;
  end;
  mChunks := RenderChunks(FUnits[AGroup].InterfaceChunks);
  if mChunks <> '' then
  begin
    Result := Result + mChunks + FBreak;
  end;
  Result := Result + 'implementation' + FBreak + FBreak;
  if mImplUses <> '' then
  begin
    Result := Result + mImplUses + FBreak + FBreak;
  end;
  mChunks := RenderChunks(FUnits[AGroup].ImplementationChunks);
  if mChunks <> '' then
  begin
    Result := Result + mChunks + FBreak;
  end;
  if FUnits[AGroup].Tail <> '' then
  begin
    Result := Result + FUnits[AGroup].Tail + FBreak + FBreak;
  end;
  Result := Result + 'end.' + FBreak;
end;

procedure TSplitWriterRun.IndexGroups;
var
  mGroup: Integer;
  mName: string;
begin
  for mGroup := 0 to High(FProposal.Groups) do
  begin
    for mName in FProposal.Groups[mGroup].Members do
    begin
      FGroupOf.AddOrSetValue(LowerCase(mName), mGroup);
    end;
    for mName in FProposal.Groups[mGroup].ToInterface do
    begin
      FExported.AddOrSetValue(LowerCase(mName), True);
    end;
  end;
end;

function TSplitWriterRun.Files: TArray<TUnitSplitFile>;
var
  mGroup: Integer;
  mFile: TUnitSplitFile;
begin
  Result := nil;
  mFile := Default(TUnitSplitFile);
  mFile.UnitName := FProposal.Groups[FKeeper].UnitName;
  mFile.Keeps := True;
  mFile.Text := Render(FKeeper);
  mFile.Declared := FUnits[FKeeper].Declared;
  Result := Result + [mFile];
  for mGroup := 0 to High(FProposal.Groups) do
  begin
    if (mGroup <> FKeeper) and (Length(FProposal.Groups[mGroup].Members) > 0) then
    begin
      mFile.UnitName := FProposal.Groups[mGroup].UnitName;
      mFile.Keeps := False;
      mFile.Text := Render(mGroup);
      mFile.Declared := FUnits[mGroup].Declared;
      Result := Result + [mFile];
    end;
  end;
end;

function TSplitWriterRun.Run(out AFiles: TArray<TUnitSplitFile>): Boolean;
begin
  AFiles := nil;
  Result := False;
  if (FTree = nil) or (FTree.Root = nil) or (FTree.Root.Kind <> TSyntaxKind.UnitFile) then
  begin
    FReason := cTexts[TUnitSplitWriterText.NotAUnit].Text;
    Exit;
  end;
  FIntf := FTree.Root.FindChild(TSyntaxKind.InterfaceSection);
  FImpl := FTree.Root.FindChild(TSyntaxKind.ImplementationSection);
  if (FIntf = nil) or (FImpl = nil) then
  begin
    FReason := cTexts[TUnitSplitWriterText.NotAUnit].Text;
    Exit;
  end;
  if not Check then
  begin
    Exit;
  end;
  FTokens := FTree.Tokens;
  FParts := TDeclarationParts.Collect(FTree);
  CollectSections(FIntf);
  CollectSections(FImpl);
  IndexGroups;
  SetLength(FUnits, Length(FProposal.Groups));
  if not Region(BodyStart(FIntf), FImpl.StartOffset, True) or not Region(BodyStart(FImpl), BodyEnd, False) then
  begin
    Exit;
  end;
  AddTail;
  AFiles := Files;
  Result := True;
end;

{ TUnitSplitWriter }

class function TUnitSplitWriter.IsUnitName(const AName: string): Boolean;
var
  mPart: string;
  mIndex: Integer;
begin
  Result := AName <> '';
  for mPart in AName.Split(['.']) do
  begin
    if (mPart = '') or not CharInSet(mPart[1], ['A'..'Z', 'a'..'z', '_']) then
    begin
      Exit(False);
    end;
    for mIndex := 2 to Length(mPart) do
    begin
      if not CharInSet(mPart[mIndex], ['A'..'Z', 'a'..'z', '0'..'9', '_']) then
      begin
        Exit(False);
      end;
    end;
  end;
end;

class function TUnitSplitWriter.Write(const AText: string; ATree: TSyntaxTree; const AProposal: TUnitSplitProposal;
  out AFiles: TArray<TUnitSplitFile>; out AReason: string): Boolean;
begin
  Result := TUnitSplitWriter.Write(AText, ATree, AProposal, nil, AFiles, AReason);
end;

class function TUnitSplitWriter.Write(const AText: string; ATree: TSyntaxTree; const AProposal: TUnitSplitProposal;
  const ADeclares: TUnitSplitDeclares; out AFiles: TArray<TUnitSplitFile>; out AReason: string): Boolean;
var
  mRun: TSplitWriterRun;
begin
  mRun := TSplitWriterRun.Create(AText, ATree, AProposal, ADeclares);
  try
    Result := mRun.Run(AFiles);
    AReason := mRun.Reason;
  finally
    mRun.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Architecture.UnitSplit.Writer', cTexts);

end.
