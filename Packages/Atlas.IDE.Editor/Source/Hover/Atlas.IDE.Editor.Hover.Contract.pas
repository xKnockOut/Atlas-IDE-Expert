/// <summary>Inhalt des Hover-Tooltips aus dem Objekt "atlas" der Hover-Antwort, dazu Schriften und Messen.</summary>
/// <remarks>
/// Inhalt des Hover-Tooltips (#442, #588) aus dem Objekt "atlas" der Hover-
/// Antwort: Deklaration, Unit, Doku (Klartext und strukturiert samt
/// Anzeige-Einstellungen), Wert, Veraltung, dazu Art und Herkunft für
/// die Kopfzeile, Fundort, Typnamen in der Deklaration als Links und die
/// Vererbungskette. Ohne "atlas" (fremder Server, Direktiven, Schlüsselwörter)
/// wird der Klartext wie bisher in Deklaration und Doku geteilt.
/// Bei Komponentenklassen (#110) kommen die published-Properties und Ereignisse
/// samt geerbter aus "atlas.published", dazu die Standard-Property.
/// Neu zugewiesene Variablen (#712) aus "atlas.reassigned": Art, Zahl der
/// Zuweisungen und ihre Zeilen.
/// Weitere Abschnitte (TAtlasHoverFacts): eingesetzte Typargumente bei Mitgliedern generischer Typen (#2566,
/// "atlas.bindings"), verdrahtete Handler einer Ereignis-Eigenschaft (#2592, "atlas.eventBindings"), die
/// Wirkungen einer Routine (#3928, "atlas.effects") und die Ausnahmen, die sie auslösen kann (#2598,
/// "atlas.raises"). Alles Anklickbare (Typ einer Bindung, Rumpf eines Handlers, Fundstelle einer Wirkung oder
/// Ausnahme) steht einmal in Facts.Jumps; die Einträge tragen den Index darin (-1 ohne Fundort). Ist ein Abschnitt
/// auf dem Server abgeschaltet, fehlt sein Feld.
/// Mitglieder von Records, Klassen und Interfaces (#3076, "atlas.members", Facts.TypeMembers): je Deklaration Name,
/// Art, Typ, Zugriff, Zweig des varianten Teils und deklarierender Typ, nur was an der Hover-Stelle sichtbar ist.
/// </remarks>
unit Atlas.IDE.Editor.Hover.Contract;

interface

uses
  System.Types,
  System.JSON,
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
    /// <summary>Typ aus dem JSON-Objekt AObject; leer ohne Objekt.</summary>
    class function FromJson(const AObject: TJSONObject): TAtlasHoverTypeRef; static;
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
    Visibility: string;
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
    /// <summary>record, class, interface oder object.</summary>
    TypeKind: string;
    /// <summary>Der Server zeigt zuerst die published-Ansicht (Komponenten).</summary>
    PublishedFirst: Boolean;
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
    /// <summary>Abschnitte aus dem Objekt "atlas" der Hover-Antwort.</summary>
    class function FromJson(AAtlas: TJSONObject): TAtlasHoverFacts; static;
  end;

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
    /// <summary>Zeile „Neu zugewiesen: …“ (#712) mit 1-basierten Zeilen, höchstens MaxReassignedLines, dann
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
    /// <summary>Indizes der anzuzeigenden Kettenglieder; -1 steht für "…" (mehr als MaxChainShown).</summary>
    function VisibleChain: TArray<Integer>;
    /// <summary>Index des Links an der Textstelle AIndex (0-basiert); -1 ohne.</summary>
    function LinkAt(AIndex: Integer): Integer;
    /// <summary>Inhalt aus dem Objekt "atlas" der Hover-Antwort AHover; leer ohne.</summary>
    class function FromHover(const AHover: TJSONValue): TAtlasHoverData; static;
    /// <summary>Wie FromHover; gibt AResponse danach frei (Antwort von TLspSession.HoverResponseAt).</summary>
    class function FromResponse(AResponse: TJSONValue): TAtlasHoverData; static;
  end;

  {$SCOPEDENUMS ON}
  /// <summary>Schriften des Tooltips: UI, Editorschrift, beide verkleinert, Badge.</summary>
  TAtlasHoverFont = (Ui, Mono, SmallUi, SmallMono, Badge);
  {$SCOPEDENUMS OFF}

  /// <summary>Schrift mit Schnitt für ein Textstück des Tooltips.</summary>
  TAtlasHoverFace = record
    Font: TAtlasHoverFont;
    Bold: Boolean;
    Underline: Boolean;
    /// <summary>Schrift AFont, fett mit ABold, unterstrichen mit AUnderline.</summary>
    class function Create(AFont: TAtlasHoverFont; ABold, AUnderline: Boolean): TAtlasHoverFace; static;
  end;

  /// <summary>Messen in der Oberfläche; Build ruft nur diese Funktionen.</summary>
  IAtlasHoverMeasure = interface
    /// <summary>Breite von AText in der Schrift AFace.</summary>
    ['{96C7EBD2-5C83-4DC6-8E88-88DB86BCD6D5}']
    function TextWidth(const AFace: TAtlasHoverFace; const AText: string): Integer;
    /// <summary>Zeilenhöhe der Schrift (Höhe von „Wg“).</summary>
    function TextHeight(const AFace: TAtlasHoverFace): Integer;
    /// <summary>Höhe von AText in der UI-Schrift, umbrochen an Wortgrenzen auf AWidth.</summary>
    function BlockHeight(const AText: string; AWidth: Integer): Integer;
    /// <summary>Breite der eingefärbten Deklaration [AFrom, ATill) in der Editorschrift.</summary>
    function DeclarationWidth(AFrom, ATill: Integer): Integer;
    /// <summary>Zeilen der eingefärbten Deklaration bei Umbruch an Leerzeichen.</summary>
    function DeclarationLines(AWidth, AIndent: Integer): TArray<TPoint>;
  end;

implementation

uses
  System.Generics.Collections,
  System.SysUtils,
  System.StrUtils,
  System.Math;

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

class function TAtlasHoverTypeRef.FromJson(const AObject: TJSONObject): TAtlasHoverTypeRef;
begin
  Result := Default(TAtlasHoverTypeRef);
  if AObject = nil then
  begin
    Exit;
  end;
  Result.Name := AObject.GetValue<string>('name', '');
  Result.UnitName := AObject.GetValue<string>('unit', '');
  Result.FileName := AObject.GetValue<string>('file', '');
  Result.Line := AObject.GetValue<Integer>('line', 0);
  Result.Character := AObject.GetValue<Integer>('character', 0);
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

function TAtlasHoverData.LinkAt(AIndex: Integer): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(Links) do
  begin
    if (AIndex >= Links[mIndex].Start) and (AIndex < Links[mIndex].Start + Links[mIndex].Length) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function PlainText(const AHover: TJSONValue): string;
var
  mContents: TJSONValue;
begin
  Result := '';
  if not (AHover is TJSONObject) then
  begin
    Exit;
  end;
  mContents := TJSONObject(AHover).GetValue('contents');
  if mContents is TJSONString then
  begin
    Result := mContents.Value;
  end
  else if mContents is TJSONObject then
  begin
    Result := TJSONObject(mContents).GetValue<string>('value', '');
  end;
end;

function MemberFromJson(AObject: TJSONObject): TAtlasHoverMember;
var
  mKind: string;
begin
  Result := Default(TAtlasHoverMember);
  Result.Name := AObject.GetValue<string>('name', '');
  Result.TypeName := AObject.GetValue<string>('type', '');
  Result.DefaultValue := AObject.GetValue<string>('default', '');
  mKind := AObject.GetValue<string>('defaultKind', '');
  if mKind = 'explicit' then
  begin
    Result.DefaultKind := hdExplicit;
  end
  else if mKind = 'implicit' then
  begin
    Result.DefaultKind := hdImplicit;
  end
  else if mKind = 'nodefault' then
  begin
    Result.DefaultKind := hdNoDefault;
  end;
  Result.Stored := AObject.GetValue<string>('stored', '');
  Result.DeclaringClass := AObject.GetValue<string>('declaringClass', '');
  Result.IsEvent := AObject.GetValue<Boolean>('event', False);
end;

/// <summary>Rückfall ohne "atlas": erster Absatz Deklaration, der Rest Doku; Markdown-Zäune entfernen.</summary>
procedure ReadPlain(var AData: TAtlasHoverData; const AHover: TJSONValue);
var
  mText: string;
  mSplit: Integer;
begin
  mText := StringReplace(PlainText(AHover), '```pascal', '', [rfReplaceAll]);
  mText := Trim(StringReplace(mText, '```', '', [rfReplaceAll]));
  mSplit := Pos(#10#10, mText);
  if mSplit = 0 then
  begin
    AData.Declaration := mText;
  end
  else
  begin
    AData.Declaration := Trim(Copy(mText, 1, mSplit - 1));
    AData.Documentation := Trim(Copy(mText, mSplit + 2, MaxInt));
  end;
end;

/// <summary>Doku als Klartext und strukturiert (#654) samt Anzeige laut Server.</summary>
procedure ReadDocumentation(var AData: TAtlasHoverData; AAtlas: TJSONObject);
begin
  // Seit #654 ist "documentation" strukturiert, der Klartext steht in "documentationText".
  if not AAtlas.TryGetValue<string>('documentationText', AData.Documentation) and
    (AAtlas.GetValue('documentation') is TJSONString) then
  begin
    AData.Documentation := AAtlas.GetValue('documentation').Value;
  end;
  AData.Doc := TAtlasDoc.FromJson(AAtlas.GetValue('documentation'));
  // Nur Begründungen (#1123) bzw. der Inhalt einer Unit (#1921) strukturiert: die Doku als Klartext davor, sonst
  // fiele sie weg (beim Unit-Namen der Dateipfad).
  if (AData.Documentation <> '') and not AData.Doc.IsEmpty and
    (Length(AData.Doc.Sections) = Length(AData.Doc.SectionsOf(TAtlasDocSectionKind.Rationale)) +
    Length(AData.Doc.SectionsOf(TAtlasDocSectionKind.UnitContents))) then
  begin
    AData.Doc.Sections := TAtlasDoc.FromText(AData.Documentation).Sections + AData.Doc.Sections;
  end;
  AData.Display := TAtlasDocDisplay.FromJson(AAtlas.GetValue('xmlDoc'),
    TAtlasDocDisplay.Create(TAtlasDocExpand.Last, 0));
end;

function LinksFromJson(AAtlas: TJSONObject): TArray<TAtlasHoverLink>;
var
  mList: TJSONArray;
  mValue: TJSONValue;
  mItem: TJSONObject;
  mLink: TAtlasHoverLink;
begin
  Result := nil;
  if not AAtlas.TryGetValue<TJSONArray>('links', mList) then
  begin
    Exit;
  end;
  for mValue in mList do
  begin
    if mValue is TJSONObject then
    begin
      mItem := TJSONObject(mValue);
      mLink.Start := mItem.GetValue<Integer>('start', 0);
      mLink.Length := mItem.GetValue<Integer>('length', 0);
      mLink.Target := TAtlasHoverTypeRef.FromJson(mItem);
      if mLink.Length > 0 then
      begin
        Result := Result + [mLink];
      end;
    end;
  end;
end;

function AncestorsFromJson(AAtlas: TJSONObject): TArray<TAtlasHoverTypeRef>;
var
  mList: TJSONArray;
  mValue: TJSONValue;
begin
  Result := nil;
  if not AAtlas.TryGetValue<TJSONArray>('ancestors', mList) then
  begin
    Exit;
  end;
  for mValue in mList do
  begin
    if mValue is TJSONObject then
    begin
      Result := Result + [TAtlasHoverTypeRef.FromJson(TJSONObject(mValue))];
    end;
  end;
end;

/// <summary>published-Properties und Ereignisse (#110).</summary>
procedure ReadPublished(var AData: TAtlasHoverData; AAtlas: TJSONObject);
var
  mItem: TJSONObject;
  mList: TJSONArray;
  mValue: TJSONValue;
begin
  if not AAtlas.TryGetValue<TJSONObject>('published', mItem) then
  begin
    Exit;
  end;
  AData.DefaultProperty := mItem.GetValue<string>('defaultProperty', '');
  if not mItem.TryGetValue<TJSONArray>('members', mList) then
  begin
    Exit;
  end;
  for mValue in mList do
  begin
    if mValue is TJSONObject then
    begin
      AData.Members := AData.Members + [MemberFromJson(TJSONObject(mValue))];
    end;
  end;
end;

/// <summary>Neu zugewiesene Variablen (#712).</summary>
procedure ReadReassigned(var AData: TAtlasHoverData; AAtlas: TJSONObject);
var
  mItem: TJSONObject;
  mList: TJSONArray;
  mValue: TJSONValue;
begin
  if not AAtlas.TryGetValue<TJSONObject>('reassigned', mItem) then
  begin
    Exit;
  end;
  AData.ReassignedTarget := mItem.GetValue<string>('target', '');
  AData.ReassignedWrites := mItem.GetValue<Integer>('writes', 0);
  if not mItem.TryGetValue<TJSONArray>('lines', mList) then
  begin
    Exit;
  end;
  for mValue in mList do
  begin
    if mValue is TJSONNumber then
    begin
      AData.ReassignedLines := AData.ReassignedLines + [TJSONNumber(mValue).AsInt];
    end;
  end;
end;

{ TAtlasHoverEventBinding }

/// <summary>„Datei.pas:89“ aus Pfad und Zeile ab 0.</summary>
function PlaceOf(const AFileName: string; ALine: Integer): string;
begin
  Result := ExtractFileName(AFileName.Replace('/', PathDelim)) + ':' + IntToStr(ALine + 1);
end;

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

/// <summary>Sprungziel aus file/line/character von AObject anhängen; Index in AJumps bzw. -1 ohne Datei.</summary>
function AddJump(var AJumps: TArray<TAtlasHoverTypeRef>; AObject: TJSONObject; const AName: string): Integer;
var
  mRef: TAtlasHoverTypeRef;
begin
  Result := -1;
  mRef := TAtlasHoverTypeRef.FromJson(AObject);
  if not mRef.HasLocation then
  begin
    Exit;
  end;
  mRef.Name := AName;
  Result := Length(AJumps);
  SetLength(AJumps, Result + 1);
  AJumps[Result] := mRef;
end;

procedure ReadBindings(var AFacts: TAtlasHoverFacts; AAtlas: TJSONObject);
var
  mObject, mItem: TJSONObject;
  mList: TJSONArray;
  mValue: TJSONValue;
  mBinding: TAtlasHoverBinding;
begin
  if not AAtlas.TryGetValue<TJSONObject>('bindings', mObject) then
  begin
    Exit;
  end;
  AFacts.BindingsOrigin := mObject.GetValue<string>('origin', '');
  if not mObject.TryGetValue<TJSONArray>('items', mList) then
  begin
    Exit;
  end;
  for mValue in mList do
  begin
    if mValue is TJSONObject then
    begin
      mItem := TJSONObject(mValue);
      mBinding.Name := mItem.GetValue<string>('name', '');
      mBinding.TypeName := mItem.GetValue<string>('type', '');
      mBinding.Jump := AddJump(AFacts.Jumps, mItem, mBinding.TypeName);
      AFacts.Bindings := AFacts.Bindings + [mBinding];
    end;
  end;
end;

procedure ReadEventBindings(var AFacts: TAtlasHoverFacts; AAtlas: TJSONObject);
var
  mObject, mItem: TJSONObject;
  mList: TJSONArray;
  mValue: TJSONValue;
  mBinding: TAtlasHoverEventBinding;
begin
  if not AAtlas.TryGetValue<TJSONObject>('eventBindings', mObject) then
  begin
    Exit;
  end;
  AFacts.Event := mObject.GetValue<string>('event', '');
  AFacts.EventsOmitted := mObject.GetValue<Integer>('omitted', 0);
  if not mObject.TryGetValue<TJSONArray>('items', mList) then
  begin
    Exit;
  end;
  for mValue in mList do
  begin
    if mValue is TJSONObject then
    begin
      mItem := TJSONObject(mValue);
      mBinding.FromForm := SameText(mItem.GetValue<string>('origin', ''), 'form');
      mBinding.Component := mItem.GetValue<string>('component', '');
      mBinding.Handler := mItem.GetValue<string>('handler', '');
      mBinding.Cleared := mItem.GetValue<Boolean>('cleared', False);
      mBinding.SourceFile := mItem.GetValue<string>('source', '');
      mBinding.SourceLine := mItem.GetValue<Integer>('sourceLine', 0);
      mBinding.Jump := AddJump(AFacts.Jumps, mItem, mBinding.Handler);
      AFacts.EventBindings := AFacts.EventBindings + [mBinding];
    end;
  end;
end;

/// <summary>Zeile „Wirkungen“ (#3928): Text des Servers und die Stelle sites[lead].</summary>
procedure ReadEffects(var AFacts: TAtlasHoverFacts; AAtlas: TJSONObject);
var
  mObject, mSite: TJSONObject;
  mList: TJSONArray;
  mLead: Integer;
begin
  AFacts.Effects.Jump := -1;
  if not AAtlas.TryGetValue<TJSONObject>('effects', mObject) then
  begin
    Exit;
  end;
  AFacts.Effects.Summary := mObject.GetValue<string>('summary', '');
  mLead := mObject.GetValue<Integer>('lead', 0);
  if not mObject.TryGetValue<TJSONArray>('sites', mList) or (mLead < 0) or (mLead >= mList.Count) or
    not (mList.Items[mLead] is TJSONObject) then
  begin
    Exit;
  end;
  mSite := TJSONObject(mList.Items[mLead]);
  AFacts.Effects.Jump := AddJump(AFacts.Jumps, mSite, mSite.GetValue<string>('call', ''));
  if AFacts.Effects.Jump >= 0 then
  begin
    AFacts.Effects.Place := PlaceOf(AFacts.Jumps[AFacts.Effects.Jump].FileName,
      AFacts.Jumps[AFacts.Effects.Jump].Line);
  end;
end;

function RaiseFromJson(var AJumps: TArray<TAtlasHoverTypeRef>; AItem: TJSONObject): TAtlasHoverRaise;
var
  mOrigin: string;
  mPath: TJSONArray;
  mValue: TJSONValue;
begin
  Result := Default(TAtlasHoverRaise);
  Result.ExceptionClass := AItem.GetValue<string>('class', '');
  mOrigin := AItem.GetValue<string>('origin', '');
  if SameText(mOrigin, 'xmlDoc') then
  begin
    Result.Origin := TAtlasHoverRaiseOrigin.XmlDoc;
  end
  else if SameText(mOrigin, 'library') then
  begin
    Result.Origin := TAtlasHoverRaiseOrigin.Library_;
  end;
  if AItem.TryGetValue<TJSONArray>('path', mPath) then
  begin
    for mValue in mPath do
    begin
      Result.Path := Result.Path + [mValue.Value];
    end;
  end;
  Result.FileName := AItem.GetValue<string>('file', '');
  Result.Line := AItem.GetValue<Integer>('line', 0);
  Result.Jump := AddJump(AJumps, AItem, Result.ExceptionClass);
end;

procedure ReadRaises(var AFacts: TAtlasHoverFacts; AAtlas: TJSONObject);
var
  mObject: TJSONObject;
  mList: TJSONArray;
  mValue: TJSONValue;
begin
  if not AAtlas.TryGetValue<TJSONObject>('raises', mObject) then
  begin
    Exit;
  end;
  AFacts.RaisesDepth := Max(1, mObject.GetValue<Integer>('depth', 1));
  AFacts.VirtualCalls := mObject.GetValue<Integer>('virtualCalls', 0);
  AFacts.MethodPointers := mObject.GetValue<Integer>('methodPointers', 0);
  AFacts.Truncated := mObject.GetValue<Boolean>('truncated', False);
  if not mObject.TryGetValue<TJSONArray>('items', mList) then
  begin
    Exit;
  end;
  for mValue in mList do
  begin
    if mValue is TJSONObject then
    begin
      AFacts.Raises := AFacts.Raises + [RaiseFromJson(AFacts.Jumps, TJSONObject(mValue))];
    end;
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

function MemberRowFromJson(var AJumps: TArray<TAtlasHoverTypeRef>; AItem: TJSONObject): TAtlasHoverTypeMember;
var
  mList: TJSONArray;
  mValue: TJSONValue;
begin
  Result := Default(TAtlasHoverTypeMember);
  Result.Name := AItem.GetValue<string>('name', '');
  Result.Kind := AItem.GetValue<string>('kind', '');
  Result.Visibility := AItem.GetValue<string>('visibility', '');
  Result.Signature := AItem.GetValue<string>('signature', Result.Name);
  Result.TypeName := AItem.GetValue<string>('type', '');
  Result.IsClass := AItem.GetValue<Boolean>('class', False);
  Result.Access := AItem.GetValue<string>('access', '');
  Result.VariantBranch := AItem.GetValue<string>('variant', '');
  Result.DeclaringType := AItem.GetValue<string>('declaringType', '');
  if AItem.TryGetValue<TJSONArray>('directives', mList) then
  begin
    for mValue in mList do
    begin
      Result.Directives := Trim(Result.Directives + ' ' + mValue.Value);
    end;
  end;
  Result.Jump := AddJump(AJumps, AItem, Result.Name);
end;

procedure ReadTypeMembers(var AFacts: TAtlasHoverFacts; AAtlas: TJSONObject);
var
  mObject: TJSONObject;
  mList: TJSONArray;
  mValue: TJSONValue;
begin
  if not AAtlas.TryGetValue<TJSONObject>('members', mObject) then
  begin
    Exit;
  end;
  AFacts.TypeMembers.TypeName := mObject.GetValue<string>('type', '');
  AFacts.TypeMembers.TypeKind := mObject.GetValue<string>('kind', '');
  AFacts.TypeMembers.PublishedFirst := SameText(mObject.GetValue<string>('view', ''), 'published');
  AFacts.TypeMembers.Omitted := mObject.GetValue<Integer>('omitted', 0);
  if mObject.TryGetValue<TJSONArray>('interfaces', mList) then
  begin
    for mValue in mList do
    begin
      AFacts.TypeMembers.Interfaces := AFacts.TypeMembers.Interfaces + [mValue.Value];
    end;
  end;
  if not mObject.TryGetValue<TJSONArray>('members', mList) then
  begin
    Exit;
  end;
  for mValue in mList do
  begin
    if mValue is TJSONObject then
    begin
      AFacts.TypeMembers.Members := AFacts.TypeMembers.Members + [MemberRowFromJson(AFacts.Jumps,
        TJSONObject(mValue))];
    end;
  end;
end;

class function TAtlasHoverFacts.FromJson(AAtlas: TJSONObject): TAtlasHoverFacts;
begin
  Result := Default(TAtlasHoverFacts);
  if AAtlas = nil then
  begin
    Exit;
  end;
  ReadBindings(Result, AAtlas);
  ReadEventBindings(Result, AAtlas);
  ReadEffects(Result, AAtlas);
  ReadRaises(Result, AAtlas);
  ReadTypeMembers(Result, AAtlas);
end;

class function TAtlasHoverData.FromResponse(AResponse: TJSONValue): TAtlasHoverData;
begin
  try
    Result := FromHover(AResponse);
  finally
    AResponse.Free;
  end;
end;

class function TAtlasHoverData.FromHover(const AHover: TJSONValue): TAtlasHoverData;
var
  mAtlas: TJSONObject;
begin
  Result := Default(TAtlasHoverData);
  mAtlas := nil;
  if AHover is TJSONObject then
  begin
    mAtlas := TJSONObject(AHover).GetValue('atlas') as TJSONObject;
  end;
  if mAtlas = nil then
  begin
    ReadPlain(Result, AHover);
    Exit;
  end;
  Result.Declaration := mAtlas.GetValue<string>('declaration', '');
  Result.UnitName := mAtlas.GetValue<string>('unit', '');
  ReadDocumentation(Result, mAtlas);
  Result.Value := mAtlas.GetValue<string>('value', '');
  Result.Deprecation := mAtlas.GetValue<string>('deprecation', '');
  Result.Kind := mAtlas.GetValue<string>('kind', '');
  Result.Origin := mAtlas.GetValue<string>('origin', '');
  Result.DocWiki := mAtlas.GetValue<string>('docWiki', '');
  Result.Location := TAtlasHoverTypeRef.FromJson(mAtlas);
  Result.Location.Name := '';
  Result.Location.UnitName := Result.UnitName;
  Result.ChainOf := mAtlas.GetValue<string>('chainOf', '');
  Result.Links := LinksFromJson(mAtlas);
  Result.Ancestors := AncestorsFromJson(mAtlas);
  ReadPublished(Result, mAtlas);
  ReadReassigned(Result, mAtlas);
  Result.Facts := TAtlasHoverFacts.FromJson(mAtlas);
  // Der angezeigte Typ selbst: erstes Kettenglied mit demselben Fundort.
  if (Length(Result.Ancestors) > 0) and Result.Ancestors[0].IsAt(Result.Location) then
  begin
    Result.Location.Name := Result.Ancestors[0].Name;
  end;
end;

{ TAtlasHoverFace }

class function TAtlasHoverFace.Create(AFont: TAtlasHoverFont; ABold, AUnderline: Boolean): TAtlasHoverFace;
begin
  Result.Font := AFont;
  Result.Bold := ABold;
  Result.Underline := AUnderline;
end;

end.
