/// <summary>Regel unused-public-member: öffentliches Mitglied wird im Projekt nie verwendet.</summary>
/// <remarks>
/// Regel unused-public-member (#1102, Gruppe „Stil und Metriken“): eine
/// public- oder published-Methode, -Konstante oder -Property (auf Wunsch auch
/// protected und Felder) bzw. eine Routine, Konstante, ein Typ oder eine
/// globale Variable aus dem interface-Teil (Option unitKinds, Typen und
/// Variablen seit #64), die in der ganzen Projektgruppe nirgends verwendet
/// wird. Erweitert unused-private-member (#1020) über die Grenze der Unit.
///
/// Bei Typen zählen Vorkommen in der eigenen Deklaration und in den Rümpfen
/// der eigenen Methoden (samt Methodenkopf TTyp.Name) nicht; ein Typ, den eine
/// Datei des Suchbereichs registriert (RegisterComponents …), gilt als
/// verwendet. Für Attributklassen (XyzAttribute) zählt auch die Kurzform [Xyz].
/// Zu keepAttributes und keepPatterns kommen deadCode.keepAttributes und
/// deadCode.keepPatterns aus den Einstellungen (#64).
///
/// Ablauf je Kandidat:
/// - Ausnahmen über den Dienst „gilt als verwendet“ (Semantics.ConsideredUsed).
/// - Dateien im Suchbereich (Projekt bzw. Projektgruppe, IProjectGroupFiles):
///   Nur Dateien, in denen der Name als Bezeichner vorkommt (Verwendungen im
///   Index, #492), werden geparst; jedes Vorkommen außer Deklarationen und dem
///   eigenen Rumpf wird über die Namensauflösung geprüft. Löst es nicht sicher
///   auf, zählt es als Verwendung.
/// - Formulardateien (Ereignis-Handler, Properties) und, mit
///   stringLiteralsCountAsUse, String-Literale mit genau dem Namen (RTTI).
/// - published-Mitglieder gelten als verwendet, solange eine Formulardatei des
///   Suchbereichs nicht lesbar ist, und für Klassen, die eine Datei des
///   Suchbereichs in RegisterComponents, RegisterClass oder RegisterClasses
///   nennt (Streaming und Objektinspektor erreichen sie über RTTI).
/// - Verwendungen nur in Testprojekten zählen mit testsCountAsUse = false nicht;
///   die Meldung nennt dann das Testprojekt.
///
/// Die Regel schweigt, solange die Projekte nicht vollständig indiziert sind,
/// eine Datei mit dem Namen nicht lesbar ist, die Unit Include-Dateien einbindet
/// oder ein Projekt der Unit eine Art hat, die nicht in projectKinds steht
/// (Vorgabe: nur Anwendungen; Packages und DLLs haben Nutzer außerhalb der
/// Gruppe).
/// </remarks>
unit Rules.Builtin.PublicMembers;

interface

uses
  Rules.Contract,
  Rules.Registry;

const
  cUnusedPublicMemberRuleId = 'unused-public-member';

type
  TUnusedPublicMemberRule = class(TInterfacedObject, IRule, IRuleCrossFile)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Liest die übrigen Dateien des Projekts, sobald sie prüfen kann.</summary>
    function ReadsOtherFiles(const AContext: TRuleContext): Boolean;
  end;

/// <summary>Trägt die Regel TUnusedPublicMemberRule in ARegistry ein.</summary>
procedure RegisterPublicMemberRules(const ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Extractor.TypeText,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.RoutineSignatures,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Pascal.DirectiveNames,
  Atlas.Common.Semantics.NameResolver,
  Rules.Derived,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Semantics.ConsideredUsed,
  Atlas.Text.Lines,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Names,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Projects.Contract.Group,
  Rules.Trees,
  Rules.Builtin.PublicMembers.Verdicts,
  Rules.Builtin.PublicMembers.Files;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TPublicMembersText = (GlobalVariable, PublicType, Searched, FileOne, FileMany, AndSep, FormOne, FormMany, OfGroup,
    OfProject, MarkPublic, NeverUsed, OnlyUsedIn, Title, FieldNoun, ConstantNoun, PropertyNoun, ClassVariableNoun,
    RoutineNoun, MethodNoun, PublishedKind, ProtectedNeuter, ProtectedKind, PublicNeuter, PublicKind);

const
  cTexts: array[TPublicMembersText] of TAtlasText = (
    (De: 'Globale Variable'; En: 'Global variable'),
    (De: 'Öffentlicher Typ'; En: 'Public type'),
    (De: 'Durchsucht: '; En: 'Searched: '),
    (De: 'Datei'; En: 'file'),
    (De: 'Dateien'; En: 'files'),
    (De: ' und '; En: ' and '),
    (De: 'Formular'; En: 'form'),
    (De: 'Formulare'; En: 'forms'),
    (De: ' der Projektgruppe'; En: ' of the project group'),
    (De: ' des Projekts'; En: ' of the project'),
    (De: 'Als bewusst öffentlich markieren (lsp-ignore)'; En: 'Mark as intentionally public (lsp-ignore)'),
    (De: '%s %s wird im Projekt nirgends verwendet.'; En: '%s %s is not used anywhere in the project.'),
    (De: '%s %s wird nur in %s verwendet.'; En: '%s %s is only used in %s.'),
    (De: 'Öffentliches Mitglied wird im Projekt nie verwendet'; En: 'Public member is never used in the project'),
    (De: 'Feld'; En: 'field'),
    (De: 'Konstante'; En: 'constant'),
    (De: 'Property'; En: 'property'),
    (De: 'Klassenvariable'; En: 'class variable'),
    (De: 'Routine'; En: 'routine'),
    (De: 'Methode'; En: 'method'),
    (De: 'Published-%s'; En: 'Published %s'),
    (De: 'Geschütztes %s'; En: 'Protected %s'),
    (De: 'Geschützte %s'; En: 'Protected %s'),
    (De: 'Öffentliches %s'; En: 'Public %s'),
    (De: 'Öffentliche %s'; En: 'Public %s'));

{$SCOPEDENUMS OFF}

const
  /// <summary>Aufrufe, die Klassen für Streaming und Objektinspektor bekannt machen.</summary>
  cRegisterCalls: array[0..2] of string = ('RegisterComponents', 'RegisterClass', 'RegisterClasses');

type
  TUsage = TPublicMemberUsage;

  /// <summary>Eine Datei im Suchbereich.</summary>
  TSearchFile = record
    FileName: string;
    /// <summary>Gehört nur zu Testprojekten.</summary>
    OnlyTests: Boolean;
    /// <summary>Name des ersten Testprojekts für die Meldung.</summary>
    TestProject: string;
  end;

/// <summary>"Öffentliche Methode", "Published-Property", "Geschütztes Feld" …</summary>
function KindText(const ASymbol: TIndexSymbol): string;
var
  mNoun: string;
  mNeuter: Boolean;
begin
  // Unit-Ebene (#64): Typen und globale Variablen.
  if ASymbol.Container = '' then
    case ASymbol.Kind of
      TIndexSymbolKind.Variable:
        Exit(cTexts[TPublicMembersText.GlobalVariable].Text);
      TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType, TIndexSymbolKind.RecordType,
      TIndexSymbolKind.InterfaceType, TIndexSymbolKind.EnumType, TIndexSymbolKind.TypeAlias:
        Exit(cTexts[TPublicMembersText.PublicType].Text);
    else
      // Übrige Arten: nichts zu tun.
    end;
  mNeuter := ASymbol.Kind = TIndexSymbolKind.Field;
  case ASymbol.Kind of
    TIndexSymbolKind.Field:
      mNoun := cTexts[TPublicMembersText.FieldNoun].Text;
    TIndexSymbolKind.Constant:
      mNoun := cTexts[TPublicMembersText.ConstantNoun].Text;
    TIndexSymbolKind.Property_:
      mNoun := cTexts[TPublicMembersText.PropertyNoun].Text;
    TIndexSymbolKind.Variable:
      mNoun := cTexts[TPublicMembersText.ClassVariableNoun].Text;
    TIndexSymbolKind.Routine:
      mNoun := cTexts[TPublicMembersText.RoutineNoun].Text;
  else
    mNoun := cTexts[TPublicMembersText.MethodNoun].Text;
  end;
  // Das Geschlecht des Nomens zählt nur im Deutschen; die englischen Texte sind gleich.
  case ASymbol.Visibility of
    TIndexVisibility.Published:
      Result := cTexts[TPublicMembersText.PublishedKind].Fmt([mNoun]);
    TIndexVisibility.Protected, TIndexVisibility.StrictProtected:
      if mNeuter then
      begin
        Result := cTexts[TPublicMembersText.ProtectedNeuter].Fmt([mNoun]);
      end
      else
      begin
        Result := cTexts[TPublicMembersText.ProtectedKind].Fmt([mNoun]);
      end;
  else
    if mNeuter then
    begin
      Result := cTexts[TPublicMembersText.PublicNeuter].Fmt([mNoun]);
    end
    else
    begin
      Result := cTexts[TPublicMembersText.PublicKind].Fmt([mNoun]);
    end;
  end;
end;

function VisibilityKey(AVisibility: TIndexVisibility): string;
begin
  case AVisibility of
    TIndexVisibility.Published:
      Result := 'published';
    TIndexVisibility.Protected, TIndexVisibility.StrictProtected:
      Result := 'protected';
    TIndexVisibility.Public:
      Result := 'public';
  else
    Result := '';
  end;
end;

function MemberKindKey(const ASymbol: TIndexSymbol): string;
begin
  case ASymbol.Kind of
    TIndexSymbolKind.Method, TIndexSymbolKind.Routine:
      Result := 'method';
    TIndexSymbolKind.Constant:
      Result := 'constant';
    TIndexSymbolKind.Property_:
      Result := 'property';
    TIndexSymbolKind.Field:
      Result := 'field';
    TIndexSymbolKind.Variable:
      Result := 'classVar';
  else
    Result := '';
  end;
end;

/// <summary>Kennung für die Option unitKinds (#64); '' für Arten, die die Regel auf Unit-Ebene nicht prüft
/// (Helfer werden über den erweiterten Typ verwendet).</summary>
function UnitKindKey(const ASymbol: TIndexSymbol): string;
begin
  case ASymbol.Kind of
    TIndexSymbolKind.Routine:
      Result := 'routine';
    TIndexSymbolKind.Constant:
      Result := 'constant';
    TIndexSymbolKind.Variable:
      Result := 'variable';
    TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType, TIndexSymbolKind.RecordType,
    TIndexSymbolKind.InterfaceType, TIndexSymbolKind.EnumType, TIndexSymbolKind.TypeAlias:
      Result := 'type';
  else
    Result := '';
  end;
end;

function IsTypeSymbol(const ASymbol: TIndexSymbol): Boolean;
begin
  Result := (ASymbol.Container = '') and (UnitKindKey(ASymbol) = 'type');
end;

/// <summary>Kurzform einer Attributklasse ([Behalten] für BehaltenAttribute), sonst ''.</summary>
function AttributeShortName(const ASymbol: TIndexSymbol): string;
begin
  Result := '';
  if (ASymbol.Kind = TIndexSymbolKind.ClassType) and (Length(ASymbol.Name) > Length('Attribute')) and
    EndsText('Attribute', ASymbol.Name) then
  begin
    Result := Copy(ASymbol.Name, 1, Length(ASymbol.Name) - Length('Attribute'));
  end;
end;

/// <summary>Ist ARoutine (Rumpf im implementation-Teil) die Umsetzung von ASymbol? Bei Überladungen zählen nur
/// gleiche Parametertypen; der Rumpf einer anderen Überladung ruft ASymbol auf, das ist eine Verwendung.</summary>
function IsOwnOverload(const ASymbol: TIndexSymbol; ARoutine: TSyntaxNode): Boolean;
var
  mMin, mMax: Integer;
  mTypes: TArray<string>;
begin
  Result := True;
  if not ASymbol.HasDirective('overload') then
  begin
    Exit;
  end;
  TIndexTypeText.ParamInfo(ARoutine, mMin, mMax, mTypes);
  // Rumpf ohne Parameterliste (Delphi erlaubt sie wegzulassen): nicht zuzuordnen, wie bisher als eigener Rumpf.
  if (mTypes = nil) and (ASymbol.ParamTypes <> nil) then
  begin
    Exit;
  end;
  Result := AnsiSameText(string.Join(',', mTypes), string.Join(',', ASymbol.ParamTypes));
end;

function SamePosition(const A, B: TTextPosition): Boolean;
begin
  Result := (A.Line = B.Line) and (A.Character = B.Character);
end;

function Contains(const AItems: TArray<string>; const AItem: string): Boolean;
begin
  Result := IndexText(AItem, AItems) >= 0;
end;

/// <summary>Bindet die Unit mit {$I …} bzw. {$INCLUDE …} Dateien ein?</summary>
function HasIncludes(const ATokens: TArray<TPascalToken>): Boolean;
var
  mToken: TPascalToken;
  mName: string;
begin
  for mToken in ATokens do
  begin
    if mToken.Kind = TPascalTokenKind.Directive then
    begin
      mName := TDirectiveNames.LeadingName(TDirectiveNames.Body(mToken.Text));
      if SameText(mName, 'I') or SameText(mName, 'INCLUDE') then
      begin
        Exit(True);
      end;
    end;
  end;
  Result := False;
end;

/// <summary>Steht bei AIndex ein Aufruf RegisterComponents, RegisterClass oder RegisterClasses mit Klammer?</summary>
function IsRegisterCall(const ATokens: TArray<TPascalToken>; AIndex: Integer): Boolean;
begin
  Result := (ATokens[AIndex].Kind = TPascalTokenKind.Identifier) and
    (IndexText(TTextNames.WithoutAmpersand(ATokens[AIndex].Text), cRegisterCalls) >= 0) and ATokens[AIndex + 1].IsSymbol('(');
end;

/// <summary>Nennen die Argumente ab der öffnenden Klammer bei AOpen bis zur schließenden die Klasse AClass?
/// RegisterComponents('Seite', [TA, TB]), RegisterClass(TA).</summary>
function ArgumentsName(const ATokens: TArray<TPascalToken>; AOpen: Integer; const AClass: string): Boolean;
var
  mAt, mDepth: Integer;
begin
  Result := False;
  mDepth := 0;
  mAt := AOpen;
  while not Result and (mAt <= High(ATokens)) do
  begin
    if ATokens[mAt].IsSymbol('(') then
    begin
      Inc(mDepth);
    end
    else if ATokens[mAt].IsSymbol(')') then
    begin
      Dec(mDepth);
      if mDepth = 0 then
      begin
        Exit;
      end;
    end
    else
    begin
      Result := (ATokens[mAt].Kind = TPascalTokenKind.Identifier) and SameText(TTextNames.WithoutAmpersand(ATokens[mAt].Text), AClass);
    end;
    Inc(mAt);
  end;
end;

/// <summary>Nennt ein Aufruf RegisterComponents, RegisterClass oder RegisterClasses in ATokens die Klasse
/// AClass?</summary>
function RegistersIn(const ATokens: TArray<TPascalToken>; const AClass: string): Boolean;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(ATokens) - 1 do
  begin
    if IsRegisterCall(ATokens, mIndex) and ArgumentsName(ATokens, mIndex + 1, AClass) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Steht das String-Literal ALiteral (samt Hochkommas) in ATokens?</summary>
function LiteralIn(const ATokens: TArray<TPascalToken>; const ALiteral: string): Boolean;
var
  mToken: TPascalToken;
begin
  for mToken in ATokens do
  begin
    if (mToken.Kind = TPascalTokenKind.StringLiteral) and SameText(mToken.Text, ALiteral) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>"1 Datei" bzw. "12 Dateien".</summary>
function Counted(ACount: Integer; const AOne, AMany: string): string;
begin
  if ACount = 1 then
  begin
    Result := '1 ' + AOne;
  end
  else
  begin
    Result := Format('%d %s', [ACount, AMany]);
  end;
end;

/// <summary>Erste Deklaration von ASymbol (im Typ bzw. im interface-Teil)? Merkt sie in ASeen.</summary>
function FirstDeclaration(const ASymbol: TIndexSymbol; ASeen: TDictionary<string, Boolean>): Boolean;
var
  mKey: string;
begin
  if ASymbol.Unavailable or (ASymbol.FileName <> '') then
  begin
    Exit(False);
  end;
  // Nur die erste Deklaration entscheidet, nicht der Rumpf; Überladungen einzeln. Auch eine nicht gewünschte
  // Deklaration (protected) zählt als gesehen, sonst prüfte die Regel den Rumpf, der im Index als public steht.
  mKey := LowerCase(ASymbol.Container + '.' + ASymbol.Name + '(' + string.Join(',', ASymbol.ParamTypes) + ')');
  Result := not ASeen.ContainsKey(mKey);
  if Result then
  begin
    ASeen.Add(mKey, True);
  end;
end;

type
  /// <summary>Optionen der Regel.</summary>
  TPublicMemberOptions = record
    Visibilities, MemberKinds, ProjectKinds, UnitKinds: TArray<string>;
    UnitLevel, WholeGroup, TestsCount, StringsCount: Boolean;
    class function Read(const AOptions: string): TPublicMemberOptions; static;
    /// <summary>Gehören alle Projekte von AFileName zu einer erlaubten Art?</summary>
    function KindsAllowed(const AProjects: TArray<TGroupProject>; const AFileName: string): Boolean;
    /// <summary>Prüft die Regel ASymbol nach Art und Sichtbarkeit?</summary>
    function Wanted(const ASymbol: TIndexSymbol): Boolean;
  end;

  /// <summary>Welche Vorkommen eines Namens in einer Datei keine Verwendung sind.</summary>
  TOccurrenceFilter = record
    /// <summary>Deklarationen mit dem Namen.</summary>
    Declared: TArray<TTextPosition>;
    /// <summary>Eigene Rümpfe bzw. die eigene Typdeklaration.</summary>
    Bodies: TArray<TTextRange>;
    function Excludes(const APosition: TTextPosition): Boolean;
  end;

  /// <summary>Dateien und Formulare im Suchbereich samt gelesenen Texten.</summary>
  TSearchArea = class
  private
    FContext: TRuleContext;
    FFiles: TList<TSearchFile>;
    FForms: TList<string>;
    FTexts: TDictionary<string, string>;
    // Klassen (Kurzname, klein) -> in RegisterComponents/RegisterClass(es) genannt; je Prüfung einmal.
    FRegistered: TDictionary<string, Boolean>;
    // Dateien, die einen Registrieraufruf nennen (samt der eigenen); nil, solange nicht gesucht. Einmal je
    // Prüfung statt je Klasse: Sonst fragt jede Klasse alle Dateien des Projekts erneut ab.
    FRegisterFiles: TList<TSearchFile>;
    // Nennt eine Datei einen Registrieraufruf, ohne dass der Index es sicher sagt? Dann gilt jede Klasse als
    // registriert.
    FRegisterUnknown: Boolean;
    // Antworten außerhalb der eigenen Datei über Prüfläufe hinweg (Formulare lesbar, registrierte Klassen); gehört
    // dem Lauf.
    FVerdicts: TPublicMemberVerdicts;
    // Namen je Datei (String-Literale, Formularnamen) für diesen Lauf, über dem Vorrat des Laufs.
    FNames: TPublicMemberRunNames;
    // Kandidaten je Name aus dem Wortindex und die schon geparsten Bäume anderer Dateien; nil bis zum ersten Bedarf.
    FCandidates: TPublicMemberFiles;
    FTrees: TPublicMemberTrees;
    procedure AddSource(ASeen: TDictionary<string, Integer>; const AProject: TGroupProject; const ASource: string);
    procedure AddForms(ASeen: TDictionary<string, Integer>; const AProject: TGroupProject);
    /// <summary>Nennt AFile einen der Registrieraufrufe? AUnknown: für einen ist es nicht sicher.</summary>
    function MentionsRegisterCall(const AFile: string; out AUnknown: Boolean): Boolean;
    function FileRegisters(const AEntry: TSearchFile; const AShort: string): Boolean;
    /// <summary>Sucht einmal die anderen Dateien mit Registrieraufruf (FRegisterFiles, FRegisterUnknown).</summary>
    procedure FindRegisterFiles;
    /// <summary>Registriert eine andere Datei des Suchbereichs die Klasse AShort?</summary>
    function OthersRegister(const AShort: string): Boolean;
  public
    constructor Create(const AContext: TRuleContext; AVerdicts: TPublicMemberVerdicts; ANames: TPublicMemberNames);
    destructor Destroy; override;
    procedure Collect(const AProjects: TArray<TGroupProject>);
    function IsOwnFile(const AFile: string): Boolean;
    function TextOf(const AFile: string; out AText: string): Boolean;
    function InForms(const AName: string): Boolean;
    /// <summary>Ist eine Formulardatei des Suchbereichs nicht lesbar? Dann können published-Methoden dort als
    /// Handler stehen.</summary>
    function FormUnreadable: Boolean;
    /// <summary>Registriert eine Datei des Suchbereichs die Klasse AContainer (RegisterComponents,
    /// RegisterClass, RegisterClasses)? Nicht lesbare Dateien mit einem dieser Aufrufe zählen als ja.</summary>
    function IsRegistered(const AContainer: string): Boolean;
    /// <summary>Kommt AName als String-Literal ('Name') in einer anderen Datei des Suchbereichs vor?</summary>
    function InOtherStrings(const AName: string): Boolean;
    /// <summary>Kommt AName als String-Literal ('Name') in der eigenen Datei vor?</summary>
    function InOwnStrings(const AName: string): Boolean;
    /// <summary>Durchsuchter Bereich für den Befund-Hover: "Durchsucht: 214 Units und 37 Formulare der
    /// Projektgruppe".</summary>
    function SearchedText(AWholeGroup: Boolean): string;
    /// <summary>Plätze in Files, in denen einer der Namen ANames stehen kann; ohne Wortindex alle.</summary>
    function FilesNaming(const ANames: TArray<string>): TArray<Integer>;
    /// <summary>Syntaxbaum der anderen Datei AFile; nil, wenn sie nicht lesbar ist. Gehört dem Suchbereich.
    /// </summary>
    function TreeOf(const AFile: string): TSyntaxTree;
    property Files: TList<TSearchFile> read FFiles;
    property Forms: TList<string> read FForms;
  end;

  /// <summary>Ein Lauf von unused-public-member über eine Datei.</summary>
  TPublicMemberScan = class
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FOptions: TPublicMemberOptions;
    FCache: IRuleDerivedCache;
    FLocal: TUnitIndex;
    FLines: TArray<string>;
    FLineBreak: string;
    FResolver: TNameResolver;
    FConsidered: TConsideredUsed;
    FArea: TSearchArea;
    // Antworten außerhalb der eigenen Datei, aus dem Gedächtnis der Regeln oder neu; gehört dem Lauf, bis
    // Remember sie zurücklegt.
    FVerdicts: TPublicMemberVerdicts;
    // Namen je Datei für die Suche ohne Namensauflösung, über Prüfläufe hinweg im Gedächtnis der Regeln; gehört dem
    // Lauf, bis Remember sie zurücklegt.
    FNames: TPublicMemberNames;
    FFingerprint: string;
    function IsTarget(const AResolved: TResolvedSymbol; const ASymbol: TIndexSymbol; AAmbiguous: Boolean): Boolean;
    /// <summary>Deklarationen mit dem Namen in AFile: dort ist der Name keine Verwendung.</summary>
    function DeclaredAt(const AFile, AName: string): TArray<TTextPosition>;
    /// <summary>Bereiche von ASymbol in der eigenen Datei, deren Vorkommen keine Verwendung sind: die Rümpfe der
    /// Routine (Rekursion), bei Typen die Deklaration und die Rümpfe ihrer Methoden samt Kopf (#64).</summary>
    function OwnRanges(const ASymbol: TIndexSymbol): TArray<TTextRange>;
    /// <summary>Löst das Vorkommen bei APosition auf ASymbol auf? Nicht sicher auflösbar zählt als ja.</summary>
    function ResolvesTo(ATree: TSyntaxTree; const AFile: string; const APosition: TTextPosition;
      const ASymbol: TIndexSymbol): Boolean;
    function TokenUses(ATree: TSyntaxTree; const AFile: string; const ASymbol: TIndexSymbol;
      const AToken: TPascalToken; const AFilter: TOccurrenceFilter; const AShort: string): Boolean;
    /// <summary>Verwendet ATree (Datei AFile) ASymbol? Nicht sicher auflösbare Vorkommen zählen als Verwendung.
    /// </summary>
    function UsedInTree(ATree: TSyntaxTree; const AFile: string; const ASymbol: TIndexSymbol): Boolean;
    /// <summary>Kommt der Name von ASymbol (bei Attributklassen auch die Kurzform) in AFile vor?</summary>
    function NameInFile(const AFile: string; const ASymbol: TIndexSymbol): TNameAnswer;
    /// <summary>Verwendet AFile ASymbol (AUsed)? False, wenn das nicht sicher zu beantworten ist.</summary>
    function UsedIn(const AFile: string; const ASymbol: TIndexSymbol; out AUsed: Boolean): Boolean;
    /// <summary>Used: verwendet oder nicht sicher; OnlyTests: verwendet, zählt aber nicht; sonst Unused.</summary>
    function FileUsage(const AEntry: TSearchFile; const ASymbol: TIndexSymbol): TUsage;
    /// <summary>Wo außerhalb der eigenen Datei wird ASymbol verwendet (andere Dateien, Formulare, Strings)?
    /// </summary>
    function OtherUsage(const ASymbol: TIndexSymbol): TPublicMemberVerdict;
    /// <summary>Wo wird ASymbol verwendet? ATestProject: das Testprojekt bei OnlyTests. Was nicht sicher zu
    /// beantworten ist, gilt als Used.</summary>
    function UsageOf(const ASymbol: TIndexSymbol; out ATestProject: string): TUsage;
    /// <summary>Fingerabdruck dessen, wovon die Antworten außerhalb der eigenen Datei abhängen; '' = nicht merken.
    /// </summary>
    function Fingerprint: string;
    /// <summary>Schlüssel im Gedächtnis der Regeln.</summary>
    function MemoryKey: string;
    /// <summary>Antworten früherer Läufe mit demselben Fingerabdruck, sonst leer.</summary>
    procedure Recall;
    /// <summary>Antworten für den nächsten Lauf ablegen, auch nach einem Abbruch: Jede ist vollständig.</summary>
    procedure Remember;
    function IgnoreFix(const ASymbol: TIndexSymbol): TRuleFix;
    /// <summary>Gilt ASymbol ohne Suche als verwendet (Ausnahmen, Streaming über RTTI)?</summary>
    function IsExempt(const ASymbol: TIndexSymbol): Boolean;
    procedure CheckSymbol(const ASymbol: TIndexSymbol);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport;
      const AOptions: TPublicMemberOptions);
    destructor Destroy; override;
    procedure Run(const AProjects: TArray<TGroupProject>);
  end;

{ TPublicMemberOptions }

class function TPublicMemberOptions.Read(const AOptions: string): TPublicMemberOptions;
begin
  Result.Visibilities := TRuleOptions.Strings(AOptions, 'visibilities', ['public', 'published']);
  Result.MemberKinds := TRuleOptions.Strings(AOptions, 'memberKinds', ['method', 'constant', 'property']);
  Result.ProjectKinds := TRuleOptions.Strings(AOptions, 'projectKinds', ['application']);
  Result.UnitLevel := TRuleOptions.Bool(AOptions, 'unitLevel', True);
  Result.UnitKinds := TRuleOptions.Strings(AOptions, 'unitKinds', ['routine', 'constant', 'type', 'variable']);
  Result.WholeGroup := not SameText(TRuleOptions.Text(AOptions, 'scope', 'projectGroup'), 'project');
  Result.TestsCount := TRuleOptions.Bool(AOptions, 'testsCountAsUse', True);
  Result.StringsCount := TRuleOptions.Bool(AOptions, 'stringLiteralsCountAsUse', True);
end;

function TPublicMemberOptions.KindsAllowed(const AProjects: TArray<TGroupProject>; const AFileName: string): Boolean;
var
  mProject: TGroupProject;
  mSource: string;
begin
  for mProject in AProjects do
  begin
    for mSource in mProject.Sources do
    begin
      if SameText(mSource, AFileName) and not Contains(ProjectKinds, ProjectKindKey(mProject.Kind)) then
      begin
        Exit(False);
      end;
    end;
  end;
  Result := True;
end;

function TPublicMemberOptions.Wanted(const ASymbol: TIndexSymbol): Boolean;
begin
  if ASymbol.Unavailable or (ASymbol.FileName <> '') then
  begin
    Exit(False);
  end;
  // Unit-Ebene: Arten aus unitKinds (#64), unabhängig von memberKinds.
  if ASymbol.Container = '' then
  begin
    Exit(UnitLevel and ASymbol.InInterface and (UnitKindKey(ASymbol) <> '') and
      Contains(UnitKinds, UnitKindKey(ASymbol)));
  end;
  Result := Contains(MemberKinds, MemberKindKey(ASymbol)) and (ASymbol.Kind in [TIndexSymbolKind.Method,
    TIndexSymbolKind.Constant, TIndexSymbolKind.Property_, TIndexSymbolKind.Field, TIndexSymbolKind.Variable]) and
    Contains(Visibilities, VisibilityKey(ASymbol.Visibility));
end;

{ TOccurrenceFilter }

function TOccurrenceFilter.Excludes(const APosition: TTextPosition): Boolean;
var
  mSkip: TTextPosition;
begin
  for mSkip in Declared do
  begin
    if SamePosition(mSkip, APosition) then
    begin
      Exit(True);
    end;
  end;
  Result := TTextRange.AnyEncloses(Bodies, APosition);
end;

{ TSearchArea }

constructor TSearchArea.Create(const AContext: TRuleContext; AVerdicts: TPublicMemberVerdicts;
  ANames: TPublicMemberNames);
begin
  inherited Create;
  FContext := AContext;
  FVerdicts := AVerdicts;
  FNames := TPublicMemberRunNames.Create(ANames, TextOf);
  FFiles := TList<TSearchFile>.Create;
  FForms := TList<string>.Create;
  FTexts := TDictionary<string, string>.Create;
  FRegistered := TDictionary<string, Boolean>.Create;
end;

destructor TSearchArea.Destroy;
begin
  FNames.Free;
  FTrees.Free;
  FCandidates.Free;
  FTexts.Free;
  FRegistered.Free;
  FRegisterFiles.Free;
  FForms.Free;
  FFiles.Free;
  inherited;
end;

procedure TSearchArea.AddSource(ASeen: TDictionary<string, Integer>; const AProject: TGroupProject;
  const ASource: string);
var
  mEntry: TSearchFile;
  mPosition: Integer;
begin
  if ASeen.TryGetValue(UpperCase(ASource), mPosition) then
  begin
    // Gehört die Datei auch zu einem Projekt, das kein Test ist, zählt sie normal.
    if not AProject.IsTest then
    begin
      mEntry := FFiles[mPosition];
      mEntry.OnlyTests := False;
      mEntry.TestProject := '';
      FFiles[mPosition] := mEntry;
    end;
    Exit;
  end;
  mEntry := Default(TSearchFile);
  mEntry.FileName := ASource;
  mEntry.OnlyTests := AProject.IsTest;
  if AProject.IsTest then
  begin
    mEntry.TestProject := ChangeFileExt(ExtractFileName(AProject.FileName), '');
  end;
  ASeen.Add(UpperCase(ASource), FFiles.Count);
  FFiles.Add(mEntry);
end;

procedure TSearchArea.AddForms(ASeen: TDictionary<string, Integer>; const AProject: TGroupProject);
var
  mForm: string;
begin
  // Über ASeen statt FForms.Contains: Die Liste je Formular linear zu durchsuchen war quadratisch.
  for mForm in AProject.Forms do
  begin
    if not ASeen.ContainsKey('F|' + UpperCase(mForm)) then
    begin
      ASeen.Add('F|' + UpperCase(mForm), FForms.Count);
      FForms.Add(mForm);
    end;
  end;
end;

function TSearchArea.MentionsRegisterCall(const AFile: string; out AUnknown: Boolean): Boolean;
var
  mCall: string;
begin
  Result := False;
  AUnknown := False;
  for mCall in cRegisterCalls do
  begin
    case FContext.ProjectFiles.NameIn(AFile, mCall) of
      TNameAnswer.Present:
        Result := True;
      TNameAnswer.Unknown:
        AUnknown := True;
    else
      // Übrige Werte bewusst ohne Wirkung.
    end;
  end;
end;

function TSearchArea.FileRegisters(const AEntry: TSearchFile; const AShort: string): Boolean;
var
  mText: string;
  mTree: TSyntaxTree;
begin
  if IsOwnFile(AEntry.FileName) then
  begin
    Exit(RegistersIn(FContext.Tree.Tokens, AShort));
  end;
  if not TextOf(AEntry.FileName, mText) then
  begin
    Exit(True);
  end;
  mTree := TSyntaxTreeCache.Parse(mText);
  try
    Result := RegistersIn(mTree.Tokens, AShort);
  finally
    mTree.Free;
  end;
end;

procedure TSearchArea.FindRegisterFiles;
var
  mEntry: TSearchFile;
  mUnknown: Boolean;
  mPlace: Integer;
begin
  FRegisterFiles := TList<TSearchFile>.Create;
  FRegisterUnknown := False;
  // Nur Dateien, die laut Wortindex einen der Aufrufe nennen können, statt jede Datei je Aufruf zu fragen.
  for mPlace in FilesNaming(TArray<string>.Create(cRegisterCalls[0], cRegisterCalls[1], cRegisterCalls[2])) do
  begin
    mEntry := FFiles[mPlace];
    if IsOwnFile(mEntry.FileName) then
    begin
      // Die eigene Datei prüft IsRegistered bei jedem Lauf selbst.
      Continue;
    end;
    if MentionsRegisterCall(mEntry.FileName, mUnknown) and not mUnknown then
    begin
      FRegisterFiles.Add(mEntry);
    end
    else if mUnknown then
    begin
      FRegisterUnknown := True;
    end;
  end;
end;

procedure TSearchArea.Collect(const AProjects: TArray<TGroupProject>);
var
  mSeen: TDictionary<string, Integer>;
  mEntry: TSearchFile;
  mProject: TGroupProject;
  mSource: string;
begin
  mSeen := TDictionary<string, Integer>.Create;
  try
    // Die eigene Datei zuerst: Dort steht die häufigste Verwendung.
    mEntry := Default(TSearchFile);
    mEntry.FileName := FContext.FileName;
    FFiles.Add(mEntry);
    mSeen.Add(UpperCase(FContext.FileName), 0);
    for mProject in AProjects do
    begin
      for mSource in mProject.Sources do
      begin
        AddSource(mSeen, mProject, mSource);
      end;
      AddForms(mSeen, mProject);
    end;
  finally
    mSeen.Free;
  end;
end;

function TSearchArea.IsOwnFile(const AFile: string): Boolean;
begin
  Result := SameText(AFile, FContext.FileName);
end;

function TSearchArea.TextOf(const AFile: string; out AText: string): Boolean;
begin
  if IsOwnFile(AFile) then
  begin
    AText := FContext.Text;
    Exit(True);
  end;
  if FTexts.TryGetValue(UpperCase(AFile), AText) then
  begin
    Exit(True);
  end;
  Result := FContext.ProjectFiles.ReadText(AFile, AText);
  if Result then
  begin
    FTexts.Add(UpperCase(AFile), AText);
  end;
end;

function TSearchArea.FilesNaming(const ANames: TArray<string>): TArray<Integer>;
var
  mNames: TArray<string>;
  mPlace: Integer;
begin
  if FCandidates = nil then
  begin
    SetLength(mNames, FFiles.Count);
    for mPlace := 0 to FFiles.Count - 1 do
    begin
      mNames[mPlace] := FFiles[mPlace].FileName;
    end;
    FCandidates := TPublicMemberFiles.Create(FContext.Index, mNames);
  end;
  if not FCandidates.Candidates(ANames, Result) then
  begin
    SetLength(Result, FFiles.Count);
    for mPlace := 0 to FFiles.Count - 1 do
    begin
      Result[mPlace] := mPlace;
    end;
  end;
end;

function TSearchArea.TreeOf(const AFile: string): TSyntaxTree;
var
  mText: string;
begin
  Result := nil;
  if not TextOf(AFile, mText) then
  begin
    Exit;
  end;
  if FTrees = nil then
  begin
    FTrees := TPublicMemberTrees.Create;
  end;
  Result := FTrees.Get(AFile, mText);
end;

function TSearchArea.InForms(const AName: string): Boolean;
var
  mForm, mUpper: string;
begin
  // Namen je Formular einmal ausgewertet (TPublicMemberNames), statt je Mitglied jeden Formulartext zu durchsuchen.
  mUpper := UpperCase(AName);
  for mForm in FForms do
  begin
    if FNames.InForm(mForm, mUpper) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TSearchArea.FormUnreadable: Boolean;
var
  mForm, mText: string;
begin
  if FVerdicts.FormsState = 0 then
  begin
    FVerdicts.FormsState := 1;
    for mForm in FForms do
    begin
      if not TextOf(mForm, mText) then
      begin
        FVerdicts.FormsState := 2;
      end;
    end;
  end;
  Result := FVerdicts.FormsState = 2;
end;

function TSearchArea.OthersRegister(const AShort: string): Boolean;
var
  mEntry: TSearchFile;
begin
  if FVerdicts.TryRegistered(AShort, Result) then
  begin
    Exit;
  end;
  if FRegisterFiles = nil then
  begin
    FindRegisterFiles;
  end;
  Result := FRegisterUnknown;
  for mEntry in FRegisterFiles do
  begin
    Result := Result or FileRegisters(mEntry, AShort);
    if Result then
    begin
      Break;
    end;
  end;
  FVerdicts.AddRegistered(AShort, Result);
end;

function TSearchArea.IsRegistered(const AContainer: string): Boolean;
var
  mShort: string;
begin
  mShort := Copy(AContainer, LastDelimiter('.', AContainer) + 1, MaxInt);
  if FRegistered.TryGetValue(LowerCase(mShort), Result) then
  begin
    Exit;
  end;
  Result := RegistersIn(FContext.Tree.Tokens, mShort) or OthersRegister(mShort);
  FRegistered.Add(LowerCase(mShort), Result);
end;

function TSearchArea.InOwnStrings(const AName: string): Boolean;
begin
  Result := LiteralIn(FContext.Tree.Tokens, '''' + AName + '''');
end;

function TSearchArea.InOtherStrings(const AName: string): Boolean;
var
  mEntry: TSearchFile;
  mLiteral: string;
begin
  // String-Literale je Unit einmal ausgewertet (TPublicMemberNames), statt je Mitglied jeden Text zu durchsuchen.
  mLiteral := UpperCase('''' + AName + '''');
  for mEntry in FFiles do
  begin
    if not IsOwnFile(mEntry.FileName) and FNames.InLiterals(mEntry.FileName, mLiteral) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TSearchArea.SearchedText(AWholeGroup: Boolean): string;
begin
  Result := cTexts[TPublicMembersText.Searched].Text + Counted(FFiles.Count, cTexts[TPublicMembersText.FileOne].Text,
    cTexts[TPublicMembersText.FileMany].Text);
  if FForms.Count > 0 then
  begin
    Result := Result + cTexts[TPublicMembersText.AndSep].Text + Counted(FForms.Count,
      cTexts[TPublicMembersText.FormOne].Text, cTexts[TPublicMembersText.FormMany].Text);
  end;
  if AWholeGroup then
  begin
    Result := Result + cTexts[TPublicMembersText.OfGroup].Text;
  end
  else
  begin
    Result := Result + cTexts[TPublicMembersText.OfProject].Text;
  end;
end;

{ TPublicMemberScan }

constructor TPublicMemberScan.Create(const AContext: TRuleContext; const AReport: IRuleReport;
  const AOptions: TPublicMemberOptions);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
  FOptions := AOptions;
  FCache := TRuleDerived.Open(AContext);
  FLocal := TRuleDerived.UnitIndex(FCache, AContext);
  FLines := TTextLines.SplitLines(AContext.Text, FLineBreak);
  if FLineBreak = '' then
  begin
    FLineBreak := sLineBreak;
  end;
  FVerdicts := TPublicMemberVerdicts.Create;
  FNames := nil;
  if AContext.Memory <> nil then
  begin
    FNames := AContext.Memory.Take(TPublicMemberNames.cMemoryKey, TPublicMemberNames.cMemoryPrint) as
      TPublicMemberNames;
  end;
  if FNames = nil then
  begin
    FNames := TPublicMemberNames.Create;
  end;
  FArea := TSearchArea.Create(AContext, FVerdicts, FNames);
  // Optionen der Regel und deadCode.keep* aus den Einstellungen (#64) zusammen.
  FConsidered := TConsideredUsed.Create(AContext.Index, FLocal, TRuleDerived.CodeTokens(FCache, AContext),
    TRuleOptions.Strings(AContext.Options, 'keepAttributes', []) + AContext.KeepAttributes,
    TRuleOptions.Strings(AContext.Options, 'keepPatterns', []) + AContext.KeepPatterns);
  // Resolver des Laufs (TRuleDerived.Resolver); gehört dem Cache.
  FResolver := TRuleDerived.Resolver(FCache, AContext);
end;

destructor TPublicMemberScan.Destroy;
begin
  FConsidered.Free;
  FArea.Free;
  FVerdicts.Free;
  FNames.Free;
  inherited;
end;

function TPublicMemberScan.IsTarget(const AResolved: TResolvedSymbol; const ASymbol: TIndexSymbol;
  AAmbiguous: Boolean): Boolean;
begin
  Result := AResolved.Found and SameText(AResolved.Name, ASymbol.Name) and
    SameText(AResolved.Container, ASymbol.Container) and
    (SameText(AResolved.UnitName, FLocal.UnitName) or FArea.IsOwnFile(AResolved.FileName));
  // Bei eindeutig aufgelösten Überladungen zählt nur die passende.
  if Result and not AAmbiguous and (ASymbol.Kind in [TIndexSymbolKind.Method, TIndexSymbolKind.Routine]) and
    ASymbol.HasDirective('overload') and (AResolved.ParamTypes <> nil) then
  begin
    Result := AnsiSameText(string.Join(',', AResolved.ParamTypes), string.Join(',', ASymbol.ParamTypes));
  end;
end;

function TPublicMemberScan.DeclaredAt(const AFile, AName: string): TArray<TTextPosition>;
var
  mIndexed: TUnitIndex;
  mSymbol: TIndexSymbol;
  mPosition: Integer;
begin
  Result := nil;
  if FArea.IsOwnFile(AFile) then
  begin
    for mPosition in FLocal.SymbolsNamed(AName) do
    begin
      Result := Result + [FLocal.Symbols[mPosition].SelectionRange.StartPos];
    end;
    Exit;
  end;
  if not FContext.Index.FindFile(AFile, mIndexed) then
  begin
    Exit;
  end;
  for mSymbol in mIndexed.Symbols do
  begin
    if SameText(mSymbol.Name, AName) and (mSymbol.FileName = '') then
    begin
      Result := Result + [mSymbol.SelectionRange.StartPos];
    end;
  end;
end;

function TPublicMemberScan.OwnRanges(const ASymbol: TIndexSymbol): TArray<TTextRange>;
var
  mNode: TSyntaxNode;
  mWanted: string;
  mIsType: Boolean;
begin
  Result := nil;
  mWanted := ASymbol.QualifiedName;
  mIsType := IsTypeSymbol(ASymbol);
  if mIsType then
  begin
    Result := [ASymbol.Range];
  end;
  for mNode in TRuleDerived.Routines(FCache, FContext) do
  begin
    if (SameText(mNode.Name, mWanted) and (mIsType or IsOwnOverload(ASymbol, mNode))) or
      (mIsType and StartsText(ASymbol.Name + '.', TRoutineSignatures.WithoutTypeParams(mNode.Name))) then
    begin
      Result := Result + [TTextRange.Create(mNode.StartPos, mNode.EndPos)];
    end;
  end;
end;

function TPublicMemberScan.ResolvesTo(ATree: TSyntaxTree; const AFile: string; const APosition: TTextPosition;
  const ASymbol: TIndexSymbol): Boolean;
var
  mResults: TArray<TResolvedSymbol>;
  mResolved: TResolvedSymbol;
begin
  if Assigned(FContext.Cancelled) and FContext.Cancelled() then
  begin
    raise ERuleCheckCancelled.Create(cUnusedPublicMemberRuleId);
  end;
  mResults := FResolver.ResolveAll(ATree, AFile, APosition);
  if (mResults = nil) or not mResults[0].Found then
  begin
    Exit(True);
  end;
  for mResolved in mResults do
  begin
    if IsTarget(mResolved, ASymbol, Length(mResults) > 1) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TPublicMemberScan.TokenUses(ATree: TSyntaxTree; const AFile: string; const ASymbol: TIndexSymbol;
  const AToken: TPascalToken; const AFilter: TOccurrenceFilter; const AShort: string): Boolean;
var
  mName: string;
begin
  Result := False;
  if AToken.Kind <> TPascalTokenKind.Identifier then
  begin
    Exit;
  end;
  mName := TTextNames.WithoutAmpersand(AToken.Text);
  // [Behalten] verwendet BehaltenAttribute; die Namensauflösung kennt die Kurzform nicht.
  if (AShort <> '') and SameText(mName, AShort) and not TTextRange.AnyEncloses(AFilter.Bodies, AToken.StartPos) then
  begin
    Exit(True);
  end;
  if SameText(mName, ASymbol.Name) and not AFilter.Excludes(AToken.StartPos) then
  begin
    Result := ResolvesTo(ATree, AFile, AToken.StartPos, ASymbol);
  end;
end;

function TPublicMemberScan.UsedInTree(ATree: TSyntaxTree; const AFile: string; const ASymbol: TIndexSymbol): Boolean;
var
  mFilter: TOccurrenceFilter;
  mShort: string;
  mIndex: Integer;
begin
  Result := False;
  mFilter.Declared := DeclaredAt(AFile, ASymbol.Name);
  mFilter.Bodies := nil;
  if FArea.IsOwnFile(AFile) then
  begin
    mFilter.Bodies := OwnRanges(ASymbol);
  end;
  mShort := AttributeShortName(ASymbol);
  FResolver.PinTree(ATree, AFile);
  try
    mIndex := 0;
    while not Result and (mIndex <= High(ATree.Tokens)) do
    begin
      Result := TokenUses(ATree, AFile, ASymbol, ATree.Tokens[mIndex], mFilter, mShort);
      Inc(mIndex);
    end;
  finally
    FResolver.UnpinTree;
  end;
end;

function TPublicMemberScan.NameInFile(const AFile: string; const ASymbol: TIndexSymbol): TNameAnswer;
begin
  Result := FContext.ProjectFiles.NameIn(AFile, ASymbol.Name);
  if (Result = TNameAnswer.Absent) and (AttributeShortName(ASymbol) <> '') then
  begin
    Result := FContext.ProjectFiles.NameIn(AFile, AttributeShortName(ASymbol));
  end;
end;

function TPublicMemberScan.UsedIn(const AFile: string; const ASymbol: TIndexSymbol; out AUsed: Boolean): Boolean;
var
  mAnswer: TNameAnswer;
  mTree: TSyntaxTree;
begin
  AUsed := False;
  if FArea.IsOwnFile(AFile) then
  begin
    AUsed := UsedInTree(FContext.Tree, FContext.FileName, ASymbol);
    Exit(True);
  end;
  // Absent: sicher nicht verwendet; Unknown: nicht sicher.
  mAnswer := NameInFile(AFile, ASymbol);
  if mAnswer <> TNameAnswer.Present then
  begin
    Exit(mAnswer = TNameAnswer.Absent);
  end;
  // Derselbe Baum für alle Symbole des Laufs statt je Symbol neu geparst.
  mTree := FArea.TreeOf(AFile);
  Result := mTree <> nil;
  if Result then
  begin
    AUsed := UsedInTree(mTree, AFile, ASymbol);
  end;
end;

function TPublicMemberScan.FileUsage(const AEntry: TSearchFile; const ASymbol: TIndexSymbol): TUsage;
var
  mUsed: Boolean;
begin
  if not UsedIn(AEntry.FileName, ASymbol, mUsed) then
  begin
    Exit(TUsage.Used);
  end;
  if not mUsed then
  begin
    Exit(TUsage.Unused);
  end;
  if AEntry.OnlyTests and not FOptions.TestsCount then
  begin
    Exit(TUsage.OnlyTests);
  end;
  Result := TUsage.Used;
end;

function TPublicMemberScan.OtherUsage(const ASymbol: TIndexSymbol): TPublicMemberVerdict;
var
  mEntry: TSearchFile;
  mUsage: TUsage;
  mPlace: Integer;
begin
  Result := TPublicMemberVerdict.Create(TUsage.Unused, '');
  // Nur die Dateien, in denen der Name laut Wortindex stehen kann (Reihenfolge wie im Suchbereich).
  for mPlace in FArea.FilesNaming(TArray<string>.Create(ASymbol.Name, AttributeShortName(ASymbol))) do
  begin
    mEntry := FArea.Files[mPlace];
    if FArea.IsOwnFile(mEntry.FileName) then
    begin
      Continue;
    end;
    mUsage := FileUsage(mEntry, ASymbol);
    if mUsage = TUsage.Used then
    begin
      Exit(TPublicMemberVerdict.Create(TUsage.Used, ''));
    end;
    if mUsage = TUsage.OnlyTests then
    begin
      if Result.TestProject = '' then
      begin
        Result.TestProject := mEntry.TestProject;
      end;
      Result.Usage := TUsage.OnlyTests;
    end;
  end;
  if FArea.InForms(ASymbol.Name) or (FOptions.StringsCount and FArea.InOtherStrings(ASymbol.Name)) then
  begin
    Result := TPublicMemberVerdict.Create(TUsage.Used, '');
  end;
end;

function TPublicMemberScan.UsageOf(const ASymbol: TIndexSymbol; out ATestProject: string): TUsage;
var
  mUsed: Boolean;
  mVerdict: TPublicMemberVerdict;
begin
  ATestProject := '';
  // Die eigene Datei bei jedem Lauf: Dort tippt der Benutzer, und dort steht die häufigste Verwendung.
  if UsedIn(FContext.FileName, ASymbol, mUsed) and mUsed then
  begin
    Exit(TUsage.Used);
  end;
  if FOptions.StringsCount and FArea.InOwnStrings(ASymbol.Name) then
  begin
    Exit(TUsage.Used);
  end;
  if not FVerdicts.TryUsage(ASymbol, mVerdict) then
  begin
    mVerdict := OtherUsage(ASymbol);
    FVerdicts.AddUsage(ASymbol, mVerdict);
  end;
  ATestProject := mVerdict.TestProject;
  Result := mVerdict.Usage;
end;

function TPublicMemberScan.IgnoreFix(const ASymbol: TIndexSymbol): TRuleFix;
var
  mLine: Integer;
  mIndent: string;
begin
  mLine := ASymbol.Range.StartPos.Line;
  mIndent := '';
  if mLine < Length(FLines) then
  begin
    mIndent := Copy(FLines[mLine], 1, Length(FLines[mLine]) - Length(TrimLeft(FLines[mLine])));
  end;
  Result := TRuleFix.Create(cTexts[TPublicMembersText.MarkPublic].Text,
    [TTextEdit.Create(TTextRange.Create(mLine, 0, mLine, 0), mIndent + '// lsp-ignore: ' +
    cUnusedPublicMemberRuleId + FLineBreak)]);
  Result.Alternative := True;
end;

function TPublicMemberScan.IsExempt(const ASymbol: TIndexSymbol): Boolean;
begin
  if FConsidered.Reason(ASymbol) <> TConsideredUsedReason.None then
  begin
    Exit(True);
  end;
  if (ASymbol.Visibility = TIndexVisibility.Published) and (ASymbol.Container <> '') and
    (((ASymbol.Kind = TIndexSymbolKind.Method) and FArea.FormUnreadable) or FArea.IsRegistered(ASymbol.Container)) then
  begin
    Exit(True);
  end;
  // Registrierte Klassen erreichen Streaming und Objektinspektor über RTTI (#64).
  Result := IsTypeSymbol(ASymbol) and FArea.IsRegistered(ASymbol.Name);
end;

procedure TPublicMemberScan.CheckSymbol(const ASymbol: TIndexSymbol);
var
  mTestProject: string;
begin
  if IsExempt(ASymbol) then
  begin
    Exit;
  end;
  case UsageOf(ASymbol, mTestProject) of
    TUsage.Unused:
      FReport.AddWithDetails(ASymbol.SelectionRange, cTexts[TPublicMembersText.NeverUsed].Fmt(
        [KindText(ASymbol), ASymbol.QualifiedName]), FArea.SearchedText(FOptions.WholeGroup), TRuleConfidence.Medium,
        [IgnoreFix(ASymbol)]);
    TUsage.OnlyTests:
      FReport.AddWithDetails(ASymbol.SelectionRange, cTexts[TPublicMembersText.OnlyUsedIn].Fmt(
        [KindText(ASymbol), ASymbol.QualifiedName, mTestProject]), FArea.SearchedText(FOptions.WholeGroup),
        TRuleConfidence.Medium, [IgnoreFix(ASymbol)]);
  else
    // Verwendet: nichts zu melden.
  end;
end;

function TPublicMemberScan.Fingerprint: string;
var
  mPrint: TPublicMemberFingerprint;
  mEntry: TSearchFile;
  mForm: string;
  mOwn: TUnitIndex;
begin
  mPrint := TPublicMemberFingerprint.Start;
  mPrint.Add(FContext.Options);
  mPrint.Add(FContext.FileName);
  for mEntry in FArea.Files do
  begin
    if not FArea.IsOwnFile(mEntry.FileName) then
    begin
      mPrint.AddFile(FContext.Index, mEntry.FileName);
      mPrint.Add(BoolToStr(mEntry.OnlyTests, True) + ':' + mEntry.TestProject);
    end;
  end;
  for mForm in FArea.Forms do
  begin
    mPrint.Add(mForm);
  end;
  // Die anderen Dateien sehen vom eigenen Stand nur den interface-Teil, und zwar den im Index.
  if FContext.Index.FindFile(FContext.FileName, mOwn) then
  begin
    mPrint.AddInterface(mOwn);
  end
  else
  begin
    mPrint.Spoil;
  end;
  Result := mPrint.Value;
end;

function TPublicMemberScan.MemoryKey: string;
begin
  Result := cUnusedPublicMemberRuleId + ':' + UpperCase(FContext.FileName);
end;

procedure TPublicMemberScan.Recall;
var
  mKept: TObject;
begin
  // Ohne Gedächtnis (Linter) braucht niemand den Fingerabdruck; er liest den Index-Eintrag jeder Datei des
  // Suchbereichs, je Unit also alle Dateien (#3957: Sekunden bei 800 Units).
  if FContext.Memory = nil then
  begin
    Exit;
  end;
  FFingerprint := Fingerprint;
  if FFingerprint = '' then
  begin
    Exit;
  end;
  mKept := FContext.Memory.Take(MemoryKey, FFingerprint);
  if mKept is TPublicMemberVerdicts then
  begin
    FVerdicts.Free;
    FVerdicts := TPublicMemberVerdicts(mKept);
    FArea.FVerdicts := FVerdicts;
  end
  else
  begin
    mKept.Free;
  end;
end;

procedure TPublicMemberScan.Remember;
begin
  if FContext.Memory = nil then
  begin
    Exit;
  end;
  // Die Namen je Datei für die nächste Unit, unabhängig vom Fingerabdruck dieser Datei; zuletzt abgelegt, fallen sie
  // im Gedächtnis nicht heraus, solange Units geprüft werden.
  FContext.Memory.Keep(TPublicMemberNames.cMemoryKey, TPublicMemberNames.cMemoryPrint, FNames);
  FNames := nil;
  FreeAndNil(FArea.FNames);
  if FFingerprint = '' then
  begin
    Exit;
  end;
  // Das Gedächtnis übernimmt die Antworten; der Lauf rechnet danach nicht mehr mit ihnen.
  FContext.Memory.Keep(MemoryKey, FFingerprint, FVerdicts);
  FVerdicts := nil;
  FArea.FVerdicts := nil;
end;

procedure TPublicMemberScan.Run(const AProjects: TArray<TGroupProject>);
var
  mSymbol: TIndexSymbol;
  mSeen: TDictionary<string, Boolean>;
begin
  FArea.Collect(AProjects);
  Recall;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mSymbol in FLocal.Symbols do
    begin
      if FirstDeclaration(mSymbol, mSeen) and FOptions.Wanted(mSymbol) then
      begin
        CheckSymbol(mSymbol);
      end;
    end;
  finally
    mSeen.Free;
    Remember;
  end;
end;

{ TUnusedPublicMemberRule }

function TUnusedPublicMemberRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cUnusedPublicMemberRuleId, TRuleSeverity.Hint,
    cTexts[TPublicMembersText.Title].Text);
end;

/// <summary>Hat der Lauf Baum, Projektdateien, Index und Dateinamen, und bindet die Unit nichts ein?</summary>
function CanCheck(const AContext: TRuleContext): Boolean;
begin
  Result := (AContext.Tree <> nil) and (AContext.Tree.Root <> nil) and (AContext.ProjectFiles <> nil) and
    (AContext.Index <> nil) and (AContext.FileName <> '');
  Result := Result and not HasIncludes(AContext.Tree.Tokens);
end;

procedure TUnusedPublicMemberRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mOptions: TPublicMemberOptions;
  mProjects: TArray<TGroupProject>;
  mReason: string;
  mScan: TPublicMemberScan;
begin
  if not CanCheck(AContext) then
  begin
    Exit;
  end;
  mOptions := TPublicMemberOptions.Read(AContext.Options);
  mProjects := AContext.ProjectFiles.ProjectsOf(AContext.FileName, mOptions.WholeGroup);
  if (mProjects = nil) or not mOptions.KindsAllowed(mProjects, AContext.FileName) or
    not AContext.ProjectFiles.Complete(mReason) then
  begin
    Exit;
  end;
  mScan := TPublicMemberScan.Create(AContext, AReport, mOptions);
  try
    mScan.Run(mProjects);
  finally
    mScan.Free;
  end;
end;

function TUnusedPublicMemberRule.ReadsOtherFiles(const AContext: TRuleContext): Boolean;
begin
  Result := CanCheck(AContext);
end;

procedure RegisterPublicMemberRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TUnusedPublicMemberRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Builtin.PublicMembers', cTexts);

end.
