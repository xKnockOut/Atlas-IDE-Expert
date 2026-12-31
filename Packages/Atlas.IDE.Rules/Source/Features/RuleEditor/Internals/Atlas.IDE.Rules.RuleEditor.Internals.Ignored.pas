/// <summary>Ignorierte Widersprüche je Einstellungsdatei, lokal abgelegt, ohne VCL und Open Tools API.</summary>
/// <remarks>
/// Ignorierte Widersprüche je Einstellungsdatei (#2612), ohne VCL und Open Tools API: „Ignorieren“ im Hinweis des
/// Regel-Editors merkt sich den Schlüssel des Widerspruchs (TAtlasRuleConflicts, "method-order.placement") für die
/// bearbeitete atlas.json bzw. die globale Datei. Die Ablage liegt lokal je Datei, nicht im Repository:
///   %LOCALAPPDATA%\Atlas\ruleconflicts\&lt;schlüssel&gt;.json (Schlüssel wie die Projekt-Zusammenfassung #592,
///   SummaryKeyOf des Dateipfads), Format 1, UTF-8 ohne BOM:
///     {"format": 1, "file": "C:\\Projekte\\App\\atlas.json", "ignored": ["method-order.placement"]}
/// Lesen und Schreiben über TAtlasDataFile: atomar ersetzt, eine unbrauchbare Datei liegt danach als .defekt daneben,
/// eine beim Lesen gesperrte wird nicht überschrieben.</remarks>
unit Atlas.IDE.Rules.RuleEditor.Internals.Ignored;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Files.DataFile;

type
  TAtlasIgnoredConflicts = class
  private
    /// <summary>Liest die Ablage AFileName nach AIds (nil ohne brauchbaren Inhalt); das Ergebnis sagt, ob sie
    /// geschrieben werden darf.</summary>
    class function Read(const AFileName: string; out AIds: TArray<string>): TAtlasDataLoad; static;
  public const
    cFolderName = 'ruleconflicts';
    cFormat = 1;
  public
    /// <summary>%LOCALAPPDATA%\Atlas\ruleconflicts.</summary>
    class function Folder: string; static;
    /// <summary>Datei zur Einstellungsdatei AConfigFile in AFolder (%LOCALAPPDATA%\Atlas\ruleconflicts).</summary>
    class function FileFor(const AFolder, AConfigFile: string): string; static;
    /// <summary>Ignorierte Schlüssel aus dem Text der Ablage; nil bei unbrauchbarem Text (AValid False).</summary>
    class function Parse(const AText: string; out AValid: Boolean): TArray<string>; static;
    /// <summary>Text der Ablage für AConfigFile mit den Schlüsseln AIds.</summary>
    class function ToJson(const AConfigFile: string; const AIds: TArray<string>): string; static;
    /// <summary>Ignorierte Schlüssel von AConfigFile; nil ohne Datei, Ordner oder Dateinamen.</summary>
    class function Load(const AFolder, AConfigFile: string): TArray<string>; static;
    /// <summary>Hängt AId an die Ablage von AConfigFile (nur einmal); False, wenn sie sich nicht schreiben lässt.
    /// </summary>
    class function Add(const AFolder, AConfigFile, AId: string): Boolean; static;
    /// <summary>Steht AId unter den ignorierten (ohne Groß-/Kleinschreibung)?</summary>
    class function Contains(const AIds: TArray<string>; const AId: string): Boolean; static;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.IOUtils,
  System.JSON,
  System.StrUtils,
  Atlas.Text.Json,
  Atlas.Plugin.Projects.Summary.Json,
  Atlas.Text.AppData;

const
  // Art der Ablage im Protokoll (ohne Pfad).
  cKind = 'Ignorierte Widersprüche'; // german-ok
  cFormatKey = 'format';
  cFileKey = 'file';
  cIgnoredKey = 'ignored';

{ TAtlasIgnoredConflicts }

class function TAtlasIgnoredConflicts.Folder: string;
begin
  Result := TPath.Combine(TPath.Combine(TAppData.Local, 'Atlas'), cFolderName);
end;

class function TAtlasIgnoredConflicts.FileFor(const AFolder, AConfigFile: string): string;
begin
  Result := SummaryFileFor(AFolder, AConfigFile);
end;

class function TAtlasIgnoredConflicts.Contains(const AIds: TArray<string>; const AId: string): Boolean;
begin
  Result := MatchText(AId, AIds);
end;

class function TAtlasIgnoredConflicts.Parse(const AText: string; out AValid: Boolean): TArray<string>;
var
  mRoot: TJSONValue;
  mItems: TJSONValue;
  mItem: TJSONValue;
  mId: string;
begin
  Result := nil;
  mRoot := TJSONObject.ParseJSONValue(AText);
  try
    AValid := mRoot is TJSONObject;
    if not AValid then
    begin
      Exit;
    end;
    mItems := TJSONObject(mRoot).GetValue(cIgnoredKey);
    if mItems is TJSONArray then
    begin
      for mItem in TJSONArray(mItems) do
      begin
        mId := '';
        // TJSONNumber erbt in Delphi 12 und FPC von TJSONString: Zahlen gehören nicht in die Liste.
        if (mItem is TJSONString) and not (mItem is TJSONNumber) then
        begin
          mId := TJSONString(mItem).Value;
        end;
        if (mId <> '') and not Contains(Result, mId) then
        begin
          Result := Result + [mId];
        end;
      end;
    end;
  finally
    mRoot.Free;
  end;
end;

class function TAtlasIgnoredConflicts.ToJson(const AConfigFile: string; const AIds: TArray<string>): string;
var
  mRoot: TJSONObject;
begin
  mRoot := TJSONObject.Create;
  try
    mRoot.AddPair(cFormatKey, TJSONNumber.Create(cFormat));
    mRoot.AddPair(cFileKey, AConfigFile);
    mRoot.AddPair(cIgnoredKey, TJsonBuild.Strings(AIds));
    Result := mRoot.ToJSON([]);
  finally
    mRoot.Free;
  end;
end;

class function TAtlasIgnoredConflicts.Read(const AFileName: string; out AIds: TArray<string>): TAtlasDataLoad;
var
  mIds: TArray<string>;
begin
  mIds := nil;
  Result := TAtlasDataFile.Load(AFileName, cKind,
    function(const AText: string): Boolean
    var
      mValid: Boolean;
    begin
      mIds := Parse(AText, mValid);
      Result := mValid;
    end);
  AIds := mIds;
end;

class function TAtlasIgnoredConflicts.Load(const AFolder, AConfigFile: string): TArray<string>;
begin
  Result := nil;
  if (AFolder <> '') and (Trim(AConfigFile) <> '') then
  begin
    Read(FileFor(AFolder, AConfigFile), Result);
  end;
end;

class function TAtlasIgnoredConflicts.Add(const AFolder, AConfigFile, AId: string): Boolean;
var
  mFile: string;
  mIds: TArray<string>;
begin
  Result := False;
  if (AFolder = '') or (Trim(AConfigFile) = '') or (AId = '') then
  begin
    Exit;
  end;
  mFile := FileFor(AFolder, AConfigFile);
  // Eine vorhandene, nicht lesbare Ablage nicht überschreiben: ihr Inhalt ginge verloren (unbrauchbare legt Load
  // als .defekt beiseite).
  if not TAtlasDataFile.Writable(Read(mFile, mIds)) then
  begin
    Exit;
  end;
  if not Contains(mIds, AId) then
  begin
    mIds := mIds + [AId];
  end;
  try
    TAtlasDataFile.Write(mFile, ToJson(AConfigFile, mIds));
    Result := True;
  except
    on E: Exception do
    begin
      TAtlasDataFile.ReportNotWritten(cKind, E);
    end;
  end;
end;

end.
