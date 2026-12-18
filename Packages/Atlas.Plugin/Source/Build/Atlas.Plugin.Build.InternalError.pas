/// <summary>Interne Compilerfehler erkennen und die Schritte, die helfen, in sinnvoller Reihenfolge anbieten.</summary>
/// <remarks>
/// Interne Compilerfehler (#566) ohne VCL und Open Tools API: Erkennung in den Meldungen des Compilers (Code F2084,
/// „Internal error“/„Interner Fehler“, „Out of memory“), Reihenfolge der Schritte, die helfen (DCUs der Unit und ihrer
/// abhängigen Units löschen, sauber neu bauen, IDE neu starten), Auswahl der zu löschenden .dcu-Dateien und der Text
/// des Fehlerberichts für Embarcadero. Ein interner Fehler hat keine Ursache im Quelltext, darum sucht die Erkennung
/// nur nach der Meldung und nie nach einer Stelle im Code.
/// </remarks>
unit Atlas.Plugin.Build.InternalError;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.Contract.InternalError;

type
  TAtlasInternalErrors = class
  public
    /// <summary>Erste Meldung eines internen Compilerfehlers (Fehler oder fatal); False ohne.</summary>
    class function Find(const AMessages: TArray<TAtlasCompilerMessage>;
      out AError: TAtlasInternalError): Boolean; static;
    /// <summary>Ist AMessage ein interner Compilerfehler?</summary>
    class function IsInternal(const AMessage: TAtlasCompilerMessage; out AKind: TAtlasInternalErrorKind): Boolean;
      static;
    /// <summary>Name der Unit aus dem Dateinamen: ohne Ordner (/ und \) und ohne die letzte Endung.</summary>
    class function UnitOf(const AFileName: string): string; static;
    /// <summary>Die Schritte in der Reihenfolge, in der sie angeboten werden: der zuletzt erfolgreiche zuerst, sonst
    /// die Vorgabe.</summary>
    class function Steps(AHasLast: Boolean; ALast: TAtlasFixStep): TArray<TAtlasFixStep>; static;
    /// <summary>Schlüssel eines Schritts für die gespeicherte Datei.</summary>
    class function StepKey(AStep: TAtlasFixStep): string; static;
    /// <summary>Schritt zum Schlüssel AKey; False, wenn der Schlüssel unbekannt ist.</summary>
    class function TryStep(const AKey: string; out AStep: TAtlasFixStep): Boolean; static;
    /// <summary>Die Units, deren .dcu fallen: AUnit und ihre abhängigen Units, je Name einmal (ohne Beachtung der
    /// Groß-/Kleinschreibung); AUnit zuerst.</summary>
    class function UnitNames(const AUnit: string; const ADependents: TArray<string>): TArray<string>; static;
    /// <summary>Aus ADcuFiles (Pfade) genau die .dcu-Dateien, deren Name einer Unit aus AUnits entspricht; nie eine
    /// Datei, deren Name nur mit einem Unit-Namen beginnt.</summary>
    class function DcuFiles(const AUnits, ADcuFiles: TArray<string>): TArray<string>; static;
    /// <summary>Ausgabeordner der .dcu (Wert von DCC_DcuOutput) mit eingesetzter Plattform und Konfiguration, als
    /// absoluter Pfad mit \; '' bei leerem Wert oder unbekannter Variable.</summary>
    class function DcuFolder(const AValue, AProjectDir, APlatform, AConfiguration: string): string; static;
    /// <summary>Text des Fehlerberichts (Englisch, für Embarcadero): Meldung, Compilerversion, Unit, Projekt; ohne
    /// Quelltext und ohne Ordnernamen.</summary>
    class function Report(const AError: TAtlasInternalError; const ACompiler, AProjectFile, AConfiguration,
      APlatform: string): string; static;
    /// <summary>Name des Ordners für den Fehlerbericht: InternalError-Unit-Datum-Uhrzeit.</summary>
    class function ReportFolder(const AUnit: string; ANow: TDateTime): string; static;
    /// <summary>Batchdatei, die wartet, bis der Prozess APid der IDE beendet ist, und dann AIdeExe mit AProject
    /// startet.</summary>
    class function RestartScript(APid: Cardinal; const AIdeExe, AProject: string): string; static;
  end;

implementation

const
  cInternalCode = 'F2084';
  cDriveColonPos = 2;
  cDriveSlashPos = 3;
  cDcuExtension = '.dcu';
  cDcuExtensionLength = 4;
  cNoCode = '-';
  cCrLf = #13#10;
  cReportHeader = 'Internal compiler error';
  cReportMessage = 'Message: ';
  cReportCode = 'Code: ';
  cReportUnit = 'Unit: ';
  cReportCompiler = 'Compiler: ';
  cReportProject = 'Project: ';
  cReportConfiguration = 'Configuration: ';
  cReportPlatform = 'Platform: ';
  cReportNote = 'The project file (project options) is in this folder. The source code is not included: add the unit ' +
    'and the files it uses only if you want to.';
  cFolderProject = 'project';
  cFolderPrefix = 'InternalError-';
  cFolderTime = 'yyyymmdd-hhnnss';
  cRestartHead = '@echo off' + cCrLf + 'chcp 65001 >nul' + cCrLf + 'set /a n=0' + cCrLf + ':wait' + cCrLf;
  cRestartWait = 'if errorlevel 1 goto start' + cCrLf + 'set /a n+=1' + cCrLf + 'if %n% gtr 180 goto done' + cCrLf +
    'ping -n 2 127.0.0.1 >nul' + cCrLf + 'goto wait' + cCrLf + ':start' + cCrLf;
  cTaskPrefix = 'tasklist /fi "PID eq ';
  cTaskMiddle = '" /fo csv /nh | find """';
  cTaskTail = '""" >nul';
  cStartPrefix = 'start "" "';
  cQuoteSep = '" "';
  cQuote = '"';
  cRestartTail = ':done' + cCrLf + 'del "%~f0"' + cCrLf;

  cInternalTexts: array[0..1] of string = ('internal error', 'interner fehler'); // german-ok Meldung des Compilers
  cMemoryTexts: array[0..4] of string = (
    'out of memory',
    'nicht genügend speicher', // german-ok Meldung des Compilers
    'zu wenig speicher', // german-ok Meldung des Compilers
    'nicht genügend arbeitsspeicher', // german-ok Meldung des Compilers
    'zu wenig arbeitsspeicher'); // german-ok Meldung des Compilers

function ContainsAny(const AText: string; const APhrases: array of string): Boolean;
var
  mPhrase: string;
begin
  Result := False;
  for mPhrase in APhrases do
  begin
    Result := Result or (Pos(mPhrase, AText) > 0);
  end;
end;

function BaseName(const AFileName: string): string;
var
  mIndex: Integer;
begin
  Result := AFileName;
  for mIndex := Length(AFileName) downto 1 do
  begin
    if (AFileName[mIndex] = '\') or (AFileName[mIndex] = '/') then
    begin
      Result := Copy(AFileName, mIndex + 1, Length(AFileName));
      Exit;
    end;
  end;
end;

function WithoutExtension(const AName: string): string;
var
  mIndex: Integer;
begin
  Result := AName;
  for mIndex := Length(AName) downto 1 do
  begin
    if AName[mIndex] = '.' then
    begin
      Result := Copy(AName, 1, mIndex - 1);
      Exit;
    end;
  end;
end;

function Backslashes(const AText: string): string;
var
  mIndex: Integer;
begin
  Result := AText;
  for mIndex := 1 to Length(Result) do
  begin
    if Result[mIndex] = '/' then
    begin
      Result[mIndex] := '\';
    end;
  end;
end;

function ReplaceText(const AText, AFrom, ATo: string): string;
begin
  Result := StringReplace(AText, AFrom, ATo, [rfReplaceAll, rfIgnoreCase]);
end;

function IsAbsolute(const APath: string): Boolean;
begin
  Result := (Copy(APath, 1, 2) = '\\') or ((Length(APath) >= cDriveSlashPos) and (APath[cDriveColonPos] = ':') and
    (APath[cDriveSlashPos] = '\'));
end;

function BatchText(const AText: string): string;
begin
  // In einer Batchdatei verdoppelt sich %; ein Anführungszeichen hat in einem Pfad nichts verloren.
  Result := ReplaceText(ReplaceText(AText, '"', ''), '%', '%%');
end;

{ TAtlasInternalErrors }

class function TAtlasInternalErrors.IsInternal(const AMessage: TAtlasCompilerMessage;
  out AKind: TAtlasInternalErrorKind): Boolean;
var
  mText: string;
begin
  AKind := TAtlasInternalErrorKind.Internal;
  Result := False;
  if (AMessage.Severity <> TAtlasCompilerSeverity.Error) and (AMessage.Severity <> TAtlasCompilerSeverity.Fatal) then
  begin
    Exit;
  end;
  mText := AnsiLowerCase(AMessage.Text);
  if SameText(AMessage.Code, cInternalCode) or ContainsAny(mText, cInternalTexts) then
  begin
    Result := True;
  end
  else if ContainsAny(mText, cMemoryTexts) then
  begin
    AKind := TAtlasInternalErrorKind.OutOfMemory;
    Result := True;
  end;
end;

class function TAtlasInternalErrors.Find(const AMessages: TArray<TAtlasCompilerMessage>;
  out AError: TAtlasInternalError): Boolean;
var
  mMessage: TAtlasCompilerMessage;
  mKind: TAtlasInternalErrorKind;
begin
  AError := Default(TAtlasInternalError);
  Result := False;
  for mMessage in AMessages do
  begin
    if IsInternal(mMessage, mKind) then
    begin
      AError.Kind := mKind;
      AError.Code := mMessage.Code;
      AError.Text := mMessage.Text;
      AError.FileName := mMessage.FileName;
      AError.UnitName := UnitOf(mMessage.FileName);
      Result := True;
      Exit;
    end;
  end;
end;

class function TAtlasInternalErrors.UnitOf(const AFileName: string): string;
begin
  Result := WithoutExtension(BaseName(AFileName));
end;

class function TAtlasInternalErrors.Steps(AHasLast: Boolean; ALast: TAtlasFixStep): TArray<TAtlasFixStep>;
var
  mStep: TAtlasFixStep;
begin
  Result := nil;
  if AHasLast then
  begin
    Result := Result + [ALast];
  end;
  for mStep := Low(TAtlasFixStep) to High(TAtlasFixStep) do
  begin
    if not AHasLast or (mStep <> ALast) then
    begin
      Result := Result + [mStep];
    end;
  end;
end;

class function TAtlasInternalErrors.StepKey(AStep: TAtlasFixStep): string;
const
  cKeys: array[TAtlasFixStep] of string = ('delete-dcus', 'clean-build', 'restart-ide');
begin
  Result := cKeys[AStep];
end;

class function TAtlasInternalErrors.TryStep(const AKey: string; out AStep: TAtlasFixStep): Boolean;
var
  mStep: TAtlasFixStep;
begin
  AStep := TAtlasFixStep.DeleteDcus;
  Result := False;
  for mStep := Low(TAtlasFixStep) to High(TAtlasFixStep) do
  begin
    if SameText(StepKey(mStep), AKey) then
    begin
      AStep := mStep;
      Result := True;
      Exit;
    end;
  end;
end;

class function TAtlasInternalErrors.UnitNames(const AUnit: string;
  const ADependents: TArray<string>): TArray<string>;

  procedure Add(const AName: string);
  var
    mKnown: string;
  begin
    if AName = '' then
    begin
      Exit;
    end;
    for mKnown in Result do
    begin
      if SameText(mKnown, AName) then
      begin
        Exit;
      end;
    end;
    Result := Result + [AName];
  end;

var
  mName: string;
begin
  Result := nil;
  Add(AUnit);
  for mName in ADependents do
  begin
    Add(mName);
  end;
end;

class function TAtlasInternalErrors.DcuFiles(const AUnits, ADcuFiles: TArray<string>): TArray<string>;
var
  mFile, mName: string;
  mBase: string;
begin
  Result := nil;
  for mFile in ADcuFiles do
  begin
    mBase := BaseName(mFile);
    if not SameText(Copy(mBase, Length(mBase) - cDcuExtensionLength + 1, cDcuExtensionLength), cDcuExtension) then
    begin
      Continue;
    end;
    mBase := WithoutExtension(mBase);
    for mName in AUnits do
    begin
      if SameText(mName, mBase) then
      begin
        Result := Result + [mFile];
        Break;
      end;
    end;
  end;
end;

class function TAtlasInternalErrors.DcuFolder(const AValue, AProjectDir, APlatform,
  AConfiguration: string): string;
var
  mDir: string;
begin
  Result := Trim(Backslashes(AValue));
  if Result = '' then
  begin
    Exit;
  end;
  mDir := Backslashes(AProjectDir);
  while (mDir <> '') and (mDir[Length(mDir)] = '\') do
  begin
    Delete(mDir, Length(mDir), 1);
  end;
  Result := ReplaceText(Result, '$(Platform)', APlatform);
  Result := ReplaceText(Result, '$(Config)', AConfiguration);
  Result := ReplaceText(Result, '$(ProjectDir)', mDir + '\');
  Result := ReplaceText(Result, '$(MSBuildProjectDirectory)', mDir);
  if Pos('$(', Result) > 0 then
  begin
    Result := '';
    Exit;
  end;
  if not IsAbsolute(Result) then
  begin
    Result := mDir + '\' + Result;
  end;
  while Pos('\.\', Result) > 0 do
  begin
    Result := ReplaceText(Result, '\.\', '\');
  end;
  while (Result <> '') and (Result[Length(Result)] = '\') do
  begin
    Delete(Result, Length(Result), 1);
  end;
end;

class function TAtlasInternalErrors.Report(const AError: TAtlasInternalError; const ACompiler, AProjectFile,
  AConfiguration, APlatform: string): string;
var
  mCode: string;
begin
  mCode := AError.Code;
  if mCode = '' then
  begin
    mCode := cNoCode;
  end;
  Result :=
    cReportHeader + cCrLf +
    cReportMessage + AError.Text + cCrLf +
    cReportCode + mCode + cCrLf +
    cReportUnit + BaseName(AError.FileName) + cCrLf +
    cReportCompiler + ACompiler + cCrLf +
    cReportProject + BaseName(AProjectFile) + cCrLf +
    cReportConfiguration + AConfiguration + cCrLf +
    cReportPlatform + APlatform + cCrLf + cCrLf +
    cReportNote + cCrLf;
end;

class function TAtlasInternalErrors.ReportFolder(const AUnit: string; ANow: TDateTime): string;
var
  mUnit: string;
begin
  mUnit := AUnit;
  if mUnit = '' then
  begin
    mUnit := cFolderProject;
  end;
  Result := cFolderPrefix + mUnit + '-' + FormatDateTime(cFolderTime, ANow, TFormatSettings.Invariant);
end;

class function TAtlasInternalErrors.RestartScript(APid: Cardinal; const AIdeExe, AProject: string): string;
var
  mPid: string;
begin
  mPid := IntToStr(APid);
  Result := cRestartHead +
    cTaskPrefix + mPid + cTaskMiddle + mPid + cTaskTail + cCrLf +
    cRestartWait +
    cStartPrefix + BatchText(AIdeExe) + cQuoteSep + BatchText(AProject) + cQuote + cCrLf +
    cRestartTail;
end;

end.
