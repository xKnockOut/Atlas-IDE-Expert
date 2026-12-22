/// <summary>Blöcke von find_breaking_change: lokale Änderungen in Blöcke zerlegen, koppeln, vorauswählen und in der
/// Arbeitskopie einzeln zurücknehmen.</summary>
/// <remarks>
/// Host-Rolle Core: Blöcke von find_breaking_change (#4003), ohne Dateizugriff, Git und Bau.
/// - Split: Je geänderte Datei die geänderten Zeilenblöcke (Atlas.Text.Diff); Dateien, die kein Pascal-Quelltext sind
///   (Formulare, Ressourcen), sind ein einziger Block.
/// - Couple: Blöcke, die nur zusammen übersetzen, bilden eine Gruppe, die die Suche nie trennt. Gekoppelt wird nach
///   dem Text der geänderten Zeilen (alt und neu): Ein Block, der eine Routine, Methode, Property oder einen Typ
///   deklariert, gehört zu jedem Block, der den Namen nennt (Deklaration und Implementierung, neue Methode und
///   Aufruf). Ein Block in einer uses-Klausel gehört zu allen Blöcken seiner Unit, weil die Verwendung der Unit ohne
///   Symbolindex nicht sicher zuzuordnen ist. Die Kopplung ist bewusst grob: lieber eine Gruppe zu groß als eine
///   Teilmenge, die nicht übersetzt.
/// - Preselect: nur Gruppen mit einem Block in einer Datei, die der Test erreicht; die übrigen bleiben stehen.
/// - Compose: der Text einer Datei, in dem nur die behaltenen Blöcke neu sind und alle anderen alt.</remarks>
unit Core.BreakingChange.Blocks;

interface

type
  /// <summary>Eine geänderte Datei: Pfad, Zeilen im Ausgangsstand und jetzt (leer = Datei fehlt dort).</summary>
  TBreakingChangeFile = record
    Path: string;
    /// <summary>Bisheriger Pfad einer umbenannten Datei, sonst ''.</summary>
    OldPath: string;
    OldLines: TArray<string>;
    NewLines: TArray<string>;
  end;

  /// <summary>Ein Änderungsblock der Datei FileIndex: im alten Text ab OldStart OldCount Zeilen, im neuen ab NewStart
  /// NewCount Zeilen (0-basiert).</summary>
  TBreakingChangeBlock = record
    FileIndex: Integer;
    OldStart: Integer;
    OldCount: Integer;
    NewStart: Integer;
    NewCount: Integer;
  end;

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
    /// <summary>Gruppen gekoppelter Blöcke, jede aufsteigend, geordnet nach ihrem ersten Block.</summary>
    class function Couple(const AFiles: TArray<TBreakingChangeFile>;
      const ABlocks: TArray<TBreakingChangeBlock>): TArray<TArray<Integer>>; static;
    /// <summary>Indizes der Gruppen mit einem Block in einer der Dateien AReachable (Pfade ohne Rücksicht auf
    /// Groß-/Kleinschreibung und Art des Schrägstrichs).</summary>
    class function Preselect(const AFiles: TArray<TBreakingChangeFile>; const ABlocks: TArray<TBreakingChangeBlock>;
      const AGroups: TArray<TArray<Integer>>; const AReachable: TArray<string>): TArray<Integer>; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Text.Diff;

type
  /// <summary>Wörter der geänderten Zeilen eines Blocks: alle Namen und die deklarierten (klein).</summary>
  TBlockWords = record
    Names: TArray<string>;
    Declared: TArray<string>;
    InUses: Boolean;
  end;

const
  /// <summary>Endungen von Pascal-Quelltext; andere Dateien sind ein einziger Block.</summary>
  cPascalExtensions: array[0..5] of string = ('.pas', '.dpr', '.dpk', '.inc', '.pp', '.lpr');
  /// <summary>Wörter, nach denen der deklarierte Name einer Routine oder Property folgt.</summary>
  cRoutineWords: array[0..4] of string = ('procedure', 'function', 'constructor', 'destructor', 'property');
  /// <summary>Wörter nach "Name =", die eine Typdeklaration anzeigen.</summary>
  cTypeWords: array[0..2] of string = ('class', 'record', 'interface');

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

/// <summary>Deklariert das Wort ATokens[AIndex] einen Namen (procedure Name, Name = class)? Dann steht er in
/// AName.</summary>
function DeclaresAt(const ATokens: TArray<string>; AIndex: Integer; out AName: string): Boolean;
begin
  Result := False;
  if AIndex >= High(ATokens) then
  begin
    Exit;
  end;
  if MatchStr(ATokens[AIndex], cRoutineWords) then
  begin
    AName := LastPart(ATokens[AIndex + 1]);
    Result := True;
  end
  else if (ATokens[AIndex + 1] = '=') and (AIndex + 2 <= High(ATokens)) then
  begin
    AName := LastPart(ATokens[AIndex]);
    Result := MatchStr(ATokens[AIndex + 2], cTypeWords);
  end;
end;

/// <summary>Nimmt die Namen und deklarierten Namen der Zeile ALine in AWords auf.</summary>
procedure AddWords(var AWords: TBlockWords; const ALine: string);
var
  mTokens: TArray<string>;
  mIndex: Integer;
  mName: string;
begin
  mTokens := Tokens(ALine);
  for mIndex := 0 to High(mTokens) do
  begin
    if IsNameChar(mTokens[mIndex][1]) then
    begin
      AWords.Names := AWords.Names + mTokens[mIndex].Split(['.']);
    end;
    if DeclaresAt(mTokens, mIndex, mName) then
    begin
      AWords.Declared := AWords.Declared + [mName];
    end;
  end;
end;

/// <summary>Je Zeile: steht sie in einer uses-Klausel (vom Wort uses bis zum Semikolon)?</summary>
function UsesLines(const ALines: TArray<string>): TArray<Boolean>;
var
  mIndex: Integer;
  mTokens: TArray<string>;
  mInUses: Boolean;
begin
  SetLength(Result, Length(ALines));
  mInUses := False;
  for mIndex := 0 to High(ALines) do
  begin
    mTokens := Tokens(ALines[mIndex]);
    mInUses := mInUses or ((Length(mTokens) > 0) and (mTokens[0] = 'uses'));
    Result[mIndex] := mInUses;
    mInUses := mInUses and not MatchStr(';', mTokens);
  end;
end;

/// <summary>Nimmt die Zeilen AStart..AStart+ACount-1 in AWords auf; InUses, wenn eine davon in AInUses steht.
/// </summary>
procedure AddLines(var AWords: TBlockWords; const ALines: TArray<string>; const AInUses: TArray<Boolean>;
  AStart, ACount: Integer);
var
  mIndex: Integer;
begin
  for mIndex := AStart to AStart + ACount - 1 do
  begin
    AddWords(AWords, ALines[mIndex]);
    AWords.InUses := AWords.InUses or AInUses[mIndex];
  end;
end;

/// <summary>Wörter je Block aus den alten und neuen Zeilen.</summary>
function WordsOf(const AFiles: TArray<TBreakingChangeFile>;
  const ABlocks: TArray<TBreakingChangeBlock>): TArray<TBlockWords>;
var
  mIndex: Integer;
  mFile: Integer;
  mOldUses: TArray<TArray<Boolean>>;
  mNewUses: TArray<TArray<Boolean>>;
begin
  SetLength(mOldUses, Length(AFiles));
  SetLength(mNewUses, Length(AFiles));
  for mFile := 0 to High(AFiles) do
  begin
    mOldUses[mFile] := UsesLines(AFiles[mFile].OldLines);
    mNewUses[mFile] := UsesLines(AFiles[mFile].NewLines);
  end;
  SetLength(Result, Length(ABlocks));
  for mIndex := 0 to High(ABlocks) do
  begin
    Result[mIndex] := Default(TBlockWords);
    mFile := ABlocks[mIndex].FileIndex;
    AddLines(Result[mIndex], AFiles[mFile].OldLines, mOldUses[mFile], ABlocks[mIndex].OldStart,
      ABlocks[mIndex].OldCount);
    AddLines(Result[mIndex], AFiles[mFile].NewLines, mNewUses[mFile], ABlocks[mIndex].NewStart,
      ABlocks[mIndex].NewCount);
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
    if MatchStr(mName, AWords.Names) then
    begin
      Exit(True);
    end;
  end;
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

/// <summary>Gehören die Blöcke AFirst und ASecond zusammen?</summary>
function Coupled(const ABlocks: TArray<TBreakingChangeBlock>; const AWords: TArray<TBlockWords>;
  AFirst, ASecond: Integer): Boolean;
begin
  Result := NamesAny(AWords[ASecond], AWords[AFirst].Declared) or NamesAny(AWords[AFirst], AWords[ASecond].Declared)
    or ((ABlocks[AFirst].FileIndex = ABlocks[ASecond].FileIndex) and (AWords[AFirst].InUses or
    AWords[ASecond].InUses));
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
    if MatchStr(LowerCase(ExtractFileExt(AFiles[mFile].Path)), cPascalExtensions) then
    begin
      for mHunk in TTextDiff.Hunks(AFiles[mFile].OldLines, AFiles[mFile].NewLines) do
      begin
        mBlock.OldStart := mHunk.OldStart;
        mBlock.OldCount := mHunk.OldCount;
        mBlock.NewStart := mHunk.NewStart;
        mBlock.NewCount := mHunk.NewCount;
        Result := Result + [mBlock];
      end;
    end
    else if string.Join(#10, AFiles[mFile].OldLines) <> string.Join(#10, AFiles[mFile].NewLines) then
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
  const ABlocks: TArray<TBreakingChangeBlock>): TArray<TArray<Integer>>;
var
  mWords: TArray<TBlockWords>;
  mParents: TArray<Integer>;
  mFirst: Integer;
  mSecond: Integer;
begin
  mWords := WordsOf(AFiles, ABlocks);
  SetLength(mParents, Length(ABlocks));
  for mFirst := 0 to High(ABlocks) do
  begin
    mParents[mFirst] := mFirst;
  end;
  for mFirst := 0 to High(ABlocks) do
  begin
    for mSecond := mFirst + 1 to High(ABlocks) do
    begin
      if Coupled(ABlocks, mWords, mFirst, mSecond) then
      begin
        Join(mParents, mFirst, mSecond);
      end;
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
