/// <summary>Welcher vorgeschlagene Commit einen Bezeichner verwendet, den ein anderer erst einführt (#2589).</summary>
/// <remarks>
/// Host-Rolle Core, ohne Dateizugriff und Index: eine Näherung aus den Wörtern der Blöcke.
/// - Eingeführt ist ein Bezeichner, den die neuen Zeilen eines Blocks deklarieren (Routine, Property, Typ, Konstante,
///   Variable, Aufzählungswert) und den vorher keine der geänderten Dateien enthielt; dazu der Name einer neuen Unit.
/// - Ein Commit braucht ihn, wenn seine neuen Zeilen ihn enthalten und er ihn nicht selbst einführt.
/// Steht der andere Commit davor, passt die Reihenfolge; steht er dahinter, übersetzt der Stand dazwischen nicht.
/// Umgekehrte Fälle (Bezeichner entfernt, bevor die letzte Verwendung geht) erkennt die Näherung nicht.</remarks>
unit Core.CommitSplit.Needs;

interface

uses
  Core.BreakingChange.Blocks;

type
  /// <summary>Bezeichner, den ein Commit aus einem anderen braucht.</summary>
  TCommitSplitNeed = record
    /// <summary>Index der Gruppe, die ihn einführt.</summary>
    Group: Integer;
    /// <summary>Bezeichner, wie er deklariert ist.</summary>
    Name: string;
  end;

  /// <summary>Abhängigkeiten zwischen den Gruppen einer Aufteilung.</summary>
  TCommitSplitNeeds = class
  public const
    /// <summary>Höchstens so viele Bezeichner je Gruppe.</summary>
    cMaxNames = 5;
  public
    /// <summary>Je Gruppe aus AGroups (Indizes in ABlocks), was sie aus anderen Gruppen braucht, jeder Bezeichner
    /// einmal in der Reihenfolge seiner Verwendung. Führen ihn mehrere ein, zählt die erste vor der Gruppe, sonst die
    /// erste danach.</summary>
    class function Between(const AFiles: TArray<TBreakingChangeFile>; const ABlocks: TArray<TBreakingChangeBlock>;
      const AGroups: TArray<TArray<Integer>>): TArray<TArray<TCommitSplitNeed>>; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections;

type
  /// <summary>Wer führt was ein: Bezeichner klein geschrieben, je Bezeichner die Gruppen aufsteigend.</summary>
  TIntroductions = class
  private
    /// <summary>Wörter aller alten Stände, klein.</summary>
    FKnown: THashSet<string>;
    FGroups: TDictionary<string, TArray<Integer>>;
    /// <summary>Schreibweise je Bezeichner.</summary>
    FNames: TDictionary<string, string>;
    /// <summary>Alle Namen der Zeile ALine und ihre Teile sind bekannt.</summary>
    procedure AddKnown(const ALine: string);
    /// <summary>Die Gruppe AGroup führt AName ein, wenn er nicht schon bekannt ist.</summary>
    procedure Add(const AName: string; AGroup: Integer);
    /// <summary>Deklarationen der neuen Zeile ALine der Gruppe AGroup.</summary>
    procedure AddLine(const ALine: string; AGroup: Integer);
  public
    /// <summary>Bekannt ist, was die alten Stände von AFiles enthalten.</summary>
    constructor Create(const AFiles: TArray<TBreakingChangeFile>);
    destructor Destroy; override;
    /// <summary>Nimmt auf, was der Block ABlock der Datei AFile in der Gruppe AGroup einführt.</summary>
    procedure AddBlock(const AFile: TBreakingChangeFile; const ABlock: TBreakingChangeBlock; AGroup: Integer);
    /// <summary>Andere Gruppe als AGroup, die das Wort AWord einführt; False, wenn es keine gibt oder AGroup es selbst
    /// einführt.</summary>
    function Find(const AWord: string; AGroup: Integer; out ANeed: TCommitSplitNeed): Boolean;
  end;

const
  /// <summary>Wörter, nach denen der Name einer Routine oder Property folgt.</summary>
  cRoutineWords: array[0..4] of string = ('procedure', 'function', 'constructor', 'destructor', 'property');
  /// <summary>Wörter vor einer Deklaration in derselben Zeile.</summary>
  cLeadingWords: array[0..11] of string = ('var', 'const', 'type', 'threadvar', 'resourcestring', 'class', 'strict',
    'private', 'protected', 'public', 'published', 'out');

/// <summary>Beginnt AWord einen Namen? Wie im Lexer auch mit Umlaut (#4304).</summary>
function IsName(const AWord: string): Boolean;
begin
  Result := CharInSet(AWord[1], ['A'..'Z', 'a'..'z', '_']) or (Ord(AWord[1]) > 127);
end;

/// <summary>Letzter Teil eines Namens mit Punkt.</summary>
function LastPart(const AName: string): string;
begin
  Result := AName.Substring(AName.LastIndexOf('.') + 1);
end;

/// <summary>Wort AIndex aus AWords, '' dahinter.</summary>
function WordAt(const AWords: TArray<string>; AIndex: Integer): string;
begin
  Result := '';
  if AIndex <= High(AWords) then
  begin
    Result := AWords[AIndex];
  end;
end;

/// <summary>Namen einer Liste „A, B, C“ ab AIndex; danach steht AIndex auf dem Wort hinter der Liste.</summary>
function NameList(const AWords: TArray<string>; var AIndex: Integer): TArray<string>;
begin
  Result := nil;
  while (AIndex <= High(AWords)) and IsName(AWords[AIndex]) do
  begin
    Result := Result + [AWords[AIndex]];
    Inc(AIndex);
    if WordAt(AWords, AIndex) <> ',' then
    begin
      Break;
    end;
    Inc(AIndex);
  end;
end;

/// <summary>Deklarierte Namen der Anweisung ab AIndex: „A, B: Typ“, „A = Wert“, „T = (A, B)“, „procedure T.A“.
/// </summary>
function DeclaredAt(const AWords: TArray<string>; AIndex: Integer): TArray<string>;
var
  mIndex: Integer;
begin
  mIndex := AIndex;
  while (mIndex <= High(AWords)) and MatchText(AWords[mIndex], cLeadingWords) do
  begin
    Inc(mIndex);
  end;
  if MatchText(WordAt(AWords, mIndex), cRoutineWords) and (mIndex < High(AWords)) then
  begin
    Result := [LastPart(AWords[mIndex + 1])];
    Exit;
  end;
  Result := NameList(AWords, mIndex);
  if WordAt(AWords, mIndex) = '=' then
  begin
    if WordAt(AWords, mIndex + 1) = '(' then
    begin
      Inc(mIndex, 2);
      Result := Result + NameList(AWords, mIndex);
    end;
  end
  else if (WordAt(AWords, mIndex) <> ':') or (WordAt(AWords, mIndex + 1) = '=') then
  begin
    Result := nil;
  end;
end;

{ TIntroductions }

constructor TIntroductions.Create(const AFiles: TArray<TBreakingChangeFile>);
var
  mFile: TBreakingChangeFile;
  mLine: string;
begin
  inherited Create;
  FKnown := THashSet<string>.Create;
  FGroups := TDictionary<string, TArray<Integer>>.Create;
  FNames := TDictionary<string, string>.Create;
  for mFile in AFiles do
  begin
    for mLine in mFile.OldLines do
    begin
      AddKnown(mLine);
    end;
  end;
end;

destructor TIntroductions.Destroy;
begin
  FNames.Free;
  FGroups.Free;
  FKnown.Free;
  inherited Destroy;
end;

procedure TIntroductions.AddKnown(const ALine: string);
var
  mWord, mPart: string;
begin
  for mWord in TBreakingChangeBlocks.Words(AnsiLowerCase(ALine)) do
  begin
    FKnown.Add(mWord);
    for mPart in mWord.Split(['.']) do
    begin
      FKnown.Add(mPart);
    end;
  end;
end;

procedure TIntroductions.Add(const AName: string; AGroup: Integer);
var
  mKey: string;
  mGroups: TArray<Integer>;
begin
  mKey := AnsiLowerCase(AName);
  if FKnown.Contains(mKey) then
  begin
    Exit;
  end;
  if not FGroups.TryGetValue(mKey, mGroups) then
  begin
    mGroups := nil;
    FNames.Add(mKey, AName);
  end;
  if (mGroups = nil) or (mGroups[High(mGroups)] <> AGroup) then
  begin
    FGroups.AddOrSetValue(mKey, mGroups + [AGroup]);
  end;
end;

procedure TIntroductions.AddLine(const ALine: string; AGroup: Integer);
var
  mWords: TArray<string>;
  mIndex: Integer;
  mName: string;
begin
  mWords := TBreakingChangeBlocks.Words(ALine);
  for mIndex := 0 to High(mWords) do
  begin
    // Eine Anweisung beginnt mit der Zeile oder nach einem Semikolon.
    if (mIndex = 0) or (mWords[mIndex - 1] = ';') then
    begin
      for mName in DeclaredAt(mWords, mIndex) do
      begin
        Add(mName, AGroup);
      end;
    end;
  end;
end;

procedure TIntroductions.AddBlock(const AFile: TBreakingChangeFile; const ABlock: TBreakingChangeBlock;
  AGroup: Integer);
var
  mLine: Integer;
  mPath: string;
begin
  if (AFile.OldLines = nil) or (AFile.OldPath <> '') then
  begin
    mPath := AFile.Path.Replace('\', '/');
    if EndsText('.pas', mPath) then
    begin
      Add(ChangeFileExt(mPath.Substring(mPath.LastIndexOf('/') + 1), ''), AGroup);
    end;
  end;
  for mLine := ABlock.NewStart to ABlock.NewStart + ABlock.NewCount - 1 do
  begin
    AddLine(AFile.NewLines[mLine], AGroup);
  end;
end;

function TIntroductions.Find(const AWord: string; AGroup: Integer; out ANeed: TCommitSplitNeed): Boolean;
var
  mKey: string;
  mGroups: TArray<Integer>;
  mGroup: Integer;
begin
  ANeed.Group := -1;
  ANeed.Name := '';
  mKey := AnsiLowerCase(AWord);
  if not FGroups.TryGetValue(mKey, mGroups) then
  begin
    Exit(False);
  end;
  for mGroup in mGroups do
  begin
    if mGroup = AGroup then
    begin
      Exit(False);
    end;
  end;
  ANeed.Group := mGroups[0];
  ANeed.Name := FNames[mKey];
  Result := True;
end;

/// <summary>Bezeichner, die die Gruppe AGroup mit den Blöcken AMembers aus anderen braucht.</summary>
function NeedsOf(AIntroductions: TIntroductions; const AFiles: TArray<TBreakingChangeFile>;
  const ABlocks: TArray<TBreakingChangeBlock>; const AMembers: TArray<Integer>;
  AGroup: Integer): TArray<TCommitSplitNeed>;
var
  mSeen: THashSet<string>;
  mBlock: TBreakingChangeBlock;
  mMember, mLine: Integer;
  mWord, mPart: string;
  mNeed: TCommitSplitNeed;
begin
  Result := nil;
  mSeen := THashSet<string>.Create;
  try
    for mMember in AMembers do
    begin
      mBlock := ABlocks[mMember];
      for mLine := mBlock.NewStart to mBlock.NewStart + mBlock.NewCount - 1 do
      begin
        for mWord in TBreakingChangeBlocks.Words(AFiles[mBlock.FileIndex].NewLines[mLine]) do
        begin
          for mPart in [mWord] + mWord.Split(['.']) do
          begin
            if (Length(Result) < TCommitSplitNeeds.cMaxNames) and mSeen.Add(AnsiLowerCase(mPart)) and
              AIntroductions.Find(mPart, AGroup, mNeed) then
            begin
              Result := Result + [mNeed];
            end;
          end;
        end;
      end;
    end;
  finally
    mSeen.Free;
  end;
end;

{ TCommitSplitNeeds }

class function TCommitSplitNeeds.Between(const AFiles: TArray<TBreakingChangeFile>;
  const ABlocks: TArray<TBreakingChangeBlock>;
  const AGroups: TArray<TArray<Integer>>): TArray<TArray<TCommitSplitNeed>>;
var
  mIntroductions: TIntroductions;
  mGroup, mMember: Integer;
begin
  Result := nil;
  mIntroductions := TIntroductions.Create(AFiles);
  try
    for mGroup := 0 to High(AGroups) do
    begin
      for mMember in AGroups[mGroup] do
      begin
        mIntroductions.AddBlock(AFiles[ABlocks[mMember].FileIndex], ABlocks[mMember], mGroup);
      end;
    end;
    SetLength(Result, Length(AGroups));
    for mGroup := 0 to High(AGroups) do
    begin
      Result[mGroup] := NeedsOf(mIntroductions, AFiles, ABlocks, AGroups[mGroup], mGroup);
    end;
  finally
    mIntroductions.Free;
  end;
end;

end.
