/// <summary>Sichere Korrekturen für Compilermeldungen über alle Dateien: Argumente und Antwort von
/// atlas.server.fixCompilerMessages.</summary>
/// <remarks>
/// Sichere Korrekturen für Compilermeldungen über alle Dateien (#2631), die reinen Teile des Plugins: die Meldungen
/// des letzten Builds als Argumente von atlas.server.fixCompilerMessages und die Liste der Meldungen mit sicherer
/// Korrektur aus der Antwort (die Glühbirne in der Meldungsliste). Der Server entscheidet, was „sicher“ heißt (genau
/// eine Korrektur ohne Wahl); Vorschau und Anwenden sind die der Sammelkorrektur (#1352).
/// </remarks>
unit Atlas.Plugin.Problems.CompilerFixes;

interface

uses
  Atlas.Plugin.Problems.Contract;

type
  TAtlasCompilerFixes = class
  public const
    /// <summary>Befehl des Servers (Lsp.Adapters.CompilerBulkFix).</summary>
    cCommand = 'atlas.server.fixCompilerMessages';
    /// <summary>Marke vor dem Meldungstext einer Meldung mit sicherer Korrektur (Glühbirne).</summary>
    cBulb = #$D83D#$DCA1;
  public
    /// <summary>Compilermeldungen mit Nummer unter AFindings (Quelle dcc oder Error Insight der IDE).</summary>
    class function Messages(const AFindings: TArray<TAtlasFinding>): TArray<TAtlasFinding>; static;
    /// <summary>Argumente von atlas.server.fixCompilerMessages für die Compilermeldungen unter AFindings; AScan
    /// fragt nur nach der Liste der Meldungen mit sicherer Korrektur; ALanguage "de" oder "en" ('' = Sprache des
    /// Servers).</summary>
    class function ArgumentsJson(const AFindings: TArray<TAtlasFinding>; AScan: Boolean;
      const ALanguage: string): string; static;
    /// <summary>Sprache der Oberfläche für Anfragen an den Server: "de" oder "en".</summary>
    class function LanguageCode: string; static;
    /// <summary>Schlüssel einer Meldung: Datei (Groß-/Kleinschreibung und Trenner ohne Wirkung), Zeile ab 1, Nummer.
    /// </summary>
    class function KeyOf(const AFileName: string; ALine: Integer; const ACode: string): string; static;
    /// <summary>Schlüssel (KeyOf) aller Meldungen mit sicherer Korrektur in der Antwort des Servers; leer bei
    /// einer Antwort, die nicht passt.</summary>
    class function SafeKeys(const AAnswerJson: string): TArray<string>; static;
    /// <summary>Hat der Befund (Compilermeldung) eine sichere Korrektur laut ASafeKeys?</summary>
    class function IsSafe(const AFinding: TAtlasFinding; const ASafeKeys: TArray<string>): Boolean; static;
    /// <summary>Wie viele der Befunde AFindings haben eine sichere Korrektur?</summary>
    class function SafeCount(const AFindings: TArray<TAtlasFinding>; const ASafeKeys: TArray<string>): Integer;
      static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Problems.Explanation;

{ TAtlasCompilerFixes }

class function TAtlasCompilerFixes.Messages(const AFindings: TArray<TAtlasFinding>): TArray<TAtlasFinding>;
var
  mFinding: TAtlasFinding;
begin
  Result := nil;
  for mFinding in AFindings do
  begin
    if TAtlasRuleExplanation.MessageCode(mFinding.Problem) <> '' then
    begin
      Result := Result + [mFinding];
    end;
  end;
end;

class function TAtlasCompilerFixes.ArgumentsJson(const AFindings: TArray<TAtlasFinding>; AScan: Boolean;
  const ALanguage: string): string;
var
  mArguments: TJSONArray;
  mOptions, mMessage: TJSONObject;
  mMessages: TJSONArray;
  mFinding: TAtlasFinding;
begin
  mArguments := TJSONArray.Create;
  try
    mOptions := TJSONObject.Create;
    mArguments.AddElement(mOptions);
    mMessages := TJSONArray.Create;
    mOptions.AddPair('messages', mMessages);
    for mFinding in Messages(AFindings) do
    begin
      mMessage := TJSONObject.Create;
      mMessages.AddElement(mMessage);
      mMessage.AddPair('code', TAtlasRuleExplanation.MessageCode(mFinding.Problem));
      mMessage.AddPair('message', mFinding.Problem.Message);
      mMessage.AddPair('file', mFinding.FileName);
      mMessage.AddPair('line', TJSONNumber.Create(mFinding.Problem.StartLine + 1));
      mMessage.AddPair('column', TJSONNumber.Create(mFinding.Problem.StartCharacter + 1));
    end;
    mOptions.AddPair('scan', TJSONBool.Create(AScan));
    if ALanguage <> '' then
    begin
      mOptions.AddPair('language', ALanguage);
    end;
    Result := mArguments.ToJSON;
  finally
    mArguments.Free;
  end;
end;

class function TAtlasCompilerFixes.LanguageCode: string;
begin
  Result := 'de';
  if TAtlasStrings.Language = TAtlasLanguage.English then
  begin
    Result := 'en';
  end;
end;

class function TAtlasCompilerFixes.KeyOf(const AFileName: string; ALine: Integer; const ACode: string): string;
begin
  Result := TPathKeys.KeyOf(AFileName) + '|' + IntToStr(ALine) + '|' + UpperCase(ACode);
end;

class function TAtlasCompilerFixes.SafeKeys(const AAnswerJson: string): TArray<string>;
var
  mAnswer: TJSONObject;
  mSafe: TJSONValue;
  mItem: TJSONValue;
  mObject: TJSONObject;
begin
  Result := nil;
  mAnswer := TJsonRead.ParseObject(AAnswerJson);
  if mAnswer = nil then
  begin
    Exit;
  end;
  try
    mSafe := TJsonRead.Value(mAnswer, 'safe');
    if not (mSafe is TJSONArray) then
    begin
      Exit;
    end;
    for mItem in TJSONArray(mSafe) do
    begin
      mObject := TJsonRead.AsObject(mItem);
      if mObject <> nil then
      begin
        Result := Result + [KeyOf(TJsonRead.Text(mObject, 'file'), TJsonRead.Int(mObject, 'line'),
          TJsonRead.Text(mObject, 'code'))];
      end;
    end;
  finally
    mAnswer.Free;
  end;
end;

class function TAtlasCompilerFixes.IsSafe(const AFinding: TAtlasFinding; const ASafeKeys: TArray<string>): Boolean;
var
  mKey, mSafe: string;
begin
  Result := False;
  if ASafeKeys = nil then
  begin
    Exit;
  end;
  mKey := KeyOf(AFinding.FileName, AFinding.Problem.StartLine + 1,
    TAtlasRuleExplanation.MessageCode(AFinding.Problem));
  for mSafe in ASafeKeys do
  begin
    if mSafe = mKey then
    begin
      Exit(True);
    end;
  end;
end;

class function TAtlasCompilerFixes.SafeCount(const AFindings: TArray<TAtlasFinding>;
  const ASafeKeys: TArray<string>): Integer;
var
  mFinding: TAtlasFinding;
begin
  Result := 0;
  for mFinding in AFindings do
  begin
    if IsSafe(mFinding, ASafeKeys) then
    begin
      Inc(Result);
    end;
  end;
end;

end.
