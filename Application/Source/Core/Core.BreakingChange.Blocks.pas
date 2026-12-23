/// <summary>Blöcke von find_breaking_change: lokale Änderungen in Blöcke zerlegen, koppeln, vorauswählen und in der
/// Arbeitskopie einzeln zurücknehmen.</summary>
/// <remarks>
/// Host-Rolle Core: Blöcke von find_breaking_change (#4003), ohne Dateizugriff, Git und Bau.
/// - Split: Je geänderte Datei die geänderten Zeilenblöcke (Atlas.Text.Diff); Dateien, die kein Pascal-Quelltext sind
///   (Formulare, Ressourcen), sind ein einziger Block. Eine eingefügte oder entfernte Methode beginnt mit ihrem Kopf,
///   nicht mit dem end der Methode davor (Atlas.Text.Diff.Slide).
/// - Couple: Blöcke, die nur zusammen übersetzen, bilden eine Gruppe, die die Suche nie trennt. Gekoppelt wird nach
///   dem Text der geänderten Zeilen (alt und neu): Ein Block, der eine Routine, Methode, Property, einen Typ, ein
///   Feld, eine Variable oder Konstante deklariert, gehört zu jedem Block, der den Namen nennt (Deklaration und
///   Implementierung, neue Methode und Aufruf). Was nur in der Unit gilt (implementation-Teil, Programm, Parameter),
///   koppelt nur in derselben Datei; Konstruktor und Destruktor koppeln mit Blöcken, die auch ihren Typ nennen
///   (jede Klasse hat ein Create). Ein Block in einer uses-Klausel gehört zu den Blöcken seiner Unit,
///   die einen Namen aus dem interface-Teil einer hinzugekommenen oder entfallenen Unit nennen; kennt der
///   Symbolindex eine dieser Units nicht, zu allen Blöcken seiner Unit. Die Kopplung ist bewusst grob: lieber eine
///   Gruppe zu groß als eine Teilmenge, die nicht übersetzt.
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
  end;

  /// <summary>Ein Änderungsblock der Datei FileIndex: im alten Text ab OldStart OldCount Zeilen, im neuen ab NewStart
  /// NewCount Zeilen (0-basiert).</summary>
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
    /// <summary>Text der Datei AFile (Index AFileIndex): Blöcke mit AKept[Block] neu, alle anderen alt.</summary>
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
    /// <summary>Hinzugekommene und entfallene Units in den Zeilen der uses-Klausel, mit Punkten; bei einer
    /// Projektdatei die ihrer DCCReference-Einträge.</summary>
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
  /// <summary>Projektdatei, deren DCCReference-Einträge Units nennen.</summary>
  cProjectExt = '.dproj';
  /// <summary>Eintrag einer Unit in der Projektdatei (klein).</summary>
  cReferenceWord = 'dccreference';
  /// <summary>Erstes Wort einer Unit.</summary>
  cUnitWord = 'unit';
  /// <summary>Endung einer Unit.</summary>
  cPascalExt = '.pas';

/// <summary>Pfad zum Vergleichen: klein, mit Schrägstrich.</summary>
function PathKey(const APath: string): string;
begin
  Result := LowerCase(APath).Replace('\', '/');
end;

/// <summary>Zeichen eines Namens (auch Punkt für qualifizierte Namen)?</summary>
function IsNameChar(AChar: Char): Boolean;
begin
  Result := CharInSet(AChar, ['A'..'Z', 'a'..'z', '0'..'9', '_', '.']);
end;

/// <summary>Beginnt AWord wie ein Name (nicht mit einer Ziffer wie die Marke 0: einer case-Anweisung)?</summary>
function IsName(const AWord: string): Boolean;
begin
  Result := CharInSet(AWord[1], ['a'..'z', '_']);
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

/// <summary>TBreakingChangeBlocks.Words, klein geschrieben.</summary>
function Tokens(const ALine: string): TArray<string>;
begin
  Result := TBreakingChangeBlocks.Words(LowerCase(ALine));
end;

/// <summary>Letzter Teil eines qualifizierten Namens (TX.Foo: foo).</summary>
function LastPart(const AName: string): string;
begin
  Result := AName.Substring(AName.LastIndexOf('.') + 1);
end;

/// <summary>Deklariert das Wort ATokens[AIndex] eine Routine oder Property (procedure Name)? Dann steht ihr Name in
/// AName, wie er da steht.</summary>
function DeclaresRoutine(const ATokens: TArray<string>; AIndex: Integer; out AName: string): Boolean;
begin
  Result := (AIndex < High(ATokens)) and MatchStr(ATokens[AIndex], cRoutineWords);
  if Result then
  begin
    AName := ATokens[AIndex + 1];
  end;
end;

/// <summary>Beginnt bei ATokens[AIndex] eine Typdeklaration (Name = class)? Dann steht ihr Name in AName.</summary>
function DeclaresType(const ATokens: TArray<string>; AIndex: Integer; out AName: string): Boolean;
begin
  Result := (AIndex + 2 <= High(ATokens)) and (ATokens[AIndex + 1] = '=') and
    MatchStr(ATokens[AIndex + 2], cTypeWords);
  if Result then
  begin
    AName := LastPart(ATokens[AIndex]);
  end;
end;

/// <summary>Namen am Anfang der Zeile, die sie als Feld, Variable oder Konstante deklariert („FCount, FSize:
/// Integer“, „const cMax = 3“); nil bei anderen Zeilen.</summary>
function DeclaredData(const ATokens: TArray<string>): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  mIndex := 0;
  while (mIndex <= High(ATokens)) and MatchStr(ATokens[mIndex], cSectionWords) do
  begin
    Inc(mIndex);
  end;
  while (mIndex + 1 <= High(ATokens)) and IsName(ATokens[mIndex]) and (Pos('.', ATokens[mIndex]) = 0) do
  begin
    Result := Result + [ATokens[mIndex]];
    if (ATokens[mIndex + 1] = '=') or ((ATokens[mIndex + 1] = ':') and
      ((mIndex + 2 > High(ATokens)) or (ATokens[mIndex + 2] <> '='))) then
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

/// <summary>Nimmt die Namen und deklarierten Namen der Zeile ALine mit der Lage AInfo in AWords auf.</summary>
procedure AddWords(var AWords: TBlockWords; const ALine: string; const AInfo: TLineInfo);
var
  mTokens: TArray<string>;
  mIndex: Integer;
  mName: string;
begin
  mTokens := Tokens(ALine);
  AddDeclared(AWords, DeclaredData(mTokens), AInfo.Local);
  for mIndex := 0 to High(mTokens) do
  begin
    if IsNameChar(mTokens[mIndex][1]) then
    begin
      AWords.Names := AWords.Names + mTokens[mIndex].Split(['.']);
    end;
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
const
  /// <summary>Wörter einer Vorwärtsdeklaration: Name = class ;</summary>
  cForwardWords = 4;
var
  mName: string;
begin
  Result := AType;
  if ATokens[0] = 'end' then
  begin
    Result := '';
  end
  else if DeclaresType(ATokens, 0, mName) and
    not ((Length(ATokens) = cForwardWords) and (ATokens[High(ATokens)] = ';')) then
  begin
    Result := mName;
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
begin
  Result := nil;
  SetLength(Result, Length(ALines));
  mInfo := Default(TLineInfo);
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
    end;
    mLocal := mLocal or MatchStr(mTokens[0], cLocalWords);
    mInfo.InUses := mInfo.InUses or (mTokens[0] = 'uses');
    mInfo.Local := mLocal or (mDepth > 0);
    Result[mIndex] := mInfo;
    mInfo.InUses := mInfo.InUses and not MatchStr(';', mTokens);
    mInfo.TypeName := TypeAfter(mTokens, mInfo.TypeName);
    mDepth := DepthAfter(mTokens, mDepth);
  end;
end;

/// <summary>Units in der Zeile ALine einer uses-Klausel (klein, mit Punkten).</summary>
function UnitsIn(const ALine: string): TArray<string>;
var
  mToken: string;
begin
  Result := nil;
  for mToken in Tokens(ALine) do
  begin
    if IsNameChar(mToken[1]) and (mToken <> 'uses') and (mToken <> 'in') then
    begin
      Result := Result + [mToken];
    end;
  end;
end;

/// <summary>Units der DCCReference-Einträge in den Zeilen ALines einer Projektdatei (klein, ohne Endung).</summary>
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
        Result := Result + [mToken.Substring(0, mToken.Length - Length(cPascalExt))];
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

/// <summary>Units, die nur in AFirst oder nur in ASecond stehen.</summary>
function Exclusive(const AFirst, ASecond: TArray<string>): TArray<string>;
var
  mUnit: string;
begin
  Result := nil;
  for mUnit in AFirst do
  begin
    if not MatchStr(mUnit, ASecond) then
    begin
      Result := Result + [mUnit];
    end;
  end;
  for mUnit in ASecond do
  begin
    if not MatchStr(mUnit, AFirst) then
    begin
      Result := Result + [mUnit];
    end;
  end;
end;

/// <summary>Ergänzt AWords um die eigene Unit einer neuen oder gelöschten Datei AFile und um die Units, deren
/// DCCReference dazukommt oder entfällt.</summary>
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
    mOldInfos[mFile] := LineInfos(AFiles[mFile].OldLines);
    mNewInfos[mFile] := LineInfos(AFiles[mFile].NewLines);
  end;
  SetLength(Result, Length(ABlocks));
  for mIndex := 0 to High(ABlocks) do
  begin
    Result[mIndex] := Default(TBlockWords);
    mFile := ABlocks[mIndex].FileIndex;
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

/// <summary>Legt eine neue oder gelöschte Unit mit den uses-Klauseln und Projektdateien zusammen, die sie nennen.
/// </summary>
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
      if MatchStr(AWords[mOwn].OwnUnit, AWords[mOther].Units) then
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
      ANames.Add(LowerCase(mName));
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
/// mit allen, wenn der Symbolindex eine dieser Units nicht kennt.</summary>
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
      if (ABlocks[mOther].FileIndex = ABlocks[AUses].FileIndex) and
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

class function TBreakingChangeBlocks.Split(const AFiles: TArray<TBreakingChangeFile>): TArray<TBreakingChangeBlock>;
var
  mFile: Integer;
  mHunk: TTextLineHunk;
  mBlock: TBreakingChangeBlock;
begin
  Result := nil;
  for mFile := 0 to High(AFiles) do
  begin
    mBlock.FileIndex := mFile;
    if not AFiles[mFile].Whole and MatchStr(LowerCase(ExtractFileExt(AFiles[mFile].Path)), cPascalExtensions) then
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
      mBlock.OldStart := 0;
      mBlock.OldCount := Length(AFiles[mFile].OldLines);
      mBlock.NewStart := 0;
      mBlock.NewCount := Length(AFiles[mFile].NewLines);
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
    if ABlocks[mIndex].FileIndex <> AFileIndex then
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
