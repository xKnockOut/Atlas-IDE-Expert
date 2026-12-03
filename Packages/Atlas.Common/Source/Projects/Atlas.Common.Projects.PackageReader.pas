unit Atlas.Common.Projects.PackageReader;

// Liest requires und contains einer Package-Datei (.dpk, #46). Die Listen sind
// Teil des Quelltexts: "requires rtl, vcl;" und "contains A in 'A.pas', B;".
// Bei Programmen und Bibliotheken (.dpr) ist es die uses-Liste der
// Projekteinträge "A in 'A.pas' {frmA}" samt Formular-Kommentar (#3125).
// contains und requires sind am Anweisungsanfang gemeint; Kommentare und
// Direktiven zwischen den Einträgen werden übergangen. Für die Prüfung an der
// .dpk (implicit-package-import) behält jeder Eintrag seine Stelle, und das
// abschließende Semikolon von contains ist der Ort für neue Einträge.

interface

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract;

type
  /// <summary>Ein Eintrag aus requires oder contains.</summary>
  TPackageEntry = record
    Name: string;
    /// <summary>Pfad aus in '…' wie in der Datei (meist relativ zur .dpk); '' ohne.</summary>
    Path: string;
    /// <summary>Stelle des Namens.</summary>
    Range: TTextRange;
    /// <summary>Stelle des Pfads samt Hochkommas; leer ohne in '…'.</summary>
    PathRange: TTextRange;
    /// <summary>Stelle des Formular-Kommentars samt Klammern; leer ohne.</summary>
    FormRange: TTextRange;
    /// <summary>Formular aus dem Kommentar hinter dem Pfad ({frmKunde} oder {dmDaten: TDataModule}); '' ohne.
    /// </summary>
    Form: string;
    /// <summary>Klasse aus dem Formular-Kommentar ({dmDaten: TDataModule} → TDataModule); '' bei Formularen.
    /// </summary>
    FormClass: string;
  end;

  TPackageSource = record
    /// <summary>Die Datei beginnt mit "package"; sonst sind die übrigen Felder leer.</summary>
    IsPackage: Boolean;
    /// <summary>Die Datei beginnt mit "program" oder "library" (#3125); Uses sind dann die Projekteinträge.
    /// </summary>
    IsProgram: Boolean;
    Name: string;
    /// <summary>Stelle des Namens hinter package, program oder library.</summary>
    NameRange: TTextRange;
    Uses_: TArray<TPackageEntry>;
    /// <summary>uses ist vorhanden; UsesEnd ist dann die Stelle des abschließenden Semikolons.</summary>
    HasUses: Boolean;
    UsesEnd: TTextPosition;
    Requires: TArray<TPackageEntry>;
    Contains: TArray<TPackageEntry>;
    /// <summary>contains ist vorhanden; ContainsEnd ist dann die Stelle des abschließenden Semikolons.</summary>
    HasContains: Boolean;
    ContainsEnd: TTextPosition;
    /// <summary>Index von AName in Contains (ohne Groß-/Kleinschreibung); -1 ohne.</summary>
    function ContainsIndex(const AName: string): Integer;
    /// <summary>AName steht in requires (ohne Groß-/Kleinschreibung).</summary>
    function RequiresPackage(const AName: string): Boolean;
    /// <summary>Einträge mit Pfad des Projekts: contains eines Packages, uses eines Programms.</summary>
    function ProjectEntries: TArray<TPackageEntry>;
  end;

  TPackageReader = class
  public
    /// <summary>Liest .dpk, .dpr (program oder library); sonst sind IsPackage und IsProgram falsch.</summary>
    class function Read(const AText: string): TPackageSource; static;
    /// <summary>Text für einen neuen contains-Eintrag vor ContainsEnd: ", Zeilenende, zwei Leerzeichen,
    /// Name in 'Pfad'" (APath '' = ohne in).</summary>
    class function ContainsInsertion(const AName, APath, ALineBreak: string): string; static;
  end;

implementation

uses
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.TokenCursor;

function IsWord(const AToken: TPascalToken; const AWord: string): Boolean;
begin
  Result := ((AToken.Kind = TPascalTokenKind.Identifier) or (AToken.Kind = TPascalTokenKind.Keyword)) and
    SameText(AToken.Text, AWord);
end;

function Unquote(const AText: string): string;
begin
  Result := AText;
  if (Length(Result) >= 2) and (Result[1] = '''') and (Result[Length(Result)] = '''') then
  begin
    Result := Copy(Result, 2, Length(Result) - 2).Replace('''''', '''');
  end;
end;

/// <summary>Formular aus einem Kommentar: "{frmKunde}" → frmKunde, "{dmDaten: TDataModule}" → dmDaten und
/// TDataModule; Zeilenkommentare ergeben nichts.</summary>
procedure ReadFormComment(const AText: string; var AEntry: TPackageEntry);
var
  mInner: string;
  mColon: Integer;
begin
  mInner := '';
  if AText.StartsWith('{') then
  begin
    mInner := Copy(AText, 2, Length(AText) - 2);
  end
  else if AText.StartsWith('(*') then
  begin
    mInner := Copy(AText, 3, Length(AText) - 4);
  end;
  mColon := Pos(':', mInner);
  if mColon > 0 then
  begin
    AEntry.FormClass := Trim(Copy(mInner, mColon + 1, MaxInt));
    mInner := Copy(mInner, 1, mColon - 1);
  end;
  AEntry.Form := Trim(mInner);
end;

type
  /// <summary>Eintrag, der in ReadList gerade gelesen wird.</summary>
  TListState = record
    Entry: TPackageEntry;
    First: Integer;
    Last: Integer;
    AfterIn: Boolean;
  end;

procedure ResetEntry(var AState: TListState);
begin
  AState.Entry := Default(TPackageEntry);
  AState.First := -1;
  AState.AfterIn := False;
end;

procedure FlushEntry(const ATokens: TArray<TPascalToken>; var AState: TListState;
  var AEntries: TArray<TPackageEntry>);
begin
  if AState.Entry.Name <> '' then
  begin
    AState.Entry.Range := TTextRange.Create(ATokens[AState.First].StartPos, ATokens[AState.Last].EndPos);
    AEntries := AEntries + [AState.Entry];
  end;
  ResetEntry(AState);
end;

/// <summary>Nimmt das Token AIndex in den Eintrag auf; False bei einem unerwarteten Wort (z. B. "end"): Die Liste
/// ist dann unvollständig.</summary>
function TakeListToken(const ATokens: TArray<TPascalToken>; AIndex: Integer; var AState: TListState): Boolean;
var
  mToken: TPascalToken;
begin
  Result := True;
  mToken := ATokens[AIndex];
  if mToken.IsKeyword('in') then
  begin
    AState.AfterIn := True;
  end
  else if AState.AfterIn then
  begin
    if mToken.Kind = TPascalTokenKind.StringLiteral then
    begin
      AState.Entry.Path := Unquote(mToken.Text);
      AState.Entry.PathRange := TTextRange.Create(mToken.StartPos, mToken.EndPos);
    end
    else if (mToken.Kind = TPascalTokenKind.Comment) and (AState.Entry.Form = '') then
    begin
      ReadFormComment(mToken.Text, AState.Entry);
      if AState.Entry.Form <> '' then
      begin
        AState.Entry.FormRange := TTextRange.Create(mToken.StartPos, mToken.EndPos);
      end;
    end;
  end
  else if (mToken.Kind = TPascalTokenKind.Identifier) or mToken.IsSymbol('.') then
  begin
    if AState.First < 0 then
    begin
      AState.First := AIndex;
    end;
    AState.Last := AIndex;
    AState.Entry.Name := AState.Entry.Name + mToken.Text;
  end
  else
  begin
    Result := IsTrivia(mToken);
  end;
end;

/// <summary>Liest eine Liste ab dem Token hinter requires/contains bis zum Semikolon; liefert dessen Index.</summary>
function ReadList(const ATokens: TArray<TPascalToken>; AIndex: Integer; var AEntries: TArray<TPackageEntry>): Integer;
var
  mState: TListState;
begin
  ResetEntry(mState);
  mState.Last := -1;
  Result := AIndex;
  while Result <= High(ATokens) do
  begin
    if ATokens[Result].IsSymbol(';') then
    begin
      FlushEntry(ATokens, mState, AEntries);
      Exit;
    end;
    if ATokens[Result].IsSymbol(',') then
    begin
      FlushEntry(ATokens, mState, AEntries);
    end
    else if not TakeListToken(ATokens, Result, mState) then
    begin
      Break;
    end;
    Inc(Result);
  end;
  FlushEntry(ATokens, mState, AEntries);
  Result := -1;
end;

{ TPackageSource }

function TPackageSource.ContainsIndex(const AName: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(Contains) do
  begin
    if SameText(Contains[mIndex].Name, AName) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function TPackageSource.RequiresPackage(const AName: string): Boolean;
var
  mEntry: TPackageEntry;
begin
  for mEntry in Requires do
  begin
    if SameText(mEntry.Name, AName) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TPackageSource.ProjectEntries: TArray<TPackageEntry>;
begin
  Result := Uses_;
  if IsPackage then
  begin
    Result := Contains;
  end;
end;

{ TPackageReader }

/// <summary>Liest die Anweisung ab AIndex (hinter einem Semikolon): requires oder contains. Liefert den Index des
/// nächsten Semikolons oder -1, wenn die Liste nicht endet.</summary>
function ReadSection(const ATokens: TArray<TPascalToken>; AIndex: Integer; var ASource: TPackageSource): Integer;
begin
  Result := AIndex;
  if ASource.IsProgram then
  begin
    if IsWord(ATokens[AIndex], 'uses') then
    begin
      Result := ReadList(ATokens, AIndex + 1, ASource.Uses_);
      if Result >= 0 then
      begin
        ASource.HasUses := True;
        ASource.UsesEnd := ATokens[Result].StartPos;
      end;
    end;
  end
  else if IsWord(ATokens[AIndex], 'requires') then
  begin
    Result := ReadList(ATokens, AIndex + 1, ASource.Requires);
  end
  else if IsWord(ATokens[AIndex], 'contains') then
  begin
    Result := ReadList(ATokens, AIndex + 1, ASource.Contains);
    if Result >= 0 then
    begin
      ASource.HasContains := True;
      ASource.ContainsEnd := ATokens[Result].StartPos;
    end;
  end;
end;

{ TPackageReader }

class function TPackageReader.Read(const AText: string): TPackageSource;
var
  mTokens: TArray<TPascalToken>;
  mIndex: Integer;
begin
  Result := Default(TPackageSource);
  mTokens := TPascalLexer.Tokenize(AText);
  mIndex := NextCode(mTokens, 0);
  if mIndex > High(mTokens) then
  begin
    Exit;
  end;
  Result.IsPackage := IsWord(mTokens[mIndex], 'package');
  Result.IsProgram := IsWord(mTokens[mIndex], 'program') or IsWord(mTokens[mIndex], 'library');
  if not Result.IsPackage and not Result.IsProgram then
  begin
    Exit;
  end;
  mIndex := NextCode(mTokens, mIndex + 1);
  while (mIndex <= High(mTokens)) and not mTokens[mIndex].IsSymbol(';') do
  begin
    if (mTokens[mIndex].Kind = TPascalTokenKind.Identifier) or mTokens[mIndex].IsSymbol('.') then
    begin
      if Result.Name = '' then
      begin
        Result.NameRange.StartPos := mTokens[mIndex].StartPos;
      end;
      Result.Name := Result.Name + mTokens[mIndex].Text;
      Result.NameRange.EndPos := mTokens[mIndex].EndPos;
    end;
    mIndex := NextCode(mTokens, mIndex + 1);
  end;
  // requires und contains nur am Anweisungsanfang: nach einem Semikolon.
  while (mIndex >= 0) and (mIndex <= High(mTokens)) do
  begin
    if mTokens[mIndex].IsSymbol(';') then
    begin
      mIndex := NextCode(mTokens, mIndex + 1);
      if mIndex <= High(mTokens) then
      begin
        mIndex := ReadSection(mTokens, mIndex, Result);
      end;
    end
    else
    begin
      Inc(mIndex);
    end;
  end;
end;

class function TPackageReader.ContainsInsertion(const AName, APath, ALineBreak: string): string;
begin
  Result := ',' + ALineBreak + '  ' + AName;
  if APath <> '' then
  begin
    Result := Result + ' in ''' + APath.Replace('''', '''''') + '''';
  end;
end;

end.
