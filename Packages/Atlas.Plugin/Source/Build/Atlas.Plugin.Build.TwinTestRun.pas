/// <summary>Bau-Zwilling: Testprojekte auswählen und einen Testlauf als Zeile des Ergebnisses zeigen.</summary>
/// <remarks>
/// Bau-Zwilling (#2303), Tests nach dem Bau, ohne VCL, Open Tools API und Prozesse:
/// - Selected vergleicht den Namen eines Projekts mit der Einstellung build.twin.tests.
/// - RowOf macht aus dem Bericht des Testprogramms eine Zeile wie bei einem gebauten Projekt; jeder rote Test wird eine
///   Meldung, die auf seine Methode zeigt (Unit aus den Einträgen der Projektdatei).
/// </remarks>
unit Atlas.Plugin.Build.TwinTestRun;

interface

uses
  Atlas.Text.TestResults,
  Atlas.Plugin.Build.Contract.Matrix;

type
  /// <summary>Auswahl der Testprojekte und Zeile eines Testlaufs.</summary>
  TAtlasTwinTestRun = class
  public
    /// <summary>Nennt ASetting das Projekt AProjectFile? Einträge sind Projektnamen ohne Endung, auch mit * als
    /// Platzhalter, getrennt durch Komma, Semikolon oder Zeilenumbruch.</summary>
    class function Selected(const ASetting, AProjectFile: string): Boolean; static;
    /// <summary>Zeile (ab 1), in der die Methode AMethod der Klasse AFixture umgesetzt ist; 0, wenn sie in ASource
    /// fehlt.</summary>
    class function MethodLine(const ASource, AFixture, AMethod: string): Integer; static;
    /// <summary>Zeile für den Testlauf AResult des Programms, das die Zeile ABuilt gebaut hat. Ohne lesbaren Bericht
    /// mit AResult.Error als Grund.</summary>
    class function RowOf(const ABuilt: TAtlasMatrixRow; const AResult: TTestRunResult): TAtlasMatrixRow; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Text.Chars,
  Atlas.Text.DUnitX.CommandLine,
  Atlas.Text.Files,
  Atlas.Text.Lines,
  Atlas.Text.Names,
  Atlas.Text.Wildcards,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Files.TextFile;

/// <summary>Datei der Unit AUnitName laut den Einträgen der Projektdatei AProjectFile; '' ohne Eintrag.</summary>
function UnitFile(const AProjectFile, AUnitName: string): string;
var
  mPart, mPath: string;
begin
  Result := '';
  if AUnitName = '' then
  begin
    Exit;
  end;
  for mPart in TTextFiles.ReadQuietly(AProjectFile).Split(['"']) do
  begin
    mPath := mPart.Replace('\', PathDelim);
    if SameText(ExtractFileName(mPath), AUnitName + '.pas') then
    begin
      Result := ExpandFileName(ExtractFilePath(AProjectFile) + mPath);
      Exit;
    end;
  end;
end;

/// <summary>Zeile der Methode des Tests ACase in seiner Unit AFileName; 0, wenn sie dort fehlt oder die Datei nicht
/// lesbar ist.</summary>
function PlaceOf(const ACase: TTestCaseResult; const AFileName: string): Integer;
var
  mBytes: TBytes;
begin
  Result := 0;
  // Nicht TTextFiles: Das liest nur UTF-8, und eine Unit in ANSI mit einem Umlaut käme unter Delphi leer zurück.
  if TAtlasTextFile.TryReadAllBytes(AFileName, mBytes) then
  begin
    Result := TAtlasTwinTestRun.MethodLine(TAtlasTextFile.Decode(mBytes).Text, ACase.Fixture, ACase.Method);
  end;
end;

/// <summary>Meldung für den roten Test ACase aus der Projektdatei AProjectFile.</summary>
function MessageOf(const ACase: TTestCaseResult; const AProjectFile: string): TAtlasCompilerMessage;
var
  mText: string;
begin
  Result := Default(TAtlasCompilerMessage);
  Result.Severity := TAtlasCompilerSeverity.Error;
  Result.Text := TDUnitXCommandLine.Caption(ACase.Fixture, ACase.Method, ACase.CaseName);
  mText := TTextLines.CollapseSpace(ACase.Message);
  if mText <> '' then
  begin
    Result.Text := Result.Text + ': ' + mText;
  end;
  Result.FileName := UnitFile(AProjectFile, ACase.UnitName);
  if Result.FileName <> '' then
  begin
    Result.Line := PlaceOf(ACase, Result.FileName);
  end;
end;

{ TAtlasTwinTestRun }

class function TAtlasTwinTestRun.Selected(const ASetting, AProjectFile: string): Boolean;
var
  mName, mList, mPattern: string;
begin
  Result := False;
  mName := ChangeFileExt(ExtractFileName(AProjectFile), '');
  mList := ASetting.Replace(#13#10, ',').Replace(#13, ',').Replace(#10, ',').Replace(';', ',');
  for mPattern in TTextNames.SplitList(mList) do
  begin
    Result := Result or TTextWildcards.Match(mPattern, mName, True);
  end;
end;

class function TAtlasTwinTestRun.MethodLine(const ASource, AFixture, AMethod: string): Integer;
var
  mLines: TArray<string>;
  mWanted, mLine: string;
  mIndex: Integer;
begin
  Result := 0;
  mWanted := AFixture + '.' + AMethod;
  mLines := TTextLines.SplitLines(ASource);
  for mIndex := 0 to High(mLines) do
  begin
    mLine := TTextLines.CollapseSpace(mLines[mIndex]);
    if (StartsText('procedure ' + mWanted, mLine) or StartsText('function ' + mWanted, mLine)) and
      not TTextChars.IsIdentChar(TTextChars.CharAt(mLine, mLine.IndexOf(' ') + Length(mWanted) + 2)) then
    begin
      Result := mIndex + 1;
      Exit;
    end;
  end;
end;

class function TAtlasTwinTestRun.RowOf(const ABuilt: TAtlasMatrixRow; const AResult: TTestRunResult): TAtlasMatrixRow;
var
  mFailures: TArray<TTestCaseResult>;
  mIndex: Integer;
begin
  Result := Default(TAtlasMatrixRow);
  Result.Combo := ABuilt.Combo;
  Result.Output := ABuilt.Output;
  Result.IsTestRun := True;
  Result.DurationMs := AResult.DurationMs;
  Result.TestsPassed := AResult.Count(TTestOutcome.Passed);
  Result.TestsTotal := AResult.Total;
  if not AResult.Valid then
  begin
    Result.State := TAtlasMatrixState.NotBuilt;
    Result.Reason := AResult.Error;
    Exit;
  end;
  mFailures := AResult.Failures;
  Result.Errors := Integer(Length(mFailures));
  SetLength(Result.Messages, Length(mFailures));
  SetLength(Result.OnlyHere, Length(mFailures));
  for mIndex := 0 to High(mFailures) do
  begin
    Result.Messages[mIndex] := MessageOf(mFailures[mIndex], ABuilt.Combo.Project);
  end;
  Result.State := TAtlasMatrixState.Succeeded;
  if Result.Errors > 0 then
  begin
    Result.State := TAtlasMatrixState.Failed;
  end;
end;

end.
