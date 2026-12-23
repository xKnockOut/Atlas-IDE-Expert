/// <summary>Blöcke von find_breaking_change: lokale Änderungen in Blöcke zerlegen, koppeln, vorauswählen und in der
/// Arbeitskopie einzeln zurücknehmen.</summary>
/// <remarks>
/// Host-Rolle Core: Blöcke von find_breaking_change (#4003), ohne Dateizugriff, Git und Bau.
/// - Split: Je geänderte Datei die geänderten Zeilenblöcke (Atlas.Text.Diff); Dateien, die kein Pascal-Quelltext sind
///   (Formulare, Ressourcen), sind ein einziger Block. Eine eingefügte oder entfernte Methode beginnt mit ihrem Kopf,
///   nicht mit dem end der Methode davor (Atlas.Text.Diff.Slide). Kodierung, BOM und Zeilenenden sind ein eigener
///   Block (IsFormat), wenn die Datei das so angibt (OwnFormat).
/// - Couple: Blöcke, die nur zusammen übersetzen, bilden eine Gruppe, die die Suche nie trennt. Gekoppelt wird nach
///   dem Text der geänderten Zeilen (alt und neu): Ein Block, der eine Routine, Methode, Property, einen Typ, ein
///   Feld, eine Variable, Konstante oder einen Aufzählungswert deklariert, gehört zu jedem Block, der den Namen nennt
///   (Deklaration und Implementierung, neue Methode und Aufruf). Was nur in der Unit gilt (implementation-Teil,
///   Programm, Parameter), koppelt nur in derselben Datei; Konstruktor und Destruktor koppeln mit Blöcken, die auch
///   ihren Typ nennen (jede Klasse hat ein Create). Ein Block in einer uses-Klausel gehört zu den Blöcken seiner Unit,
///   die einen Namen aus dem interface-Teil einer hinzugekommenen oder entfallenen Unit nennen; kennt der
///   Symbolindex eine dieser Units nicht, zu allen Blöcken seiner Unit. Die Kopplung ist bewusst grob: lieber eine
///   Gruppe zu groß als eine Teilmenge, die nicht übersetzt.
///   Formulare deklarieren nichts, sie nennen nur Namen (Ereignis und Methode, Komponente und Feld); Projektdateien
///   koppeln nur über ihre Units. Wechselt eine Unit den Ordner, zählt der geänderte Pfad im uses-Eintrag und in der
///   Projektdatei als Änderung dieser Unit. Das Format einer Datei koppelt mit nichts.
/// - Preselect: nur Gruppen mit einem Block in einer Datei, die der Test erreicht; die übrigen bleiben stehen.
/// - Compose: der Text einer Datei, in dem nur die behaltenen Blöcke neu sind und alle anderen alt.</remarks>
unit Core.BreakingChange.Blocks;

interface

type
  /// <summary>Eine geänderte Datei: Pfad, Zeilen im Ausgangsstand und jetzt (leer = Datei fehlt dort).</summary>
  TBreakingChangeFile = record
    /// <summary>Pfad im Repository mit /.</summary>
    Path: string;
    /// <summary>Bisheriger Pfad einer umbenannten Datei, sonst ''.</summary>
    OldPath: string;
    /// <summary>Zeilen im Ausgangsstand.</summary>
    OldLines: TArray<string>;
    /// <summary>Zeilen jetzt.</summary>
    NewLines: TArray<string>;
    /// <summary>Nur als Ganzes ein Block, auch bei Pascal-Quelltext (nur Kodierung oder Zeilenenden geändert).
    /// </summary>
    Whole: Boolean;
    /// <summary>Kodierung, BOM oder Zeilenenden haben sich geändert und sind ein eigener Block, bei Whole der
    /// einzige.</summary>
    OwnFormat: Boolean;
  end;

  /// <summary>Ein Änderungsblock der Datei FileIndex: im alten Text ab OldStart OldCount Zeilen, im neuen ab NewStart
  /// NewCount Zeilen (0-basiert). Mit IsFormat ist es stattdessen das Format der Datei.</summary>
  TBreakingChangeBlock = record
    /// <summary>Stelle der Datei in der Liste.</summary>
    FileIndex: Integer;
    /// <summary>Erste Zeile im alten Text.</summary>
    OldStart: Integer;
    /// <summary>Zeilen im alten Text.</summary>
    OldCount: Integer;
    /// <summary>Erste Zeile im neuen Text.</summary>
    NewStart: Integer;
    /// <summary>Zeilen im neuen Text.</summary>
    NewCount: Integer;
    /// <summary>Kodierung, BOM und Zeilenenden der Datei, keine Zeilen.</summary>
    IsFormat: Boolean;
  end;

  /// <summary>Namen, die die Unit AUnitName im interface-Teil deklariert; nil, wenn der Symbolindex sie nicht
  /// kennt.</summary>
  TBreakingChangeExports = reference to function(const AUnitName: string): TArray<string>;

  /// <summary>Zerlegt, koppelt und wählt Änderungsblöcke und setzt daraus Dateitexte zusammen.</summary>
  TBreakingChangeBlocks = class
  public
    /// <summary>Wörter (wie geschrieben, Namen mit Punkt zusammen) und einzelne Zeichen der Zeile ALine ohne
    /// Kommentare und Strings.</summary>
    class function Words(const ALine: string): TArray<string>; static;
    /// <summary>Blöcke aller Dateien, je Datei aufsteigend.</summary>
    class function Split(const AFiles: TArray<TBreakingChangeFile>): TArray<TBreakingChangeBlock>; static;
    /// <summary>Text der Datei AFile (Index AFileIndex): Blöcke mit AKept[Block] neu, alle anderen alt. Ihr Format
    /// bestimmt der Aufrufer.</summary>
    class function Compose(const AFile: TBreakingChangeFile; AFileIndex: Integer;
      const ABlocks: TArray<TBreakingChangeBlock>; const AKept: TArray<Boolean>): TArray<string>; static;
    /// <summary>Gruppen gekoppelter Blöcke, jede aufsteigend, geordnet nach ihrem ersten Block. AExports: Namen je
    /// Unit aus dem Symbolindex; nil koppelt einen uses-Block mit allen Blöcken seiner Unit.</summary>
    class function Couple(const AFiles: TArray<TBreakingChangeFile>; const ABlocks: TArray<TBreakingChangeBlock>;
      const AExports: TBreakingChangeExports): TArray<TArray<Integer>>; static;
    /// <summary>Indizes der Gruppen mit einem Block in einer der Dateien AReachable (Pfade ohne Rücksicht auf
    /// Groß-/Kleinschreibung und Art des Schrägstrichs).</summary>
    class function Preselect(const AFiles: TArray<TBreakingChangeFile>; const ABlocks: TArray<TBreakingChangeBlock>;
      const AGroups: TArray<TArray<Integer>>; const AReachable: TArray<string>): TArray<Integer>; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Text.Diff,
  Atlas.Text.Diff.Slide;

type
  /// <summary>Lage einer Zeile in ihrer Datei.</summary>
  TLineInfo = record
    /// <summary>Steht sie in einer uses-Klausel (vom Wort uses bis zum Semikolon)?</summary>
    InUses: Boolean;
    /// <summary>Gelten Namen aus ihr nur in dieser Datei (implementation-Teil, Programm, Parameterliste)?</summary>
    Local: Boolean;
    /// <summary>Typ (klein), in dessen Deklaration sie steht; '' ohne.</summary>
    TypeName: string;
    /// <summary>Aufzählungswerte (klein), die sie deklariert.</summary>
    Values: TArray<string>;
  end;

  /// <summary>Stand beim Lesen der Aufzählungen einer Datei von Zeile zu Zeile.</summary>
  TEnumState = record
    /// <summary>In einem type-Abschnitt? Nur dort leitet „Name = (“ eine Aufzählung ein, sonst eine Konstante.
    /// </summary>
    InTypes: Boolean;
    /// <summary>Klammertiefe in der Werteliste; 0 = in keiner.</summary>
    Depth: Integer;
    /// <summary>Ist der nächste Name ein Wert (nach der Klammer und nach jedem Komma)?</summary>
    AtValue: Boolean;
  end;

  /// <summary>Wörter der geänderten Zeilen eines Blocks (klein).</summary>
  TBlockWords = record
    /// <summary>Alle Namen, qualifizierte in ihren Teilen.</summary>
    Names: TArray<string>;
    /// <summary>Deklarierte Namen, die auch andere Dateien sehen; Konstruktor und Destruktor mit Typ
    /// („tkasse.create“).</summary>
    Declared: TArray<string>;
    /// <summary>Deklarierte Namen, die nur in dieser Datei gelten.</summary>
    LocalDeclared: TArray<string>;
    /// <summary>Eine der Zeilen steht in einer uses-Klausel.</summary>
    InUses: Boolean;
    /// <summary>Hinzugekommene, entfallene und in einen anderen Ordner verschobene Units in den Zeilen der
    /// uses-Klausel, mit Punkten; bei einer Projektdatei die ihrer DCCReference-Einträge.</summary>
    Units: TArray<string>;
    /// <summary>Name aus „unit X;“, wenn der Block die Unit anlegt oder löscht; sonst ''.</summary>
    OwnUnit: string;
  end;

const
  /// <summary>Endungen von Pascal-Quelltext; andere Dateien sind ein einziger Block.</summary>
  cPascalExtensions: array[0..5] of string = ('.pas', '.dpr', '.dpk', '.inc', '.pp', '.lpr');
  /// <summary>Wörter, nach denen der deklarierte Name einer Routine oder Property folgt.</summary>
  cRoutineWords: array[0..4] of string = ('procedure', 'function', 'constructor', 'destructor', 'property');
  /// <summary>Die davon, deren Name erst mit dem Typ etwas sagt.</summary>
  cLifetimeWords: array[0..1] of string = ('constructor', 'destructor');
  /// <summary>Erste Wörter, ab denen Namen nur noch in der Datei gelten.</summary>
  cLocalWords: array[0..2] of string = ('implementation', 'library', 'program');
  /// <summary>Erste Wörter, vor denen jede Parameterliste zu Ende ist (nach unlesbaren Klammern, etwa in einem
  /// mehrzeiligen Kommentar).</summary>
  cFreshWords: array[0..7] of string = ('constructor', 'destructor', 'end', 'function', 'implementation', 'procedure',
    'property', 'type');
  /// <summary>Wörter nach "Name =", die eine Typdeklaration anzeigen.</summary>
  cTypeWords: array[0..2] of string = ('class', 'record', 'interface');
  /// <summary>Wörter vor den Namen einer Deklaration von Feldern, Variablen und Konstanten.</summary>
  cSectionWords: array[0..3] of string = ('class', 'const', 'threadvar', 'var');
  /// <summary>Wort vor einer Variablen, die ihren Wert gleich bekommen darf.</summary>
  cVarWord = 'var';
  /// <summary>Wort, mit dem ein Abschnitt von Typen beginnt.</summary>
  cTypeWord = 'type';
  /// <summary>Wörter, die in einer Klasse vor einem Abschnitt stehen.</summary>
  cVisibilityWords: array[0..5] of string = ('class', 'private', 'protected', 'public', 'published', 'strict');
  /// <summary>Wörter, die einen Abschnitt von Typen beenden.</summary>
  cNoTypeWords: array[0..5] of string = ('begin', 'const', 'implementation', 'resourcestring', 'threadvar', 'var');
  /// <summary>Projektdatei, deren DCCReference-Einträge Units nennen.</summary>
  cProjectExt = '.dproj';
  /// <summary>Eintrag einer Unit in der Projektdatei (klein).</summary>
  cReferenceWord = 'dccreference';
  /// <summary>Erstes Wort einer Unit.</summary>
  cUnitWord = 'unit';
  /// <summary>Endung einer Unit.</summary>
  cPascalExt = '.pas';
  /// <summary>Trennt in einem Eintrag die Unit von ihrer Pfadangabe.</summary>
  cEntryMark = '|';

/// <summary>Pfad zum Vergleichen: klein, mit Schrägstrich.</summary>
function PathKey(const APath: string): string;
begin
  Result := LowerCase(APath).Replace('\', '/');
end;

/// <summary>Zeichen außerhalb von ASCII? Es gehört wie im Lexer immer zu einem Namen.</summary>
function IsWide(AChar: Char): Boolean;
begin
  Result := Ord(AChar) >= 128;
end;

/// <summary>Zeichen eines Namens (auch Punkt für qualifizierte Namen)?</summary>
function IsNameChar(AChar: Char): Boolean;
begin
  Result := CharInSet(AChar, ['A'..'Z', 'a'..'z', '0'..'9', '_', '.']) or IsWide(AChar);
end;

/// <summary>Beginnt AWord wie ein Name (nicht mit einer Ziffer wie die Marke 0: einer case-Anweisung)?</summary>
function IsName(const AWord: string): Boolean;
begin
  Result := CharInSet(AWord[1], ['a'..'z', '_']) or IsWide(AWord[1]);
end;

/// <summary>Index nach dem Kommentar oder String, der bei AIndex beginnt; AIndex selbst, wenn keiner beginnt.
/// </summary>
function SkipNoise(const ALine: string; AIndex: Integer): Integer;
var
  mClose: Char;
begin
  if Copy(ALine, AIndex, 2) = '//' then
  begin
    Exit(Length(ALine) + 1);
  end;
  if ALine[AIndex] = '''' then
  begin
    mClose := '''';
  end
  else if ALine[AIndex] = '{' then
  begin
    mClose := '}';
  end
  else
  begin
    Exit(AIndex);
  end;
  Result := Pos(mClose, ALine, AIndex + 1);
  if Result = 0 then
  begin
    // Nicht geschlossen: Rest der Zeile.
    Result := Length(ALine);
  end;
  Inc(Result);
end;

/// <summary>Wörter und einzelne Zeichen der Zeile ALine ohne Kommentare; mit AStrings auch die Strings samt ihren
/// Anführungszeichen.</summary>
function Scan(const ALine: string; AStrings: Boolean): TArray<string>;
var
  mIndex: Integer;
  mStart: Integer;
begin
  Result := nil;
  mIndex := 1;
  while mIndex <= Length(ALine) do
  begin
    mStart := mIndex;
    mIndex := SkipNoise(ALine, mIndex);
    if mIndex <> mStart then
    begin
      if AStrings and (ALine[mStart] = '''') then
      begin
        Result := Result + [Copy(ALine, mStart, mIndex - mStart)];
      end;
      Continue;
    end;
    while (mIndex <= Length(ALine)) and IsNameChar(ALine[mIndex]) do
    begin
      Inc(mIndex);
    end;
    if mIndex = mStart then
    begin
      Inc(mIndex);
      if ALine[mStart] > ' ' then
      begin
        Result := Result + [string(ALine[mStart])];
      end;
    end
    else
    begin
      Result := Result + [Copy(ALine, mStart, mIndex - mStart)];
    end;
  end;
end;

/// <summary>AText klein, auch Umlaute: Delphi unterscheidet bei Namen nicht zwischen Ö und ö.</summary>
function Lower(const AText: string): string;
begin
  Result := AText.ToLower;
end;

/// <summary>TBreakingChangeBlocks.Words, klein geschrieben.</summary>
function Tokens(const ALine: string): TArray<string>;
begin
  Result := Scan(Lower(ALine), False);
end;

/// <summary>Letzter Teil eines qualifizierten Namens (TX.Foo: foo).</summary>
function LastPart(const AName: string): string;
begin
  Result := AName.Substring(AName.LastIndexOf('.') + 1);
end;

/// <summary>Index hinter der Liste der Typparameter „&lt;T: class&gt;“, die bei ATokens[AIndex] beginnt; AIndex, wenn
/// dort keine steht.</summary>
function AfterTypeParams(const ATokens: TArray<string>; AIndex: Integer): Integer;
var
  mIndex: Integer;
  mDepth: Integer;
begin
  Result := AIndex;
  if (AIndex > High(ATokens)) or (ATokens[AIndex] <> '<') then
  begin
    Exit;
  end;
  mDepth := 0;
  for mIndex := AIndex to High(ATokens) do
  begin
    if ATokens[mIndex] = '<' then
    begin
      Inc(mDepth);
    end
    else if ATokens[mIndex] = '>' then
    begin
      Dec(mDepth);
    end;
    if mDepth = 0 then
    begin
      Exit(mIndex + 1);
    end;
  end;
end;

/// <summary>Deklariert das Wort ATokens[AIndex] eine Routine oder Property (procedure Name)? Dann steht ihr Name in
/// AName, wie er da steht, bei einer Methode eines generischen Typs ohne dessen Typparameter.</summary>
function DeclaresRoutine(const ATokens: TArray<string>; AIndex: Integer; out AName: string): Boolean;
var
  mNext: Integer;
begin
  Result := (AIndex < High(ATokens)) and MatchStr(ATokens[AIndex], cRoutineWords);
  if not Result then
  begin
    Exit;
  end;
  AName := ATokens[AIndex + 1];
  mNext := AfterTypeParams(ATokens, AIndex + 2);
  if (mNext > AIndex + 2) and (mNext <= High(ATokens)) and ATokens[mNext].StartsWith('.') then
  begin
    AName := AName + ATokens[mNext];
  end;
end;

/// <summary>Beginnt bei ATokens[AIndex] eine Typdeklaration (Name = class, Name&lt;T&gt; = class)? Dann steht ihr Name
/// in AName.</summary>
function DeclaresType(const ATokens: TArray<string>; AIndex: Integer; out AName: string): Boolean;
var
  mNext: Integer;
begin
  mNext := AfterTypeParams(ATokens, AIndex + 1);
  Result := (mNext < High(ATokens)) and (ATokens[mNext] = '=') and IsName(ATokens[AIndex]) and
    MatchStr(ATokens[mNext + 1], cTypeWords);
  if Result then
  begin
    AName := LastPart(ATokens[AIndex]);
  end;
end;

/// <summary>Beendet das Wort ATokens[AIndex] die Namen einer Deklaration: „=“, „:“ oder, mit AWithValue, „:=“?
/// </summary>
function EndsNames(const ATokens: TArray<string>; AIndex: Integer; AWithValue: Boolean): Boolean;
begin
  Result := (AIndex <= High(ATokens)) and ((ATokens[AIndex] = '=') or ((ATokens[AIndex] = ':') and
    (AWithValue or (AIndex = High(ATokens)) or (ATokens[AIndex + 1] <> '='))));
end;

/// <summary>Namen am Anfang der Zeile, die sie als Feld, Variable, Konstante oder Typ deklariert („FCount, FSize:
/// Integer“, „const cMax = 3“, „var mZahl := 5“, „TFertig&lt;T&gt; = reference to …“); nil bei anderen
/// Zeilen.</summary>
function DeclaredData(const ATokens: TArray<string>): TArray<string>;
var
  mIndex: Integer;
  mWithValue: Boolean;
begin
  Result := nil;
  mWithValue := False;
  mIndex := 0;
  while (mIndex <= High(ATokens)) and MatchStr(ATokens[mIndex], cSectionWords) do
  begin
    mWithValue := ATokens[mIndex] = cVarWord;
    Inc(mIndex);
  end;
  while (mIndex + 1 <= High(ATokens)) and IsName(ATokens[mIndex]) and (Pos('.', ATokens[mIndex]) = 0) do
  begin
    Result := Result + [ATokens[mIndex]];
    if EndsNames(ATokens, AfterTypeParams(ATokens, mIndex + 1), mWithValue) then
    begin
      Exit;
    end;
    if ATokens[mIndex + 1] <> ',' then
    begin
      Break;
    end;
    Inc(mIndex, 2);
  end;
  Result := nil;
end;

/// <summary>Nimmt die deklarierten ANames in AWords auf; ALocal: Sie gelten nur in dieser Datei.</summary>
procedure AddDeclared(var AWords: TBlockWords; const ANames: TArray<string>; ALocal: Boolean);
begin
  if ALocal then
  begin
    AWords.LocalDeclared := AWords.LocalDeclared + ANames;
  end
  else
  begin
    AWords.Declared := AWords.Declared + ANames;
  end;
end;

/// <summary>Nimmt die Routine AName, die das Wort AWord in einer Zeile mit der Lage AInfo deklariert, in AWords auf.
/// </summary>
procedure AddRoutine(var AWords: TBlockWords; const AWord, AName: string; const AInfo: TLineInfo);
var
  mMethod: Boolean;
begin
  mMethod := (Pos('.', AName) > 0) or (AInfo.TypeName <> '');
  if not MatchStr(AWord, cLifetimeWords) or not mMethod then
  begin
    // Eine Routine ohne Typ im implementation-Teil kennt nur diese Unit.
    AddDeclared(AWords, [LastPart(AName)], AInfo.Local and not mMethod);
  end
  else if Pos('.', AName) > 0 then
  begin
    AddDeclared(AWords, [AName], False);
  end
  else
  begin
    AddDeclared(AWords, [AInfo.TypeName + '.' + AName], False);
  end;
end;

/// <summary>Nimmt das Wort AToken in die Namen von AWords auf, wenn es einer ist; einen mit Punkt in seinen Teilen.
/// </summary>
procedure AddName(var AWords: TBlockWords; const AToken: string);
begin
  if IsNameChar(AToken[1]) then
  begin
    AWords.Names := AWords.Names + AToken.Split(['.']);
  end;
end;

/// <summary>Nimmt die Namen und deklarierten Namen der Zeile ALine mit der Lage AInfo in AWords auf.</summary>
procedure AddWords(var AWords: TBlockWords; const ALine: string; const AInfo: TLineInfo);
var
  mTokens: TArray<string>;
  mIndex: Integer;
  mName: string;
begin
  mTokens := Tokens(ALine);
  AddDeclared(AWords, DeclaredData(mTokens) + AInfo.Values, AInfo.Local);
  for mIndex := 0 to High(mTokens) do
  begin
    AddName(AWords, mTokens[mIndex]);
    if DeclaresRoutine(mTokens, mIndex, mName) then
    begin
      AddRoutine(AWords, mTokens[mIndex], mName, AInfo);
    end
    else if DeclaresType(mTokens, mIndex, mName) then
    begin
      AddDeclared(AWords, [mName], AInfo.Local);
    end;
  end;
end;

/// <summary>Klammertiefe nach der Zeile ATokens, vor der sie ADepth war; nie unter 0.</summary>
function DepthAfter(const ATokens: TArray<string>; ADepth: Integer): Integer;
var
  mToken: string;
begin
  Result := ADepth;
  for mToken in ATokens do
  begin
    if mToken = '(' then
    begin
      Inc(Result);
    end
    else if (mToken = ')') and (Result > 0) then
    begin
      Dec(Result);
    end;
  end;
end;

/// <summary>Typ, in dessen Deklaration die Zeile nach ATokens steht; vor ATokens war es AType.</summary>
function TypeAfter(const ATokens: TArray<string>; const AType: string): string;
var
  mName: string;
begin
  Result := AType;
  if ATokens[0] = 'end' then
  begin
    Result := '';
  end
  // Eine Vorwärtsdeklaration (Name = class;) hat keinen Rumpf.
  else if DeclaresType(ATokens, 0, mName) and
    not ((ATokens[High(ATokens)] = ';') and MatchStr(ATokens[High(ATokens) - 1], cTypeWords)) then
  begin
    Result := mName;
  end;
end;

/// <summary>Beginnt die Zeile ATokens eine Aufzählung („Name = (“)? Dann steht AIndex hinter der Klammer. Hält in
/// AState fest, ob ein Abschnitt von Typen beginnt oder endet.</summary>
function StartsEnum(const ATokens: TArray<string>; var AState: TEnumState; out AIndex: Integer): Boolean;
begin
  AIndex := 0;
  while (AIndex < High(ATokens)) and MatchStr(ATokens[AIndex], cVisibilityWords) do
  begin
    Inc(AIndex);
  end;
  if ATokens[AIndex] = cTypeWord then
  begin
    AState.InTypes := True;
    Inc(AIndex);
  end
  else if ATokens[AIndex] = 'end' then
  begin
    // Nach einer Klasse geht der Abschnitt weiter, in dem sie steht; nach einer Routine folgt keine Aufzählung.
    AState.InTypes := True;
  end
  else if MatchStr(ATokens[AIndex], cNoTypeWords) then
  begin
    AState.InTypes := False;
  end;
  Result := AState.InTypes and (AIndex + 2 <= High(ATokens)) and IsName(ATokens[AIndex]) and
    (ATokens[AIndex + 1] = '=') and (ATokens[AIndex + 2] = '(');
  Inc(AIndex, 3);
end;

/// <summary>Aufzählungswerte in der Zeile ATokens; AState ist der Stand davor und danach.</summary>
function EnumValues(const ATokens: TArray<string>; var AState: TEnumState): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  mIndex := 0;
  if AState.Depth = 0 then
  begin
    if not StartsEnum(ATokens, AState, mIndex) then
    begin
      Exit;
    end;
    AState.Depth := 1;
    AState.AtValue := True;
  end;
  while (mIndex <= High(ATokens)) and (AState.Depth > 0) do
  begin
    if AState.AtValue and IsName(ATokens[mIndex]) then
    begin
      Result := Result + [ATokens[mIndex]];
    end;
    AState.AtValue := (AState.Depth = 1) and (ATokens[mIndex] = ',');
    if ATokens[mIndex] = '(' then
    begin
      Inc(AState.Depth);
    end
    else if ATokens[mIndex] = ')' then
    begin
      Dec(AState.Depth);
    end;
    Inc(mIndex);
  end;
end;

/// <summary>Lage jeder Zeile von ALines.</summary>
function LineInfos(const ALines: TArray<string>): TArray<TLineInfo>;
var
  mIndex: Integer;
  mTokens: TArray<string>;
  mInfo: TLineInfo;
  mLocal: Boolean;
  mDepth: Integer;
  mEnum: TEnumState;
  mInValues: Boolean;
begin
  Result := nil;
  SetLength(Result, Length(ALines));
  mInfo := Default(TLineInfo);
  mEnum := Default(TEnumState);
  mLocal := False;
  mDepth := 0;
  for mIndex := 0 to High(ALines) do
  begin
    mTokens := Tokens(ALines[mIndex]);
    if mTokens = nil then
    begin
      Continue;
    end;
    if MatchStr(mTokens[0], cFreshWords) then
    begin
      mDepth := 0;
      mEnum.Depth := 0;
    end;
    mInValues := mEnum.Depth > 0;
    mInfo.Values := EnumValues(mTokens, mEnum);
    mLocal := mLocal or MatchStr(mTokens[0], cLocalWords);
    mInfo.InUses := mInfo.InUses or (mTokens[0] = 'uses');
    // Die Klammer einer Aufzählung ist keine Parameterliste.
    mInfo.Local := mLocal or ((mDepth > 0) and not mInValues);
    Result[mIndex] := mInfo;
    mInfo.InUses := mInfo.InUses and not MatchStr(';', mTokens);
    mInfo.TypeName := TypeAfter(mTokens, mInfo.TypeName);
    mDepth := DepthAfter(mTokens, mDepth);
  end;
end;

/// <summary>Einträge in der Zeile ALine einer uses-Klausel (klein): Unit mit Punkten, dahinter mit cEntryMark ihre
/// Pfadangabe aus „in '…'“.</summary>
function UnitsIn(const ALine: string): TArray<string>;
var
  mToken: string;
begin
  Result := nil;
  for mToken in Scan(Lower(ALine), True) do
  begin
    if (mToken[1] = '''') and (Result <> nil) then
    begin
      Result[High(Result)] := Result[High(Result)] + cEntryMark + mToken;
    end
    else if IsNameChar(mToken[1]) and (mToken <> 'uses') and (mToken <> 'in') then
    begin
      Result := Result + [mToken];
    end;
  end;
end;

/// <summary>Einträge der DCCReference in den Zeilen ALines einer Projektdatei (klein): Unit ohne Endung, dahinter mit
/// cEntryMark die Pfadangabe.</summary>
function ReferencedUnits(const ALines: TArray<string>): TArray<string>;
var
  mLine: string;
  mTokens: TArray<string>;
  mToken: string;
begin
  Result := nil;
  for mLine in ALines do
  begin
    mTokens := Tokens(mLine);
    if not MatchStr(cReferenceWord, mTokens) then
    begin
      Continue;
    end;
    for mToken in mTokens do
    begin
      if mToken.EndsWith(cPascalExt) then
      begin
        Result := Result + [mToken.Substring(0, mToken.Length - Length(cPascalExt)) + cEntryMark +
          string.Join('', mTokens)];
      end;
    end;
  end;
end;

/// <summary>Name aus „unit X;“ in den Zeilen ALines (klein, mit Punkten); '' ohne.</summary>
function UnitNameIn(const ALines: TArray<string>): string;
var
  mLine: string;
  mTokens: TArray<string>;
begin
  for mLine in ALines do
  begin
    mTokens := Tokens(mLine);
    if (Length(mTokens) > 1) and (mTokens[0] = cUnitWord) then
    begin
      Exit(mTokens[1]);
    end;
  end;
  Result := '';
end;

/// <summary>Ist die Datei APath Pascal-Quelltext?</summary>
function IsPascal(const APath: string): Boolean;
begin
  Result := MatchStr(LowerCase(ExtractFileExt(APath)), cPascalExtensions);
end;

/// <summary>Nimmt die Namen in den geänderten Zeilen des Formulars AFile in AWords auf. Es ist als Ganzes ein Block;
/// seine übrigen Zeilen (Left, Top, Caption) haben mit der Änderung nichts zu tun.</summary>
procedure AddFormNames(var AWords: TBlockWords; const AFile: TBreakingChangeFile);
var
  mHunk: TTextLineHunk;
  mLines: TArray<string>;
  mLine: string;
  mToken: string;
begin
  for mHunk in TTextDiff.Hunks(AFile.OldLines, AFile.NewLines) do
  begin
    mLines := Copy(AFile.OldLines, mHunk.OldStart, mHunk.OldCount) + Copy(AFile.NewLines, mHunk.NewStart,
      mHunk.NewCount);
    for mLine in mLines do
    begin
      for mToken in Tokens(mLine) do
      begin
        AddName(AWords, mToken);
      end;
    end;
  end;
end;

/// <summary>Nimmt die Zeilen AStart..AStart+ACount-1 mit ihrer Lage AInfos in AWords auf; InUses und Units, wenn eine
/// davon in einer uses-Klausel steht.</summary>
procedure AddLines(var AWords: TBlockWords; const ALines: TArray<string>; const AInfos: TArray<TLineInfo>;
  AStart, ACount: Integer);
var
  mIndex: Integer;
begin
  for mIndex := AStart to AStart + ACount - 1 do
  begin
    AddWords(AWords, ALines[mIndex], AInfos[mIndex]);
    if AInfos[mIndex].InUses then
    begin
      AWords.InUses := True;
      AWords.Units := AWords.Units + UnitsIn(ALines[mIndex]);
    end;
  end;
end;

/// <summary>Unit des Eintrags AEntry, ohne die Pfadangabe.</summary>
function UnitOf(const AEntry: string): string;
begin
  Result := AEntry.Split([cEntryMark])[0];
end;

/// <summary>Units der Einträge, die nur in AFirst oder nur in ASecond stehen; eine mit geänderter Pfadangabe
/// auch.</summary>
function Exclusive(const AFirst, ASecond: TArray<string>): TArray<string>;
var
  mEntry: string;
begin
  Result := nil;
  for mEntry in AFirst do
  begin
    if not MatchStr(mEntry, ASecond) then
    begin
      Result := Result + [UnitOf(mEntry)];
    end;
  end;
  for mEntry in ASecond do
  begin
    if not MatchStr(mEntry, AFirst) then
    begin
      Result := Result + [UnitOf(mEntry)];
    end;
  end;
end;

/// <summary>Ergänzt AWords um die eigene Unit einer neuen oder gelöschten Datei AFile und um die Units, deren
/// DCCReference dazukommt, entfällt oder ihren Pfad ändert.</summary>
procedure AddUnits(var AWords: TBlockWords; const AFile: TBreakingChangeFile);
begin
  if (AFile.OldLines = nil) or (AFile.NewLines = nil) then
  begin
    AWords.OwnUnit := UnitNameIn(AFile.OldLines + AFile.NewLines);
  end;
  if SameText(ExtractFileExt(AFile.Path), cProjectExt) then
  begin
    AWords.Units := Exclusive(ReferencedUnits(AFile.OldLines), ReferencedUnits(AFile.NewLines));
  end;
end;

/// <summary>Wörter des Blocks, der eine Datei AFile ohne Pascal-Quelltext als Ganzes ist: nur Namen und Units, keine
/// Deklarationen.</summary>
function WordsOfFile(const AFile: TBreakingChangeFile): TBlockWords;
begin
  Result := Default(TBlockWords);
  if not SameText(ExtractFileExt(AFile.Path), cProjectExt) then
  begin
    AddFormNames(Result, AFile);
  end;
  AddUnits(Result, AFile);
end;

/// <summary>Wörter je Block aus den alten und neuen Zeilen.</summary>
function WordsOf(const AFiles: TArray<TBreakingChangeFile>;
  const ABlocks: TArray<TBreakingChangeBlock>): TArray<TBlockWords>;
var
  mOldUnits: TArray<string>;
  mIndex: Integer;
  mFile: Integer;
  mOldInfos: TArray<TArray<TLineInfo>>;
  mNewInfos: TArray<TArray<TLineInfo>>;
begin
  SetLength(mOldInfos, Length(AFiles));
  SetLength(mNewInfos, Length(AFiles));
  for mFile := 0 to High(AFiles) do
  begin
    if IsPascal(AFiles[mFile].Path) then
    begin
      mOldInfos[mFile] := LineInfos(AFiles[mFile].OldLines);
      mNewInfos[mFile] := LineInfos(AFiles[mFile].NewLines);
    end;
  end;
  SetLength(Result, Length(ABlocks));
  for mIndex := 0 to High(ABlocks) do
  begin
    Result[mIndex] := Default(TBlockWords);
    mFile := ABlocks[mIndex].FileIndex;
    if ABlocks[mIndex].IsFormat then
    begin
      Continue;
    end;
    // Whole: gleicher Text, nur Kodierung oder Zeilenenden sind anders.
    if AFiles[mFile].Whole or not IsPascal(AFiles[mFile].Path) then
    begin
      Result[mIndex] := WordsOfFile(AFiles[mFile]);
      Continue;
    end;
    AddLines(Result[mIndex], AFiles[mFile].OldLines, mOldInfos[mFile], ABlocks[mIndex].OldStart,
      ABlocks[mIndex].OldCount);
    mOldUnits := Result[mIndex].Units;
    Result[mIndex].Units := nil;
    AddLines(Result[mIndex], AFiles[mFile].NewLines, mNewInfos[mFile], ABlocks[mIndex].NewStart,
      ABlocks[mIndex].NewCount);
    Result[mIndex].Units := Exclusive(mOldUnits, Result[mIndex].Units);
    AddUnits(Result[mIndex], AFiles[mFile]);
  end;
end;

/// <summary>Nennt AWords alle Teile des Namens AName?</summary>
function NamesAll(const AWords: TBlockWords; const AName: string): Boolean;
var
  mPart: string;
begin
  Result := True;
  for mPart in AName.Split(['.']) do
  begin
    if not MatchStr(mPart, AWords.Names) then
    begin
      Exit(False);
    end;
  end;
end;

/// <summary>Nennt AWords einen der Namen in ADeclared?</summary>
function NamesAny(const AWords: TBlockWords; const ADeclared: TArray<string>): Boolean;
var
  mName: string;
begin
  Result := False;
  for mName in ADeclared do
  begin
    if NamesAll(AWords, mName) then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Nennt AOther einen Namen, den AWords deklariert? ASameFile: Beide stehen in derselben Datei, dann zählen
/// auch die Namen, die nur dort gelten.</summary>
function UsesDeclared(const AOther, AWords: TBlockWords; ASameFile: Boolean): Boolean;
begin
  Result := NamesAny(AOther, AWords.Declared) or (ASameFile and NamesAny(AOther, AWords.LocalDeclared));
end;

/// <summary>Wurzel von AIndex in der Mengenzerlegung AParents.</summary>
function RootOf(const AParents: TArray<Integer>; AIndex: Integer): Integer;
begin
  Result := AIndex;
  while AParents[Result] <> Result do
  begin
    Result := AParents[Result];
  end;
end;

/// <summary>Legt die Mengen von AFirst und ASecond zusammen; die kleinere Wurzel bleibt.</summary>
procedure Join(var AParents: TArray<Integer>; AFirst, ASecond: Integer);
var
  mFirst: Integer;
  mSecond: Integer;
begin
  mFirst := RootOf(AParents, AFirst);
  mSecond := RootOf(AParents, ASecond);
  if mFirst < mSecond then
  begin
    AParents[mSecond] := mFirst;
  end
  else
  begin
    AParents[mFirst] := mSecond;
  end;
end;

/// <summary>Legt Blöcke zusammen, von denen einer einen Namen deklariert, den der andere nennt.</summary>
procedure JoinDeclarations(var AParents: TArray<Integer>; const ABlocks: TArray<TBreakingChangeBlock>;
  const AWords: TArray<TBlockWords>);
var
  mFirst: Integer;
  mSecond: Integer;
  mSameFile: Boolean;
begin
  for mFirst := 0 to High(AWords) do
  begin
    for mSecond := mFirst + 1 to High(AWords) do
    begin
      mSameFile := ABlocks[mFirst].FileIndex = ABlocks[mSecond].FileIndex;
      if UsesDeclared(AWords[mSecond], AWords[mFirst], mSameFile) or
        UsesDeclared(AWords[mFirst], AWords[mSecond], mSameFile) then
      begin
        Join(AParents, mFirst, mSecond);
      end;
    end;
  end;
end;

/// <summary>Legt eine neue oder gelöschte Unit mit den uses-Klauseln und Projektdateien zusammen, die sie nennen, und
/// mit einer gleichnamigen anderen: Die Unit hat dann nur den Ordner gewechselt.</summary>
procedure JoinOwnUnits(var AParents: TArray<Integer>; const AWords: TArray<TBlockWords>);
var
  mOwn: Integer;
  mOther: Integer;
begin
  for mOwn := 0 to High(AWords) do
  begin
    if AWords[mOwn].OwnUnit = '' then
    begin
      Continue;
    end;
    for mOther := 0 to High(AWords) do
    begin
      if MatchStr(AWords[mOwn].OwnUnit, AWords[mOther].Units) or
        (AWords[mOwn].OwnUnit = AWords[mOther].OwnUnit) then
      begin
        Join(AParents, mOwn, mOther);
      end;
    end;
  end;
end;

/// <summary>Sammelt in ANames (klein), was die Units AUnits deklarieren; False ohne AExports oder mit einer Unit, die
/// der Symbolindex nicht kennt.</summary>
function CollectExports(const AUnits: TArray<string>; const AExports: TBreakingChangeExports;
  ANames: THashSet<string>): Boolean;
var
  mUnit: string;
  mName: string;
  mNames: TArray<string>;
begin
  Result := Assigned(AExports);
  if not Result then
  begin
    Exit;
  end;
  for mUnit in AUnits do
  begin
    mNames := AExports(mUnit);
    Result := Result and (mNames <> nil);
    for mName in mNames do
    begin
      ANames.Add(Lower(mName));
    end;
  end;
end;

/// <summary>Nennt AWords einen Namen aus ANames?</summary>
function NamesOneOf(const AWords: TBlockWords; ANames: THashSet<string>): Boolean;
var
  mName: string;
begin
  Result := False;
  for mName in AWords.Names do
  begin
    if ANames.Contains(mName) then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Legt den uses-Block AUses mit den Blöcken seiner Unit zusammen, die einen Namen aus den geänderten Units
/// nennen oder selbst in einer uses-Klausel stehen (eine Unit kann zwischen interface und implementation umziehen);
/// mit allen, wenn der Symbolindex eine dieser Units nicht kennt. Das Format der Datei übersetzt mit jedem Text.
/// </summary>
procedure JoinUses(var AParents: TArray<Integer>; const ABlocks: TArray<TBreakingChangeBlock>;
  const AWords: TArray<TBlockWords>; AUses: Integer; const AExports: TBreakingChangeExports);
var
  mNames: THashSet<string>;
  mKnown: Boolean;
  mOther: Integer;
begin
  mNames := THashSet<string>.Create;
  try
    mKnown := CollectExports(AWords[AUses].Units, AExports, mNames);
    for mOther := 0 to High(ABlocks) do
    begin
      if (ABlocks[mOther].FileIndex = ABlocks[AUses].FileIndex) and not ABlocks[mOther].IsFormat and
        (not mKnown or AWords[mOther].InUses or NamesOneOf(AWords[mOther], mNames)) then
      begin
        Join(AParents, AUses, mOther);
      end;
    end;
  finally
    mNames.Free;
  end;
end;

/// <summary>Gruppen aus der Mengenzerlegung AParents, geordnet nach ihrem ersten Block.</summary>
function GroupsOf(const AParents: TArray<Integer>): TArray<TArray<Integer>>;
var
  mIndex: Integer;
  mSlot: TArray<Integer>;
  mGroup: TArray<Integer>;
  mRoot: Integer;
begin
  Result := nil;
  SetLength(mSlot, Length(AParents));
  for mIndex := 0 to High(AParents) do
  begin
    mRoot := RootOf(AParents, mIndex);
    if mRoot = mIndex then
    begin
      mSlot[mIndex] := Length(Result);
      mGroup := [mIndex];
      Result := Result + [mGroup];
    end
    else
    begin
      Result[mSlot[mRoot]] := Result[mSlot[mRoot]] + [mIndex];
    end;
  end;
end;

{ TBreakingChangeBlocks }

class function TBreakingChangeBlocks.Words(const ALine: string): TArray<string>;
begin
  Result := Scan(ALine, False);
end;

/// <summary>Block der Datei AFile (Index AFileIndex), die nur als Ganzes zählt.</summary>
function WholeBlock(const AFile: TBreakingChangeFile; AFileIndex: Integer): TBreakingChangeBlock;
begin
  Result := Default(TBreakingChangeBlock);
  Result.FileIndex := AFileIndex;
  Result.OldCount := Length(AFile.OldLines);
  Result.NewCount := Length(AFile.NewLines);
  Result.IsFormat := AFile.Whole and AFile.OwnFormat;
end;

class function TBreakingChangeBlocks.Split(const AFiles: TArray<TBreakingChangeFile>): TArray<TBreakingChangeBlock>;
var
  mFile: Integer;
  mHunk: TTextLineHunk;
  mBlock: TBreakingChangeBlock;
begin
  Result := nil;
  for mFile := 0 to High(AFiles) do
  begin
    mBlock := Default(TBreakingChangeBlock);
    mBlock.FileIndex := mFile;
    if not AFiles[mFile].Whole and IsPascal(AFiles[mFile].Path) then
    begin
      for mHunk in TTextDiffSlide.Hunks(AFiles[mFile].OldLines, AFiles[mFile].NewLines) do
      begin
        mBlock.OldStart := mHunk.OldStart;
        mBlock.OldCount := mHunk.OldCount;
        mBlock.NewStart := mHunk.NewStart;
        mBlock.NewCount := mHunk.NewCount;
        Result := Result + [mBlock];
      end;
    end
    else if AFiles[mFile].Whole or
      (string.Join(#10, AFiles[mFile].OldLines) <> string.Join(#10, AFiles[mFile].NewLines)) then
    begin
      Result := Result + [WholeBlock(AFiles[mFile], mFile)];
    end;
    if AFiles[mFile].OwnFormat and not AFiles[mFile].Whole then
    begin
      mBlock := Default(TBreakingChangeBlock);
      mBlock.FileIndex := mFile;
      mBlock.IsFormat := True;
      Result := Result + [mBlock];
    end;
  end;
end;

class function TBreakingChangeBlocks.Compose(const AFile: TBreakingChangeFile; AFileIndex: Integer;
  const ABlocks: TArray<TBreakingChangeBlock>; const AKept: TArray<Boolean>): TArray<string>;
var
  mIndex: Integer;
  mOld: Integer;
begin
  Result := nil;
  mOld := 0;
  for mIndex := 0 to High(ABlocks) do
  begin
    if (ABlocks[mIndex].FileIndex <> AFileIndex) or ABlocks[mIndex].IsFormat then
    begin
      Continue;
    end;
    // Zwischen den Blöcken sind alter und neuer Text gleich.
    Result := Result + Copy(AFile.OldLines, mOld, ABlocks[mIndex].OldStart - mOld);
    if AKept[mIndex] then
    begin
      Result := Result + Copy(AFile.NewLines, ABlocks[mIndex].NewStart, ABlocks[mIndex].NewCount);
    end
    else
    begin
      Result := Result + Copy(AFile.OldLines, ABlocks[mIndex].OldStart, ABlocks[mIndex].OldCount);
    end;
    mOld := ABlocks[mIndex].OldStart + ABlocks[mIndex].OldCount;
  end;
  Result := Result + Copy(AFile.OldLines, mOld, Length(AFile.OldLines) - mOld);
end;

class function TBreakingChangeBlocks.Couple(const AFiles: TArray<TBreakingChangeFile>;
  const ABlocks: TArray<TBreakingChangeBlock>; const AExports: TBreakingChangeExports): TArray<TArray<Integer>>;
var
  mWords: TArray<TBlockWords>;
  mParents: TArray<Integer>;
  mIndex: Integer;
begin
  mWords := WordsOf(AFiles, ABlocks);
  SetLength(mParents, Length(ABlocks));
  for mIndex := 0 to High(ABlocks) do
  begin
    mParents[mIndex] := mIndex;
  end;
  JoinDeclarations(mParents, ABlocks, mWords);
  JoinOwnUnits(mParents, mWords);
  for mIndex := 0 to High(ABlocks) do
  begin
    if mWords[mIndex].InUses then
    begin
      JoinUses(mParents, ABlocks, mWords, mIndex, AExports);
    end;
  end;
  Result := GroupsOf(mParents);
end;

class function TBreakingChangeBlocks.Preselect(const AFiles: TArray<TBreakingChangeFile>;
  const ABlocks: TArray<TBreakingChangeBlock>; const AGroups: TArray<TArray<Integer>>;
  const AReachable: TArray<string>): TArray<Integer>;
var
  mReachable: TArray<string>;
  mPath: string;
  mGroup: Integer;
  mBlock: Integer;
begin
  mReachable := nil;
  for mPath in AReachable do
  begin
    mReachable := mReachable + [PathKey(mPath)];
  end;
  Result := nil;
  for mGroup := 0 to High(AGroups) do
  begin
    for mBlock in AGroups[mGroup] do
    begin
      if MatchStr(PathKey(AFiles[ABlocks[mBlock].FileIndex].Path), mReachable) then
      begin
        Result := Result + [mGroup];
        Break;
      end;
    end;
  end;
end;

end.
