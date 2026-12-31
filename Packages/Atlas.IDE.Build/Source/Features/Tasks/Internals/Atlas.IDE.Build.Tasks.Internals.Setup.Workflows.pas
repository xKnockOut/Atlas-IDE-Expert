/// <summary>Projektaufgaben einrichten, Teil ohne VCL: die Befehle der CI aus den Workflow-Dateien von GitHub und
/// GitLab.</summary>
/// <remarks>
/// Projektaufgaben einrichten (#2298), Teil ohne VCL: die Befehle der CI aus .github/workflows/*.yml und
/// .gitlab-ci.yml. Kein YAML-Parser, nur die einfachen Formen:
/// - GitHub: Schritt mit run: einzeilig („run: pwsh Tools/x.ps1“) oder als Block (| bzw. &gt;), name: des Schritts
///   als Name.
/// - GitLab: script:, before_script: und after_script: einzeilig oder als Liste („- pwsh Tools/x.ps1“, auch „- |“),
///   der Name ist der Schlüssel des Jobs.
/// Jede Zeile eines Blocks ist ein Befehl; endet sie auf \ oder ` (bzw. ^), gehört die nächste dazu.
/// Unbrauchbar für die IDE sind Befehle mit secrets., sudo und apt.</remarks>
unit Atlas.IDE.Build.Tasks.Internals.Setup.Workflows;

interface

type
  /// <summary>Ein Befehl aus der CI.</summary>
  TAtlasCiCommand = record
    /// <summary>name: des Schritts bzw. Name des Jobs; '' ohne.</summary>
    StepName: string;
    Line: string;
  end;

  TAtlasCiCommands = TArray<TAtlasCiCommand>;

  TAtlasTaskWorkflows = class
  public
    /// <summary>Die Befehle aus dem Text einer Workflow-Datei in der Reihenfolge der Datei.</summary>
    class function Commands(const AYaml: string): TAtlasCiCommands; static;
    /// <summary>Wörter einer Befehlszeile; Anführungszeichen ("…" und '…') fassen zusammen und fallen weg.</summary>
    class function Words(const ALine: string): TArray<string>; static;
    /// <summary>Befehl, den die IDE nicht nachbilden kann: secrets., sudo, apt (auch apt-get).</summary>
    class function Unusable(const ALine: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections;

type
  /// <summary>Stand beim Lesen der Zeilen.</summary>
  TScan = record
    Lines: TArray<string>;
    Index: Integer;
    Job: string;
    StepName: string;
    /// <summary>Spalte der Schlüssel des aktuellen Schritts; -1 ohne Schritt.</summary>
    StepKeyIndent: Integer;
    /// <summary>Spalte des Schlüssels script: dessen Liste gerade offen ist; -1 ohne.</summary>
    ListKeyIndent: Integer;
    /// <summary>Befehle des Schritts, bis der Name feststeht (name: kann hinter run: stehen).</summary>
    Pending: TList<string>;
    Found: TList<TAtlasCiCommand>;
  end;

function LeadingBlanks(const ALine: string): Integer;
begin
  Result := 0;
  while (Result < Length(ALine)) and CharInSet(ALine[Result + 1], [' ', #9]) do
  begin
    Inc(Result);
  end;
end;

function IsBlank(const ALine: string): Boolean;
begin
  Result := Trim(ALine) = '';
end;

/// <summary>Text ohne Kommentar am Ende (" #" außerhalb von Anführungszeichen).</summary>
function WithoutComment(const AText: string): string;
var
  mIndex: Integer;
  mQuote: Char;
begin
  Result := AText;
  mQuote := #0;
  for mIndex := 1 to Length(AText) do
  begin
    if mQuote <> #0 then
    begin
      if AText[mIndex] = mQuote then
      begin
        mQuote := #0;
      end;
    end
    else if CharInSet(AText[mIndex], ['"', '''']) then
    begin
      mQuote := AText[mIndex];
    end
    else if (AText[mIndex] = '#') and ((mIndex = 1) or CharInSet(AText[mIndex - 1], [' ', #9])) then
    begin
      Result := Copy(AText, 1, mIndex - 1);
      Break;
    end;
  end;
  Result := Trim(Result);
end;

/// <summary>Wert eines Skalars ohne umschließende Anführungszeichen.</summary>
function Unquote(const AValue: string): string;
begin
  Result := Trim(AValue);
  if (Length(Result) >= 2) and (Result[1] = '"') and (Result[Length(Result)] = '"') then
  begin
    Result := Copy(Result, 2, Length(Result) - 2);
    Result := StringReplace(Result, '\"', '"', [rfReplaceAll]);
    Result := StringReplace(Result, '\\', '\', [rfReplaceAll]);
  end
  else if (Length(Result) >= 2) and (Result[1] = '''') and (Result[Length(Result)] = '''') then
  begin
    Result := StringReplace(Copy(Result, 2, Length(Result) - 2), '''''', '''', [rfReplaceAll]);
  end;
end;

/// <summary>"Schlüssel: Wert" mit einem Schlüssel aus Buchstaben, Ziffern, _ . -; AValue ohne Kommentar.</summary>
function SplitKey(const AText: string; out AKey, AValue: string): Boolean;
var
  mColon: Integer;
  mIndex: Integer;
begin
  Result := False;
  mColon := Pos(':', AText);
  if mColon < 2 then
  begin
    Exit;
  end;
  if (mColon < Length(AText)) and not CharInSet(AText[mColon + 1], [' ', #9]) then
  begin
    Exit;
  end;
  for mIndex := 1 to mColon - 1 do
  begin
    if not (CharInSet(AText[mIndex], ['a'..'z', 'A'..'Z', '0'..'9', '_', '.', '-'])) then
    begin
      Exit;
    end;
  end;
  AKey := LowerCase(Copy(AText, 1, mColon - 1));
  AValue := WithoutComment(Copy(AText, mColon + 1, MaxInt));
  Result := True;
end;

const
  /// <summary>Längster Blockanzeiger eines YAML-Werts („|“, „>-“, „|2+“).</summary>
  cMaxMarkerLength = 3;

function IsBlockMarker(const AValue: string): Boolean;
begin
  Result := (AValue <> '') and CharInSet(AValue[1], ['|', '>']) and (Length(AValue) <= cMaxMarkerLength);
end;

function JoinsNext(const ALine: string): Boolean;
begin
  Result := (ALine <> '') and CharInSet(ALine[Length(ALine)], ['\', '`', '^']);
end;

/// <summary>Befehl zur Liste hinzufügen (leer und Kommentar nicht).</summary>
procedure AddCommand(var AScan: TScan; const ALine: string);
begin
  if (ALine <> '') and (ALine[1] <> '#') then
  begin
    AScan.Pending.Add(ALine);
  end;
end;

/// <summary>Zeilen eines Blocks, die tiefer eingerückt sind als AKeyIndent (leere Zeilen gehören dazu); der Index
/// steht danach auf der letzten Zeile des Blocks.</summary>
function BlockLines(var AScan: TScan; AKeyIndent: Integer): TArray<string>;
var
  mList: TList<string>;
  mNext: Integer;
  mBase: Integer;
  mLine: string;
begin
  mList := TList<string>.Create;
  try
    mBase := -1;
    mNext := AScan.Index + 1;
    while (mNext < Length(AScan.Lines)) and (IsBlank(AScan.Lines[mNext]) or
      (LeadingBlanks(AScan.Lines[mNext]) > AKeyIndent)) do
    begin
      mLine := AScan.Lines[mNext];
      if not IsBlank(mLine) then
      begin
        if mBase < 0 then
        begin
          mBase := LeadingBlanks(mLine);
        end;
        mList.Add(Copy(mLine, mBase + 1, MaxInt));
      end;
      Inc(mNext);
    end;
    AScan.Index := mNext - 1;
    Result := mList.ToArray;
  finally
    mList.Free;
  end;
end;

/// <summary>Zeilen eines | -Blocks als Befehle, mit zusammengezogenen Fortsetzungszeilen.</summary>
procedure AddLiteralBlock(var AScan: TScan; const ALines: TArray<string>);
var
  mIndex: Integer;
  mCommand: string;
  mLine: string;
begin
  mCommand := '';
  for mIndex := 0 to High(ALines) do
  begin
    mLine := Trim(ALines[mIndex]);
    if (mCommand = '') and (mLine <> '') and (mLine[1] = '#') then
    begin
      Continue;
    end;
    if JoinsNext(mLine) then
    begin
      mCommand := Trim(mCommand + ' ' + Trim(Copy(mLine, 1, Length(mLine) - 1)));
    end
    else
    begin
      AddCommand(AScan, Trim(mCommand + ' ' + mLine));
      mCommand := '';
    end;
  end;
  AddCommand(AScan, mCommand);
end;

/// <summary>Zeilen eines > -Blocks: alles ist ein Befehl.</summary>
procedure AddFoldedBlock(var AScan: TScan; const ALines: TArray<string>);
var
  mLine: string;
  mCommand: string;
begin
  mCommand := '';
  for mLine in ALines do
  begin
    mCommand := Trim(mCommand + ' ' + Trim(mLine));
  end;
  AddCommand(AScan, mCommand);
end;

/// <summary>Wert von run: bzw. script: (einzeilig oder Block) bzw. eines Listenelements.</summary>
procedure AddValue(var AScan: TScan; const AValue: string; AKeyIndent: Integer);
var
  mLines: TArray<string>;
begin
  if IsBlockMarker(AValue) then
  begin
    mLines := BlockLines(AScan, AKeyIndent);
    if AValue[1] = '>' then
    begin
      AddFoldedBlock(AScan, mLines);
    end
    else
    begin
      AddLiteralBlock(AScan, mLines);
    end;
  end
  else if AValue <> '' then
  begin
    AddCommand(AScan, Unquote(AValue));
  end;
end;

/// <summary>Befehle des Schritts mit seinem Namen an die Ergebnisse hängen.</summary>
procedure Flush(var AScan: TScan);
var
  mLine: string;
  mCommand: TAtlasCiCommand;
  mName: string;
begin
  mName := AScan.StepName;
  if mName = '' then
  begin
    mName := AScan.Job;
  end;
  for mLine in AScan.Pending do
  begin
    mCommand.StepName := mName;
    mCommand.Line := mLine;
    AScan.Found.Add(mCommand);
  end;
  AScan.Pending.Clear;
  AScan.StepName := '';
end;

/// <summary>Ein Schlüssel auf Spalte AIndent: Name des Schritts, run: oder script:.</summary>
procedure HandleKey(var AScan: TScan; const AKey, AValue: string; AIndent: Integer);
begin
  if (AIndent = AScan.StepKeyIndent) and (AKey = 'name') then
  begin
    AScan.StepName := Unquote(AValue);
  end
  else if (AIndent = AScan.StepKeyIndent) and (AKey = 'run') then
  begin
    AddValue(AScan, AValue, AIndent);
  end
  else if (AKey = 'script') or (AKey = 'before_script') or (AKey = 'after_script') then
  begin
    AScan.ListKeyIndent := -1;
    if AValue = '' then
    begin
      AScan.ListKeyIndent := AIndent;
    end
    else
    begin
      AddValue(AScan, AValue, AIndent);
    end;
  end
  else if AIndent <= AScan.ListKeyIndent then
  begin
    AScan.ListKeyIndent := -1;
  end;
end;

/// <summary>Ein Listenelement („- …“) auf Spalte AIndent: ein neuer Schritt (Abbildung) oder ein Befehl der
/// script:-Liste.</summary>
procedure HandleItem(var AScan: TScan; const AContent: string; AIndent: Integer);
var
  mBody, mKey, mValue: string;
begin
  mBody := TrimLeft(Copy(AContent, 2, MaxInt));
  if SplitKey(mBody, mKey, mValue) and not ((AScan.ListKeyIndent >= 0) and (AIndent > AScan.ListKeyIndent)) then
  begin
    Flush(AScan);
    AScan.StepKeyIndent := AIndent + Length(AContent) - Length(mBody);
    HandleKey(AScan, mKey, mValue, AScan.StepKeyIndent);
  end
  else if (AScan.ListKeyIndent >= 0) and (AIndent > AScan.ListKeyIndent) then
  begin
    AddValue(AScan, WithoutComment(mBody), AIndent);
  end;
end;

/// <summary>Schlüssel der obersten Ebene, die kein Job sind (GitHub und GitLab).</summary>
function IsReservedTop(const AKey: string): Boolean;
begin
  Result := (AKey = 'jobs') or (AKey = 'on') or (AKey = 'env') or (AKey = 'defaults') or (AKey = 'permissions') or
    (AKey = 'concurrency') or (AKey = 'stages') or (AKey = 'variables') or (AKey = 'default') or
    (AKey = 'include') or (AKey = 'workflow') or (AKey = 'cache') or (AKey = 'services');
end;

/// <summary>Ein Schlüssel der obersten Ebene ohne Wert ist bei GitLab ein Job.</summary>
procedure HandleTop(var AScan: TScan; const AContent: string);
var
  mKey, mValue: string;
begin
  Flush(AScan);
  AScan.StepKeyIndent := -1;
  AScan.ListKeyIndent := -1;
  AScan.Job := '';
  if SplitKey(AContent, mKey, mValue) and (mValue = '') and not IsReservedTop(mKey) then
  begin
    AScan.Job := mKey;
  end;
end;

procedure ScanLine(var AScan: TScan; const ALine: string);
var
  mIndent: Integer;
  mContent, mKey, mValue: string;
begin
  mIndent := LeadingBlanks(ALine);
  mContent := Copy(ALine, mIndent + 1, MaxInt);
  if (mIndent = 0) and not ((mContent = '-') or (Copy(mContent, 1, 2) = '- ')) then
  begin
    HandleTop(AScan, mContent);
  end
  else if (mContent = '-') or (Copy(mContent, 1, 2) = '- ') then
  begin
    HandleItem(AScan, mContent, mIndent);
  end
  else if SplitKey(mContent, mKey, mValue) then
  begin
    HandleKey(AScan, mKey, mValue, mIndent);
  end;
end;

{ TAtlasTaskWorkflows }

class function TAtlasTaskWorkflows.Commands(const AYaml: string): TAtlasCiCommands;
var
  mScan: TScan;
  mLine: string;
begin
  mScan := Default(TScan);
  mScan.StepKeyIndent := -1;
  mScan.ListKeyIndent := -1;
  mScan.Lines := StringReplace(AYaml, #13, '', [rfReplaceAll]).Split([#10]);
  mScan.Pending := TList<string>.Create;
  mScan.Found := TList<TAtlasCiCommand>.Create;
  try
    mScan.Index := 0;
    while mScan.Index < Length(mScan.Lines) do
    begin
      mLine := mScan.Lines[mScan.Index];
      if not IsBlank(mLine) and (Copy(Trim(mLine), 1, 1) <> '#') then
      begin
        ScanLine(mScan, mLine);
      end;
      Inc(mScan.Index);
    end;
    Flush(mScan);
    Result := mScan.Found.ToArray;
  finally
    mScan.Found.Free;
    mScan.Pending.Free;
  end;
end;

class function TAtlasTaskWorkflows.Words(const ALine: string): TArray<string>;
var
  mIndex: Integer;
  mQuote: Char;
  mWord: TStringBuilder;
  mInWord: Boolean;
  mList: TList<string>;
begin
  mList := TList<string>.Create;
  mWord := TStringBuilder.Create;
  try
    mQuote := #0;
    mInWord := False;
    for mIndex := 1 to Length(ALine) do
    begin
      if mQuote <> #0 then
      begin
        if ALine[mIndex] = mQuote then
        begin
          mQuote := #0;
        end
        else
        begin
          mWord.Append(ALine[mIndex]);
        end;
      end
      else if CharInSet(ALine[mIndex], ['"', '''']) then
      begin
        mQuote := ALine[mIndex];
        mInWord := True;
      end
      else if CharInSet(ALine[mIndex], [' ', #9]) then
      begin
        if mInWord then
        begin
          mList.Add(mWord.ToString);
        end;
        mWord.Clear;
        mInWord := False;
      end
      else
      begin
        mWord.Append(ALine[mIndex]);
        mInWord := True;
      end;
    end;
    if mInWord then
    begin
      mList.Add(mWord.ToString);
    end;
    Result := mList.ToArray;
  finally
    mWord.Free;
    mList.Free;
  end;
end;

class function TAtlasTaskWorkflows.Unusable(const ALine: string): Boolean;
var
  mWord: string;
  mLower: string;
begin
  Result := Pos('secrets.', LowerCase(ALine)) > 0;
  for mWord in Words(ALine) do
  begin
    mLower := LowerCase(mWord);
    if (mLower = 'sudo') or (mLower = 'apt') or (mLower = 'apt-get') then
    begin
      Result := True;
    end;
  end;
end;

end.
