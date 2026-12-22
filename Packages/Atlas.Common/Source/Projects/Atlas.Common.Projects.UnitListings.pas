/// <summary>Threadsichere Ordnerlisten der Unit-Suche (#1016, #2624): Units je Ordner nach .pas und .dcu, einmal
/// gelesen.</summary>
/// <remarks>
/// Ordnerlisten der Unit-Suche (#1016, #2624): je Ordner die Units, die er enthält, getrennt nach .pas und .dcu. Der
/// Ordner wird einmal gelesen und dann aus dem Speicher beantwortet; Ordner mit offenem Makro bleiben leer. Die Klasse
/// ist threadsicher; gelesen wird außerhalb der Sperre, damit ein langsames Netzlaufwerk Fragen nach anderen Ordnern
/// nicht aufhält (#4019).</remarks>
unit Atlas.Common.Projects.UnitListings;

interface

uses
  System.SysUtils,
  System.Generics.Collections;

type
  /// <summary>Eine Unit in einem Ordner: Schreibweise des Namens und die Dateien, soweit es sie gibt.</summary>
  TUnitListedFiles = record
    /// <summary>Name ohne Endung, wie ihn das Dateisystem schreibt.</summary>
    Name: string;
    /// <summary>Pfad der .pas-Datei; '' ohne.</summary>
    Source: string;
    /// <summary>Pfad der .dcu-Datei; '' ohne.</summary>
    Compiled: string;
  end;

  TUnitFolderListings = class
  private
    FListFiles: TFunc<string, TArray<string>>;
    FLock: TObject;
    // Ordner (klein) -> Unit-Name (klein) -> Dateien. Unter FLock.
    FListings: TObjectDictionary<string, TDictionary<string, TUnitListedFiles>>;
    /// <summary>Unit-Dateien in AFolder nach Unit-Name, frisch gelesen; leer für Ordner mit offenem Makro. Der
    /// Aufrufer übernimmt das Objekt.</summary>
    function ReadFolder(const AFolder: string): TDictionary<string, TUnitListedFiles>;
    /// <summary>Unit-Dateien in AFolder nach Unit-Name, beim ersten Zugriff gelesen und gemerkt. Gehört der Klasse.
    /// </summary>
    function Listing(const AFolder: string): TDictionary<string, TUnitListedFiles>;
  public
    /// <summary>AListFiles liefert die Dateien eines Ordners (vollständige Pfade, mindestens .pas und .dcu); nil =
    /// alle Ordner leer.</summary>
    constructor Create(const AListFiles: TFunc<string, TArray<string>>);
    destructor Destroy; override;
    /// <summary>Gibt es AName (ohne Endung, Groß- und Kleinschreibung gleich) als .pas oder .dcu in AFolder?
    /// </summary>
    function Contains(const AFolder, AName: string): Boolean;
    /// <summary>Die Dateien zu AName in AFolder; False ohne.</summary>
    function Files(const AFolder, AName: string; out AFiles: TUnitListedFiles): Boolean;
    /// <summary>Namen aller Units in AFolder in der Schreibweise des Dateisystems.</summary>
    function Names(const AFolder: string): TArray<string>;
  end;

/// <summary>Enthält der Pfad ein offenes Makro "$(…)"?</summary>
function HasOpenMacro(const APath: string): Boolean;

implementation

uses
  Atlas.Common.Projects.Paths,
  Atlas.Text.Names;

function HasOpenMacro(const APath: string): Boolean;
begin
  Result := Pos('$(', APath) > 0;
end;

{ TUnitFolderListings }

constructor TUnitFolderListings.Create(const AListFiles: TFunc<string, TArray<string>>);
begin
  inherited Create;
  FListFiles := AListFiles;
  FLock := TObject.Create;
  FListings := TObjectDictionary<string, TDictionary<string, TUnitListedFiles>>.Create([doOwnsValues]);
end;

destructor TUnitFolderListings.Destroy;
begin
  FListings.Free;
  FLock.Free;
  inherited;
end;

/// <summary>Trägt die Datei AFileName in ANames ein, wenn sie eine .pas oder .dcu ist.</summary>
procedure AddListed(ANames: TDictionary<string, TUnitListedFiles>; const AFileName: string);
var
  mExtension, mKey: string;
  mListed: TUnitListedFiles;
begin
  mExtension := LowerCase(TProjectPaths.Extension(AFileName));
  if (mExtension <> '.pas') and (mExtension <> '.dcu') then
  begin
    Exit;
  end;
  mKey := LowerCase(TProjectPaths.BaseName(AFileName));
  if not ANames.TryGetValue(mKey, mListed) then
  begin
    mListed := Default(TUnitListedFiles);
  end;
  mListed.Name := TProjectPaths.BaseName(AFileName);
  if mExtension = '.pas' then
  begin
    mListed.Source := AFileName;
  end
  else
  begin
    mListed.Compiled := AFileName;
  end;
  ANames.AddOrSetValue(mKey, mListed);
end;

function TUnitFolderListings.ReadFolder(const AFolder: string): TDictionary<string, TUnitListedFiles>;
var
  mFileName: string;
begin
  Result := TDictionary<string, TUnitListedFiles>.Create;
  try
    if Assigned(FListFiles) and not HasOpenMacro(AFolder) then
    begin
      for mFileName in FListFiles(AFolder) do
      begin
        AddListed(Result, mFileName);
      end;
    end;
  except
    Result.Free;
    raise;
  end;
end;

function TUnitFolderListings.Listing(const AFolder: string): TDictionary<string, TUnitListedFiles>;
var
  mKey: string;
  mRead: TDictionary<string, TUnitListedFiles>;
begin
  mKey := TTextNames.FolderKey(AFolder);
  TMonitor.Enter(FLock);
  try
    if FListings.TryGetValue(mKey, Result) then
    begin
      Exit;
    end;
  finally
    TMonitor.Exit(FLock);
  end;
  mRead := ReadFolder(AFolder);
  TMonitor.Enter(FLock);
  try
    // Lasen zwei Threads denselben Ordner, gilt die erste Liste: Ein anderer Aufrufer kann sie schon benutzen.
    if FListings.TryGetValue(mKey, Result) then
    begin
      mRead.Free;
    end
    else
    begin
      Result := mRead;
      FListings.Add(mKey, Result);
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TUnitFolderListings.Files(const AFolder, AName: string; out AFiles: TUnitListedFiles): Boolean;
var
  mNames: TDictionary<string, TUnitListedFiles>;
begin
  mNames := Listing(AFolder);
  TMonitor.Enter(FLock);
  try
    Result := mNames.TryGetValue(LowerCase(AName), AFiles);
  finally
    TMonitor.Exit(FLock);
  end;
  if not Result then
  begin
    AFiles := Default(TUnitListedFiles);
  end;
end;

function TUnitFolderListings.Contains(const AFolder, AName: string): Boolean;
var
  mFiles: TUnitListedFiles;
begin
  Result := Files(AFolder, AName, mFiles);
end;

function TUnitFolderListings.Names(const AFolder: string): TArray<string>;
var
  mNames: TDictionary<string, TUnitListedFiles>;
  mListed: TUnitListedFiles;
  mResult: TList<string>;
begin
  mNames := Listing(AFolder);
  mResult := TList<string>.Create;
  try
    TMonitor.Enter(FLock);
    try
      for mListed in mNames.Values do
      begin
        mResult.Add(mListed.Name);
      end;
    finally
      TMonitor.Exit(FLock);
    end;
    Result := mResult.ToArray;
  finally
    mResult.Free;
  end;
end;

end.
