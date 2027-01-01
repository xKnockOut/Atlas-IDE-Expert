/// <summary>Sammelt den Inhalt eines Hovers (THoverInfo) an einer Stelle: Deklaration, Dokumentationskommentar, Werte,
/// Typen und weitere Abschnitte des Symbols.</summary>
/// <remarks>Die Deklaration ist die erste Zeile der Fundstelle ab ihrem Anfang. Der
/// Dokumentationskommentar sind die ///-Zeilen direkt darüber, zerlegt von
/// TXmlDoc samt &lt;inheritdoc/&gt; (TLspDocumentation, #654). Bei Methoden mit
/// getrennter Implementierung gilt die Deklaration (TDefinitions).
/// Bei Klassen folgen die published-Properties und Ereignisse samt geerbter
/// (TPublishedMembers). Auf einem Attribut (#119) zusätzlich die Konstruktoren
/// der Attributklasse, bei Argumenten die mit passender Parameterzahl.
/// Zahlenliterale zeigen ihre Schreibweisen, Bezeichner von System ohne
/// Quelltext die eingebaute Beschreibung (#880), Unit-Namen den Dateinamen
/// und den Inhalt der Unit (#1921, TLspHoverUnitContents).</remarks>
unit Lsp.Internals.Hover.Lookup;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Lsp.Internals.Hover.Info;

type
  TLspHoverLookup = class
  public
    /// <summary>Hover-Inhalt an APosition; ATreeText ist der Text von ATree, ADelphiVersion der Release-Name für
    /// die DocWiki-Links ('' = neueste).</summary>
    class function InfoAt(const ASource: THoverSource; ATree: TSyntaxTree; const ATreeText, AFileName: string;
      const APosition: TTextPosition; const ADelphiVersion: string): THoverInfo; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.OrdinalConstants,
  Atlas.Common.Pascal.Lexer,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Files,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Pascal.SystemIntrinsics,
  Atlas.Common.Semantics.SystemIntrinsicSymbols,
  Atlas.Common.Pascal.Attributes,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Pascal.XmlDoc,
  Atlas.Common.Dfm.FormInfo,
  Atlas.Common.Semantics.Definitions,
  Lsp.Internals.Documentation,
  Lsp.Internals.Hover.DocWiki,
  Lsp.Internals.WinApiDocs,
  Lsp.Internals.MessageHandlers,
  Lsp.Internals.HoverValues,
  Lsp.Internals.HoverTypes,
  Atlas.Common.Index.PublishedMembers,
  Atlas.Common.Index.PublishedMembersCache,
  Lsp.Internals.Hover.UnitContents,
  Lsp.Internals.Hover.Bindings,
  Lsp.Internals.Hover.EventBindings,
  Lsp.Internals.Hover.MemberTable,
  Atlas.Common.Semantics.RaiseAnalysis,
  Atlas.Common.Dfm.Contract,
  Atlas.Common.Dfm.EventHandlers,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Semantics.Rationale,
  Atlas.Common.Diagnostics.RequestScope,
  Atlas.Text.Lines,
  Atlas.Text.PathKeys,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Rationale.Entries;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TLookupText = (PossibleElement, PossibleElements);

const
  cTexts: array[TLookupText] of TAtlasText = (
    (De: ' · 1 mögliches Element'; En: ' · 1 possible element'),
    (De: ' · %s mögliche Elemente'; En: ' · %s possible elements'));

{$SCOPEDENUMS OFF}

/// <summary>Fester Wert des Aufzählungswerts AMember („Fuenf = 5“) aus den Quellzeilen ALines in AExpression;
/// False ohne „=“.</summary>
function FixedExpression(const ALines: TArray<string>; const AMember: TIndexSymbol; out AExpression: string): Boolean;
var
  mText: string;
  mToken: TPascalToken;
begin
  AExpression := '';
  mText := AMember.Range.TextIn(ALines);
  for mToken in TPascalLexer.Tokenize(mText) do
  begin
    if mToken.IsSymbol('=') then
    begin
      AExpression := Copy(mText, mToken.Offset + 2, MaxInt);
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Ordinalzahl des Aufzählungswerts AMember der Unit AUnit mit den Zeilen ALines: Position im Typ, hinter
/// einem festen Wert von dort gezählt. False, wenn der feste Wert ein Ausdruck ist, der sich nicht ohne
/// Namensauflösung auswerten lässt.</summary>
function EnumOrdinal(const AUnit: TUnitIndex; const ALines: TArray<string>; const AMember: TIndexSymbol;
  out AOrdinal: Int64): Boolean;
var
  mSymbol: TIndexSymbol;
  mExpression: string;
begin
  AOrdinal := -1;
  Result := True;
  for mSymbol in AUnit.Symbols do
  begin
    if (mSymbol.Kind <> TIndexSymbolKind.EnumMember) or not SameText(mSymbol.Container, AMember.Container) then
    begin
      Continue;
    end;
    if FixedExpression(ALines, mSymbol, mExpression) then
    begin
      Result := TOrdinalConstants.Evaluate(mExpression, nil, AOrdinal);
    end
    else
    begin
      Inc(AOrdinal);
    end;
    if mSymbol.SelectionRange.StartPos = AMember.SelectionRange.StartPos then
    begin
      Exit;
    end;
  end;
end;

/// <summary>Zahl der Werte der Aufzählung ABaseType laut Index; -1, wenn sie sich nicht auflösen lässt.</summary>
function EnumMemberCount(AResolver: TNameResolver; const AUnit: TUnitIndex; const ABaseType: string): Integer;
var
  mResolved: TResolvedSymbol;
  mEnumUnit: TUnitIndex;
  mSymbol: TIndexSymbol;
begin
  Result := -1;
  if not (AResolver.ResolveTypeFrom(AUnit, ABaseType, mResolved) and
    (mResolved.SymbolKind = TIndexSymbolKind.EnumType) and AResolver.DeclaringUnit(mResolved, mEnumUnit)) then
  begin
    Exit;
  end;
  Result := 0;
  for mSymbol in mEnumUnit.Symbols do
  begin
    if (mSymbol.Kind = TIndexSymbolKind.EnumMember) and SameText(mSymbol.Container, mResolved.Name) then
    begin
      Inc(Result);
    end;
  end;
end;

/// <summary>Bei Mengentypen "set of TBar · 4 mögliche Elemente" (#38); Aufzählungen über den Index gezählt.
/// '' bei anderen Typen.</summary>
function SetTypeValue(AResolver: TNameResolver; const AUnit: TUnitIndex; const ADeclaration: string): string;
var
  mBaseType: string;
  mCount: Integer;
begin
  Result := '';
  if not THoverValues.SetBaseType(ADeclaration, mBaseType) then
  begin
    Exit;
  end;
  mCount := THoverValues.BaseTypeCount(mBaseType);
  if mCount < 0 then
  begin
    mCount := EnumMemberCount(AResolver, AUnit, mBaseType);
  end;
  Result := 'set of ' + mBaseType;
  if mCount = 1 then
  begin
    Result := Result + cTexts[TLookupText.PossibleElement].Text;
  end
  else if mCount >= 0 then
  begin
    Result := Result + cTexts[TLookupText.PossibleElements].Fmt([IntToStr(mCount)]);
  end;
end;

/// <summary>Text der Formulardatei neben AUnitFile (.dfm vor .fmx); die geöffnete Datei AOpenFile aus AOpenText.
/// '' ohne Formulardatei.</summary>
function FormText(const AUnitFile, AOpenFile, AOpenText: string; const AReadText: TDocumentReadText;
  out AFormFile: string): string;
var
  mExtension: string;
begin
  Result := '';
  for mExtension in TArray<string>.Create('.dfm', '.fmx') do
  begin
    AFormFile := ChangeFileExt(AUnitFile, mExtension);
    if TPathKeys.Same(AFormFile, AOpenFile) then
    begin
      Result := AOpenText;
    end
    else if not (Assigned(AReadText) and AReadText(AFormFile, Result)) then
    begin
      Result := '';
    end;
    if Result <> '' then
    begin
      Break;
    end;
  end;
end;

/// <summary>Konstruktor ASymbol steht in der Deklaration der Klasse AClass (Zeilen dazwischen).</summary>
function IsOwnConstructor(const ASymbol, AClass: TIndexSymbol; const ALines: TArray<string>): Boolean;
begin
  Result := (ASymbol.Kind = TIndexSymbolKind.Constructor_) and SameText(ASymbol.Container, AClass.Name) and
    (ASymbol.Range.StartPos.Line > AClass.Range.StartPos.Line) and
    (ASymbol.Range.StartPos.Line < AClass.Range.EndPos.Line) and (ASymbol.Range.StartPos.Line <= High(ALines));
end;

/// <summary>Konstruktoren von AClass in AUnit, die AArgCount Argumente annehmen; passt keiner, alle.</summary>
function AttributeConstructors(const AUnit: TUnitIndex; const AClass: TIndexSymbol; const ALines: TArray<string>;
  AArgCount: Integer): string;
var
  mSymbol: TIndexSymbol;
  mAll, mMatching, mLine: string;
begin
  mAll := '';
  mMatching := '';
  for mSymbol in AUnit.Symbols do
  begin
    if IsOwnConstructor(mSymbol, AClass, ALines) then
    begin
      mLine := Trim(ALines[mSymbol.Range.StartPos.Line]);
      mAll := mAll + IfThen(mAll <> '', #10) + mLine;
      if (AArgCount >= mSymbol.MinArgs) and (AArgCount <= mSymbol.MaxArgs) then
      begin
        mMatching := mMatching + IfThen(mMatching <> '', #10) + mLine;
      end;
    end;
  end;
  Result := IfThen(mMatching <> '', mMatching, mAll);
end;

/// <summary>Leser, der jede Datei in diesem Hover-Lauf nur einmal liest. Die Zwischenspeicher für Mitglieder,
/// Standard-Property und Nachrichten prüfen bei jedem Hover, ob die Texte ihrer Dateien (bei TButton mehrere
/// hundert KB je Vorfahr-Unit) noch dieselben sind, und lasen sie dafür jeweils neu von der Platte. Eigene Routine,
/// damit die anonyme Methode nur diese Kopien einfängt.</summary>
function MemoReader(const AInner: TDocumentReadText; ACache: TDictionary<string, string>): TDocumentReadText;
begin
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := ACache.TryGetValue(TPathKeys.KeyOf(AFileName), AText);
      if not Result then
      begin
        AText := '';
        Result := Assigned(AInner) and AInner(AFileName, AText);
        if Result then
        begin
          ACache.AddOrSetValue(TPathKeys.KeyOf(AFileName), AText);
        end;
      end;
    end;
end;

/// <summary>Leser für TPublishedMembers: die eigene Datei kommt aus dem Editor, nicht von der Platte. Eigene
/// Routine, damit die anonyme Methode nur diese Kopien einfängt.</summary>
function MemberReader(const AFileName, ATreeText: string; const AReadText: TDocumentReadText): TMemberReadText;
begin
  Result :=
    function(const AName: string; out AText: string): Boolean
    begin
      Result := TPathKeys.Same(AName, AFileName);
      if Result then
      begin
        AText := ATreeText;
      end
      else
      begin
        Result := Assigned(AReadText) and AReadText(AName, AText);
      end;
    end;
end;

/// <summary>Derselbe Leser für TMessageHandlers.</summary>
function MessageReader(const AFileName, ATreeText: string; const AReadText: TDocumentReadText): TMessageReadText;
begin
  Result :=
    function(const AName: string; out AText: string): Boolean
    begin
      Result := TPathKeys.Same(AName, AFileName);
      if Result then
      begin
        AText := ATreeText;
      end
      else
      begin
        Result := Assigned(AReadText) and AReadText(AName, AText);
      end;
    end;
end;

type
  /// <summary>Ein Hover-Lauf: Felder statt Locals, Schritte als Methoden.</summary>
  THoverLookupRun = class
  private
    FSource: THoverSource;
    FReads: TDictionary<string, string>;
    /// <summary>Eigener Zwischenspeicher, wenn die Quelle keinen mitbringt; sonst nil.</summary>
    FOwnMembers: TPublishedMembersCache;
    FTree: TSyntaxTree;
    FTreeText: string;
    FFileName: string;
    FPosition: TTextPosition;
    FDelphiVersion: string;
    FInfo: THoverInfo;
    /// <summary>Erstes Ziel der Definition.</summary>
    FTarget: TDefinitionTarget;
    /// <summary>Text und Zeilen der Datei des Ziels.</summary>
    FText: string;
    FLines: TArray<string>;
    FOwner: TUnitIndex;
    FSelfName: string;
    FTypeSymbol: Boolean;
    FDocSymbol: TResolvedSymbol;
    FDocContainer: string;
    /// <summary>Zeilen je Datei (groß) für die XMLDoc von „Kann auslösen“.</summary>
    FDocLines: TDictionary<string, TArray<string>>;
    function TryNumber: Boolean;
    function TryIntrinsic: Boolean;
    function FindTarget: Boolean;
    function TryUnitName: Boolean;
    function ReadDeclaration: Boolean;
    function FindOwnerUnit: Boolean;
    function IsTargetSymbol(const ASymbol: TIndexSymbol): Boolean;
    function ValueOf(const ASymbol: TIndexSymbol): string;
    procedure ApplySymbol(const ASymbol: TIndexSymbol);
    /// <summary>Mitgliedertabelle (#3076) und „Kann auslösen“ (#2598).</summary>
    procedure ApplyParts(const ASymbol: TIndexSymbol);
    procedure ApplyDocumentation;
    function IsGenericMember: Boolean;
    function EventComponent: string;
    procedure ApplyEvents(const ASymbol: TIndexSymbol);
    function SiteTypeName: string;
    procedure ApplyMembers(const ASymbol: TIndexSymbol);
    function RaiseDocsOf(const ASymbol: TResolvedSymbol): TArray<string>;
    function RaiseDocs: TRaiseDocLookup;
    procedure ApplyRaises;
    procedure ApplyBindings;
    procedure ApplyTypes;
    function IsTargetClass(const ASymbol: TIndexSymbol): Boolean;
    function MessagesOf(const AClassName: string): string;
    function MessagesInOtherUnit(const AClassName: string; const AReader: TMemberReadText): string;
    procedure ApplyClass(const ASymbol: TIndexSymbol);
  public
    constructor Create(const ASource: THoverSource; ATree: TSyntaxTree; const ATreeText, AFileName: string;
      const APosition: TTextPosition);
    destructor Destroy; override;
    function Run(const ADelphiVersion: string): THoverInfo;
  end;

{ THoverLookupRun }

constructor THoverLookupRun.Create(const ASource: THoverSource; ATree: TSyntaxTree; const ATreeText,
  AFileName: string; const APosition: TTextPosition);
begin
  inherited Create;
  FSource := ASource;
  FReads := TDictionary<string, string>.Create;
  FSource.ReadText := MemoReader(ASource.ReadText, FReads);
  if FSource.MemberCache = nil then
  begin
    FOwnMembers := TPublishedMembersCache.Create;
    FSource.MemberCache := FOwnMembers;
  end;
  FTree := ATree;
  FTreeText := ATreeText;
  FFileName := AFileName;
  FPosition := APosition;
  FDocLines := TDictionary<string, TArray<string>>.Create;
end;

destructor THoverLookupRun.Destroy;
begin
  FDocLines.Free;
  FSource.ReadText := nil;
  FReads.Free;
  FOwnMembers.Free;
  inherited Destroy;
end;

function THoverLookupRun.TryNumber: Boolean;
var
  mToken: TPascalToken;
  mNumber: Int64;
begin
  // Zahlenliteral unter dem Cursor: Schreibweisen statt Deklaration.
  Result := False;
  for mToken in FTree.Tokens do
  begin
    if (mToken.Kind = TPascalTokenKind.Number) and (TTextPosition.Compare(mToken.StartPos, FPosition) <= 0) and
      (TTextPosition.Compare(FPosition, mToken.EndPos) < 0) then
    begin
      if THoverValues.TryParseNumber(mToken.Text, mNumber) then
      begin
        FInfo.Declaration := mToken.Text;
        FInfo.Value := THoverValues.FormatNumber(mNumber);
      end
      else
      begin
        TRequestDiagnostics.Reason('numberUnparsed');
      end;
      Exit(True);
    end;
  end;
end;

function THoverLookupRun.TryIntrinsic: Boolean;
var
  mName: string;
  mIntrinsic: TSystemIntrinsic;
begin
  // Bezeichner von System ohne Quelltext (#880): Kopf und Beschreibung aus der eingebauten Liste.
  Result := TSystemIntrinsicSymbols.NameAt(FTree, FPosition, mName);
  if not Result then
  begin
    Exit;
  end;
  for mIntrinsic in TSystemIntrinsics.Find(mName) do
  begin
    if FInfo.Declaration <> '' then
    begin
      FInfo.Declaration := FInfo.Declaration + #10;
    end;
    FInfo.Declaration := FInfo.Declaration + mIntrinsic.Declaration;
    if FInfo.Documentation = '' then
    begin
      FInfo.Documentation := mIntrinsic.Documentation;
    end;
  end;
  FInfo.UnitName := 'System';
end;

function THoverLookupRun.FindTarget: Boolean;
var
  mTargets: TArray<TDefinitionTarget>;
begin
  mTargets := TDefinitions.Targets(FSource.Resolver, FSource.Index, FTree, FFileName, FPosition, True);
  Result := Length(mTargets) > 0;
  if Result then
  begin
    FTarget := mTargets[0];
  end
  else if not TryIntrinsic then
  begin
    // Grundcodes für das Diagnoselog (#647).
    TRequestDiagnostics.Reason('noTarget');
  end;
end;

function THoverLookupRun.TryUnitName: Boolean;
var
  mUnit: TUnitIndex;
  mText: string;
begin
  // Unit-Namen: Ziel ist der Dateianfang. Vor dem Lesen der Datei prüfen, denn dafür wird ihr Text nicht gebraucht.
  Result := (FTarget.Range.StartPos = TTextPosition.Create(0, 0)) and (FTarget.Range.EndPos = FTarget.Range.StartPos)
    and not TPathKeys.Same(FTarget.FileName, FFileName);
  if not Result then
  begin
    Exit;
  end;
  if FSource.Index.FindFile(FTarget.FileName, mUnit) then
  begin
    FInfo.Declaration := 'unit ' + mUnit.UnitName + ';';
    FInfo.DocWikiUrl := TDocWiki.Url(FDelphiVersion, mUnit.UnitName, '', '');
    FInfo.Rationale := TRationale.DecodeAll(mUnit.Rationale);
    FInfo.UnitContents := TLspHoverUnitContents.Select(TLspHoverUnitContents.Collect(mUnit, FTree.Tokens),
      THoverUnitMode.All);
  end;
  FInfo.Documentation := '`' + FTarget.FileName + '`';
  // Doku der Unit aus dem ///-Block über unit (#4023), vor dem Dateinamen.
  if Assigned(FSource.ReadText) and FSource.ReadText(FTarget.FileName, mText) then
  begin
    FInfo.Doc := TXmlDoc.Parse(TXmlDoc.UnitDoc(TTextLines.SplitLines(mText)));
    if not FInfo.Doc.IsEmpty then
    begin
      FInfo.Documentation := FInfo.Doc.ToMarkdown + #10#10 + FInfo.Documentation;
    end;
  end;
end;

/// <summary>Kommentar hinter ARange in derselben Zeile ("FAnzahl: Integer; // Zähler"); '' ohne oder wenn dort
/// weiterer Code steht (folgende Parameter).</summary>
function TrailingComment(const ALines: TArray<string>; const ARange: TTextRange): string;
var
  mTail: string;
begin
  mTail := Copy(ALines[ARange.EndPos.Line], ARange.EndPos.Character + 1, MaxInt);
  if TrimLeft(mTail).StartsWith('//') or TrimLeft(mTail).StartsWith('{') or TrimLeft(mTail).StartsWith('(*') then
  begin
    Result := mTail;
  end
  else
  begin
    Result := '';
  end;
end;

function THoverLookupRun.ReadDeclaration: Boolean;
var
  mStart: TTextPosition;
  mOwn, mSpanned: string;
begin
  if TPathKeys.Same(FTarget.FileName, FFileName) then
  begin
    FText := FTreeText;
  end
  else if not (Assigned(FSource.ReadText) and FSource.ReadText(FTarget.FileName, FText)) then
  begin
    TRequestDiagnostics.Reason('declarationUnreadable');
    Exit(False);
  end;
  FLines := TTextLines.SplitLines(FText);
  mStart := FTarget.Range.StartPos;
  Result := (mStart.Line >= 0) and (mStart.Line <= High(FLines));
  if not Result then
  begin
    TRequestDiagnostics.Reason('declarationOutOfRange');
    Exit;
  end;
  FInfo.Declaration := TrimRight(Copy(FLines[mStart.Line], mStart.Character + 1, MaxInt));
  // Klammern über mehrere Zeilen (Aufzählung mit Kommentaren je Wert, lange Parameterliste): ganz zeigen.
  if THoverValues.SpannedDeclaration(FLines, mStart.Line, mStart.Character, mSpanned) then
  begin
    FInfo.Declaration := mSpanned;
  end;
  // Mehrere Namen in einer Deklaration (A, B: Integer): Der Bereich gilt für die ganze Liste, gezeigt wird nur
  // der gehoverte Name mit seinem Typ, bei Parametern ohne die folgenden.
  if (FTarget.Range.EndPos.Line <= High(FLines)) and THoverValues.NameDeclaration(FTarget.Range.TextIn(FLines),
    FTarget.SelectionRange.TextIn(FLines), mOwn) then
  begin
    FInfo.Declaration := TrimRight(mOwn + TrailingComment(FLines, FTarget.Range));
  end;
  FInfo.Doc := TXmlDoc.Parse(TXmlDoc.CommentAbove(FLines, mStart.Line));
  FInfo.Documentation := FInfo.Doc.ToMarkdown;
  FInfo.FileName := FTarget.FileName;
  FInfo.Line := FTarget.SelectionRange.StartPos.Line;
  FInfo.Character := FTarget.SelectionRange.StartPos.Character;
end;

function THoverLookupRun.FindOwnerUnit: Boolean;
begin
  // Aus einer Include-Datei (#500): die einbindende Unit, die Datei dahinter. Die eigene Datei
  // auch ohne Index (noch nicht gespeichert bzw. nicht im Projekt) aus dem Baum.
  Result := TIndexFiles.UnitOf(FSource.Index, FTarget.FileName, FOwner);
  if not Result and TPathKeys.Same(FTarget.FileName, FFileName) then
  begin
    FOwner := TIndexExtractor.Extract(FTree, FFileName);
    Result := True;
  end;
  if not Result then
  begin
    TRequestDiagnostics.Reason('unitNotIndexed');
  end
  else if not TPathKeys.Same(FTarget.FileName, FOwner.FileName) then
  begin
    FInfo.UnitName := FOwner.UnitName + ' (' + ExtractFileName(FTarget.FileName) + ')';
  end
  else if not TPathKeys.Same(FTarget.FileName, FFileName) then
  begin
    FInfo.UnitName := FOwner.UnitName;
  end;
end;

function THoverLookupRun.IsTargetSymbol(const ASymbol: TIndexSymbol): Boolean;
begin
  Result := (ASymbol.SelectionRange.StartPos = FTarget.SelectionRange.StartPos) and
    TPathKeys.Same(FOwner.SymbolFile(ASymbol), FTarget.FileName);
end;

function THoverLookupRun.ValueOf(const ASymbol: TIndexSymbol): string;
var
  mOrdinal: Int64;
begin
  Result := '';
  case ASymbol.Kind of
    TIndexSymbolKind.Constant:
      // Ganze Deklaration: Mengen und Texte über mehrere Zeilen (Resourcestrings, #38).
      Result := THoverValues.ConstantValue(FTarget.Range.OneLineIn(FLines));
    TIndexSymbolKind.TypeAlias:
      Result := SetTypeValue(FSource.Resolver, FOwner, FTarget.Range.OneLineIn(FLines));
    TIndexSymbolKind.EnumMember:
      if EnumOrdinal(FOwner, FLines, ASymbol, mOrdinal) then
      begin
        Result := 'Ord = ' + IntToStr(mOrdinal);
      end;
  else
    // Andere Arten haben keinen Wert für die Kopfzeile.
  end;
end;

procedure THoverLookupRun.ApplySymbol(const ASymbol: TIndexSymbol);
var
  mFormFile: string;
begin
  FSelfName := ASymbol.Name;
  FDocSymbol := TResolvedSymbol.FromIndex(FOwner, ASymbol);
  FDocContainer := ASymbol.Container;
  if FDocContainer = '' then
  begin
    FDocContainer := ASymbol.Name;
  end;
  FInfo.Kind := TLspHoverTypes.KindOf(ASymbol.Kind, FInfo.Declaration);
  // Aufzählungswert: Die Zeile ab dem Namen enthält auch die folgenden Werte („B, C, D);“); gezeigt wird nur
  // dieser Wert mit seinem Typ, die Ordnungszahl steht als Wert darunter (wie in 2.2.5).
  if (ASymbol.Kind = TIndexSymbolKind.EnumMember) and (ASymbol.Container <> '') then
  begin
    FInfo.Declaration := ASymbol.Container + '.' + ASymbol.Name;
  end;
  FInfo.Rationale := TRationaleSelection.OfSymbol(FOwner, ASymbol);
  FTypeSymbol := (ASymbol.Container = '') and (ASymbol.Kind in [TIndexSymbolKind.ClassType,
    TIndexSymbolKind.ObjectType, TIndexSymbolKind.InterfaceType]);
  FInfo.DocWikiUrl := TDocWiki.Url(FDelphiVersion, FOwner.UnitName, ASymbol.Container, ASymbol.Name);
  if (ASymbol.Container = '') and TWinApiDocs.IsWinApiUnit(FOwner.UnitName) then
  begin
    FInfo.WinApi := TWinApiDocs.HoverText(ASymbol.Name);
  end;
  FInfo.Value := ValueOf(ASymbol);
  FInfo.Deprecation := THoverValues.Deprecation(ASymbol.Directives, ASymbol.DeprecatedText);
  if (ASymbol.Kind = TIndexSymbolKind.Field) and (ASymbol.Container <> '') then
  begin
    FInfo.FormValues := TFormInfo.FieldMarkdown(FormText(FTarget.FileName, FFileName, FTreeText, FSource.ReadText,
      mFormFile), mFormFile, ASymbol.Container, ASymbol.Name);
  end;
  if (ASymbol.Kind = TIndexSymbolKind.Property_) and FSource.EventBindings and TDfmProperty.IsEventName(ASymbol.Name)
    and TPublishedMembers.IsEventType(FSource.Index, MemberReader(FFileName, FTreeText, FSource.ReadText),
    ASymbol.TypeName) then
  begin
    ApplyEvents(ASymbol);
  end;
  ApplyParts(ASymbol);
end;

procedure THoverLookupRun.ApplyParts(const ASymbol: TIndexSymbol);
begin
  if FSource.TypeMembers and (ASymbol.Container = '') and (ASymbol.Kind in [TIndexSymbolKind.ClassType,
    TIndexSymbolKind.ObjectType, TIndexSymbolKind.RecordType, TIndexSymbolKind.InterfaceType]) then
  begin
    ApplyMembers(ASymbol);
  end;
  if FSource.Raises and (ASymbol.Kind in [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_,
    TIndexSymbolKind.Routine]) then
  begin
    ApplyRaises;
  end;
  if FSource.Effects and (ASymbol.Kind in [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_,
    TIndexSymbolKind.Routine]) then
  begin
    // Wirkungen (#3928) über die aufgerufenen Routinen, mit den Ausnahmen aus „Kann auslösen“, falls gesammelt.
    FInfo.Effects := FSource.EffectsOf(TLspDocumentation.Reader(FFileName, FTreeText, FSource.ReadText), FDocSymbol,
      FInfo.Raises);
  end;
end;

function THoverLookupRun.SiteTypeName: string;
var
  mNode: TSyntaxNode;
begin
  // Typ, in dessen Deklaration oder Methode die Hover-Stelle steht; '' außerhalb.
  Result := '';
  mNode := TSyntaxNodes.DeepestAt(FTree.Root, TLineTable.Build(FTreeText).OffsetAt(FPosition));
  while mNode <> nil do
  begin
    if mNode.Kind = TSyntaxKind.TypeDecl then
    begin
      Exit(mNode.EnclosingTypeName);
    end;
    if (mNode.Kind = TSyntaxKind.RoutineDecl) and (Pos('.', mNode.Name) > 0) then
    begin
      Exit(Copy(mNode.Name, 1, LastDelimiter('.', mNode.Name) - 1));
    end;
    mNode := mNode.Parent;
  end;
end;

procedure THoverLookupRun.ApplyMembers(const ASymbol: TIndexSymbol);
begin
  FInfo.MemberTable := TMemberTable.Collect(FSource.Index, FOwner, ASymbol,
    TMemberSite.Create(FFileName, SiteTypeName));
end;

function THoverLookupRun.RaiseDocsOf(const ASymbol: TResolvedSymbol): TArray<string>;
var
  mKey, mText: string;
  mLines: TArray<string>;
  mReader: TDocumentReadText;
  mDoc: TXmlDoc;
  mEntry: TXmlDocEntry;
begin
  Result := nil;
  mReader := TLspDocumentation.Reader(FFileName, FTreeText, FSource.ReadText);
  mKey := TPathKeys.KeyOf(ASymbol.FileName);
  if not FDocLines.TryGetValue(mKey, mLines) then
  begin
    mLines := nil;
    if (ASymbol.FileName <> '') and mReader(ASymbol.FileName, mText) then
    begin
      mLines := TLspDocumentation.SplitLines(mText);
    end;
    FDocLines.Add(mKey, mLines);
  end;
  if mLines = nil then
  begin
    Exit;
  end;
  mDoc := TLspDocumentation.Load(FSource.Resolver, ASymbol, mLines, ASymbol.Range.StartPos.Line, mReader,
    FSource.XmlDocAtBody);
  for mEntry in mDoc.Exceptions do
  begin
    Result := Result + [mEntry.Name];
  end;
end;

function THoverLookupRun.RaiseDocs: TRaiseDocLookup;
begin
  Result :=
    function(const ASymbol: TResolvedSymbol): TArray<string>
    begin
      Result := RaiseDocsOf(ASymbol);
    end;
end;

procedure THoverLookupRun.ApplyRaises;
begin
  // „Kann auslösen“ (#2598): raise, XMLDoc und RTL-Tabelle über die aufgerufenen Routinen.
  FInfo.Raises := TRaiseAnalysis.Collect(TRaiseSource.Create(FSource.Resolver, FSource.Index,
    TLspDocumentation.Reader(FFileName, FTreeText, FSource.ReadText), RaiseDocs(), FSource.RaiseCache,
    FSource.RaisesDepth), FDocSymbol);
end;

function THoverLookupRun.EventComponent: string;
var
  mTokens: TArray<TPascalToken>;
  mName: Integer;
begin
  // FButton.OnClick: nur die Belegungen von FButton; Self.OnClick und OnClick ohne Objekt: alle.
  mTokens := FTree.Tokens;
  mName := QualifierAt(mTokens, FPosition);
  Result := '';
  if (mName >= 0) and not SameText(mTokens[mName].Text, 'Self') then
  begin
    Result := mTokens[mName].Text;
  end;
end;

procedure THoverLookupRun.ApplyEvents(const ASymbol: TIndexSymbol);
var
  mForms: TArray<TEventHandlerForm>;
  mForm: TEventHandlerForm;
begin
  // Verdrahtete Handler (#2592) aus der Unit mit dem Hover und ihrer Formulardatei.
  mForms := nil;
  mForm.Text := FormText(FFileName, FFileName, FTreeText, FSource.ReadText, mForm.FileName);
  if mForm.Text <> '' then
  begin
    mForms := [mForm];
  end;
  FInfo.EventBindings := THoverEventBindings.Select(TEventHandlers.Collect(FFileName, FTreeText, mForms, True),
    ASymbol.Name, EventComponent);
end;

procedure THoverLookupRun.ApplyDocumentation;
begin
  // XMLDoc mit <inheritdoc/>, Doku am Methodenrumpf (#2426) und den Fundorten der cref-Verweise (#654).
  FInfo.Doc := TLspDocumentation.Load(FSource.Resolver, FDocSymbol, FLines, FTarget.Range.StartPos.Line,
    TLspDocumentation.Reader(FFileName, FTreeText, FSource.ReadText), FSource.XmlDocAtBody);
  FInfo.Documentation := FInfo.Doc.ToMarkdown;
  FInfo.DocTargets := TLspDocumentation.Targets(FSource.Resolver, FOwner, FDocContainer, FInfo.Doc);
end;

function THoverLookupRun.IsGenericMember: Boolean;
var
  mSymbol: TIndexSymbol;
begin
  // Nur Mitglieder eines generischen Typs: Die zweite Namensauflösung kostet sonst bei jedem Hover.
  Result := False;
  if FDocContainer = FSelfName then
  begin
    Exit;
  end;
  for mSymbol in FOwner.Symbols do
  begin
    if (mSymbol.TypeParams <> '') and (mSymbol.Container = '') and SameText(mSymbol.Name, FDocContainer) then
    begin
      Exit(True);
    end;
  end;
end;

procedure THoverLookupRun.ApplyBindings;
var
  mSite: THoverBindingSite;
begin
  // Typargumente der Instanz in die Deklaration einsetzen (#2566); Typen werden aus der eigenen Datei aufgelöst.
  if not FSource.GenericBindings or not IsGenericMember then
  begin
    Exit;
  end;
  mSite := Default(THoverBindingSite);
  mSite.Resolver := FSource.Resolver;
  if not TIndexFiles.UnitOf(FSource.Index, FFileName, mSite.FromUnit) then
  begin
    mSite.FromUnit := TIndexExtractor.Extract(FTree, FFileName);
  end;
  mSite.Tree := FTree;
  mSite.FileName := FFileName;
  mSite.Position := FPosition;
  mSite.TargetFile := FTarget.FileName;
  mSite.TargetStart := FTarget.SelectionRange.StartPos;
  FInfo.Bindings := THoverBindings.Apply(mSite, FInfo.Declaration);
end;

procedure THoverLookupRun.ApplyTypes;
var
  mChainName: string;
  mResolved: TResolvedSymbol;
begin
  // Typen in der Deklaration und Vererbungskette für den Atlas-Tooltip (#588).
  FInfo.Origin := TLspHoverTypes.Origin(FOwner.UnitName);
  FInfo.Links := TLspHoverTypes.Links(FSource.Resolver, FOwner, FInfo.Declaration, FSelfName);
  if not FTypeSymbol then
  begin
    Exit;
  end;
  mChainName := TLspHoverTypes.ClassRefTarget(FInfo.Declaration);
  if mChainName = '' then
  begin
    mChainName := FSelfName;
  end;
  if FSource.Resolver.ResolveTypeFrom(FOwner, mChainName, mResolved) then
  begin
    FInfo.ChainOf := mResolved.Name;
    FInfo.Ancestors := TLspHoverTypes.Chain(FSource.Resolver, mResolved);
  end;
end;

function THoverLookupRun.IsTargetClass(const ASymbol: TIndexSymbol): Boolean;
var
  mStart: TTextPosition;
begin
  mStart := FTarget.Range.StartPos;
  Result := (ASymbol.Kind = TIndexSymbolKind.ClassType) and (ASymbol.Container = '') and
    ((ASymbol.Range.StartPos = mStart) or (ASymbol.SelectionRange.StartPos = mStart)) and
    TPathKeys.Same(FOwner.SymbolFile(ASymbol), FTarget.FileName);
end;

function THoverLookupRun.MessagesOf(const AClassName: string): string;
var
  mReader: TMessageReadText;
begin
  mReader := MessageReader(FFileName, FTreeText, FSource.ReadText);
  if TPathKeys.Same(FTarget.FileName, FFileName) then
  begin
    Result := TMessageHandlers.Overview(FSource.Resolver, FTree, FFileName, AClassName, mReader,
      FSource.SourceOf).ToMarkdown;
    Exit;
  end;
  // Klasse in einer anderen Unit (oft VCL): ohne gemeinsamen Baum parst der Server die ganze Unit. Gemerkt wird
  // das Ergebnis, solange die gelesenen Dateien (die Unit und die Vorfahren) denselben Text haben.
  Result := FSource.MemberCache.Text(FSource.Index, 'messages|' + FTarget.FileName + '|' + AClassName,
    MemberReader(FFileName, FTreeText, FSource.ReadText),
    function(AReader: TMemberReadText): string
    begin
      Result := MessagesInOtherUnit(AClassName, AReader);
    end);
end;

/// <summary>Derselbe Leser als TMessageReadText; eigene Routine, damit die Methodenreferenz keinen fremden Rahmen
/// festhält.</summary>
function AsMessageReader(const AReader: TMemberReadText): TMessageReadText;
begin
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := AReader(AFileName, AText);
    end;
end;

function THoverLookupRun.MessagesInOtherUnit(const AClassName: string; const AReader: TMemberReadText): string;
var
  mText: string;
  mClassTree: TSyntaxTree;
begin
  // Über den Leser, damit die Unit selbst zu den geprüften Dateien gehört.
  if not AReader(FTarget.FileName, mText) then
  begin
    mText := FText;
  end;
  mClassTree := TSyntaxTreeCache.ParseFile(FTarget.FileName, mText, FSource.SourceOf);
  try
    Result := TMessageHandlers.Overview(FSource.Resolver, mClassTree, FTarget.FileName, AClassName,
      AsMessageReader(AReader), FSource.SourceOf).ToMarkdown;
  finally
    mClassTree.Free;
  end;
end;

procedure THoverLookupRun.ApplyClass(const ASymbol: TIndexSymbol);
var
  mUse: TAttributeUse;
  mReader: TMemberReadText;
begin
  if TAttributes.At(FTree, FPosition, mUse) then
  begin
    FInfo.Constructors := AttributeConstructors(FOwner, ASymbol, FLines, mUse.ArgCount);
  end;
  mReader := MemberReader(FFileName, FTreeText, FSource.ReadText);
  FInfo.PublishedItems := FSource.MemberCache.Collect(FSource.Index, ASymbol.Name, mReader);
  FInfo.DefaultProperty := FSource.MemberCache.DefaultProperty(FSource.Index, ASymbol.Name, mReader, FSource.SourceOf);
  FInfo.Members := TPublishedMembers.ToMarkdown(FInfo.PublishedItems, FInfo.DefaultProperty);
  FInfo.Messages := MessagesOf(ASymbol.Name);
end;

function THoverLookupRun.Run(const ADelphiVersion: string): THoverInfo;
var
  mSymbol: TIndexSymbol;
begin
  FDelphiVersion := ADelphiVersion;
  FInfo := Default(THoverInfo);
  if not TryNumber and FindTarget and not TryUnitName and ReadDeclaration and FindOwnerUnit then
  begin
    for mSymbol in FOwner.Symbols do
    begin
      if IsTargetSymbol(mSymbol) then
      begin
        ApplySymbol(mSymbol);
        Break;
      end;
    end;
    ApplyDocumentation;
    ApplyBindings;
    ApplyTypes;
    for mSymbol in FOwner.Symbols do
    begin
      if IsTargetClass(mSymbol) then
      begin
        ApplyClass(mSymbol);
        Break;
      end;
    end;
  end;
  Result := FInfo;
end;

{ TLspHoverLookup }

class function TLspHoverLookup.InfoAt(const ASource: THoverSource; ATree: TSyntaxTree; const ATreeText,
  AFileName: string; const APosition: TTextPosition; const ADelphiVersion: string): THoverInfo;
var
  mRun: THoverLookupRun;
begin
  mRun := THoverLookupRun.Create(ASource, ATree, ATreeText, AFileName, APosition);
  try
    Result := mRun.Run(ADelphiVersion);
  finally
    mRun.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Lsp.Internals.Hover.Lookup', cTexts);

end.
