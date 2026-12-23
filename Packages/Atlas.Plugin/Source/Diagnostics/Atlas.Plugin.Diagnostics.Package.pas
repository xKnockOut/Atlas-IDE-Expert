/// <summary>Diagnosepaket für „Problem melden“: gewählte Teile anonymisiert, mit Vorschau.</summary>
/// <remarks>
/// Diagnosepaket für „Problem melden“ (#766), ohne VCL und Open Tools API.
/// Build stellt die gewählten Teile anonymisiert zusammen, genau so, wie sie in
/// die ZIP-Datei kommen; die Vorschau zeigt dieselben Dateien mit Größe und
/// Inhalt. Teile:
/// - Logs: Ende von atlas.log des Plugins (schon beim Schreiben anonym, #1478:
///   name#N, datei#N, text#N; dazu Pfade unter einem Projekt zu &lt;ws&gt;,
///   andere Pfade zu &lt;pfad&gt;, Benutzer- und Rechnername zu &lt;benutzer&gt;, Text in
///   Anführungszeichen zu &lt;wert&gt;, wie der Fehlerbericht #108) und die
///   Diagnoselogs des Servers (#647, schon beim Schreiben anonym; zur
///   Sicherheit noch einmal über die Pfadregeln).
/// - Versionen: atlas-info.txt mit Atlas, RAD Studio, Windows und Plattform;
///   dazu, ob atlas.log mit Klarnamen geschrieben ist (diagnostics.log.names),
///   und GDI- und USER-Objekte sowie Adressraum der IDE (#4010).
/// - Einstellungen: einstellungen.json, jeder Wert, der wie ein Pfad aussieht,
///   wird zu "&lt;pfad&gt;", jeder andere Text außer festen Werten zu "&lt;wert&gt;"
///   (#1478); Benutzer- und Rechnername werden ersetzt.
/// - Hauptthread-Zeit je Modul und Stabilitätsbuch (JSON): dieselben Regeln, aber nur für die Werte; die Schlüssel
///   sind fest, und ein Benutzer „max“ machte sonst maxUs unlesbar.
/// - Letzte Diagnosedaten (#479): atlas-diagnosemodus.txt, ohne Dateinamen
///   geschrieben; zur Sicherheit über die Pfadregeln.
/// Die Kurzbeschreibung steht nicht in der ZIP, sondern nur in der
/// Issue-Vorlage, die der Nutzer selbst in die Zwischenablage legt. Atlas
/// sendet nichts; WriteZip schreibt nur die lokale Datei.
/// </remarks>
unit Atlas.Plugin.Diagnostics.Package;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.Text.HangReport.Package;

type
{$SCOPEDENUMS ON}
  TAtlasPackagePart = (Logs, Versions, Settings, LastData);
{$SCOPEDENUMS OFF}
  TAtlasPackageParts = set of TAtlasPackagePart;

  TAtlasPackageFile = record
    /// <summary>Name in der ZIP-Datei, Unterordner mit „/“ (plugin/atlas.log).</summary>
    Name: string;
    Part: TAtlasPackagePart;
    /// <summary>Anonymisierter Inhalt (UTF-8), so wie er in die ZIP kommt.</summary>
    Content: TBytes;
    /// <summary>Größe des Inhalts in Bytes.</summary>
    function Size: Int64;
    /// <summary>Inhalt als Text (UTF-8).</summary>
    function Text: string;
    /// <summary>Datei AName des Teils APart mit Inhalt AText.</summary>
    class function Create(const AName: string; APart: TAtlasPackagePart; const AText: string): TAtlasPackageFile;
      static;
  end;

  TAtlasPackageFiles = TArray<TAtlasPackageFile>;

  TAtlasPackageInput = record
    AtlasVersion: string;
    /// <summary>RAD Studio, z. B. „Delphi 13 (37.0)“.</summary>
    IdeVersion: string;
    /// <summary>Windows-Version ohne Benutzer- oder Rechnernamen.</summary>
    WindowsVersion: string;
    Platform: string;
    /// <summary>atlas.log des Plugins; '' ohne.</summary>
    PluginLog: string;
    /// <summary>Diagnoselogs des Servers (diag-*.log, ohne Zuordnungsdatei).</summary>
    ServerLogs: TArray<string>;
    /// <summary>Einstellungen des Plugins als JSON.</summary>
    SettingsJson: string;
    /// <summary>Letzte Diagnosedaten (#479); '' ohne.</summary>
    LastDataFile: string;
    /// <summary>Hauptthread-Zeit je Modul als JSON (#3925, TAtlasModuleLoadReport.Json); '' ohne Messung.</summary>
    MainThreadJson: string;
    /// <summary>Projektordner für die Kürzung auf &lt;ws&gt;.</summary>
    Roots: TArray<string>;
    /// <summary>Benutzer-, Rechner- und Domänenname.</summary>
    Identity: TArray<string>;
    /// <summary>atlas.log mit Klarnamen geschrieben (diagnostics.log.names, #1478).</summary>
    PluginLogNames: Boolean;
    /// <summary>Stabilitätsbuch (#4016, stability.jsonl); '' ohne.</summary>
    StabilityLog: string;
    /// <summary>GDI- und USER-Objekte sowie Adressraum der IDE (#4010, TAtlasGuiHandles.LogText); '' ohne
    /// Messung.</summary>
    Memory: string;
    /// <summary>Zeit der Erstellung in Ortszeit.</summary>
    Created: TDateTime;
    /// <summary>Zeit der Erstellung in UTC, für die letzten 30 Tage des Stabilitätsbuchs.</summary>
    CreatedUtc: TDateTime;
  end;

  TAtlasDiagnosticPackage = class
  public const
    cInfoFileName = 'atlas-info.txt';
    cSettingsFileName = 'einstellungen.json';
    cLastDataFileName = 'atlas-diagnosemodus.txt';
    cMainThreadFileName = THangPackage.cMainThreadFileName;
    cPluginFolder = 'plugin';
    cServerFolder = 'server';
    /// <summary>So viele Zeilen aus atlas.log.</summary>
    cPluginLogLines = 2000;
    /// <summary>So viele Tage aus dem Stabilitätsbuch (#4016).</summary>
    cStabilityDays = 30;
    cZipPrefix = 'Atlas-Diagnose-';
    cPathValue = '<pfad>';
    cAllParts = [TAtlasPackagePart.Logs, TAtlasPackagePart.Versions, TAtlasPackagePart.Settings,
      TAtlasPackagePart.LastData];
  private
    /// <summary>Ist AValue ein Laufwerk („C:“ allein oder mit Trenner danach)?</summary>
    class function IsDrive(const AValue: string): Boolean; static;
    /// <summary>Escape-Folge ab AIndex (Backslash) entschlüsseln; AIndex danach hinter der Folge.</summary>
    class function DecodeEscape(const AJson: string; var AIndex: Integer): string; static;
    /// <summary>Zeichenkette ab AStart (öffnendes Anführungszeichen); AStop = schließendes.</summary>
    class function DecodeString(const AJson: string; AStart: Integer; out AStop: Integer): string; static;
    /// <summary>Folgt ab AIndex nach Leerraum ein Doppelpunkt?</summary>
    class function ColonFollows(const AJson: string; AIndex: Integer): Boolean; static;
    /// <summary>Ersetzt jeden String-Wert in AJson durch das Ergebnis von AMap; Schlüssel und der übrige Text bleiben
    /// Zeichen für Zeichen.</summary>
    class function MapValues(const AJson: string; const AMap: TFunc<string, string>): string; static;
    /// <summary>AEnglishText oder AGermanText nach der Sprache.</summary>
    class function Pick(AEnglish: Boolean; const AEnglishText, AGermanText: string): string; static;
    /// <summary>Abschnitt mit den Versionen anhängen.</summary>
    class procedure AppendVersions(ABuilder: TStringBuilder; const AInput: TAtlasPackageInput;
      AParts: TAtlasPackageParts; AEnglish: Boolean); static;
    /// <summary>Hinweis auf die ZIP-Datei AZipName anhängen.</summary>
    class procedure AppendZip(ABuilder: TStringBuilder; const AZipName: string; AEnglish: Boolean); static;
  public
    /// <summary>Die Dateien der Teile AParts, anonymisiert, in fester Reihenfolge (Versionen, Einstellungen,
    /// Logs, letzte Diagnosedaten). Fehlende Quelldateien fallen weg.</summary>
    class function Build(const AInput: TAtlasPackageInput; AParts: TAtlasPackageParts): TAtlasPackageFiles; static;
    /// <summary>Inhalt von atlas-info.txt.</summary>
    class function Info(const AInput: TAtlasPackageInput): string; static;
    /// <summary>Pfade, Benutzer- und Rechnername ersetzen (Regeln des Fehlerberichts #108).</summary>
    class function Anonymize(const AText: string; const ARoots, AIdentity: TArray<string>): string; static;
    /// <summary>Wie Anonymize, dazu Text in Anführungszeichen zu &lt;wert&gt; (Protokollzeilen).</summary>
    class function AnonymizeLog(const AText: string; const ARoots, AIdentity: TArray<string>): string; static;
    /// <summary>Jeder String-Wert, der wie ein Pfad aussieht, wird zu "&lt;pfad&gt;"; Schlüssel bleiben.</summary>
    class function SettingsWithoutPaths(const AJson: string): string; static;
    /// <summary>Wie Anonymize, aber nur in den String-Werten von AJson (auch mehrere Zeilen JSON). Nur für Dateien
    /// mit festen Schlüsseln: Diese bleiben, wie sie sind.</summary>
    class function AnonymizeJson(const AJson: string; const ARoots, AIdentity: TArray<string>): string; static;
    /// <summary>Sieht AValue wie ein Pfad aus (Laufwerk, „\“, „/“ am Anfang, file:)?</summary>
    class function LooksLikePath(const AValue: string): Boolean; static;
    /// <summary>Atlas-Diagnose-2026-10-15.zip.</summary>
    class function ZipName(ANow: TDateTime): string; static;
    /// <summary>Freier Name in AFolder: Atlas-Diagnose-&lt;Datum&gt;.zip, sonst …-2.zip, …-3.zip.</summary>
    class function ZipTarget(const AFolder: string; ANow: TDateTime; const AExists: TFunc<string, Boolean>): string;
      static;
    /// <summary>Schreibt die Dateien in die ZIP-Datei ATarget; eine vorhandene wird ersetzt.</summary>
    class procedure WriteZip(const AFiles: TAtlasPackageFiles; const ATarget: string); static;
    /// <summary>Summe der Größen.</summary>
    class function TotalSize(const AFiles: TAtlasPackageFiles): Int64; static;
    /// <summary>Namen der Dateien, in denen noch ein Projektordner oder ein Name aus AIdentity (ab 3 Zeichen)
    /// steht; leer, wenn das Paket sauber ist.</summary>
    class function Leaks(const AFiles: TAtlasPackageFiles; const ARoots, AIdentity: TArray<string>): TArray<string>;
      static;
    /// <summary>Ausgefüllte Issue-Vorlage (Markdown): Beschreibung, Versionen (nur mit dem Teil Versionen),
    /// Hinweis auf das ZIP (nur Dateiname, ohne Ordner).</summary>
    class function IssueTemplate(const ADescription: string; const AInput: TAtlasPackageInput;
      AParts: TAtlasPackageParts; const AZipName: string; AEnglish: Boolean): string; static;
    /// <summary>Nur http:// und https:// mit Host, ohne Leer- und Steuerzeichen.</summary>
    class function IsWebUrl(const AUrl: string): Boolean; static;
    /// <summary>Datei lesen, auch wenn sie gerade beschrieben wird; leer ohne Datei.</summary>
    class function ReadShared(const AFileName: string): TBytes; static;
  end;

implementation

uses
  System.Zip,
  System.StrUtils,
  Atlas.Plugin.Diagnostics.BugReport,
  Atlas.Text.Anonymize,
  Atlas.Text.Json,
  Atlas.Text.Stability.Book;

{ TAtlasPackageFile }

function TAtlasPackageFile.Size: Int64;
begin
  Result := Length(Content);
end;

function TAtlasPackageFile.Text: string;
begin
  Result := TEncoding.UTF8.GetString(Content);
end;

class function TAtlasPackageFile.Create(const AName: string; APart: TAtlasPackagePart;
  const AText: string): TAtlasPackageFile;
begin
  Result.Name := AName;
  Result.Part := APart;
  Result.Content := TEncoding.UTF8.GetBytes(AText);
end;

{ TAtlasDiagnosticPackage }

class function TAtlasDiagnosticPackage.IsDrive(const AValue: string): Boolean;
const
  // Stelle des Trenners nach „C:“.
  cSeparatorIndex = 3;
begin
  // Laufwerk: „C:“ allein oder „C:/…“.
  Result := (Length(AValue) >= 2) and CharInSet(AValue[1], ['A'..'Z', 'a'..'z']) and (AValue[2] = ':');
  if Result and (Length(AValue) > 2) then
  begin
    Result := CharInSet(AValue[cSeparatorIndex], ['\', '/']);
  end;
end;

/// <summary>Text einer Datei als UTF-8 (ein BOM fällt weg).</summary>
function ReadText(const AFileName: string): string;
var
  mBytes, mBom: TBytes;
  mStart: Integer;
begin
  mBytes := TAtlasDiagnosticPackage.ReadShared(AFileName);
  mBom := TEncoding.UTF8.GetPreamble;
  mStart := 0;
  if (Length(mBom) > 0) and (Length(mBytes) >= Length(mBom)) and CompareMem(@mBytes[0], @mBom[0], Length(mBom)) then
  begin
    mStart := Length(mBom);
  end;
  Result := TEncoding.UTF8.GetString(mBytes, mStart, Length(mBytes) - mStart);
end;

/// <summary>Die letzten ACount Zeilen von AText.</summary>
function LastLines(const AText: string; ACount: Integer): TArray<string>;
var
  mLines: TArray<string>;
  mFirst, mIndex: Integer;
begin
  mLines := AText.Replace(#13#10, #10).Split([#10]);
  // Zeilenumbruch am Ende: keine leere letzte Zeile.
  if (Length(mLines) > 0) and (mLines[High(mLines)] = '') then
  begin
    SetLength(mLines, Length(mLines) - 1);
  end;
  mFirst := Length(mLines) - ACount;
  if mFirst < 0 then
  begin
    mFirst := 0;
  end;
  Result := nil;
  SetLength(Result, Length(mLines) - mFirst);
  for mIndex := mFirst to High(mLines) do
  begin
    Result[mIndex - mFirst] := mLines[mIndex];
  end;
end;

class function TAtlasDiagnosticPackage.DecodeEscape(const AJson: string; var AIndex: Integer): string;
const
  // \uXXXX
  cHexDigits = 4;
begin
  // AIndex steht auf dem Backslash; danach hinter der Folge.
  case AJson[AIndex + 1] of
    'n':
      Result := #10;
    't':
      Result := #9;
    'r':
      Result := #13;
    'b':
      Result := #8;
    'f':
      Result := #12;
    'u':
      begin
        Result := Char(StrToIntDef('$' + Copy(AJson, AIndex + 2, cHexDigits), Ord('?')));
        Inc(AIndex, cHexDigits);
      end;
  else
    Result := AJson[AIndex + 1];
  end;
  Inc(AIndex, 2);
end;

class function TAtlasDiagnosticPackage.DecodeString(const AJson: string; AStart: Integer;
  out AStop: Integer): string;
begin
  // Zeichenkette bis zum schließenden Anführungszeichen, Escapes entschlüsselt; AStart steht auf dem öffnenden.
  Result := '';
  AStop := AStart + 1;
  while (AStop <= Length(AJson)) and (AJson[AStop] <> '"') do
  begin
    if (AJson[AStop] = '\') and (AStop < Length(AJson)) then
    begin
      Result := Result + DecodeEscape(AJson, AStop);
    end
    else
    begin
      Result := Result + AJson[AStop];
      Inc(AStop);
    end;
  end;
end;

class function TAtlasDiagnosticPackage.ColonFollows(const AJson: string; AIndex: Integer): Boolean;
var
  mNext: Integer;
begin
  mNext := AIndex;
  while (mNext <= Length(AJson)) and CharInSet(AJson[mNext], [' ', #9, #10, #13]) do
  begin
    Inc(mNext);
  end;
  Result := (mNext <= Length(AJson)) and (AJson[mNext] = ':');
end;

class function TAtlasDiagnosticPackage.Pick(AEnglish: Boolean; const AEnglishText, AGermanText: string): string;
begin
  if AEnglish then
  begin
    Result := AEnglishText;
  end
  else
  begin
    Result := AGermanText;
  end;
end;

const
  // Texte der Issue-Vorlage, englisch und deutsch (die Vorlage folgt der Sprache des Issues, nicht der IDE).
  cAtlasItem = '- Atlas: ';
  cIdeItem = '- RAD Studio: ';
  cWindowsItem = '- Windows: ';
  cNotIncludedEn = '(not included)';
  cNotIncludedDe = '(nicht angegeben)';
  cZipNoteEn = '` (anonymized, checked before sharing; please attach it to this issue)';
  cZipNoteDe = '` (anonymisiert, vor dem Weitergeben geprüft; bitte an dieses Issue anhängen)';
  cNoZipEn = 'No diagnostic package created.';
  cNoZipDe = 'Kein Diagnosepaket angelegt.';
  cDescriptionHintEn = '(What happened? What did you expect? Steps to reproduce.)';
  cDescriptionHintDe = '(Was ist passiert? Was hast du erwartet? Schritte zum Nachstellen.)';
  cFooterEn = '_Created with Atlas › Report a problem; Atlas itself sends nothing._';
  cFooterDe = '_Erstellt mit Atlas › Problem melden; Atlas selbst sendet nichts._';
  // Info-Datei im Paket.
  cLogAnonymous = 'Protokoll des Plugins anonym geschrieben';
  cLogNames = 'Protokoll des Plugins mit Klarnamen geschrieben (diagnostics.log.names), im Paket über die Pfadregeln';
  cInfoIde = 'RAD Studio ';
  cInfoPlatform = 'Plattform ';
  cInfoCreated = 'Erstellt ';
  cInfoMemory = 'Speicher der IDE: '; // german-ok: Info-Datei im Paket
  // Kürzere Namen kämen in zu vielen gewöhnlichen Wörtern vor.
  cMinIdentityLength = 3;
  cHttps = 'https://';
  cHttp = 'http://';

class procedure TAtlasDiagnosticPackage.AppendVersions(ABuilder: TStringBuilder; const AInput: TAtlasPackageInput;
  AParts: TAtlasPackageParts; AEnglish: Boolean);
begin
  ABuilder.Append(Pick(AEnglish, '## Versions', '## Versionen'));
  ABuilder.Append(sLineBreak).Append(sLineBreak);
  if TAtlasPackagePart.Versions in AParts then
  begin
    ABuilder.Append(cAtlasItem).Append(AInput.AtlasVersion).Append(sLineBreak);
    ABuilder.Append(cIdeItem).Append(AInput.IdeVersion).Append(', ').Append(AInput.Platform)
      .Append(sLineBreak);
    ABuilder.Append(cWindowsItem).Append(AInput.WindowsVersion).Append(sLineBreak);
  end
  else
  begin
    ABuilder.Append(Pick(AEnglish, cNotIncludedEn, cNotIncludedDe)).Append(sLineBreak);
  end;
  ABuilder.Append(sLineBreak);
end;

class procedure TAtlasDiagnosticPackage.AppendZip(ABuilder: TStringBuilder; const AZipName: string;
  AEnglish: Boolean);
begin
  ABuilder.Append(Pick(AEnglish, '## Diagnostic package', '## Diagnosepaket'));
  ABuilder.Append(sLineBreak).Append(sLineBreak);
  if AZipName <> '' then
  begin
    ABuilder.Append('`').Append(ExtractFileName(AZipName)).Append(Pick(AEnglish, cZipNoteEn, cZipNoteDe));
  end
  else
  begin
    ABuilder.Append(Pick(AEnglish, cNoZipEn, cNoZipDe));
  end;
  ABuilder.Append(sLineBreak).Append(sLineBreak);
end;

/// <summary>atlas.log von AInput, gekürzt und anonymisiert; leer ohne Datei.</summary>
function PluginLogFile(const AInput: TAtlasPackageInput): TAtlasPackageFiles;
var
  mBuilder: TStringBuilder;
  mLine: string;
begin
  Result := nil;
  if not FileExists(AInput.PluginLog) then
  begin
    Exit;
  end;
  mBuilder := TStringBuilder.Create;
  try
    for mLine in LastLines(ReadText(AInput.PluginLog), TAtlasDiagnosticPackage.cPluginLogLines) do
    begin
      mBuilder.Append(TAtlasDiagnosticPackage.AnonymizeLog(mLine, AInput.Roots, AInput.Identity)).Append(sLineBreak);
    end;
    Result := [TAtlasPackageFile.Create(TAtlasDiagnosticPackage.cPluginFolder + '/' +
      ExtractFileName(AInput.PluginLog), TAtlasPackagePart.Logs, mBuilder.ToString)];
  finally
    mBuilder.Free;
  end;
end;

/// <summary>Die letzten Tage des Stabilitätsbuchs (#4016) von AInput; leer ohne Ereignisse in dieser Zeit.</summary>
function StabilityFile(const AInput: TAtlasPackageInput): TAtlasPackageFiles;
var
  mText, mError: string;
begin
  Result := nil;
  // Im Hauptthread und bei jedem Häkchen des Dialogs, deshalb ohne langes Warten. Nicht lesbar: Das Paket entsteht
  // trotzdem, nur ohne das Buch.
  if (AInput.StabilityLog = '') or not TStabilityBook.PeekText(AInput.StabilityLog, mText, mError) then
  begin
    Exit;
  end;
  mText := TStabilityBook.Recent(mText, AInput.CreatedUtc, TAtlasDiagnosticPackage.cStabilityDays);
  if mText <> '' then
  begin
    Result := [TAtlasPackageFile.Create(TAtlasDiagnosticPackage.cPluginFolder + '/' + TStabilityBook.cFileName,
      TAtlasPackagePart.Logs, TAtlasDiagnosticPackage.AnonymizeJson(mText, AInput.Roots, AInput.Identity))];
  end;
end;

/// <summary>Teil Logs von AInput: atlas.log (letzte Zeilen), Stabilitätsbuch, Diagnoselogs des Servers und die
/// Hauptthread-Zeit je Modul.</summary>
function LogFiles(const AInput: TAtlasPackageInput): TAtlasPackageFiles;
var
  mFileName: string;
begin
  Result := PluginLogFile(AInput) + StabilityFile(AInput);
  for mFileName in AInput.ServerLogs do
  begin
    if FileExists(mFileName) then
    begin
      Result := Result + [TAtlasPackageFile.Create(TAtlasDiagnosticPackage.cServerFolder + '/' +
        ExtractFileName(mFileName), TAtlasPackagePart.Logs, TAtlasDiagnosticPackage.Anonymize(ReadText(mFileName),
        AInput.Roots, AInput.Identity))];
    end;
  end;
  if AInput.MainThreadJson <> '' then
  begin
    Result := Result + [TAtlasPackageFile.Create(TAtlasDiagnosticPackage.cMainThreadFileName, TAtlasPackagePart.Logs,
      TAtlasDiagnosticPackage.AnonymizeJson(AInput.MainThreadJson, AInput.Roots, AInput.Identity))];
  end;
end;

class function TAtlasDiagnosticPackage.Build(const AInput: TAtlasPackageInput;
  AParts: TAtlasPackageParts): TAtlasPackageFiles;
var
  mFiles: TAtlasPackageFiles;
  mText: string;
begin
  mFiles := nil;
  if TAtlasPackagePart.Versions in AParts then
  begin
    mFiles := mFiles + [TAtlasPackageFile.Create(cInfoFileName, TAtlasPackagePart.Versions,
      Anonymize(Info(AInput), AInput.Roots, AInput.Identity))];
  end;
  if TAtlasPackagePart.Settings in AParts then
  begin
    mText := Anonymize(TTextAnonymizer.AnonymizeJsonValues(SettingsWithoutPaths(AInput.SettingsJson)), AInput.Roots,
      AInput.Identity);
    mFiles := mFiles + [TAtlasPackageFile.Create(cSettingsFileName, TAtlasPackagePart.Settings, mText)];
  end;
  if TAtlasPackagePart.Logs in AParts then
  begin
    mFiles := mFiles + LogFiles(AInput);
  end;
  if (TAtlasPackagePart.LastData in AParts) and FileExists(AInput.LastDataFile) then
  begin
    mFiles := mFiles + [TAtlasPackageFile.Create(cLastDataFileName, TAtlasPackagePart.LastData,
      Anonymize(ReadText(AInput.LastDataFile), AInput.Roots, AInput.Identity))];
  end;
  Result := mFiles;
end;

class function TAtlasDiagnosticPackage.Info(const AInput: TAtlasPackageInput): string;
var
  mLog: string;
begin
  // Klarnamen stehen nur nach ausdrücklicher Wahl im Protokoll; das Paket sagt es sichtbar (#1478).
  mLog := cLogAnonymous;
  if AInput.PluginLogNames then
  begin
    mLog := cLogNames;
  end;
  Result := 'Atlas ' + AInput.AtlasVersion + sLineBreak +
    cInfoIde + AInput.IdeVersion + sLineBreak +
    'Windows ' + AInput.WindowsVersion + sLineBreak +
    cInfoPlatform + AInput.Platform + sLineBreak +
    cInfoCreated + FormatDateTime('yyyy"-"mm"-"dd hh":"nn', AInput.Created) + sLineBreak +
    mLog + sLineBreak;
  if AInput.Memory <> '' then
  begin
    Result := Result + cInfoMemory + AInput.Memory + sLineBreak;
  end;
end;

class function TAtlasDiagnosticPackage.Anonymize(const AText: string; const ARoots, AIdentity: TArray<string>): string;
begin
  Result := TAtlasBugReport.AnonymizePaths(AText, ARoots, AIdentity);
end;

class function TAtlasDiagnosticPackage.AnonymizeLog(const AText: string; const ARoots,
  AIdentity: TArray<string>): string;
begin
  Result := TAtlasBugReport.AnonymizeLogLine(AText, ARoots, AIdentity);
end;

class function TAtlasDiagnosticPackage.MapValues(const AJson: string; const AMap: TFunc<string, string>): string;
var
  mBuilder: TStringBuilder;
  mIndex, mStop: Integer;
  mDecoded, mMapped: string;
begin
  mBuilder := TStringBuilder.Create;
  try
    mIndex := 1;
    while mIndex <= Length(AJson) do
    begin
      if AJson[mIndex] <> '"' then
      begin
        mBuilder.Append(AJson[mIndex]);
        Inc(mIndex);
        Continue;
      end;
      mDecoded := DecodeString(AJson, mIndex, mStop);
      mMapped := mDecoded;
      // Schlüssel stehen vor einem Doppelpunkt.
      if not ColonFollows(AJson, mStop + 1) then
      begin
        mMapped := AMap(mDecoded);
      end;
      if mMapped <> mDecoded then
      begin
        mBuilder.Append(TJsonText.Quote(mMapped));
      end
      else
      begin
        mBuilder.Append(Copy(AJson, mIndex, mStop - mIndex + 1));
      end;
      mIndex := mStop + 1;
    end;
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

class function TAtlasDiagnosticPackage.SettingsWithoutPaths(const AJson: string): string;
begin
  Result := MapValues(AJson,
    function(AValue: string): string
    begin
      Result := AValue;
      if LooksLikePath(AValue) then
      begin
        Result := cPathValue;
      end;
    end);
end;

class function TAtlasDiagnosticPackage.AnonymizeJson(const AJson: string; const ARoots,
  AIdentity: TArray<string>): string;
var
  mRoots, mIdentity: TArray<string>;
begin
  mRoots := ARoots;
  mIdentity := AIdentity;
  Result := MapValues(AJson,
    function(AValue: string): string
    begin
      Result := Anonymize(AValue, mRoots, mIdentity);
    end);
end;

class function TAtlasDiagnosticPackage.LooksLikePath(const AValue: string): Boolean;
var
  mValue: string;
begin
  mValue := Trim(AValue);
  if mValue = '' then
  begin
    Exit(False);
  end;
  Result := (Pos('\', mValue) > 0) or StartsText('file:', mValue) or (mValue[1] = '/') or IsDrive(mValue);
end;

class function TAtlasDiagnosticPackage.ZipName(ANow: TDateTime): string;
begin
  Result := cZipPrefix + FormatDateTime('yyyy"-"mm"-"dd', ANow) + '.zip';
end;

class function TAtlasDiagnosticPackage.ZipTarget(const AFolder: string; ANow: TDateTime;
  const AExists: TFunc<string, Boolean>): string;
var
  mFolder: string;
  mNumber: Integer;
begin
  mFolder := IncludeTrailingPathDelimiter(AFolder);
  Result := mFolder + ZipName(ANow);
  mNumber := 2;
  while Assigned(AExists) and AExists(Result) do
  begin
    Result := mFolder + cZipPrefix + FormatDateTime('yyyy"-"mm"-"dd', ANow) + '-' + IntToStr(mNumber) + '.zip';
    Inc(mNumber);
  end;
end;

class procedure TAtlasDiagnosticPackage.WriteZip(const AFiles: TAtlasPackageFiles; const ATarget: string);
var
  mZip: TZipFile;
  mItem: TAtlasPackageFile;
  mContent: TBytesStream;
begin
  if FileExists(ATarget) then
  begin
    System.SysUtils.DeleteFile(ATarget);
  end;
  mZip := TZipFile.Create;
  try
    mZip.Open(ATarget, TZipMode.zmWrite);
    for mItem in AFiles do
    begin
      mContent := TBytesStream.Create(mItem.Content);
      try
        mZip.Add(mContent, mItem.Name);
      finally
        mContent.Free;
      end;
    end;
    mZip.Close;
  finally
    mZip.Free;
  end;
end;

class function TAtlasDiagnosticPackage.TotalSize(const AFiles: TAtlasPackageFiles): Int64;
var
  mItem: TAtlasPackageFile;
begin
  Result := 0;
  for mItem in AFiles do
  begin
    Inc(Result, mItem.Size);
  end;
end;

class function TAtlasDiagnosticPackage.Leaks(const AFiles: TAtlasPackageFiles; const ARoots,
  AIdentity: TArray<string>): TArray<string>;
var
  mItem: TAtlasPackageFile;
  mText, mValue: string;
  mFound: Boolean;
begin
  Result := nil;
  for mItem in AFiles do
  begin
    mText := LowerCase(mItem.Text);
    mFound := False;
    for mValue in ARoots do
    begin
      if (Trim(mValue) <> '') and (Pos(LowerCase(ExcludeTrailingPathDelimiter(Trim(mValue))), mText) > 0) then
      begin
        mFound := True;
      end;
    end;
    for mValue in AIdentity do
    begin
      if (Length(Trim(mValue)) >= cMinIdentityLength) and (Pos(LowerCase(Trim(mValue)), mText) > 0) then
      begin
        mFound := True;
      end;
    end;
    if mFound then
    begin
      Result := Result + [mItem.Name];
    end;
  end;
end;

class function TAtlasDiagnosticPackage.IssueTemplate(const ADescription: string; const AInput: TAtlasPackageInput;
  AParts: TAtlasPackageParts; const AZipName: string; AEnglish: Boolean): string;
var
  mBuilder: TStringBuilder;
  mDescription: string;
begin
  mBuilder := TStringBuilder.Create;
  try
    mBuilder.Append(Pick(AEnglish, '## Description', '## Beschreibung')).Append(sLineBreak).Append(sLineBreak);
    mDescription := Trim(ADescription);
    if mDescription = '' then
    begin
      mDescription := Pick(AEnglish, cDescriptionHintEn, cDescriptionHintDe);
    end;
    mBuilder.Append(mDescription).Append(sLineBreak).Append(sLineBreak);
    AppendVersions(mBuilder, AInput, AParts, AEnglish);
    AppendZip(mBuilder, AZipName, AEnglish);
    mBuilder.Append(Pick(AEnglish, cFooterEn, cFooterDe));
    mBuilder.Append(sLineBreak);
    Result := Anonymize(mBuilder.ToString, AInput.Roots, AInput.Identity);
  finally
    mBuilder.Free;
  end;
end;

class function TAtlasDiagnosticPackage.IsWebUrl(const AUrl: string): Boolean;
var
  mRest: string;
  mIndex: Integer;
begin
  Result := False;
  if StartsText(cHttps, AUrl) then
  begin
    mRest := Copy(AUrl, Length(cHttps) + 1, MaxInt);
  end
  else if StartsText(cHttp, AUrl) then
  begin
    mRest := Copy(AUrl, Length(cHttp) + 1, MaxInt);
  end
  else
  begin
    Exit;
  end;
  // Ein Host muss folgen.
  if (mRest = '') or CharInSet(mRest[1], ['/', '?', '#', ':']) then
  begin
    Exit;
  end;
  for mIndex := 1 to Length(AUrl) do
  begin
    if (AUrl[mIndex] <= ' ') or CharInSet(AUrl[mIndex], ['"', '<', '>', '\', '`', '^', '{', '}', '|']) then
    begin
      Exit;
    end;
  end;
  Result := True;
end;

class function TAtlasDiagnosticPackage.ReadShared(const AFileName: string): TBytes;
var
  mStream: TFileStream;
begin
  Result := nil;
  if (AFileName = '') or not FileExists(AFileName) then
  begin
    Exit;
  end;
  mStream := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Result, mStream.Size);
    if Length(Result) > 0 then
    begin
      mStream.ReadBuffer(Result[0], Length(Result));
    end;
  finally
    mStream.Free;
  end;
end;

end.
