/// <summary>Diagnosepaket des Fensters „Atlas-Server“ mit Fehlerbericht und Dateien des Servers.</summary>
/// <remarks>
/// Diagnosepaket des Fensters „Atlas-Server“ (#1356), ohne VCL und Open Tools
/// API: eine ZIP-Datei mit dem Fehlerbericht von #108 (fehlerbericht.md) und
/// den Dateien, die der Server mit atlas.server.diagnosticPackage liefert
/// (server/status.json, server/protokoll.txt mit dem Protokoll der Sitzung,
/// server/trace.txt nur mit --trace). Anonymisiert wird wie im Fehlerbericht
/// (diagnostics.bugReport.anonymize): Den Bericht anonymisiert
/// TAtlasBugReport, die Serverdateien der Server selbst; Zugangsdaten
/// entfernt er immer. Hier werden nur Namen geprüft (nur unter server/, ohne
/// „..“, Laufwerk oder „\“), die Vorschau gebaut und der Name der ZIP-Datei
/// bestimmt; geschrieben wird mit TAtlasDiagnosticPackage.WriteZip.
/// </remarks>
unit Atlas.Plugin.Diagnostics.ServerPackage;

interface

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Diagnostics.Package;

type
  TAtlasServerDiagnostics = record
  public const
    cCommand = 'atlas.server.diagnosticPackage';
    cReportName = 'fehlerbericht.md';
    cServerFolder = 'server/';
    cZipPrefix = 'Atlas-Server-Diagnose-';
    /// <summary>Trace der letzten Minuten (#1356).</summary>
    cTraceMinutes = 5;
    /// <summary>So viele Zeichen je Datei zeigt die Vorschau; die ZIP enthält alles.</summary>
    cPreviewChars = 65536;
  public
    /// <summary>Argumente für Command: [{"anonymize": …, "traceMinutes": 5}].</summary>
    class function ServerArguments(AAnonymize: Boolean): string; static;
    /// <summary>Dateien aus der Antwort {"files":[{"name","content"}]}; Namen außerhalb von server/ oder mit
    /// „..“, Laufwerk oder „\“ fallen weg. Leer ohne Antwort.</summary>
    class function ServerFiles(const AAnswer: TJSONValue): TAtlasPackageFiles; static;
    /// <summary>Gültiger Name einer Serverdatei?</summary>
    class function IsServerName(const AName: string): Boolean; static;
    /// <summary>Bericht zuerst, dann die Dateien des Servers.</summary>
    class function Build(const AReport: string; const AServerFiles: TAtlasPackageFiles): TAtlasPackageFiles; static;
    /// <summary>Vorschau: zuerst die Liste der Dateien mit Größe (#1478), dann je Datei „== Name (Größe) ==“ und
    /// Inhalt, gekürzt auf PreviewChars mit ACutNote.</summary>
    class function Preview(const AFiles: TAtlasPackageFiles; const ACutNote: string): string; static;
    /// <summary>Atlas-Server-Diagnose-2026-10-29-1430.zip.</summary>
    class function ZipName(ANow: TDateTime): string; static;
  end;

implementation

uses
  Atlas.Plugin.Localization.Language;

{ TAtlasServerDiagnostics }

class function TAtlasServerDiagnostics.ServerArguments(AAnonymize: Boolean): string;
var
  mArguments: TJSONArray;
  mOptions: TJSONObject;
begin
  mArguments := TJSONArray.Create;
  try
    mOptions := TJSONObject.Create;
    mOptions.AddPair('anonymize', TJSONBool.Create(AAnonymize));
    mOptions.AddPair('traceMinutes', TJSONNumber.Create(cTraceMinutes));
    mArguments.AddElement(mOptions);
    Result := mArguments.ToJSON;
  finally
    mArguments.Free;
  end;
end;

class function TAtlasServerDiagnostics.ServerFiles(const AAnswer: TJSONValue): TAtlasPackageFiles;
var
  mFiles: TJSONValue;
  mItem: TJSONValue;
  mName, mContent: TJSONValue;
begin
  Result := nil;
  if not (AAnswer is TJSONObject) then
  begin
    Exit;
  end;
  mFiles := TJSONObject(AAnswer).GetValue('files');
  if not (mFiles is TJSONArray) then
  begin
    Exit;
  end;
  for mItem in TJSONArray(mFiles) do
  begin
    if not (mItem is TJSONObject) then
    begin
      Continue;
    end;
    mName := TJSONObject(mItem).GetValue('name');
    mContent := TJSONObject(mItem).GetValue('content');
    // TJSONNumber leitet von TJSONString ab; Zahlen sind weder Name noch Inhalt.
    if not (mName is TJSONString) or not (mContent is TJSONString) or (mName is TJSONNumber) or
      (mContent is TJSONNumber) then
    begin
      Continue;
    end;
    if not IsServerName(mName.Value) then
    begin
      Continue;
    end;
    Result := Result + [TAtlasPackageFile.Create(mName.Value, TAtlasPackagePart.Logs, mContent.Value)];
  end;
end;

class function TAtlasServerDiagnostics.IsServerName(const AName: string): Boolean;
begin
  Result := AName.StartsWith(cServerFolder) and (Length(AName) > Length(cServerFolder)) and
    (Pos('..', AName) = 0) and (Pos('\', AName) = 0) and (Pos(':', AName) = 0) and not AName.EndsWith('/');
end;

class function TAtlasServerDiagnostics.Build(const AReport: string;
  const AServerFiles: TAtlasPackageFiles): TAtlasPackageFiles;
begin
  SetLength(Result, 1);
  Result[0] := TAtlasPackageFile.Create(cReportName, TAtlasPackagePart.Versions, AReport);
  Result := Result + AServerFiles;
end;

{$SCOPEDENUMS ON}

type
  /// <summary>Benutzertexte dieser Unit.</summary>
  TServerPackageText = (FilesInPackage, FileSize, FileHeader);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TAtlasLanguage, TServerPackageText] of string = (
    ('Dateien im Paket:',
     '- %s (%d Bytes)',
     '== %s (%d Bytes) =='),
    ('Files in the package:',
     '- %s (%d bytes)',
     '== %s (%d bytes) =='));

/// <summary>Text AId in der Sprache der Oberfläche.</summary>
function UiText(AId: TServerPackageText): string;
begin
  Result := cTexts[TAtlasTextLanguage.Current, AId];
end;

class function TAtlasServerDiagnostics.Preview(const AFiles: TAtlasPackageFiles; const ACutNote: string): string;
var
  mBuilder: TStringBuilder;
  mFile: TAtlasPackageFile;
  mText: string;
begin
  mBuilder := TStringBuilder.Create;
  try
    // Erst die Liste aller Dateien, damit vor dem Speichern sichtbar ist, was in die ZIP kommt (#1478).
    mBuilder.Append(UiText(TServerPackageText.FilesInPackage)).Append(sLineBreak);
    for mFile in AFiles do
    begin
      mBuilder.Append(Format(UiText(TServerPackageText.FileSize), [mFile.Name, mFile.Size])).Append(sLineBreak);
    end;
    for mFile in AFiles do
    begin
      mBuilder.Append(sLineBreak);
      mBuilder.Append(Format(UiText(TServerPackageText.FileHeader), [mFile.Name, mFile.Size]));
      mBuilder.Append(sLineBreak);
      mText := mFile.Text;
      if Length(mText) > cPreviewChars then
      begin
        mBuilder.Append(Copy(mText, 1, cPreviewChars)).Append(sLineBreak).Append(ACutNote);
      end
      else
      begin
        mBuilder.Append(mText);
      end;
      mBuilder.Append(sLineBreak);
    end;
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

class function TAtlasServerDiagnostics.ZipName(ANow: TDateTime): string;
begin
  Result := cZipPrefix + FormatDateTime('yyyy"-"mm"-"dd"-"hhnn', ANow) + '.zip';
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.Plugin.Diagnostics.ServerPackage', cTexts[TAtlasLanguage.German], cTexts[TAtlasLanguage.English]);

end.
