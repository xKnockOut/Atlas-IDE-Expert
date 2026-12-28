/// <summary>Setzt Befehlszeilen für gestartete Programme zusammen; die einzige Stelle, die Argumente in
/// Anführungszeichen setzt (Server und Plugin).</summary>
/// <remarks>
/// Befehlszeilen für gestartete Programme (gemeinsam für Server und Plugin).
/// Einzige Stelle, die Argumente in Anführungszeichen setzt: Weichen Kopien
/// voneinander ab, kann ein Argument in zwei zerfallen oder ein fremdes
/// Anführungszeichen den Rest der Zeile übernehmen.
/// - Quote und Join nach den Regeln von CommandLineToArgvW (so lesen
///   Programme mit C-Laufzeit, git, svn, pwsh und dcc ihre Argumente):
///   Backslashes zählen nur vor einem Anführungszeichen, dort werden sie
///   verdoppelt, das Anführungszeichen selbst bekommt einen weiteren.
/// - QuoteForParamStr für Delphi-Programme (ParamStr): Backslashes haben dort
///   keine Sonderrolle, ein Anführungszeichen im Wert lässt sich nicht
///   verlässlich schreiben und fällt darum weg.
/// - TryJoinForCmd für Batchdateien (#4364): cmd.exe liest die Zeile vor der
///   Batchdatei selbst und deutet Zeichen, die CommandLineToArgvW nicht
///   kennt. Jedes Argument mit einem solchen Zeichen steht in
///   Anführungszeichen; was auch dort wirkt, wird abgelehnt.</remarks>
unit Atlas.Text.CommandLine;

interface

type
  TTextCommandLine = class
  public
    /// <summary>AArgument unverändert, wenn es weder leer ist noch Leerzeichen, Tabulator oder Anführungszeichen
    /// enthält; sonst in Anführungszeichen nach den Regeln von CommandLineToArgvW.</summary>
    class function Quote(const AArgument: string): string; static;
    /// <summary>AProgram und AArguments, jedes mit Quote, durch Leerzeichen getrennt (Befehlszeile für
    /// CreateProcess, das Programm als erstes Argument).</summary>
    class function Join(const AProgram: string; const AArguments: TArray<string>): string; static;
    /// <summary>AArguments mit Quote, durch Leerzeichen getrennt; '' ohne Argumente.</summary>
    class function JoinArguments(const AArguments: TArray<string>): string; static;
    /// <summary>Für Delphi-Programme: AArgument in Anführungszeichen, wenn es Leerzeichen oder Tabulatoren enthält,
    /// darin enthaltene Anführungszeichen fallen weg; sonst unverändert.</summary>
    class function QuoteForParamStr(const AArgument: string): string; static;
    /// <summary>AProgram (eine Batchdatei) und AArguments für den Teil nach cmd.exe /s /c. Das Programm steht immer in
    /// Anführungszeichen, ein Argument, sobald es ein Zeichen enthält, das cmd.exe deuten könnte; einfache Wörter
    /// bleiben ohne, weil Batchdateien sie so vergleichen (if "%1"=="release"). False, wenn sich ein Wort nicht
    /// schützen lässt (Anführungszeichen, %, Steuerzeichen): ARefused nennt es, ACommandLine ist ''.</summary>
    class function TryJoinForCmd(const AProgram: string; const AArguments: TArray<string>;
      out ACommandLine, ARefused: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils;

class function TTextCommandLine.Quote(const AArgument: string): string;
var
  mBuilder: TStringBuilder;
  mIndex, mSlashes: Integer;
begin
  if (AArgument <> '') and (AArgument.IndexOfAny([' ', #9, '"']) < 0) then
  begin
    Exit(AArgument);
  end;
  mBuilder := TStringBuilder.Create;
  try
    mBuilder.Append('"');
    mSlashes := 0;
    for mIndex := 1 to Length(AArgument) do
    begin
      if AArgument[mIndex] = '\' then
      begin
        Inc(mSlashes);
        Continue;
      end;
      // Backslashes vor einem Anführungszeichen verdoppeln, das Zeichen selbst maskieren.
      if AArgument[mIndex] = '"' then
      begin
        mBuilder.Append(StringOfChar('\', mSlashes * 2 + 1));
      end
      else
      begin
        mBuilder.Append(StringOfChar('\', mSlashes));
      end;
      mSlashes := 0;
      mBuilder.Append(AArgument[mIndex]);
    end;
    // Backslashes vor dem schließenden Anführungszeichen verdoppeln.
    mBuilder.Append(StringOfChar('\', mSlashes * 2)).Append('"');
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

class function TTextCommandLine.JoinArguments(const AArguments: TArray<string>): string;
var
  mBuilder: TStringBuilder;
  mIndex: Integer;
begin
  mBuilder := TStringBuilder.Create;
  try
    for mIndex := 0 to High(AArguments) do
    begin
      if mIndex > 0 then
      begin
        mBuilder.Append(' ');
      end;
      mBuilder.Append(Quote(AArguments[mIndex]));
    end;
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

class function TTextCommandLine.Join(const AProgram: string; const AArguments: TArray<string>): string;
begin
  Result := Quote(AProgram);
  if Length(AArguments) > 0 then
  begin
    Result := Result + ' ' + JoinArguments(AArguments);
  end;
end;

class function TTextCommandLine.QuoteForParamStr(const AArgument: string): string;
begin
  Result := AArgument;
  if (Pos(' ', AArgument) > 0) or (Pos(#9, AArgument) > 0) then
  begin
    Result := '"' + StringReplace(AArgument, '"', '', [rfReplaceAll]) + '"';
  end;
end;

/// <summary>Wirkt ein Zeichen von AWord für cmd.exe auch zwischen Anführungszeichen? Ein Anführungszeichen beendet den
/// Schutz, % setzt Variablen ein, Steuerzeichen (außer Tabulator) beenden oder kürzen die Zeile.</summary>
function IsRefusedByCmd(const AWord: string): Boolean;
var
  mChar: Char;
begin
  Result := False;
  for mChar in AWord do
  begin
    if (mChar = '"') or (mChar = '%') or ((mChar < ' ') and (mChar <> #9)) then
    begin
      Result := True;
    end;
  end;
end;

/// <summary>Enthält AWord nur Zeichen, die cmd.exe auch ohne Anführungszeichen wörtlich nimmt? Alles nicht Genannte
/// gilt als deutbar; Komma, Semikolon und = trennen für cmd.exe Argumente.</summary>
function IsPlainForCmd(const AWord: string): Boolean;
var
  mChar: Char;
begin
  Result := AWord <> '';
  for mChar in AWord do
  begin
    if not CharInSet(mChar, ['A'..'Z', 'a'..'z', '0'..'9', '#', '$', '*', '+', '-', '.', '/', ':', '?', '@', '\',
      '_']) then
    begin
      Result := False;
    end;
  end;
end;

/// <summary>AWord in Anführungszeichen. Backslashes am Ende werden verdoppelt: cmd.exe stört das nicht, und ein
/// Programm, dem die Batchdatei das Argument weitergibt (%*), liest sonst \" als Anführungszeichen im Wert.</summary>
function QuoteForCmd(const AWord: string): string;
var
  mSlashes: Integer;
begin
  mSlashes := 0;
  while (mSlashes < Length(AWord)) and (AWord[Length(AWord) - mSlashes] = '\') do
  begin
    Inc(mSlashes);
  end;
  Result := '"' + AWord + StringOfChar('\', mSlashes) + '"';
end;

class function TTextCommandLine.TryJoinForCmd(const AProgram: string; const AArguments: TArray<string>;
  out ACommandLine, ARefused: string): Boolean;
var
  mWords: TArray<string>;
  mIndex: Integer;
begin
  ACommandLine := '';
  ARefused := '';
  mWords := TArray<string>.Create(AProgram) + AArguments;
  for mIndex := 0 to High(mWords) do
  begin
    if IsRefusedByCmd(mWords[mIndex]) then
    begin
      ARefused := mWords[mIndex];
      Exit(False);
    end;
    if (mIndex = 0) or not IsPlainForCmd(mWords[mIndex]) then
    begin
      mWords[mIndex] := QuoteForCmd(mWords[mIndex]);
    end;
  end;
  ACommandLine := string.Join(' ', mWords);
  Result := True;
end;

end.
