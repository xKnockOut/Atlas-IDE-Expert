/// <summary>Liest .editorconfig-Dateien für die Formatierung (#43) vom Ordner der Datei aufwärts.</summary>
/// <remarks>
/// .editorconfig für die Formatierung (#43): Vom Ordner der Datei aufwärts
/// werden alle .editorconfig gelesen, bis eine "root = true" enthält. Nähere
/// Dateien und spätere Abschnitte gewinnen. Ausgewertet werden indent_style,
/// indent_size, tab_width, end_of_line, trim_trailing_whitespace,
/// insert_final_newline, max_line_length (Zahl oder off) und charset (für die Dateiformat-Prüfung, #4055; unset nimmt
/// eine allgemeinere Angabe zurück).
/// Abschnittsmuster: *, *.ext, *.{a,b}, Dateiname; mit "/" gelten sie für den Pfad ab dem Ordner der .editorconfig
/// (src/*.pas, vendor/**.pas, **/Tests/*.pas), "*" bleibt dabei im Ordner, "**" geht tiefer.
/// TFormatStyles legt Editor-Optionen, globale Vorgaben aus settings.json, .editorconfig und atlas.json
/// übereinander (Editor, Kommandozeile, MCP).</remarks>
unit Atlas.Common.Formatting.EditorConfig;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Configuration.Contract;

type
  TEditorConfigReadFile = reference to function(const AFileName: string; out AText: string): Boolean;

  TEditorConfig = class
  public const
    cFileName = '.editorconfig';
  public
    /// <summary>Wendet die Werte einer .editorconfig-Datei für AFileName (wie bei Matches) auf ASettings an.
    /// ARoot meldet "root = true".</summary>
    class procedure Apply(const AText, AFileName: string; var ASettings: TFormatStyle;
      out ARoot: Boolean); static;
    /// <summary>Alle .editorconfig vom Ordner von AFileName aufwärts, die fernste zuerst.</summary>
    class function ForFile(const AFileName: string; const AReadFile: TEditorConfigReadFile;
      const ABase: TFormatStyle): TFormatStyle; static;
    /// <summary>Passt AFileName auf das Abschnittsmuster APattern? AFileName ist der Pfad ab dem Ordner der
    /// .editorconfig mit "/" am Anfang ("/Unit1.pas", "/src/Unit1.pas"); ein Muster ohne "/" vergleicht nur den
    /// Namen. Ist nur der Name bekannt (ohne Ordner), zählt auch vom Muster nur der Teil hinter dem letzten "/".
    /// </summary>
    class function Matches(const APattern, AFileName: string): Boolean; static;
  end;

  /// <summary>Formatregeln für eine Datei (#43) in vier Ebenen: die FormattingOptions des Editors (LSP), darüber
  /// die globalen Vorgaben aus "format" in settings.json (TFormatStyle.Defaults), darüber .editorconfig und darüber
  /// ausdrücklich gesetzte Werte aus "format" in atlas.json (TFormatStyle.Given).</summary>
  TFormatStyles = class
  public
    /// <summary>Einstellungen für AFileName aus Editor-Optionen AOptions (nil = keine), .editorconfig (AReadFile
    /// nil = keine) und AConfigured.</summary>
    class function Resolve(const AOptions: TJSONValue; const AFileName: string; const AConfigured: TFormatStyle;
      const AReadFile: TEditorConfigReadFile): TFormatStyle; static;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Text.Glob,
  Atlas.Text.PathKeys,
  Atlas.Common.Projects.Paths;

type
  /// <summary>Eine gelesene .editorconfig und der Pfad der Datei ab ihrem Ordner.</summary>
  TConfigText = record
    Text: string;
    Path: string;
  end;

function MatchWildcard(const APattern, AText: string): Boolean;
var
  P, T, mStar, mMark: Integer;
begin
  // * und ? ohne Groß-/Kleinschreibung.
  P := 1;
  T := 1;
  mStar := 0;
  mMark := 0;
  while T <= Length(AText) do
  begin
    if (P <= Length(APattern)) and ((APattern[P] = '?') or SameText(APattern[P], AText[T])) then
    begin
      Inc(P);
      Inc(T);
    end
    else if (P <= Length(APattern)) and (APattern[P] = '*') then
    begin
      mStar := P;
      mMark := T;
      Inc(P);
    end
    else if mStar > 0 then
    begin
      P := mStar + 1;
      Inc(mMark);
      T := mMark;
    end
    else
    begin
      Exit(False);
    end;
  end;
  while (P <= Length(APattern)) and (APattern[P] = '*') do
  begin
    Inc(P);
  end;
  Result := P > Length(APattern);
end;

{ TEditorConfig }

/// <summary>Pfad von AFileName ab ADirectory, einem seiner Ordner, mit "/" am Anfang.</summary>
function PathFrom(const ADirectory, AFileName: string): string;
begin
  Result := '/' + TTextGlob.Normalize(Copy(AFileName, Length(ADirectory) + 1, MaxInt));
end;

class function TEditorConfig.ForFile(const AFileName: string; const AReadFile: TEditorConfigReadFile;
  const ABase: TFormatStyle): TFormatStyle;
var
  mDirectory, mParent: string;
  mConfig: TConfigText;
  mConfigs: TList<TConfigText>;
  mRoot: Boolean;
  mIndex: Integer;
  mProbe: TFormatStyle;
begin
  Result := ABase;
  mConfigs := TList<TConfigText>.Create;
  try
    mDirectory := TProjectPaths.DirectoryOf(AFileName);
    while mDirectory <> '' do
    begin
      if AReadFile(TProjectPaths.Combine(mDirectory, cFileName), mConfig.Text) then
      begin
        mConfig.Path := PathFrom(mDirectory, AFileName);
        mConfigs.Add(mConfig);
        mProbe := ABase;
        Apply(mConfig.Text, mConfig.Path, mProbe, mRoot);
        if mRoot then
        begin
          Break;
        end;
      end;
      mParent := TProjectPaths.DirectoryOf(mDirectory);
      if (mParent = '') or TPathKeys.Same(mParent, mDirectory) then
      begin
        Break;
      end;
      mDirectory := mParent;
    end;
    // Die fernste Datei zuerst, damit nähere sie überschreiben.
    for mIndex := mConfigs.Count - 1 downto 0 do
    begin
      Apply(mConfigs[mIndex].Text, mConfigs[mIndex].Path, Result, mRoot);
    end;
  finally
    mConfigs.Free;
  end;
end;

type
  /// <summary>Einrückung mit Tabs und tab_width: entscheiden erst am Ende, ob tab_width die Ebene bestimmt.</summary>
  TTabIndent = record
    IsTab: Boolean;
    TabWidth: Integer;
    /// <summary>Für indent_size gilt eine Zahl (die zuletzt gelesene Angabe zählt).</summary>
    HasSize: Boolean;
    /// <summary>Für indent_size gilt "tab".</summary>
    SizeIsTab: Boolean;
  end;

/// <summary>"key = value" in Kleinbuchstaben; False ohne "=".</summary>
function SplitEntry(const ALine: string; out AKey, AValue: string): Boolean;
var
  mEquals: Integer;
begin
  mEquals := Pos('=', ALine);
  Result := mEquals > 0;
  AKey := LowerCase(Trim(Copy(ALine, 1, mEquals - 1)));
  AValue := LowerCase(Trim(Copy(ALine, mEquals + 1, MaxInt)));
end;

/// <summary>"true" oder "false"; False bei anderen Werten.</summary>
function IsFlag(const AValue: string; out AFlag: Boolean): Boolean;
begin
  AFlag := AValue = 'true';
  Result := AFlag or (AValue = 'false');
end;

/// <summary>Ganze Zahl ab AMinimum.</summary>
function IsSize(const AValue: string; AMinimum: Integer; out ASize: Integer): Boolean;
begin
  Result := TryStrToInt(AValue, ASize) and (ASize >= AMinimum);
end;

/// <summary>indent_style, indent_size, tab_width; False bei anderen Schlüsseln oder Werten.</summary>
function ApplyIndent(const AKey, AValue: string; var ASettings: TFormatStyle; var ATabs: TTabIndent): Boolean;
var
  mSize: Integer;
begin
  Result := True;
  if AKey = 'indent_style' then
  begin
    ATabs.IsTab := AValue = 'tab';
    if ATabs.IsTab or (AValue = 'space') then
    begin
      ASettings.UseTabs := ATabs.IsTab;
    end;
  end
  else if (AKey = 'indent_size') and IsSize(AValue, 1, mSize) then
  begin
    ASettings.IndentSize := mSize;
    ATabs.HasSize := True;
    ATabs.SizeIsTab := False;
  end
  else if (AKey = 'indent_size') and (AValue = 'tab') then
  begin
    ATabs.HasSize := False;
    ATabs.SizeIsTab := True;
  end
  else if (AKey = 'tab_width') and IsSize(AValue, 1, mSize) then
  begin
    ATabs.TabWidth := mSize;
  end
  else
  begin
    Result := False;
  end;
end;

/// <summary>charset (#4055); False bei anderen Schlüsseln.</summary>
function ApplyEncoding(const AKey, AValue: string; var ASettings: TFormatStyle): Boolean;
begin
  Result := AKey = 'charset';
  if Result and (AValue = 'unset') then
  begin
    ASettings.Charset := '';
  end
  else if Result then
  begin
    ASettings.Charset := AValue;
  end;
end;

/// <summary>end_of_line, trim_trailing_whitespace, insert_final_newline, max_line_length.</summary>
procedure ApplyLayout(const AKey, AValue: string; var ASettings: TFormatStyle);
var
  mSize: Integer;
  mFlag: Boolean;
begin
  if (AKey = 'end_of_line') and (AValue = 'lf') then
  begin
    ASettings.EndOfLine := #10;
  end
  else if (AKey = 'end_of_line') and (AValue = 'crlf') then
  begin
    ASettings.EndOfLine := #13#10;
  end
  else if (AKey = 'trim_trailing_whitespace') and IsFlag(AValue, mFlag) then
  begin
    ASettings.TrimTrailingWhitespace := mFlag;
  end
  else if (AKey = 'insert_final_newline') and IsFlag(AValue, mFlag) then
  begin
    ASettings.InsertFinalNewline := mFlag;
  end
  else if (AKey = 'max_line_length') and IsSize(AValue, 0, mSize) then
  begin
    ASettings.MaxLineLength := mSize;
  end
  else if (AKey = 'max_line_length') and (AValue = 'off') then
  begin
    ASettings.MaxLineLength := 0;
  end;
end;

/// <summary>Abschnittskopf "[Muster]": Gilt er für AFileName (wie bei Matches)?</summary>
function SectionMatches(const ALine, AFileName: string): Boolean;
begin
  Result := (ALine[Length(ALine)] = ']') and TEditorConfig.Matches(Copy(ALine, 2, Length(ALine) - 2), AFileName);
end;

class procedure TEditorConfig.Apply(const AText, AFileName: string; var ASettings: TFormatStyle;
  out ARoot: Boolean);
var
  mLine, mEntry, mKey, mValue: string;
  mInSection, mActive: Boolean;
  mTabs: TTabIndent;
begin
  ARoot := False;
  mInSection := False;
  mActive := False;
  mTabs := Default(TTabIndent);
  for mLine in AText.Replace(#13#10, #10).Split([#10]) do
  begin
    mEntry := Trim(mLine);
    if (mEntry = '') or CharInSet(mEntry[1], ['#', ';']) then
    begin
      Continue;
    end;
    if mEntry[1] = '[' then
    begin
      mInSection := True;
      mActive := SectionMatches(mEntry, AFileName);
    end
    else if not SplitEntry(mEntry, mKey, mValue) then
    begin
      Continue;
    end
    else if not mInSection then
    begin
      ARoot := ARoot or ((mKey = 'root') and (mValue = 'true'));
    end
    else if mActive and not ApplyIndent(mKey, mValue, ASettings, mTabs) and
      not ApplyEncoding(mKey, mValue, ASettings) then
    begin
      ApplyLayout(mKey, mValue, ASettings);
    end;
  end;
  // Mit Tabs bestimmt tab_width die Breite einer Ebene, wenn keine Zahl für indent_size gilt.
  if (mTabs.SizeIsTab or (mTabs.IsTab and not mTabs.HasSize)) and (mTabs.TabWidth > 0) then
  begin
    ASettings.IndentSize := mTabs.TabWidth;
  end;
end;

/// <summary>APattern mit jeder Wahl aus seinen Gruppen {a,b}: "{x,y}/*.{pas,dpr}" ergibt vier Muster. Ohne Gruppe
/// nur APattern.</summary>
function Alternatives(const APattern: string): TArray<string>;
var
  mOpen, mClose: Integer;
  mAlternative, mRest: string;
begin
  mOpen := Pos('{', APattern);
  mClose := Pos('}', APattern);
  if (mOpen = 0) or (mClose < mOpen) then
  begin
    Result := [APattern];
    Exit;
  end;
  Result := nil;
  for mRest in Alternatives(Copy(APattern, mClose + 1, MaxInt)) do
  begin
    for mAlternative in Copy(APattern, mOpen + 1, mClose - mOpen - 1).Split([',']) do
    begin
      Result := Result + [Copy(APattern, 1, mOpen - 1) + Trim(mAlternative) + mRest];
    end;
  end;
end;

class function TEditorConfig.Matches(const APattern, AFileName: string): Boolean;
var
  mPattern, mFileName, mAlternative: string;
  mByPath: Boolean;
begin
  mPattern := APattern;
  mFileName := AFileName.Replace('\', '/');
  mByPath := (Pos('/', mPattern) > 0) and (Pos('/', mFileName) > 0);
  if not mByPath then
  begin
    mPattern := Copy(mPattern, LastDelimiter('/', mPattern) + 1, MaxInt);
    mFileName := Copy(mFileName, LastDelimiter('/', mFileName) + 1, MaxInt);
  end;
  Result := False;
  for mAlternative in Alternatives(mPattern) do
  begin
    if mByPath then
    begin
      Result := Result or TTextGlob.Matches(mAlternative, mFileName);
    end
    else
    begin
      Result := Result or MatchWildcard(mAlternative, mFileName);
    end;
  end;
end;

/// <summary>Einstellungen aus den FormattingOptions des Editors (AOptions, nil = keine).</summary>
function EditorStyle(const AOptions: TJSONValue): TFormatStyle;
var
  mSize: Integer;
  mFlag: Boolean;
begin
  Result := TFormatStyle.Default;
  if not (AOptions is TJSONObject) then
  begin
    Exit;
  end;
  if AOptions.TryGetValue<Integer>('tabSize', mSize) and (mSize >= 1) then
  begin
    Result.IndentSize := mSize;
  end;
  if AOptions.TryGetValue<Boolean>('insertSpaces', mFlag) then
  begin
    Result.UseTabs := not mFlag;
  end;
  if AOptions.TryGetValue<Boolean>('trimTrailingWhitespace', mFlag) then
  begin
    Result.TrimTrailingWhitespace := mFlag;
  end;
  if AOptions.TryGetValue<Boolean>('insertFinalNewline', mFlag) then
  begin
    Result.InsertFinalNewline := mFlag;
  end;
end;

/// <summary>Übernimmt Einrückung, Schreibweise und Zeilenende-Leerraum aus AConfigured, soweit AKeys sie nennt.
/// </summary>
procedure ApplyGivenLayout(var AStyle: TFormatStyle; const AConfigured: TFormatStyle; AKeys: TFormatKeys);
begin
  if TFormatKey.IndentSize in AKeys then
  begin
    AStyle.IndentSize := AConfigured.IndentSize;
  end;
  if TFormatKey.UseTabs in AKeys then
  begin
    AStyle.UseTabs := AConfigured.UseTabs;
  end;
  if TFormatKey.KeywordCase in AKeys then
  begin
    AStyle.KeywordCase := AConfigured.KeywordCase;
  end;
  if TFormatKey.TrimTrailingWhitespace in AKeys then
  begin
    AStyle.TrimTrailingWhitespace := AConfigured.TrimTrailingWhitespace;
  end;
  if TFormatKey.InsertFinalNewline in AKeys then
  begin
    AStyle.InsertFinalNewline := AConfigured.InsertFinalNewline;
  end;
end;

/// <summary>Übernimmt Abstände, Zeilenende und Zeilenlänge aus AConfigured, soweit AKeys sie nennt.</summary>
procedure ApplyGivenSpacing(var AStyle: TFormatStyle; const AConfigured: TFormatStyle; AKeys: TFormatKeys);
begin
  if TFormatKey.SpaceAroundAssignment in AKeys then
  begin
    AStyle.SpaceAroundAssignment := AConfigured.SpaceAroundAssignment;
  end;
  if TFormatKey.SpaceAfterComma in AKeys then
  begin
    AStyle.SpaceAfterComma := AConfigured.SpaceAfterComma;
  end;
  if TFormatKey.EndOfLine in AKeys then
  begin
    AStyle.EndOfLine := AConfigured.EndOfLine;
  end;
  if TFormatKey.MaxLineLength in AKeys then
  begin
    AStyle.MaxLineLength := AConfigured.MaxLineLength;
  end;
end;

{ TFormatStyles }

class function TFormatStyles.Resolve(const AOptions: TJSONValue; const AFileName: string;
  const AConfigured: TFormatStyle; const AReadFile: TEditorConfigReadFile): TFormatStyle;
begin
  Result := EditorStyle(AOptions);
  // Globale Vorgaben (settings.json) gelten für alle Projekte; die .editorconfig des Projekts geht ihnen vor.
  ApplyGivenLayout(Result, AConfigured, AConfigured.Defaults);
  ApplyGivenSpacing(Result, AConfigured, AConfigured.Defaults);
  if Assigned(AReadFile) and (AFileName <> '') then
  begin
    Result := TEditorConfig.ForFile(AFileName, AReadFile, Result);
  end;
  ApplyGivenLayout(Result, AConfigured, AConfigured.Given);
  ApplyGivenSpacing(Result, AConfigured, AConfigured.Given);
  // Diese Schalter kennt weder der Editor noch .editorconfig (#43).
  Result.Reindent := AConfigured.Reindent;
  Result.BeginPlacement := AConfigured.BeginPlacement;
  Result.ElsePlacement := AConfigured.ElsePlacement;
  Result.AlignAssignments := AConfigured.AlignAssignments;
  Result.AlignDeclarations := AConfigured.AlignDeclarations;
  Result.AlignComments := AConfigured.AlignComments;
  Result.SortUses := AConfigured.SortUses;
  Result.Given := AConfigured.Given;
  Result.Defaults := AConfigured.Defaults;
end;

end.
