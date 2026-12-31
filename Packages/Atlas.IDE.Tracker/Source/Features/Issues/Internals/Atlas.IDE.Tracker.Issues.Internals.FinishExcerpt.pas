/// <summary>Gekürzter Auszug der Änderungen eines Branches für die KI-Einschätzung beim Beenden: Dateien mit
/// Methoden, dann die geänderten Zeilen.</summary>
/// <remarks>
/// KI-Einschätzung beim Beenden eines Issues (#2053, Teil 2), ohne VCL, Netz und Dateizugriff; die Texte der Dateien
/// kommen einzeln von außen (Atlas.IDE.Tracker.Issues.Internals.FinishGuessRun), behalten werden nur die geänderten
/// Zeilen.
/// - Zuerst alle geänderten Dateien mit den Methoden, in denen Änderungen liegen, danach je Datei die neuen und
///   geänderten Zeilen mit ihrer Nummer unter der Methode.
/// - Zeilen ohne Aussage (leer, begin, end, uses-Abschnitte) fallen weg, lange sind gekürzt.
/// - Reicht der Platz nicht, stehen kleine Dateien ganz da, und die großen teilen sich den Rest zu gleichen Teilen.
///   Sind es so viele, dass keine mehr etwas zeigen könnte, fehlen die letzten.
/// - Dateien heißen wie in der Arbeitskopie. Liegt eine außerhalb, steht nur ihr Dateiname da: Ein voller Pfad kann
///   den Namen des Benutzers enthalten.
/// - Der Auszug merkt sich, welche Zeilen er enthält: Nennt die Antwort eine andere Stelle, hat das Modell sie
///   erfunden.
/// Die Texte sind für das Modell und deshalb englisch. Aus jedem Thread.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.FinishExcerpt;

interface

uses
  System.Generics.Collections,
  Atlas.Plugin.Problems.NewCode;

type
  /// <summary>Was der Auszug von einer Datei enthält.</summary>
  TAtlasFinishExcerptFile = record
    /// <summary>Voller Pfad.</summary>
    FileName: string;
    /// <summary>Name im Auszug, mit „/“.</summary>
    Name: string;
    /// <summary>Nummern der enthaltenen Zeilen ab 1, aufsteigend.</summary>
    Lines: TArray<Integer>;
  end;

  /// <summary>Der Auszug.</summary>
  TAtlasFinishExcerpt = record
  private
    /// <summary>Datei AName: mit genau diesem Namen, sonst die einzige mit diesem Dateinamen; -1 ohne.</summary>
    function IndexOf(const AName: string): Integer;
  public
    /// <summary>Text für das Modell; Zeilen mit #10.</summary>
    Text: string;
    /// <summary>Dateien, von denen mindestens eine Zeile enthalten ist; nil = der Auszug zeigt nichts.</summary>
    Files: TArray<TAtlasFinishExcerptFile>;
    /// <summary>Steht Zeile ALine (ab 1) der Datei AName im Auszug? AFileName ist dann ihr voller Pfad, sonst ''.
    /// </summary>
    function Locate(const AName: string; ALine: Integer; out AFileName: string): Boolean;
  end;

  /// <summary>Sammelt die geänderten Zeilen Datei für Datei und baut daraus den Auszug.</summary>
  TAtlasFinishExcerpts = class
  public const
    /// <summary>Höchstens so viele Zeichen je Zeile.</summary>
    cMaxLine = 160;
    /// <summary>Höchstens so viele Zeichen für die Liste der Dateien, dabei höchstens dieser Teil (1/N) des ganzen
    /// Platzes, und mindestens so viele je Datei.</summary>
    cMaxList = 12000;
    cListPart = 4;
    cMinListShare = 200;
    /// <summary>Mit weniger Zeichen zeigt eine Datei nichts Brauchbares.</summary>
    cMinShare = 400;
  private type
    /// <summary>Eine Zeile des Auszugs; Number ist 0 bei der Überschrift einer Methode.</summary>
    TBlockLine = record
      Number: Integer;
      Text: string;
    end;

    /// <summary>Geänderte Zeilen und Methoden einer Datei, ungekürzt.</summary>
    TBlock = record
      /// <summary>Voller Pfad und Name im Auszug.</summary>
      FileName, Name: string;
      Methods: TArray<string>;
      Lines: TArray<TBlockLine>;
      /// <summary>Überschrift der Datei im Auszug, mit Zeilenende.</summary>
      function Head: string;
      /// <summary>Zeichen des ganzen Blocks.</summary>
      function Size: Integer;
      /// <summary>Der Block mit höchstens ABudget Zeichen; ANumbers sind die enthaltenen Zeilen. '' ohne Platz.
      /// </summary>
      function Render(ABudget: Integer; out ANumbers: TArray<Integer>): string;
      /// <summary>Zeile der Liste mit höchstens ABudget Zeichen: Name und Methoden.</summary>
      function ListLine(ABudget: Integer): string;
    end;
  private
    FRoot: string;
    FBlocks: TList<TBlock>;
    /// <summary>Zeile des Auszugs mit Nummer ANumber und Text AText.</summary>
    class function LineOf(ANumber: Integer; const AText: string): TBlockLine; static;
    /// <summary>Liste der Dateien mit ihren Methoden, höchstens AMaxChars Zeichen.</summary>
    function ListText(AMaxChars: Integer): string;
    /// <summary>Die ersten Dateien mit Zeilen, höchstens so viele, dass in ARoom Zeichen jede etwas zeigen kann.
    /// </summary>
    function Shown(ARoom: Integer): TArray<TBlock>;
  public
    /// <summary>Noch ohne Dateien; ARoot ist die Wurzel der Arbeitskopie.</summary>
    constructor Create(const ARoot: string);
    destructor Destroy; override;
    /// <summary>Datei mit den geänderten Zeilen AChange und ihrem ganzen Text AText, wie er auf der Platte liegt.
    /// </summary>
    procedure Add(const AChange: TAtlasChangedFile; const AText: string);
    /// <summary>Auszug aller Dateien in ihrer Reihenfolge, höchstens AMaxChars Zeichen.</summary>
    function Build(AMaxChars: Integer): TAtlasFinishExcerpt;
    /// <summary>ABudget auf Teile der Größen ASizes verteilt: Was hineinpasst, bekommt seine Größe, die übrigen gleich
    /// viel vom Rest.</summary>
    class function Shares(const ASizes: TArray<Integer>; ABudget: Integer): TArray<Integer>; static;
    /// <summary>Liegt AFileName unter ARoot? AName ist dann der Pfad darunter mit „/“, sonst nur der
    /// Dateiname.</summary>
    class function TryRelative(const ARoot, AFileName: string; out AName: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  Atlas.Text.Lines,
  Atlas.Text.PascalScan.MethodToggle;

const
  /// <summary>Überschriften für das Modell; die Zeilenenden sind #10.</summary>
  cListHead = 'Changed files with the methods that contain changes:'#10;
  cLinesHead = #10'New and changed lines (shortened, with line numbers):'#10;
  /// <summary>Überschrift für Zeilen außerhalb jeder Methode.</summary>
  cDeclarations = 'declarations';
  /// <summary>Hier fehlt etwas.</summary>
  cMore = '…';
  /// <summary>Trennt Methoden und Zeilen.</summary>
  cComma = ', ';
  cBreak = #10;
  /// <summary>Anfang eines uses-Abschnitts.</summary>
  cUses = 'uses';
  /// <summary>Zeilen ohne Aussage.</summary>
  cEmptyWords: array[0..11] of string = ('', 'begin', 'end', 'end;', 'end.', 'end);', 'try', 'finally', 'else',
    'repeat', 'exit;', 'inherited;');

/// <summary>Beginnt mit ALine ein uses-Abschnitt?</summary>
function StartsUses(const ALine: string): Boolean;
begin
  Result := StartsText(cUses, ALine) and ((Length(ALine) = Length(cUses)) or CharInSet(ALine[Length(cUses) + 1],
    [' ', #9]));
end;

/// <summary>Je Zeile der ACount Zeilen die Nummer der Methode in APlaces, -1 außerhalb; eine geschachtelte Routine
/// gehört zu ihrer Methode. Wie TAtlasMethodToggle.BodyAt, aber in einem Durchgang für alle Zeilen.</summary>
function MethodsByLine(const APlaces: TArray<TAtlasMethodPlace>; ACount: Integer): TArray<Integer>;
var
  mPlace, mLine: Integer;
begin
  Result := nil;
  SetLength(Result, ACount);
  for mLine := 0 to ACount - 1 do
  begin
    Result[mLine] := -1;
  end;
  for mPlace := 0 to High(APlaces) do
  begin
    if APlaces[mPlace].IsBody then
    begin
      for mLine := Max(0, APlaces[mPlace].FirstLine) to Min(ACount - 1, APlaces[mPlace].LastLine) do
      begin
        Result[mLine] := mPlace;
      end;
    end;
  end;
end;

/// <summary>Zeilen ALines einer Datei ohne die, die nichts aussagen: Leeres, begin, end und uses-Abschnitte werden
/// ''. AOwners nennt je Zeile ihre Methode, -1 außerhalb; darin ist „uses“ nur ein Wort in einem Kommentar.</summary>
function Meaningful(const ALines: TArray<string>; const AOwners: TArray<Integer>): TArray<string>;
var
  mIndex: Integer;
  mUses: Boolean;
begin
  Result := nil;
  SetLength(Result, Length(ALines));
  mUses := False;
  for mIndex := 0 to High(ALines) do
  begin
    Result[mIndex] := Trim(ALines[mIndex]);
    mUses := (AOwners[mIndex] < 0) and (mUses or StartsUses(Result[mIndex]));
    if mUses then
    begin
      // Auch geänderte Zeilen mitten im Abschnitt: Unit-Namen sagen nichts über einen Punkt.
      mUses := not Result[mIndex].Contains(';');
      Result[mIndex] := '';
    end;
    if MatchText(Result[mIndex], cEmptyWords) then
    begin
      Result[mIndex] := '';
    end;
  end;
end;

/// <summary>Ist Zeile ALine (ab 0) von AChange neu oder geändert?</summary>
function IsChanged(const AChange: TAtlasChangedFile; ALine: Integer): Boolean;
begin
  Result := AChange.Whole or TAtlasChangedLines.Overlaps(AChange.Spans, ALine, ALine);
end;

{ TAtlasFinishExcerpts.TBlock }

function TAtlasFinishExcerpts.TBlock.Head: string;
begin
  Result := '== ' + Name + cBreak;
end;

function TAtlasFinishExcerpts.TBlock.Size: Integer;
var
  mLine: TBlockLine;
begin
  Result := Length(Head);
  for mLine in Lines do
  begin
    Inc(Result, Length(mLine.Text) + Length(cBreak));
  end;
end;

function TAtlasFinishExcerpts.TBlock.Render(ABudget: Integer; out ANumbers: TArray<Integer>): string;
var
  mLine: TBlockLine;
  mText: TStringBuilder;
  mNumbers: TList<Integer>;
  mRoom: Integer;
begin
  Result := '';
  ANumbers := nil;
  mRoom := ABudget;
  if Size > ABudget then
  begin
    Dec(mRoom, Length(cMore) + Length(cBreak));
  end;
  if mRoom < Length(Head) then
  begin
    Exit;
  end;
  mNumbers := TList<Integer>.Create;
  mText := TStringBuilder.Create(Head);
  try
    for mLine in Lines do
    begin
      if mText.Length + Length(mLine.Text) + Length(cBreak) > mRoom then
      begin
        mText.Append(cMore).Append(cBreak);
        Break;
      end;
      mText.Append(mLine.Text).Append(cBreak);
      if mLine.Number > 0 then
      begin
        mNumbers.Add(mLine.Number);
      end;
    end;
    ANumbers := mNumbers.ToArray;
    Result := mText.ToString;
  finally
    mText.Free;
    mNumbers.Free;
  end;
end;

function TAtlasFinishExcerpts.TBlock.ListLine(ABudget: Integer): string;
var
  mMethod, mBefore: string;
  mText: TStringBuilder;
begin
  mBefore := ': ';
  mText := TStringBuilder.Create('- ' + Name);
  try
    for mMethod in Methods do
    begin
      if mText.Length + Length(mBefore + mMethod + cComma + cMore + cBreak) > ABudget then
      begin
        mText.Append(mBefore).Append(cMore);
        Break;
      end;
      mText.Append(mBefore).Append(mMethod);
      mBefore := cComma;
    end;
    Result := mText.Append(cBreak).ToString;
  finally
    mText.Free;
  end;
end;

{ TAtlasFinishExcerpt }

function TAtlasFinishExcerpt.IndexOf(const AName: string): Integer;
var
  mIndex, mCount: Integer;
  mName: string;
begin
  mName := AName.Replace('\', '/');
  Result := -1;
  mCount := 0;
  for mIndex := 0 to High(Files) do
  begin
    if SameText(Files[mIndex].Name, mName) then
    begin
      Result := mIndex;
      Exit;
    end;
    if (mName <> '') and Files[mIndex].Name.EndsWith('/' + mName, True) then
    begin
      Result := mIndex;
      Inc(mCount);
    end;
  end;
  if mCount > 1 then
  begin
    Result := -1;
  end;
end;

/// <summary>Steht ANumber in ANumbers?</summary>
function HasNumber(const ANumbers: TArray<Integer>; ANumber: Integer): Boolean;
var
  mNumber: Integer;
begin
  Result := False;
  for mNumber in ANumbers do
  begin
    Result := Result or (mNumber = ANumber);
  end;
end;

function TAtlasFinishExcerpt.Locate(const AName: string; ALine: Integer; out AFileName: string): Boolean;
var
  mFile: Integer;
begin
  AFileName := '';
  mFile := IndexOf(AName);
  Result := (mFile >= 0) and HasNumber(Files[mFile].Lines, ALine);
  if Result then
  begin
    AFileName := Files[mFile].FileName;
  end;
end;

{ TAtlasFinishExcerpts }

constructor TAtlasFinishExcerpts.Create(const ARoot: string);
begin
  inherited Create;
  FRoot := ARoot;
  FBlocks := TList<TBlock>.Create;
end;

destructor TAtlasFinishExcerpts.Destroy;
begin
  FBlocks.Free;
  inherited;
end;

class function TAtlasFinishExcerpts.TryRelative(const ARoot, AFileName: string; out AName: string): Boolean;
var
  mRoot: string;
begin
  AName := AFileName.Replace('\', '/');
  mRoot := ARoot.Replace('\', '/').TrimRight(['/']) + '/';
  Result := (ARoot <> '') and AName.StartsWith(mRoot, True);
  if Result then
  begin
    AName := AName.Substring(Length(mRoot));
  end
  else
  begin
    AName := AName.Substring(AName.LastIndexOf('/') + 1);
  end;
end;

class function TAtlasFinishExcerpts.LineOf(ANumber: Integer; const AText: string): TBlockLine;
begin
  Result.Number := ANumber;
  Result.Text := AText;
end;

procedure TAtlasFinishExcerpts.Add(const AChange: TAtlasChangedFile; const AText: string);
var
  mBlock: TBlock;
  mPlaces: TArray<TAtlasMethodPlace>;
  mOwners: TArray<Integer>;
  mLines: TArray<string>;
  mIndex: Integer;
  mMethod, mListed, mShown: string;
  mMethods: TList<string>;
  mFound: TList<TBlockLine>;
begin
  mBlock := Default(TBlock);
  mBlock.FileName := AChange.FileName;
  TryRelative(FRoot, AChange.FileName, mBlock.Name);
  // Nummern wie bei Git und im Editor: Nur #10 trennt Zeilen.
  mLines := TTextLines.SplitAtLineFeed(AText);
  mPlaces := TAtlasMethodToggle.Places(AText);
  mOwners := MethodsByLine(mPlaces, Length(mLines));
  mLines := Meaningful(mLines, mOwners);
  mListed := '';
  mShown := '';
  mMethods := TList<string>.Create;
  mFound := TList<TBlockLine>.Create;
  try
    for mIndex := 0 to High(mLines) do
    begin
      if not IsChanged(AChange, mIndex) then
      begin
        Continue;
      end;
      mMethod := cDeclarations;
      if mOwners[mIndex] >= 0 then
      begin
        mMethod := mPlaces[mOwners[mIndex]].Name;
        // Jede Methode ist ein Stück: Ein Name kommt höchstens bei Überladungen wieder, meist gleich danach.
        if mMethod <> mListed then
        begin
          mMethods.Add(mMethod);
          mListed := mMethod;
        end;
      end;
      if mLines[mIndex] = '' then
      begin
        Continue;
      end;
      if mMethod <> mShown then
      begin
        mFound.Add(LineOf(0, '[' + mMethod + ']'));
        mShown := mMethod;
      end;
      mFound.Add(LineOf(mIndex + 1, Format('%d: %s', [mIndex + 1, TTextLines.ShortLine(mLines[mIndex], cMaxLine)])));
    end;
    mBlock.Methods := mMethods.ToArray;
    mBlock.Lines := mFound.ToArray;
  finally
    mFound.Free;
    mMethods.Free;
  end;
  FBlocks.Add(mBlock);
end;

class function TAtlasFinishExcerpts.Shares(const ASizes: TArray<Integer>; ABudget: Integer): TArray<Integer>;
var
  mIndex, mOpen, mRest, mShare: Integer;
  mAgain: Boolean;
  mGiven: TArray<Boolean>;
begin
  Result := nil;
  SetLength(Result, Length(ASizes));
  mGiven := nil;
  SetLength(mGiven, Length(ASizes));
  mOpen := Length(ASizes);
  mRest := Max(0, ABudget);
  repeat
    mAgain := False;
    mShare := mRest div Max(1, mOpen);
    for mIndex := 0 to High(ASizes) do
    begin
      if mGiven[mIndex] then
      begin
        Continue;
      end;
      Result[mIndex] := mShare;
      if ASizes[mIndex] <= mShare then
      begin
        // Passt ganz hinein: Was übrig bleibt, bekommen die anderen.
        Result[mIndex] := ASizes[mIndex];
        mGiven[mIndex] := True;
        Dec(mRest, ASizes[mIndex]);
        Dec(mOpen);
        mAgain := True;
      end;
    end;
  until not mAgain;
end;

function TAtlasFinishExcerpts.ListText(AMaxChars: Integer): string;
var
  mBlock: TBlock;
  mShare: Integer;
  mText: TStringBuilder;
begin
  mShare := Max(cMinListShare, AMaxChars div Max(1, FBlocks.Count));
  mText := TStringBuilder.Create;
  try
    for mBlock in FBlocks do
    begin
      if mText.Length + mShare > AMaxChars then
      begin
        mText.Append(cMore).Append(cBreak);
        Break;
      end;
      mText.Append(mBlock.ListLine(mShare));
    end;
    Result := mText.ToString;
  finally
    mText.Free;
  end;
end;

function TAtlasFinishExcerpts.Shown(ARoom: Integer): TArray<TBlock>;
var
  mBlock: TBlock;
  mBlocks: TList<TBlock>;
begin
  mBlocks := TList<TBlock>.Create;
  try
    for mBlock in FBlocks do
    begin
      if (mBlock.Lines <> nil) and ((mBlocks.Count + 1) * cMinShare <= Max(ARoom, cMinShare)) then
      begin
        mBlocks.Add(mBlock);
      end;
    end;
    Result := mBlocks.ToArray;
  finally
    mBlocks.Free;
  end;
end;

function TAtlasFinishExcerpts.Build(AMaxChars: Integer): TAtlasFinishExcerpt;
var
  mBlocks: TArray<TBlock>;
  mSizes, mShares: TArray<Integer>;
  mFile: TAtlasFinishExcerptFile;
  mFiles: TList<TAtlasFinishExcerptFile>;
  mText: TStringBuilder;
  mIndex, mRoom: Integer;
  mPart: string;
begin
  Result := Default(TAtlasFinishExcerpt);
  mFiles := nil;
  mText := TStringBuilder.Create(cListHead + ListText(Min(cMaxList, AMaxChars div cListPart)) + cLinesHead);
  try
    mFiles := TList<TAtlasFinishExcerptFile>.Create;
    mRoom := AMaxChars - mText.Length;
    mBlocks := Shown(mRoom);
    mSizes := nil;
    SetLength(mSizes, Length(mBlocks));
    for mIndex := 0 to High(mBlocks) do
    begin
      mSizes[mIndex] := mBlocks[mIndex].Size;
    end;
    mShares := Shares(mSizes, mRoom);
    for mIndex := 0 to High(mBlocks) do
    begin
      mPart := mBlocks[mIndex].Render(mShares[mIndex], mFile.Lines);
      if mFile.Lines <> nil then
      begin
        mFile.FileName := mBlocks[mIndex].FileName;
        mFile.Name := mBlocks[mIndex].Name;
        mFiles.Add(mFile);
        mText.Append(mPart);
      end;
    end;
    Result.Files := mFiles.ToArray;
    Result.Text := mText.ToString;
  finally
    mText.Free;
    mFiles.Free;
  end;
end;

end.
