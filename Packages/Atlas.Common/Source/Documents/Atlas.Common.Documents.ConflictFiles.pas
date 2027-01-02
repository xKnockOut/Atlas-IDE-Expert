/// <summary>Findet Formulare, Includes und Projektdateien mit ungelösten Merge-Konflikten.</summary>
/// <remarks>
/// Begleitdateien mit Konfliktmarken (#1892): Ein Merge hinterlässt Marken auch in Dateien, die keine Unit sind
/// (.dfm, .fmx, .inc, .dproj, .groupproj). Die Prüfregeln laufen dort nicht; gemeldet wird nur merge-conflict-marker.
/// Grundlage für --check und get_diagnostics, die sonst nur Quelltexte sammeln.</remarks>
unit Atlas.Common.Documents.ConflictFiles;

interface

uses
  Atlas.Common.Documents.Contract;

type
  /// <summary>Begleitdateien von Units und Projekten, in denen Konfliktmarken stehen.</summary>
  TConflictFiles = class
  public
    /// <summary>Ist AFileName ein Formular, ein Include oder eine Projektdatei (nach der Endung)?</summary>
    class function IsCompanion(const AFileName: string): Boolean; static;
    /// <summary>Begleitdateien mit Marken unter AFolder samt Unterordnern, sortiert; nil ohne den Ordner.</summary>
    class function Under(const AFolder: string; const AEncodings: IFileEncodings): TArray<string>; static;
    /// <summary>Begleitdateien mit Marken neben AUnits (.pas, .dpr, .dpk), sortiert: die gleichnamigen Formulare,
    /// dazu Includes und Projektdateien ihrer Ordner. Formulare anderer Units im selben Ordner gehören nicht dazu.
    /// </summary>
    class function Beside(const AUnits: TArray<string>; const AEncodings: IFileEncodings): TArray<string>; static;
  end;

implementation

uses
  System.Classes,
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Text.ConflictMarkers,
  Atlas.Text.PathKeys,
  Atlas.Common.Documents.FileEncoding;

const
  cFormExtensions: array[0..1] of string = ('.dfm', '.fmx');
  cSharedExtensions: array[0..2] of string = ('.inc', '.dproj', '.groupproj');

/// <summary>Ist AFileName ein Formular?</summary>
function IsForm(const AFileName: string): Boolean;
begin
  Result := MatchText(ExtractFileExt(AFileName), cFormExtensions);
end;

/// <summary>Enthält AFileName Konfliktmarken? False, wenn die Datei nicht lesbar ist.</summary>
function IsMarked(const AFileName: string; const AEncodings: IFileEncodings): Boolean;
var
  mFormat: TFileFormat;
begin
  try
    Result := TConflictMarkers.HasMarkers(TFileEncoding.LoadFromFile(AFileName, AEncodings, mFormat));
  except
    on EInOutError do
      Result := False;
    on EStreamError do
      Result := False;
  end;
end;

/// <summary>Dateien aus AFiles, die ein Begleiter sind, Marken enthalten und zu AForms passen (Formular ohne Endung in
/// Kleinbuchstaben; nil = jedes Formular).</summary>
function Marked(const AFiles: TArray<string>; AForms: THashSet<string>;
  const AEncodings: IFileEncodings): TArray<string>;
var
  mFile: string;
begin
  Result := nil;
  for mFile in AFiles do
  begin
    if TConflictFiles.IsCompanion(mFile) and
      ((AForms = nil) or not IsForm(mFile) or AForms.Contains(TPathKeys.KeyOf(ChangeFileExt(mFile, '')))) and
      IsMarked(mFile, AEncodings) then
    begin
      Result := Result + [mFile];
    end;
  end;
end;

{ TConflictFiles }

class function TConflictFiles.IsCompanion(const AFileName: string): Boolean;
begin
  Result := IsForm(AFileName) or MatchText(ExtractFileExt(AFileName), cSharedExtensions);
end;

class function TConflictFiles.Under(const AFolder: string; const AEncodings: IFileEncodings): TArray<string>;
begin
  Result := nil;
  if TDirectory.Exists(AFolder) then
  begin
    Result := Marked(TDirectory.GetFiles(AFolder, '*.*', TSearchOption.soAllDirectories), nil, AEncodings);
    TArray.Sort<string>(Result);
  end;
end;

class function TConflictFiles.Beside(const AUnits: TArray<string>; const AEncodings: IFileEncodings): TArray<string>;
var
  mUnit, mFolder: string;
  mForms: THashSet<string>;
  // Schlüssel des Ordners und seine Schreibweise: Derselbe Ordner zählt einmal.
  mFolders: TDictionary<string, string>;
begin
  Result := nil;
  mForms := THashSet<string>.Create;
  mFolders := TDictionary<string, string>.Create;
  try
    for mUnit in AUnits do
    begin
      mForms.Add(TPathKeys.KeyOf(ChangeFileExt(mUnit, '')));
      mFolder := ExtractFileDir(mUnit);
      mFolders.TryAdd(TPathKeys.KeyOf(mFolder), mFolder);
    end;
    for mFolder in mFolders.Values do
    begin
      if TDirectory.Exists(mFolder) then
      begin
        Result := Result + Marked(TDirectory.GetFiles(mFolder), mForms, AEncodings);
      end;
    end;
  finally
    mFolders.Free;
    mForms.Free;
  end;
  TArray.Sort<string>(Result);
end;

end.
