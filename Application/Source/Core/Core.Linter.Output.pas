/// <summary>Ausgabe des Linter-Modus: Ergebnis nach --output oder stdout, Meldungen auf stderr.</summary>
/// <remarks>
/// Host-Rolle Core: Ausgabe des Linter-Modus (#95). Das Ergebnis geht nach --output oder auf stdout,
/// Meldungen zum Ablauf auf stderr; das Zeitprofil (#1356) in seine Datei oder auf stderr, anonym mit name#N
/// statt Unit-Namen (#1478), mit --log-names im Klartext; die erste Zeile bzw. "anonymized" sagt, welches.</remarks>
unit Core.Linter.Output;

interface

uses
  System.SysUtils,
  Atlas.Common.Diagnostics.CheckProfile,
  Core.CommandLine;

type
  TLinterOutput = class
  public
    /// <summary>Eine Zeile auf stderr.</summary>
    class procedure Error(const AText: string); static;
    /// <summary>Ergebnis nach --output (UTF-8 ohne BOM), sonst auf stdout.</summary>
    class procedure Write(const AOptions: TCommandLineOptions; const AText: string); static;
    /// <summary>Hinweise der Befehlszeile (AOptions.Warnings) auf stderr.</summary>
    class procedure Warnings(const AOptions: TCommandLineOptions); static;
    /// <summary>Schreibt AText als UTF-8 ohne BOM nach AFileName.</summary>
    class procedure SaveUtf8(const AFileName, AText: string); static;
    /// <summary>Hängt AText als UTF-8 ohne BOM an AFileName an; legt die Datei an, wenn sie fehlt. Ist sie nicht
    /// schreibbar (Ordner fehlt, von einem zweiten Lauf gesperrt), nur eine Meldung auf stderr: Die angehängte
    /// Zusammenfassung ist eine Zugabe, und der Lauf soll mit dem Exit-Code seiner Treffer enden.</summary>
    class procedure AppendUtf8(const AFileName, AText: string); static;
    /// <summary>Hängt ABytes an AFileName an, ohne den vorhandenen Inhalt neu zu schreiben; legt die Datei an, wenn sie
    /// fehlt. Ausnahme, wenn sie nicht schreibbar ist.</summary>
    class procedure AppendBytes(const AFileName: string; const ABytes: TBytes); static;
    /// <summary>--timings (#1356): Zeitprofil in die Datei (Markdown, mit .json als JSON) oder auf stderr.</summary>
    class procedure Timings(const AOptions: TCommandLineOptions; const ATimings: TCheckTimings); static;
    /// <summary>Text des Zeitprofils: JSON bei einer .json-Datei, sonst Markdown; ohne --log-names anonym.</summary>
    class function TimingsText(const AOptions: TCommandLineOptions; const ATimings: TCheckTimings): string; static;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.JSON,
  Atlas.Common.Documents.AtomicFile,
  Atlas.Text.Files,
  Atlas.Text.LogMarks,
  Atlas.Common.Diagnostics.Anonymizer,
  Framework.Server,
  Atlas.Common.Localization.Texts;

type
{$SCOPEDENUMS ON}
  TLinterOutputText = (Plain, Anonymous, NotAppended);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TLinterOutputText] of TAtlasText = (
    (De: '_Unit-Namen im Klartext (--log-names)._'; En: '_Unit names in plain text (--log-names)._'),
    (De: '_Unit-Namen anonymisiert (name#N); im Klartext mit --log-names._';
    En: '_Unit names anonymized (name#N); in plain text with --log-names._'),
    (De: '%s ist nicht schreibbar, Zusammenfassung entfällt: %s';
    En: '%s is not writable, no summary written: %s'));

procedure WriteBytes(const AStream: TStream; const ABytes: TBytes);
begin
  if Length(ABytes) > 0 then
  begin
    AStream.WriteBuffer(ABytes[0], Length(ABytes));
  end;
end;

procedure WriteText(const AStream: TStream; const AText: string);
begin
  WriteBytes(AStream, TEncoding.UTF8.GetBytes(AText));
end;

{ TLinterOutput }

class procedure TLinterOutput.Error(const AText: string);
var
  mStream: TStream;
begin
  mStream := TStdStreams.CreateError;
  try
    WriteText(mStream, AText + sLineBreak);
  finally
    mStream.Free;
  end;
end;

class procedure TLinterOutput.Write(const AOptions: TCommandLineOptions; const AText: string);
var
  mStream: TStream;
begin
  if AOptions.OutputFile <> '' then
  begin
    SaveUtf8(AOptions.OutputFile, AText);
    Exit;
  end;
  mStream := TStdStreams.CreateOutput;
  try
    WriteText(mStream, AText);
  finally
    mStream.Free;
  end;
end;

class procedure TLinterOutput.Warnings(const AOptions: TCommandLineOptions);
var
  mWarning: TCommandLineWarning;
begin
  for mWarning in AOptions.Warnings do
  begin
    Error(mWarning.Text);
  end;
end;

class procedure TLinterOutput.SaveUtf8(const AFileName, AText: string);
begin
  // Ohne BOM, atomar: Ein Abbruch hinterlässt keinen halben Bericht und keine halbe Baseline.
  TAtomicFile.WriteBytes(AFileName, TEncoding.UTF8.GetBytes(AText));
end;

class procedure TLinterOutput.AppendBytes(const AFileName: string; const ABytes: TBytes);
var
  mStream: TFileStream;
begin
  if FileExists(AFileName) then
  begin
    mStream := TFileStream.Create(AFileName, fmOpenReadWrite or fmShareDenyWrite);
  end
  else
  begin
    mStream := TFileStream.Create(AFileName, fmCreate);
  end;
  try
    mStream.Seek(0, soEnd);
    WriteBytes(mStream, ABytes);
  finally
    mStream.Free;
  end;
end;

class procedure TLinterOutput.AppendUtf8(const AFileName, AText: string);
begin
  try
    AppendBytes(AFileName, TEncoding.UTF8.GetBytes(AText));
  except
    on E: Exception do
    begin
      if not TTextFiles.IsFileError(E) then
      begin
        raise;
      end;
      Error(cTexts[TLinterOutputText.NotAppended].Fmt([AFileName, E.Message]));
    end;
  end;
end;

/// <summary>ATimings mit name#N statt der Unit-Namen.</summary>
function AnonymousTimings(const ATimings: TCheckTimings): TCheckTimings;
var
  mAnonymizer: ILogAnonymizer;
begin
  mAnonymizer := TLogAnonymizer.Create(nil);
  Result := ATimings;
  Result.Profile := ATimings.Profile.Anonymized(
    function(const AName: string): string
    begin
      Result := mAnonymizer.Anonymize(TLogMarks.Name(AName));
    end);
end;

class procedure TLinterOutput.Timings(const AOptions: TCommandLineOptions; const ATimings: TCheckTimings);
var
  mText: string;
begin
  mText := TimingsText(AOptions, ATimings);
  if AOptions.TimingsFile = '' then
  begin
    Error(mText);
    Exit;
  end;
  ForceDirectories(ExtractFileDir(TPath.GetFullPath(AOptions.TimingsFile)));
  SaveUtf8(AOptions.TimingsFile, mText);
  Error(Format('Zeitprofil geschrieben: %s', [AOptions.TimingsFile]));
end;

class function TLinterOutput.TimingsText(const AOptions: TCommandLineOptions; const ATimings: TCheckTimings): string;
var
  mJson: TJSONObject;
  mTimings: TCheckTimings;
  mNote: string;
begin
  mTimings := ATimings;
  mNote := cTexts[TLinterOutputText.Plain].Text;
  if not AOptions.LogNames then
  begin
    mTimings := AnonymousTimings(ATimings);
    mNote := cTexts[TLinterOutputText.Anonymous].Text;
  end;
  if not TCheckTimings.IsJsonFile(AOptions.TimingsFile) then
  begin
    Exit(mNote + sLineBreak + sLineBreak + mTimings.ToMarkdown);
  end;
  mJson := mTimings.ToJson;
  try
    mJson.AddPair('anonymized', TJSONBool.Create(not AOptions.LogNames));
    Result := mJson.Format(2);
  finally
    mJson.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Core.Linter.Output', cTexts);

end.
