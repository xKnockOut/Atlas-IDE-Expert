/// <summary>Fehlerbericht des Plugins mit dem Bericht des Servers, anonymisiert und ohne Quelltext.</summary>
/// <remarks>
/// Fehlerbericht des Plugins (#108): Teil des Plugins (Atlas-, IDE-Version,
/// Plattform, Einstellungen, Auszug aus atlas.log, Ende von server-stderr.log)
/// und dahinter der Bericht des
/// Servers (atlas.server.bugReport mit Version, wirksamer Konfiguration,
/// Protokoll und den letzten Anfragen). Quelltext steht nie darin.
/// Anonymisiert (Einstellung diagnostics.bugReport.anonymize, Vorgabe an)
/// werden Pfade unter einem Projektordner zu &lt;ws&gt;\…, alle anderen absoluten
/// Pfade zu &lt;pfad&gt;, Benutzer- und Rechnername zu &lt;benutzer&gt; und im Protokoll
/// Text in Anführungszeichen zu &lt;wert&gt;. Die Regeln stehen einmal in
/// Atlas.Text.Anonymize und gelten für Server und Plugin gleich.
/// Von den Einstellungen bleiben dann nur feste Werte, Zahlen und Schalter
/// (#1478). Ohne Anonymisierung vermerkt der Kopf die ausdrückliche Wahl, und
/// schreibt atlas.log Klarnamen (diagnostics.log.names), sagt es der Abschnitt.
/// </remarks>
unit Atlas.Plugin.Diagnostics.BugReport;

interface

uses
  System.SysUtils;

type
  TAtlasBugReportInput = record
    PluginVersion: string;
    IdeVersion: string;
    Platform: string;
    /// <summary>Einstellungen des Plugins als JSON.</summary>
    Settings: string;
    /// <summary>Wirksame experimentelle Schalter (#834), nur Schlüssel; leer = keine.</summary>
    Experimental: TArray<string>;
    PluginLog: TArray<string>;
    /// <summary>Letzte Zeilen aus server-stderr.log; leer = Abschnitt entfällt.</summary>
    ServerErrorOutput: TArray<string>;
    /// <summary>Text des Servers; '' wenn er nicht läuft oder nicht antwortet.</summary>
    ServerReport: string;
    /// <summary>Warum der Teil des Servers fehlt; '' wenn er da ist.</summary>
    ServerMissing: string;
    /// <summary>Projektordner für die Kürzung auf &lt;ws&gt;.</summary>
    Roots: TArray<string>;
    Identity: TArray<string>;
    Anonymize: Boolean;
    /// <summary>atlas.log mit Klarnamen geschrieben (diagnostics.log.names, #1478).</summary>
    PluginLogNames: Boolean;
    Created: TDateTime;
  end;

  TAtlasBugReport = class
  public const
    cServerCommand = 'atlas.server.bugReport';
    cIssuesUrl = 'https://github.com/xKnockOut/Atlas-IDE-Expert/issues/new/choose';
    /// <summary>So viele Zeilen aus atlas.log.</summary>
    cLogLines = 100;
    /// <summary>So viele Zeilen aus server-stderr.log.</summary>
    cErrorOutputLines = 50;
  private
    /// <summary>Abschnitt des Plugins anhängen: Versionen, Plattform und wirksame experimentelle Schalter.</summary>
    class procedure AppendPlugin(ABuilder: TStringBuilder; const AInput: TAtlasBugReportInput); static;
    /// <summary>Abschnitt mit den Einstellungen anhängen.</summary>
    class procedure AppendSettings(ABuilder: TStringBuilder; const AInput: TAtlasBugReportInput); static;
    /// <summary>Zeilen in einem Codeblock unter ATitle, anonymisiert wie das Protokoll.</summary>
    class procedure AppendLines(ABuilder: TStringBuilder; const ATitle: string; const ALines: TArray<string>;
      const AInput: TAtlasBugReportInput); static;
    /// <summary>Abschnitt des Servers anhängen, Überschriften eine Ebene tiefer; ohne Bericht der Hinweis
    /// darauf.</summary>
    class procedure AppendServer(ABuilder: TStringBuilder; const AInput: TAtlasBugReportInput); static;
  public
    /// <summary>Angaben für den Server: [{"anonymize": …, "client": "Atlas-Plugin …, IDE …, Win32"}].</summary>
    class function ServerArguments(const AInput: TAtlasBugReportInput): string; static;
    /// <summary>Ganzer Bericht als Markdown aus AInput.</summary>
    class function Build(const AInput: TAtlasBugReportInput): string; static;
    /// <summary>Pfade in AText anonymisieren: unter den Wurzeln ARoots und mit den Namen in AIdentity.</summary>
    class function AnonymizePaths(const AText: string; const ARoots, AIdentity: TArray<string>): string; static;
    /// <summary>Eine Protokollzeile ALine anonymisieren wie AnonymizePaths.</summary>
    class function AnonymizeLogLine(const ALine: string; const ARoots, AIdentity: TArray<string>): string; static;
    /// <summary>Die letzten ACount Zeilen einer Textdatei, die gerade beschrieben werden darf;
    /// leer ohne Datei.</summary>
    class function Tail(const AFileName: string; ACount: Integer): TArray<string>; static;
    /// <summary>Vorgeschlagener Dateiname, z. B. atlas-fehlerbericht-20261014-1530.md.</summary>
    class function DefaultFileName(ANow: TDateTime): string; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.Classes,
  System.JSON,
  System.IOUtils,
  Atlas.Text.Anonymize,
  Atlas.Text.Encoding,
  Atlas.Plugin.Localization.Language;

{$SCOPEDENUMS ON}

type
  /// <summary>Benutzertexte dieser Unit (#1458).</summary>
  TBugReportText = (Platform, Experimental, None, Settings, WrittenWithRealNamesDiagnostics, AtlasBugReport, Created,
    Anonymized, WithRealNamesExplicitlyChosen, ThisReportContainsNoSource, PluginLogLastLines,
    ServerErrorOutputStderrLast);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TBugReportText] of TAtlasUiText = (
    (De: '- Plattform: '; En: '- Platform: '),
    (De: '- Experimentell: '; En: '- Experimental: '),
    (De: 'keine'; En: 'none'),
    (De: '### Einstellungen'; En: '### Settings'),
    (De: ', geschrieben mit Klarnamen (diagnostics.log.names)';
     En: ', written with real names (diagnostics.log.names)'),
    (De: '# Atlas-Fehlerbericht'; En: '# Atlas bug report'),
    (De: 'Erstellt: '; En: 'Created: '),
    (De: ' · anonymisiert'; En: ' · anonymized'),
    (De: ' · mit Klarnamen (ausdrücklich gewählt)'; En: ' · with real names (explicitly chosen)'),
    (De: 'Quelltext steht nicht in diesem Bericht. Issue anlegen: ';
     En: 'This report contains no source code. Create an issue: '),
    (De: '### Protokoll des Plugins (letzte %d Zeilen%s)'; En: '### Plugin log (last %d lines%s)'),
    (De: '### Fehlerausgabe des Servers (stderr, letzte %d Zeilen)';
     En: '### Server error output (stderr, last %d lines)'));

const
  cAtlasItem = '- Atlas: ';
  cIdeItem = '- IDE: ';
  cClientFormat = 'Atlas-Plugin %s, IDE %s, %s';

{ TAtlasBugReport }

class procedure TAtlasBugReport.AppendPlugin(ABuilder: TStringBuilder; const AInput: TAtlasBugReportInput);
begin
  ABuilder.Append('## Plugin').Append(sLineBreak).Append(sLineBreak);
  ABuilder.Append(cAtlasItem).Append(AInput.PluginVersion).Append(sLineBreak);
  ABuilder.Append(cIdeItem).Append(AInput.IdeVersion).Append(sLineBreak);
  ABuilder.Append(cTexts[TBugReportText.Platform].Text).Append(AInput.Platform).Append(sLineBreak);
  ABuilder.Append(cTexts[TBugReportText.Experimental].Text);
  if Length(AInput.Experimental) = 0 then
  begin
    ABuilder.Append(cTexts[TBugReportText.None].Text);
  end
  else
  begin
    ABuilder.Append(string.Join(', ', AInput.Experimental));
  end;
  ABuilder.Append(sLineBreak).Append(sLineBreak);
end;

class procedure TAtlasBugReport.AppendSettings(ABuilder: TStringBuilder; const AInput: TAtlasBugReportInput);
var
  mText: string;
begin
  ABuilder.Append(cTexts[TBugReportText.Settings].Text).Append(sLineBreak).Append(sLineBreak);
  mText := AInput.Settings;
  if AInput.Anonymize then
  begin
    mText := AnonymizePaths(TTextAnonymizer.AnonymizeJsonValues(mText), AInput.Roots, AInput.Identity);
  end;
  ABuilder.Append('```json').Append(sLineBreak).Append(mText.TrimRight).Append(sLineBreak).Append('```');
  ABuilder.Append(sLineBreak).Append(sLineBreak);
end;

class procedure TAtlasBugReport.AppendLines(ABuilder: TStringBuilder; const ATitle: string;
  const ALines: TArray<string>; const AInput: TAtlasBugReportInput);
var
  mLine, mText: string;
begin
  ABuilder.Append(ATitle);
  ABuilder.Append(sLineBreak).Append(sLineBreak).Append('```').Append(sLineBreak);
  for mLine in ALines do
  begin
    mText := mLine;
    if AInput.Anonymize then
    begin
      mText := AnonymizeLogLine(mText, AInput.Roots, AInput.Identity);
    end;
    ABuilder.Append(TTextAnonymizer.FenceSafe(mText)).Append(sLineBreak);
  end;
  ABuilder.Append('```').Append(sLineBreak).Append(sLineBreak);
end;

class procedure TAtlasBugReport.AppendServer(ABuilder: TStringBuilder; const AInput: TAtlasBugReportInput);
var
  mText: string;
begin
  if AInput.ServerReport = '' then
  begin
    ABuilder.Append('## Server').Append(sLineBreak).Append(sLineBreak).Append(AInput.ServerMissing)
      .Append(sLineBreak);
    Exit;
  end;
  // Überschriften des Servers eine Ebene tiefer, damit der Bericht eine Gliederung hat.
  mText := AInput.ServerReport;
  mText := StringReplace(mText, sLineBreak + '## ', sLineBreak + '### ', [rfReplaceAll]);
  if mText.StartsWith('# ') then
  begin
    mText := '#' + mText;
  end;
  ABuilder.Append(mText.TrimRight).Append(sLineBreak);
end;

class function TAtlasBugReport.ServerArguments(const AInput: TAtlasBugReportInput): string;
var
  mOptions: TJSONObject;
  mArguments: TJSONArray;
begin
  mArguments := TJSONArray.Create;
  try
    mOptions := TJSONObject.Create;
    mArguments.AddElement(mOptions);
    mOptions.AddPair('anonymize', TJSONBool.Create(AInput.Anonymize));
    mOptions.AddPair('client', Format(cClientFormat, [AInput.PluginVersion, AInput.IdeVersion,
      AInput.Platform]));
    Result := mArguments.ToJSON;
  finally
    mArguments.Free;
  end;
end;

class function TAtlasBugReport.AnonymizePaths(const AText: string; const ARoots, AIdentity: TArray<string>): string;
begin
  Result := TTextAnonymizer.AnonymizePaths(AText, ARoots, AIdentity);
end;

class function TAtlasBugReport.AnonymizeLogLine(const ALine: string; const ARoots, AIdentity: TArray<string>): string;
begin
  Result := TTextAnonymizer.AnonymizeLogLine(ALine, ARoots, AIdentity);
end;

/// <summary>Zusatz zur Überschrift des Plugin-Protokolls: geschrieben mit Klarnamen (#1478).</summary>
function PluginLogNote(const AInput: TAtlasBugReportInput): string;
begin
  Result := '';
  if AInput.PluginLogNames then
  begin
    Result := cTexts[TBugReportText.WrittenWithRealNamesDiagnostics].Text;
  end;
end;

class function TAtlasBugReport.Build(const AInput: TAtlasBugReportInput): string;
var
  mBuilder: TStringBuilder;
begin
  mBuilder := TStringBuilder.Create;
  try
    mBuilder.Append(cTexts[TBugReportText.AtlasBugReport].Text).Append(sLineBreak).Append(sLineBreak);
    mBuilder.Append(cTexts[TBugReportText.Created].Text).Append(FormatDateTime('yyyy"-"mm"-"dd hh":"nn":"ss',
      AInput.Created));
    if AInput.Anonymize then
    begin
      mBuilder.Append(cTexts[TBugReportText.Anonymized].Text);
    end
    else
    begin
      mBuilder.Append(cTexts[TBugReportText.WithRealNamesExplicitlyChosen].Text);
    end;
    mBuilder.Append(sLineBreak).Append(sLineBreak);
    mBuilder.Append(cTexts[TBugReportText.ThisReportContainsNoSource].Text).Append(cIssuesUrl);
    mBuilder.Append(sLineBreak).Append(sLineBreak);
    AppendPlugin(mBuilder, AInput);
    AppendSettings(mBuilder, AInput);
    AppendLines(mBuilder, cTexts[TBugReportText.PluginLogLastLines].Fmt([Length(AInput.PluginLog),
      PluginLogNote(AInput)]), AInput.PluginLog, AInput);
    // Was die Laufzeit des Servers vor einem Absturz noch ausgab; anonymisiert wie das Protokoll.
    if Length(AInput.ServerErrorOutput) > 0 then
    begin
      AppendLines(mBuilder, cTexts[TBugReportText.ServerErrorOutputStderrLast].Fmt([Length(AInput.ServerErrorOutput)]),
        AInput.ServerErrorOutput, AInput);
    end;
    AppendServer(mBuilder, AInput);
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

class function TAtlasBugReport.Tail(const AFileName: string; ACount: Integer): TArray<string>;
var
  mStream: TFileStream;
  mBytes: TBytes;
  mLines: TStringList;
  mIndex, mFirst: Integer;
begin
  Result := nil;
  if not TFile.Exists(AFileName) then
  begin
    Exit;
  end;
  mBytes := nil;
  mLines := TStringList.Create;
  try
    // Das Protokoll kann gerade beschrieben werden: lesend ohne Sperre öffnen.
    mStream := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyNone);
    try
      SetLength(mBytes, mStream.Size);
      if Length(mBytes) > 0 then
      begin
        SetLength(mBytes, mStream.Read(mBytes[0], Length(mBytes)));
      end;
    finally
      mStream.Free;
    end;
    // Fremde Meldungen können ANSI-Zeichen enthalten: Zeilen einzeln lesen, statt am ersten zu scheitern.
    mLines.Text := TTextEncodingProbe.DecodeMixedLines(mBytes);
    mFirst := mLines.Count - ACount;
    if mFirst < 0 then
    begin
      mFirst := 0;
    end;
    SetLength(Result, mLines.Count - mFirst);
    for mIndex := mFirst to mLines.Count - 1 do
    begin
      Result[mIndex - mFirst] := mLines[mIndex];
    end;
  finally
    mLines.Free;
  end;
end;

class function TAtlasBugReport.DefaultFileName(ANow: TDateTime): string;
begin
  Result := 'atlas-fehlerbericht-' + FormatDateTime('yyyymmdd"-"hhnn', ANow) + '.md';
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.Plugin.Diagnostics.BugReport', cTexts);

end.
