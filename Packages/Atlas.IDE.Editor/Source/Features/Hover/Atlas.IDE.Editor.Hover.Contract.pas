/// <summary>Inhalt des Hover-Tooltips (#442, #588): Deklaration, Doku, Fundort, Kette, Mitglieder und
/// Zusatzabschnitte.</summary>
/// <remarks>
/// Gelesen wird der Inhalt aus der Antwort des Servers über IAtlasHoverRules.ReadResponse
/// (Atlas.IDE.Editor.Hover.Contract.Rules); die Methoden der Records rechnen nur auf den eigenen Daten.
/// Anklickbares in den Zusatzabschnitten (TAtlasHoverFacts: Typ einer Bindung, Rumpf eines Handlers, Fundstelle einer
/// Wirkung oder Ausnahme, Deklaration eines Mitglieds) steht einmal in Facts.Jumps; die Einträge tragen den Index
/// darin (-1 ohne Fundort).</remarks>
unit Atlas.IDE.Editor.Hover.Contract;

interface

uses
  Atlas.Plugin.Documentation.Contract;

type
  /// <summary>Typ mit Fundort (0-basiert); FileName '' ohne Fundort.</summary>
  TAtlasHoverTypeRef = record
    Name: string;
    UnitName: string;
    FileName: string;
    Line: Integer;
    Character: Integer;
    /// <summary>Ist der Fundort bekannt (FileName nicht leer)?</summary>
    function HasLocation: Boolean;
    /// <summary>Dieselbe Stelle wie AOther? Beide aus derselben Antwort: Dateiname, Zeile und Spalte genügen.</summary>
    function IsAt(const AOther: TAtlasHoverTypeRef): Boolean;
    /// <summary>„Datei.pas:89“ (Zeile ab 1).</summary>
    function PlaceText: string;
  end;

  /// <summary>Vorgabe eines published-Mitglieds (#110): keine Angabe, default Wert, implizit (False, 0, erster
  /// Aufzählungswert) bzw. nodefault.</summary>
  TAtlasHoverDefaultKind = (hdNone, hdExplicit, hdImplicit, hdNoDefault);

  /// <summary>published-Property oder Ereignis einer Komponentenklasse (#110).</summary>
  TAtlasHoverMember = record
    Name: string;
    TypeName: string;
    /// <summary>Wert nach default bzw. der implizite Wert; '' ohne.</summary>
    DefaultValue: string;
    DefaultKind: TAtlasHoverDefaultKind;
    /// <summary>Text nach stored (False, IsCaptionStored); '' ohne.</summary>
    Stored: string;
    /// <summary>Klasse, die das Mitglied mit Typ deklariert.</summary>
    DeclaringClass: string;
    IsEvent: Boolean;
    /// <summary>Hat eine Vorgabe (ausdrücklich oder implizit).</summary>
    function HasDefault: Boolean;
    /// <summary>Gehört zur gewählten Art (Ereignis oder Property); mit AOnlyDefaults nur Properties mit Vorgabe.
    /// </summary>
    function Matches(AEvents, AOnlyDefaults: Boolean): Boolean;
    /// <summary>Spalte „Vorgabe“ als Klartext: "crDefault", "False (implizit)", "nodefault", dazu "stored …".
    /// </summary>
    function DefaultText(const AImplicit: string): string;
  end;

  /// <summary>Typname in der Deklaration: Start (0-basiert) und Länge im Text.</summary>
  TAtlasHoverLink = record
    Start: Integer;
    Length: Integer;
    Target: TAtlasHoverTypeRef;
  end;

  /// <summary>Typargument eines generischen Typs (#2566): Name = TypeName.</summary>
  TAtlasHoverBinding = record
    Name: string;
    TypeName: string;
    /// <summary>Index in TAtlasHoverFacts.Jumps; -1 ohne Fundort.</summary>
    Jump: Integer;
  end;

  /// <summary>Belegung einer Ereignis-Eigenschaft (#2592): Komponente → Handler bzw. := nil.</summary>
  TAtlasHoverEventBinding = record
    /// <summary>Aus der Formulardatei; sonst eine Zuweisung im Code.</summary>
    FromForm: Boolean;
    Component: string;
    /// <summary>'' bei Cleared.</summary>
    Handler: string;
    Cleared: Boolean;
    /// <summary>Formulardatei bzw. Unit mit der Zuweisung, Zeile ab 0.</summary>
    SourceFile: string;
    SourceLine: Integer;
    /// <summary>Rumpf des Handlers (Index in Jumps); -1 ohne.</summary>
    Jump: Integer;
    /// <summary>„Datei.dfm:89“ (Zeile ab 1).</summary>
    function PlaceText: string;
  end;

  /// <summary>Wirkungen einer Routine (#3928): die Zeile des Servers und die Stelle, auf die sie verweist.</summary>
  TAtlasHoverEffects = record
    /// <summary>„blockiert (Datei-IO über LoadIndex → TFile.ReadAllBytes) · kein VCL“; '' ohne Abschnitt.</summary>
    Summary: string;
    /// <summary>„Cache.pas:144“ (Zeile ab 1); '' ohne Fundort.</summary>
    Place: string;
    /// <summary>Index in TAtlasHoverFacts.Jumps; -1 ohne Fundort.</summary>
    Jump: Integer;
  end;

  {$SCOPEDENUMS ON}
  /// <summary>Herkunft einer Ausnahme (#2598): raise-Anweisung, &lt;exception cref&gt; der XMLDoc, bekannte
  /// Routine einer Bibliothek (RTL).</summary>
  TAtlasHoverRaiseOrigin = (Statement, XmlDoc, Library_);
  {$SCOPEDENUMS OFF}

  /// <summary>Ausnahme, die eine Routine auslösen kann (#2598).</summary>
  TAtlasHoverRaise = record
    ExceptionClass: string;
    Origin: TAtlasHoverRaiseOrigin;
    /// <summary>Weg der Aufrufe, innerster zuerst: TFileStream.Create, ReadText, Load; leer in der Routine selbst.
    /// </summary>
    Path: TArray<string>;
    FileName: string;
    Line: Integer;
    /// <summary>Fundstelle (Index in Jumps); -1 ohne.</summary>
    Jump: Integer;
    /// <summary>Weg „TFileStream.Create ← ReadText ← Load“, sonst „Datei.pas:412“; ARtl wird bei einer
    /// Bibliotheksroutine in Klammern angehängt.</summary>
    function Detail(const ARtl: string): string;
  end;

  /// <summary>Mitglied eines Records, einer Klasse oder eines Interfaces (#3076).</summary>
  TAtlasHoverTypeMember = record
    Name: string;
    /// <summary>field, property, method, constructor, destructor oder operator.</summary>
    Kind: string;
    /// <summary>Kopf der Deklaration in einer Zeile.</summary>
    Signature: string;
    /// <summary>Typ des Felds bzw. der Property, Ergebnis einer Funktion; '' sonst.</summary>
    TypeName: string;
    /// <summary>Direktiven durch Leerzeichen getrennt (virtual override …).</summary>
    Directives: string;
    IsClass: Boolean;
    /// <summary>Properties: read, write oder read/write.</summary>
    Access: string;
    /// <summary>Zweig des varianten Teils eines Records; '' sonst.</summary>
    VariantBranch: string;
    DeclaringType: string;
    /// <summary>Deklaration (Index in TAtlasHoverFacts.Jumps); -1 ohne.</summary>
    Jump: Integer;
    /// <summary>Methode, Konstruktor, Destruktor oder Operator (zugeklappt gezeigt).</summary>
    function IsRoutine: Boolean;
    /// <summary>Zusatz hinter dem Typ: Zugriff, Zweig, class, Direktiven.</summary>
    function Detail: string;
  end;

  /// <summary>Mitgliedertabelle eines Typs (#3076).</summary>
  TAtlasHoverTypeMembers = record
    TypeName: string;
    Interfaces: TArray<string>;
    Members: TArray<TAtlasHoverTypeMember>;
    /// <summary>Mitglieder, die der Server nicht mehr geschickt hat.</summary>
    Omitted: Integer;
    /// <summary>Hat der Typ eine Deklaration?</summary>
    function Found: Boolean;
    /// <summary>Indizes in Members: ARoutines Methoden usw., sonst Felder und Properties; ohne AInherited nur die
    /// des Typs selbst.</summary>
    function Rows(ARoutines, AInherited: Boolean): TArray<Integer>;
    /// <summary>Liste für die Zwischenablage: Typ, dann je Zeile Signatur und deklarierender Typ durch Tabulator.
    /// </summary>
    function Text(AInherited: Boolean): string;
  end;

  /// <summary>Zusatzabschnitte des Tooltips: Typargumente, Handler, Wirkungen, Ausnahmen und Mitglieder.</summary>
  TAtlasHoverFacts = record
  public const
    /// <summary>So viele Ausnahmen zeigt der Tooltip, der Rest steht als „und n weitere“.</summary>
    cMaxRaisesShown = 8;
  public
    /// <summary>Generische Deklaration und Herkunft der Bindung (#2566): „FFindings: TObjectList&lt;TFinding&gt;“.
    /// </summary>
    BindingsOrigin: string;
    Bindings: TArray<TAtlasHoverBinding>;
    /// <summary>Ereignis (#2592), z. B. OnClick; '' ohne Abschnitt. Ohne Belegung steht „Kein Handler“.</summary>
    Event: string;
    EventBindings: TArray<TAtlasHoverEventBinding>;
    EventsOmitted: Integer;
    /// <summary>Wirkungen einer Routine (#3928).</summary>
    Effects: TAtlasHoverEffects;
    /// <summary>Verfolgte Tiefe von „Kann auslösen“ (#2598); 0 ohne Abschnitt.</summary>
    RaisesDepth: Integer;
    Raises: TArray<TAtlasHoverRaise>;
    VirtualCalls: Integer;
    MethodPointers: Integer;
    /// <summary>Die Analyse hat ihre Zeit- oder Knotengrenze erreicht.</summary>
    Truncated: Boolean;
    /// <summary>Mitglieder von Records, Klassen und Interfaces (#3076).</summary>
    TypeMembers: TAtlasHoverTypeMembers;
    /// <summary>Alle Sprungziele der Abschnitte.</summary>
    Jumps: TArray<TAtlasHoverTypeRef>;
    /// <summary>Gibt es Typargumente der generischen Bindung (#2566)?</summary>
    function HasBindings: Boolean;
    /// <summary>Gibt es den Abschnitt zum Ereignis (#2592)?</summary>
    function HasEvents: Boolean;
    /// <summary>Gibt es die Zeile „Wirkungen“ (#3928)?</summary>
    function HasEffects: Boolean;
    /// <summary>Gibt es den Abschnitt „Kann auslösen“ (#2598)?</summary>
    function HasRaises: Boolean;
    /// <summary>„unvollständig: 2 virtuelle Aufrufe nicht verfolgt, Grenze erreicht“ aus den Formaten; '' wenn
    /// vollständig.</summary>
    function RaisesLimits(const AIncomplete, AVirtuals, APointers, ALimit: string): string;
  end;

  /// <summary>Inhalt des Tooltips zu einem Bezeichner.</summary>
  TAtlasHoverData = record
  public const
    cKindClassRef = 'classref';
    /// <summary>Bis zu so vielen Gliedern zeigt der Tooltip die ganze Kette.</summary>
    cMaxChainShown = 5;
    /// <summary>So viele Zeilen nennt ReassignedText.</summary>
    cMaxReassignedLines = 5;
  public
    Declaration: string;
    UnitName: string;
    /// <summary>Doku als Klartext (Sprachausgabe, Rückfall ohne Doc).</summary>
    Documentation: string;
    /// <summary>Strukturierte XMLDoc (#654); leer bei fremden Servern.</summary>
    Doc: TAtlasDoc;
    /// <summary>Anzeige laut Server (atlas.xmlDoc); Known = False ohne Angabe.</summary>
    Display: TAtlasDocDisplay;
    Value: string;
    Deprecation: string;
    /// <summary>class, classref, record, interface, enum, type, method … ('' unbekannt).</summary>
    Kind: string;
    /// <summary>VCL, FMX, RTL oder '' (eigene Unit).</summary>
    Origin: string;
    DocWiki: string;
    /// <summary>Fundort der Deklaration; Name ist der deklarierte Name, wenn bekannt.</summary>
    Location: TAtlasHoverTypeRef;
    Links: TArray<TAtlasHoverLink>;
    /// <summary>Typ, dessen Kette Ancestors zeigt (bei "class of T" T).</summary>
    ChainOf: string;
    Ancestors: TArray<TAtlasHoverTypeRef>;
    /// <summary>published-Properties und Ereignisse samt geerbter (#110), abgeleitete Klassen zuerst.</summary>
    Members: TArray<TAtlasHoverMember>;
    /// <summary>Standard-Property (Array-Property mit default), z. B. "Strings[Index: Integer]: string"; '' ohne.
    /// </summary>
    DefaultProperty: string;
    /// <summary>Art des neu zugewiesenen Namens (#712): locals, loopVars, valueParams, varParams, fields; ''
    /// ohne.</summary>
    ReassignedTarget: string;
    ReassignedWrites: Integer;
    /// <summary>Zeilen der Zuweisungen (0-basiert).</summary>
    ReassignedLines: TArray<Integer>;
    /// <summary>Typargumente, verdrahtete Handler und „Kann auslösen“ (#2566, #2592, #2598).</summary>
    Facts: TAtlasHoverFacts;
    /// <summary>Hat der Hover eine Deklaration?</summary>
    function Found: Boolean;
    /// <summary>Zeile „Neu zugewiesen: …“ (#712) mit 1-basierten Zeilen, höchstens cMaxReassignedLines, dann
    /// „…“; AOne mit %s für die Zeile, ACount mit %d und %s. '' ohne Angabe.</summary>
    function ReassignedText(const AOne, ACount: string): string;
    /// <summary>ReassignedText ohne die Zeilenliste, für Zeilen als Verweise (#3331): Text davor und danach.
    /// False ohne Angabe.</summary>
    function ReassignedSplit(const AOne, ACount: string; out ABefore, AAfter: string): Boolean;
    /// <summary>Angabe verwerfen (Einstellung aus oder Art nicht gewählt).</summary>
    procedure ClearReassigned;
    /// <summary>Zahl der published-Properties bzw. -Ereignisse (#110).</summary>
    function MemberCount(AEvents: Boolean): Integer;
    /// <summary>Indizes in Members: Properties oder Ereignisse; ohne AInherited nur die der Klasse selbst
    /// (DeclaringClass = Title), mit AOnlyDefaults nur Properties mit Vorgabe.</summary>
    function VisibleMembers(AEvents, AInherited, AOnlyDefaults: Boolean): TArray<Integer>;
    /// <summary>Liste für die Zwischenablage (#110): Titel, dann je Zeile Name, Typ, Vorgabe und deklarierende
    /// Klasse durch Tabulatoren getrennt; erst Properties, dann Ereignisse, gefiltert wie VisibleMembers.
    /// AImplicit ist das Wort für „implizit“.</summary>
    function MembersText(AInherited, AOnlyDefaults: Boolean; const AImplicit: string): string;
    /// <summary>Name des angezeigten Typs: erstes Kettenglied bzw. Name am Fundort bzw. Deklarationsanfang.</summary>
    function Title: string;
    /// <summary>Kürzel für das Badge wie in der Vervollständigung (ty, fn, pp, fd, va, co, un, kw).</summary>
    function Badge: string;
    /// <summary>"Datei.pas : 20" (1-basiert) bzw. die Unit; '' ohne beides.</summary>
    function LocationText: string;
    /// <summary>Indizes der anzuzeigenden Kettenglieder; -1 steht für "…" (mehr als cMaxChainShown).</summary>
    function VisibleChain: TArray<Integer>;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math;

/// <summary>„Datei.pas:89“ aus Pfad und Zeile ab 0.</summary>
function PlaceOf(const AFileName: string; ALine: Integer): string;
begin
  Result := ExtractFileName(AFileName.Replace('/', PathDelim)) + ':' + IntToStr(ALine + 1);
end;

{ TAtlasHoverTypeRef }

function TAtlasHoverTypeRef.HasLocation: Boolean;
begin
  Result := FileName <> '';
end;

function TAtlasHoverTypeRef.IsAt(const AOther: TAtlasHoverTypeRef): Boolean;
begin
  Result := HasLocation and SameText(ExtractFileName(FileName), ExtractFileName(AOther.FileName)) and
    (Line = AOther.Line) and (Character = AOther.Character);
end;

function TAtlasHoverTypeRef.PlaceText: string;
begin
  Result := PlaceOf(FileName, Line);
end;

{ TAtlasHoverMember }

function TAtlasHoverMember.HasDefault: Boolean;
begin
  Result := (DefaultKind = hdExplicit) or (DefaultKind = hdImplicit);
end;

function TAtlasHoverMember.Matches(AEvents, AOnlyDefaults: Boolean): Boolean;
begin
  Result := (IsEvent = AEvents) and (AEvents or not AOnlyDefaults or HasDefault);
end;

function TAtlasHoverMember.DefaultText(const AImplicit: string): string;
begin
  case DefaultKind of
    hdExplicit: Result := DefaultValue;
    hdImplicit: Result := DefaultValue + ' (' + AImplicit + ')';
    hdNoDefault: Result := 'nodefault';
  else
    Result := '';
  end;
  if Stored <> '' then
  begin
    Result := Trim(Result + ' stored ' + Stored);
  end;
end;

{ TAtlasHoverData }

function TAtlasHoverData.Found: Boolean;
begin
  Result := Declaration <> '';
end;

function TAtlasHoverData.ReassignedSplit(const AOne, ACount: string; out ABefore, AAfter: string): Boolean;
const
  // Platzhalter der Zeilenliste; kommt in den Texten nicht vor.
  cMark = #1;
var
  mText: string;
  mAt: Integer;
begin
  ABefore := '';
  AAfter := '';
  Result := (ReassignedTarget <> '') and (ReassignedWrites > 0);
  if not Result then
  begin
    Exit;
  end;
  if ReassignedWrites = 1 then
  begin
    mText := Format(AOne, [cMark]);
  end
  else
  begin
    mText := Format(ACount, [ReassignedWrites, cMark]);
  end;
  mAt := Pos(cMark, mText);
  if mAt = 0 then
  begin
    ABefore := mText;
    Exit;
  end;
  ABefore := Copy(mText, 1, mAt - 1);
  AAfter := Copy(mText, mAt + 1, MaxInt);
end;

function TAtlasHoverData.ReassignedText(const AOne, ACount: string): string;
var
  mIndex: Integer;
  mParts: TArray<string>;
  mBefore, mAfter: string;
begin
  Result := '';
  if not ReassignedSplit(AOne, ACount, mBefore, mAfter) then
  begin
    Exit;
  end;
  SetLength(mParts, Min(Length(ReassignedLines), cMaxReassignedLines));
  for mIndex := 0 to High(mParts) do
  begin
    mParts[mIndex] := IntToStr(ReassignedLines[mIndex] + 1);
  end;
  if Length(ReassignedLines) > cMaxReassignedLines then
  begin
    SetLength(mParts, Length(mParts) + 1);
    mParts[High(mParts)] := '…';
  end;
  Result := mBefore + string.Join(', ', mParts) + mAfter;
end;

procedure TAtlasHoverData.ClearReassigned;
begin
  ReassignedTarget := '';
  ReassignedWrites := 0;
  ReassignedLines := nil;
end;

function TAtlasHoverData.MemberCount(AEvents: Boolean): Integer;
var
  mMember: TAtlasHoverMember;
begin
  Result := 0;
  for mMember in Members do
  begin
    if mMember.IsEvent = AEvents then
    begin
      Inc(Result);
    end;
  end;
end;

function TAtlasHoverData.VisibleMembers(AEvents, AInherited, AOnlyDefaults: Boolean): TArray<Integer>;
var
  mIndex: Integer;
  mOwn: string;
begin
  Result := nil;
  mOwn := Title;
  for mIndex := 0 to High(Members) do
  begin
    if Members[mIndex].Matches(AEvents, AOnlyDefaults) and
      (AInherited or SameText(Members[mIndex].DeclaringClass, mOwn))
    then
    begin
      Result := Result + [mIndex];
    end;
  end;
end;

function TAtlasHoverData.MembersText(AInherited, AOnlyDefaults: Boolean; const AImplicit: string): string;
var
  mIndex, mPass: Integer;
  mMember: TAtlasHoverMember;
begin
  Result := Title;
  // Erst Properties, dann Ereignisse.
  for mPass := 0 to 1 do
  begin
    for mIndex in VisibleMembers(mPass = 1, AInherited, AOnlyDefaults) do
    begin
      mMember := Members[mIndex];
      Result := Result + sLineBreak + mMember.Name + #9 + mMember.TypeName + #9 + mMember.DefaultText(AImplicit) + #9 +
        mMember.DeclaringClass;
    end;
  end;
  if DefaultProperty <> '' then
  begin
    Result := Result + sLineBreak + DefaultProperty + #9 + 'default';
  end;
end;

function TAtlasHoverData.Title: string;
var
  mIndex: Integer;
begin
  if (Length(Ancestors) > 0) and (Kind <> cKindClassRef) then
  begin
    Exit(Ancestors[0].Name);
  end;
  if Location.Name <> '' then
  begin
    Exit(Location.Name);
  end;
  // Erster Bezeichner der Deklaration (TFoo = class, Name: Typ, procedure Bar).
  Result := Trim(Declaration);
  for mIndex := 1 to Length(Result) do
  begin
    if not CharInSet(Result[mIndex], ['A'..'Z', 'a'..'z', '0'..'9', '_', '.', '&']) then
    begin
      Result := Copy(Result, 1, mIndex - 1);
      Break;
    end;
  end;
  if MatchText(Result, ['procedure', 'function', 'constructor', 'destructor', 'property', 'class', 'type',
    'var', 'const']) then
  begin
    Result := Trim(Copy(Trim(Declaration), Length(Result) + 1, MaxInt));
    for mIndex := 1 to Length(Result) do
    begin
      if not CharInSet(Result[mIndex], ['A'..'Z', 'a'..'z', '0'..'9', '_', '.', '&']) then
      begin
        Result := Copy(Result, 1, mIndex - 1);
        Break;
      end;
    end;
  end;
end;

function TAtlasHoverData.Badge: string;
begin
  if MatchStr(Kind, ['class', 'classref', 'object', 'record', 'interface', 'helper', 'enum', 'type']) then
  begin
    Result := 'ty';
  end
  else if MatchStr(Kind, ['method', 'constructor', 'routine']) then
  begin
    Result := 'fn';
  end
  else if Kind = 'property' then
  begin
    Result := 'pp';
  end
  else if Kind = 'field' then
  begin
    Result := 'fd';
  end
  else if Kind = 'variable' then
  begin
    Result := 'va';
  end
  else if MatchStr(Kind, ['constant', 'enumMember']) then
  begin
    Result := 'co';
  end
  else if StartsText('unit ', Declaration) then
  begin
    Result := 'un';
  end
  else
  begin
    Result := 'kw';
  end;
end;

function TAtlasHoverData.LocationText: string;
begin
  if Location.HasLocation then
  begin
    Result := Format('%s : %d', [ExtractFileName(Location.FileName), Location.Line + 1]);
  end
  else
  begin
    Result := UnitName;
  end;
end;

function TAtlasHoverData.VisibleChain: TArray<Integer>;
var
  mIndex: Integer;
begin
  Result := nil;
  if Length(Ancestors) <= cMaxChainShown then
  begin
    for mIndex := 0 to High(Ancestors) do
    begin
      Result := Result + [mIndex];
    end;
    Exit;
  end;
  // Die ersten vier, dann "…", dann das letzte (meist TObject).
  for mIndex := 0 to cMaxChainShown - 2 do
  begin
    Result := Result + [mIndex];
  end;
  Result := Result + [-1, High(Ancestors)];
end;

{ TAtlasHoverEventBinding }

function TAtlasHoverEventBinding.PlaceText: string;
begin
  Result := PlaceOf(SourceFile, SourceLine);
end;

{ TAtlasHoverRaise }

function TAtlasHoverRaise.Detail(const ARtl: string): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to High(Path) do
  begin
    if mIndex > 0 then
    begin
      Result := Result + ' ← ';
    end;
    Result := Result + Path[mIndex];
  end;
  if (Result = '') and (FileName <> '') then
  begin
    Result := PlaceOf(FileName, Line);
  end;
  if (Origin = TAtlasHoverRaiseOrigin.Library_) and (ARtl <> '') then
  begin
    Result := Trim(Result + ' (' + ARtl + ')');
  end;
end;

{ TAtlasHoverFacts }

function TAtlasHoverFacts.HasBindings: Boolean;
begin
  Result := Length(Bindings) > 0;
end;

function TAtlasHoverFacts.HasEvents: Boolean;
begin
  Result := Event <> '';
end;

function TAtlasHoverFacts.HasEffects: Boolean;
begin
  Result := Effects.Summary <> '';
end;

function TAtlasHoverFacts.HasRaises: Boolean;
begin
  Result := RaisesDepth > 0;
end;

function TAtlasHoverFacts.RaisesLimits(const AIncomplete, AVirtuals, APointers, ALimit: string): string;
var
  mParts: TArray<string>;
begin
  Result := '';
  mParts := nil;
  if VirtualCalls > 0 then
  begin
    mParts := mParts + [Format(AVirtuals, [VirtualCalls])];
  end;
  if MethodPointers > 0 then
  begin
    mParts := mParts + [Format(APointers, [MethodPointers])];
  end;
  if Truncated then
  begin
    mParts := mParts + [ALimit];
  end;
  if Length(mParts) > 0 then
  begin
    Result := AIncomplete + ': ' + string.Join(', ', mParts);
  end;
end;

{ TAtlasHoverTypeMember }

function TAtlasHoverTypeMember.IsRoutine: Boolean;
begin
  Result := (Kind <> 'field') and (Kind <> 'property');
end;

function TAtlasHoverTypeMember.Detail: string;
begin
  Result := Access;
  if VariantBranch <> '' then
  begin
    Result := Trim(Result + ' case ' + VariantBranch);
  end;
  if IsClass then
  begin
    Result := Trim('class ' + Result);
  end;
  Result := Trim(Result + ' ' + Directives);
end;

{ TAtlasHoverTypeMembers }

function TAtlasHoverTypeMembers.Found: Boolean;
begin
  Result := Length(Members) > 0;
end;

function TAtlasHoverTypeMembers.Rows(ARoutines, AInherited: Boolean): TArray<Integer>;
var
  mIndex, mCount: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Members));
  mCount := 0;
  for mIndex := 0 to High(Members) do
  begin
    if (Members[mIndex].IsRoutine = ARoutines) and
      (AInherited or (Members[mIndex].DeclaringType = '') or SameText(Members[mIndex].DeclaringType, TypeName)) then
    begin
      Result[mCount] := mIndex;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

function TAtlasHoverTypeMembers.Text(AInherited: Boolean): string;
var
  mRoutines: Boolean;
  mIndex: Integer;
begin
  Result := TypeName;
  for mRoutines := False to True do
  begin
    for mIndex in Rows(mRoutines, AInherited) do
    begin
      Result := Result + sLineBreak + Members[mIndex].Signature + #9 + Members[mIndex].DeclaringType;
    end;
  end;
end;

end.
