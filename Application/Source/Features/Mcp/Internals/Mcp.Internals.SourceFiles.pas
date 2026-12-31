/// <summary>Anlegen und Löschen von Quelldateien durch refactor (#2150).</summary>
/// <remarks>
/// Neue Dateien als UTF-8 mit BOM und CRLF wie neue Units der IDE; Fehler beim Löschen als Text statt als
/// Ausnahme.</remarks>
unit Mcp.Internals.SourceFiles;

interface

uses
  Mcp.Internals.EditTools;

type
  /// <summary>Dateioperationen für TMcpEditTools.Files.</summary>
  TMcpSourceFiles = class
  public
    /// <summary>Neue Dateien als UTF-8 mit BOM und CRLF anlegen, Dateien von der Platte löschen.</summary>
    class function Operations: TMcpFileOperations; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Text.Files,
  Mcp.Contract.Errors;

/// <summary>Neue Datei aus refactor (#2150): UTF-8 mit BOM und CRLF wie neue Units der IDE, Ordner wird angelegt.
/// </summary>
procedure CreateSourceFile(const AFileName, AText: string);
begin
  if (ExtractFileDir(AFileName) <> '') and not ForceDirectories(ExtractFileDir(AFileName)) then
  begin
    raise EMcpToolError.CreateFmt('%s: %s', [ExtractFileDir(AFileName), SysErrorMessage(TTextFiles.LastOSError)]);
  end;
  TFileEncoding.SaveToFile(AFileName, AText, TFileFormat.Create(TFileEncodingKind.Utf8Bom, TLineBreakStyle.CRLF));
end;

/// <summary>Gelöschte Datei aus refactor (#2150), z. B. beim sicheren Löschen einer Unit.</summary>
function DeleteSourceFile(const AFileName: string; out AError: string): Boolean;
begin
  AError := '';
  Result := System.SysUtils.DeleteFile(AFileName);
  if not Result then
  begin
    AError := SysErrorMessage(TTextFiles.LastOSError);
  end;
end;

{ TMcpSourceFiles }

class function TMcpSourceFiles.Operations: TMcpFileOperations;
begin
  Result := Default(TMcpFileOperations);
  Result.CreateFile := CreateSourceFile;
  Result.DeleteFile := DeleteSourceFile;
end;

end.
