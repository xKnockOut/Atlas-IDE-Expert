/// <summary>Liste der Dateien, die ein Skript der CI erzeugt (Tools/CI/generated-files.json, #3855).</summary>
/// <remarks>
/// Der Server liest sie für get_generated_files und check_ci (Core.CheckCi.Plan), das Plugin für die Hinweisleiste im
/// Editor (Atlas.IDE.VersionControl.GeneratedFiles.Hosting.Notice), Tools/Check-GeneratedUntouched.ps1 für die CI.
/// Aufbau:
///   { "files": [ { "path": "docs/Regeln.md", "script": "Tools/Update-RuleCatalog.ps1" } ],
///     "mixed": [ { "path": "README.md", "script": "…", "numbersIn": ["check rules"] } ] }
/// files sind ganz erzeugt; path ist eine Git-Pfadangabe (* für beliebig viele Zeichen, auch "/"). mixed sind von Hand
/// gepflegt, erzeugt sind darin nur die Zahlen in Zeilen, die einen der Texte aus numbersIn enthalten.</remarks>
unit Atlas.Text.GeneratedFiles;

interface

type
  /// <summary>Eine erzeugte Datei bzw. ein Eintrag der Liste.</summary>
  TTextGeneratedFile = record
    /// <summary>Pfad relativ zur Wurzel des Repositorys, mit "/"; in der Liste mit Platzhalter * erlaubt.</summary>
    Path: string;
    /// <summary>Skript, das die Datei schreibt (z. B. Tools/Update-ConfigDoc.ps1).</summary>
    Script: string;
    /// <summary>Gemischte Datei: Texte, an denen die Zeilen mit erzeugten Zahlen zu erkennen sind; leer bei einer
    /// ganz erzeugten Datei.</summary>
    NumbersIn: TArray<string>;
  end;

  /// <summary>Inhalt der Liste.</summary>
  TTextGeneratedTable = record
    /// <summary>Ganz erzeugte Dateien.</summary>
    Files: TArray<TTextGeneratedFile>;
    /// <summary>Von Hand gepflegte Dateien mit erzeugten Zahlen.</summary>
    Mixed: TArray<TTextGeneratedFile>;
  end;

  TTextGeneratedFiles = class
  public const
    /// <summary>Ort der Liste relativ zur Wurzel des Repositorys.</summary>
    cTableFile = 'Tools/CI/generated-files.json';
  public
    /// <summary>Liest die Liste; False (mit leerer ATable) bei ungültigem JSON, ohne files oder bei einem Eintrag
    /// ohne path, script bzw. (in mixed) numbersIn. Ohne mixed gibt es keine gemischten Dateien.</summary>
    class function TryParse(const AJson: string; out ATable: TTextGeneratedTable): Boolean; static;
    /// <summary>Erster Eintrag aus AEntries, auf den APath passt; AFile trägt dann APath statt der Pfadangabe.
    /// </summary>
    class function Find(const AEntries: TArray<TTextGeneratedFile>; const APath: string; out AFile: TTextGeneratedFile):
      Boolean; static;
    /// <summary>Wie Find für einen Pfad aus dem Dateisystem von Windows: Groß-/Kleinschreibung zählt nicht.</summary>
    class function FindFile(const AEntries: TArray<TTextGeneratedFile>; const APath: string;
      out AFile: TTextGeneratedFile): Boolean; static;
    /// <summary>Unterscheiden sich AOld und ANew der gemischten Datei AFile, und zwar nur in den Ziffern der
    /// erzeugten Zeilen? Zeilenenden zählen nicht.</summary>
    class function OnlyNumbersChanged(const AFile: TTextGeneratedFile; const AOld, ANew: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.Text.Lines,
  Atlas.Text.Wildcards;

/// <summary>Liest die Einträge der Liste AName; False, wenn AName keine Liste von Objekten mit path und script ist.
/// Mit AWithNumbers verlangt jeder Eintrag zusätzlich numbersIn.</summary>
function TryEntries(ARoot: TJSONObject; const AName: string; AWithNumbers: Boolean;
  out AEntries: TArray<TTextGeneratedFile>): Boolean;
var
  mItems: TJSONArray;
  mItem: TJSONObject;
  mIndex: Integer;
begin
  AEntries := nil;
  mItems := TJsonRead.Items(ARoot, AName);
  Result := mItems <> nil;
  if not Result then
  begin
    Exit;
  end;
  SetLength(AEntries, mItems.Count);
  for mIndex := 0 to High(AEntries) do
  begin
    mItem := TJsonRead.AsObject(mItems.Items[mIndex]);
    AEntries[mIndex].Path := TJsonRead.TrimmedText(mItem, 'path');
    AEntries[mIndex].Script := TJsonRead.TrimmedText(mItem, 'script');
    AEntries[mIndex].NumbersIn := TJsonRead.TrimmedStrings(mItem, 'numbersIn');
    Result := Result and (AEntries[mIndex].Path <> '') and (AEntries[mIndex].Script <> '') and
      (not AWithNumbers or (AEntries[mIndex].NumbersIn <> nil));
  end;
end;

class function TTextGeneratedFiles.TryParse(const AJson: string; out ATable: TTextGeneratedTable): Boolean;
var
  mRoot: TJSONObject;
begin
  ATable := Default(TTextGeneratedTable);
  mRoot := TJsonRead.ParseObject(AJson);
  try
    Result := TryEntries(mRoot, 'files', False, ATable.Files) and
      ((TJsonRead.Value(mRoot, 'mixed') = nil) or TryEntries(mRoot, 'mixed', True, ATable.Mixed));
  finally
    mRoot.Free;
  end;
  if not Result then
  begin
    ATable := Default(TTextGeneratedTable);
  end;
end;

/// <summary>Erster Eintrag, dessen Pfadangabe auf APath passt; AFile trägt dann APath.</summary>
function FindEntry(const AEntries: TArray<TTextGeneratedFile>; const APath: string; AIgnoreCase: Boolean;
  out AFile: TTextGeneratedFile): Boolean;
var
  mEntry: TTextGeneratedFile;
begin
  AFile := Default(TTextGeneratedFile);
  Result := False;
  for mEntry in AEntries do
  begin
    if TTextWildcards.Match(mEntry.Path, APath, AIgnoreCase) then
    begin
      AFile := mEntry;
      AFile.Path := APath;
      Exit(True);
    end;
  end;
end;

class function TTextGeneratedFiles.Find(const AEntries: TArray<TTextGeneratedFile>; const APath: string;
  out AFile: TTextGeneratedFile): Boolean;
begin
  Result := FindEntry(AEntries, APath, False, AFile);
end;

class function TTextGeneratedFiles.FindFile(const AEntries: TArray<TTextGeneratedFile>; const APath: string;
  out AFile: TTextGeneratedFile): Boolean;
begin
  Result := FindEntry(AEntries, APath, True, AFile);
end;

/// <summary>Enthält ALine einen der Texte aus AMarks (ohne Groß-/Kleinschreibung)?</summary>
function HasMark(const ALine: string; const AMarks: TArray<string>): Boolean;
var
  mMark, mLine: string;
begin
  Result := False;
  mLine := ALine.ToLowerInvariant;
  for mMark in AMarks do
  begin
    Result := Result or mLine.Contains(mMark.ToLowerInvariant);
  end;
end;

/// <summary>ALine, jede Folge von Ziffern durch ein "#" ersetzt.</summary>
function WithoutNumbers(const ALine: string): string;
var
  mIndex, mLength: Integer;
begin
  SetLength(Result, ALine.Length);
  mLength := 0;
  for mIndex := 1 to ALine.Length do
  begin
    if not CharInSet(ALine[mIndex], ['0'..'9']) then
    begin
      Inc(mLength);
      Result[mLength] := ALine[mIndex];
    end
    else if (mIndex = 1) or not CharInSet(ALine[mIndex - 1], ['0'..'9']) then
    begin
      Inc(mLength);
      Result[mLength] := '#';
    end;
  end;
  SetLength(Result, mLength);
end;

/// <summary>AText mit #10 als Umbruch, die Zahlen in den Zeilen mit einem der Texte aus AMarks ersetzt.</summary>
function Normalized(const AText: string; const AMarks: TArray<string>): string;
var
  mLines: TArray<string>;
  mIndex: Integer;
begin
  mLines := TTextLines.SplitLines(AText);
  for mIndex := 0 to High(mLines) do
  begin
    if HasMark(mLines[mIndex], AMarks) then
    begin
      mLines[mIndex] := WithoutNumbers(mLines[mIndex]);
    end;
  end;
  Result := TTextLines.JoinLines(mLines, #10);
end;

class function TTextGeneratedFiles.OnlyNumbersChanged(const AFile: TTextGeneratedFile; const AOld, ANew: string):
  Boolean;
begin
  Result := (TTextLines.NormalizeLineBreaks(AOld, #10) <> TTextLines.NormalizeLineBreaks(ANew, #10)) and
    (Normalized(AOld, AFile.NumbersIn) = Normalized(ANew, AFile.NumbersIn));
end;

end.
