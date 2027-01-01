/// <summary>Ordnerlisten und Dateizugriffe für Unit-Suche und Indexaufbau, geteilt von allen Projekten des
/// Servers.</summary>
/// <remarks>
/// Host-Rolle Core: Ordnerlisten und Dateizugriffe für Unit-Suche und Indexaufbau der Arbeitsbereiche.
/// Die Listen der .pas- und .dcu-Dateien je Ordner teilen sich alle Projekte des Servers.</remarks>
unit Core.Workspace.Listings;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Projects.Contract.UnitLookup,
  Atlas.Common.Index.ProjectFiles,
  Atlas.Common.Documents.Contract;

type
  /// <summary>.pas-Dateien (für uses-unit-not-found auch .dcu, #1016) je Ordner, geteilt von allen Projekten
  /// des Servers. Neu gelesen, wenn sich der Ordner geändert hat (Datei hinzugefügt oder entfernt).</summary>
  TSharedUnitListings = class
  private type
    TListing = record
      Stamp: TDateTime;
      Files: TArray<string>;
    end;
  private
    class var FLock: TObject;
    class var FListings: TDictionary<string, TListing>;
    /// <summary>Gemerkte Liste zu AKey in AFiles; False, wenn es keine gibt oder der Ordner den Stand AStamp nicht mehr
    /// hat.</summary>
    class function Cached(const AKey: string; AStamp: TDateTime; out AFiles: TArray<string>): Boolean; static;
  public
    /// <summary>Legt Sperre und Zwischenspeicher an.</summary>
    class constructor Create;
    /// <summary>Gibt Sperre und Zwischenspeicher frei.</summary>
    class destructor Destroy;
    /// <summary>.pas-Dateien des Ordners.</summary>
    class function List(AFolder: string): TArray<string>; static;
    /// <summary>.pas- und .dcu-Dateien des Ordners.</summary>
    class function ListUnitFiles(AFolder: string): TArray<string>; static;
    /// <summary>Dateien in AFolder nach APattern, gemerkt bis zur nächsten Änderung des Ordners; leer ohne
    /// Ordner.</summary>
    class function Listed(const AFolder, APattern: string): TArray<string>; static;
    /// <summary>Leert die Listen. Für Tests: Je Testordner bliebe sonst ein Eintrag bis Programmende.</summary>
    class procedure Clear; static;
    /// <summary>List als Rückruf.</summary>
    class function ListFunc: TFunc<string, TArray<string>>; static;
    /// <summary>ListUnitFiles als Rückruf.</summary>
    class function ListUnitFilesFunc: TFunc<string, TArray<string>>; static;
  end;

  /// <summary>Dateizugriffe als Rückrufe für Unit-Suche, Projektleser und Indexaufbau; nicht lesbare Ordner und
  /// Dateien tragen nichts bei.</summary>
  TCoreFileAccess = class
  public
    /// <summary>Unterordner von AFolder, ungeteilt.</summary>
    class function Folders(AFolder: string): TArray<string>; static;
    /// <summary>.pas-Dateien von AFolder, ungeteilt (#648: alle Units der Such- und Bibliothekspfade).</summary>
    class function PasFiles(const AFolder: string): TArray<string>; static;
    /// <summary>True, wenn die Datei AFileName existiert.</summary>
    class function Exists(AFileName: string): Boolean; static;
    /// <summary>Änderungszeit (UTC) und Größe der Datei (#2624); False, wenn sie fehlt oder nicht lesbar ist.
    /// </summary>
    class function Stat(const AFileName: string; out AStamp: TDateTime; out ASize: Int64): Boolean; static;
    /// <summary>Text der Datei in ihrer Kodierung; False, wenn sie fehlt oder nicht lesbar ist.</summary>
    class function ReadText(const AFileName: string; const AEncodings: IFileEncodings;
      out AText: string): Boolean; static;
    /// <summary>Unterordner eines Ordners als Funktion; eine anonyme Methode je Rückruf statt einer Methodenreferenz,
    /// weil der Compiler diese intern abbricht (EListError).</summary>
    class function FoldersFunc: TFunc<string, TArray<string>>; static;
    /// <summary>.pas-Dateien eines Ordners als Funktion.</summary>
    class function PasFilesFunc: TIndexListUnits; static;
    /// <summary>Exists als Funktion.</summary>
    class function ExistsFunc: TFunc<string, Boolean>; static;
    /// <summary>ReadText als Funktion.</summary>
    class function ReadTextFunc(const AEncodings: IFileEncodings): TUnitLookupReadText; static;
    /// <summary>Stat als Funktion.</summary>
    class function StatFunc: TUnitLookupFileStat; static;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Text.Locked,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Text.Files,
  Atlas.Text.PathKeys;

{ TSharedUnitListings }

class constructor TSharedUnitListings.Create;
begin
  FLock := TAtlasSharedLock.New;
  FListings := TDictionary<string, TListing>.Create;
end;

class destructor TSharedUnitListings.Destroy;
begin
  FListings.Free;
  FLock.Free;
end;

class function TSharedUnitListings.Cached(const AKey: string; AStamp: TDateTime; out AFiles: TArray<string>): Boolean;
var
  mListing: TListing;
begin
  TMonitor.Enter(FLock);
  try
    Result := FListings.TryGetValue(AKey, mListing) and (mListing.Stamp = AStamp);
    AFiles := mListing.Files;
  finally
    TMonitor.Exit(FLock);
  end;
end;

class function TSharedUnitListings.List(AFolder: string): TArray<string>;
begin
  Result := Listed(AFolder, '*.pas');
end;

class function TSharedUnitListings.ListUnitFiles(AFolder: string): TArray<string>;
begin
  Result := Listed(AFolder, '*.pas') + Listed(AFolder, '*.dcu');
end;

class function TSharedUnitListings.Listed(const AFolder, APattern: string): TArray<string>;
var
  mKey: string;
  mListing: TListing;
begin
  Result := nil;
  try
    if not TDirectory.Exists(AFolder) then
    begin
      Exit;
    end;
    mListing.Stamp := TDirectory.GetLastWriteTime(AFolder);
    mKey := TPathKeys.KeyOf(AFolder) + '|' + APattern;
    if Cached(mKey, mListing.Stamp, Result) then
    begin
      Exit;
    end;
    mListing.Files := TDirectory.GetFiles(AFolder, APattern);
    TMonitor.Enter(FLock);
    try
      FListings.AddOrSetValue(mKey, mListing);
    finally
      TMonitor.Exit(FLock);
    end;
    Result := mListing.Files;
  except
    // Nicht lesbare Ordner (Rechte, Netzlaufwerk) tragen nichts bei.
    on E: Exception do
    begin
      if not TTextFiles.IsFileError(E) then
      begin
        raise;
      end;
      Result := nil;
    end;
  end;
end;

class procedure TSharedUnitListings.Clear;
begin
  TMonitor.Enter(FLock);
  try
    FListings.Clear;
  finally
    TMonitor.Exit(FLock);
  end;
end;

class function TSharedUnitListings.ListFunc: TFunc<string, TArray<string>>;
begin
  Result :=
    function(AFolder: string): TArray<string>
    begin
      Result := List(AFolder);
    end;
end;

class function TSharedUnitListings.ListUnitFilesFunc: TFunc<string, TArray<string>>;
begin
  Result :=
    function(AFolder: string): TArray<string>
    begin
      Result := ListUnitFiles(AFolder);
    end;
end;

{ TCoreFileAccess }

class function TCoreFileAccess.Folders(AFolder: string): TArray<string>;
begin
  Result := nil;
  try
    if TDirectory.Exists(AFolder) then
    begin
      Result := TDirectory.GetDirectories(AFolder);
    end;
  except
    on E: Exception do
    begin
      if not TTextFiles.IsFileError(E) then
      begin
        raise;
      end;
      Result := nil;
    end;
  end;
end;

class function TCoreFileAccess.PasFiles(const AFolder: string): TArray<string>;
begin
  Result := nil;
  try
    if TDirectory.Exists(AFolder) then
    begin
      Result := TDirectory.GetFiles(AFolder, '*.pas');
    end;
  except
    // Nicht lesbare Ordner (Rechte, Netzlaufwerk) tragen nichts bei.
    on E: Exception do
    begin
      if not TTextFiles.IsFileError(E) then
      begin
        raise;
      end;
      Result := nil;
    end;
  end;
end;

class function TCoreFileAccess.Exists(AFileName: string): Boolean;
begin
  Result := FileExists(AFileName);
end;

class function TCoreFileAccess.Stat(const AFileName: string; out AStamp: TDateTime; out ASize: Int64): Boolean;
begin
  AStamp := 0;
  ASize := 0;
  Result := FileExists(AFileName);
  if Result then
  try
    AStamp := TFile.GetLastWriteTimeUtc(AFileName);
    ASize := TFile.GetSize(AFileName);
  except
    on E: Exception do
    begin
      if not TTextFiles.IsFileError(E) then
      begin
        raise;
      end;
      Result := False;
    end;
  end;
end;

class function TCoreFileAccess.ReadText(const AFileName: string; const AEncodings: IFileEncodings;
  out AText: string): Boolean;
var
  mFormat: TFileFormat;
begin
  Result := FileExists(AFileName);
  AText := '';
  if Result then
  try
    AText := TFileEncoding.LoadFromFile(AFileName, AEncodings, mFormat);
  except
    on E: Exception do
    begin
      if not (TTextFiles.IsFileError(E) or (E is EFileEncodingError)) then
      begin
        raise;
      end;
      Result := False;
    end;
  end;
end;

class function TCoreFileAccess.FoldersFunc: TFunc<string, TArray<string>>;
begin
  Result :=
    function(AFolder: string): TArray<string>
    begin
      Result := Folders(AFolder);
    end;
end;

class function TCoreFileAccess.PasFilesFunc: TIndexListUnits;
begin
  Result :=
    function(const AFolder: string): TArray<string>
    begin
      Result := PasFiles(AFolder);
    end;
end;

class function TCoreFileAccess.ExistsFunc: TFunc<string, Boolean>;
begin
  Result :=
    function(AFileName: string): Boolean
    begin
      Result := Exists(AFileName);
    end;
end;

class function TCoreFileAccess.ReadTextFunc(const AEncodings: IFileEncodings): TUnitLookupReadText;
begin
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := ReadText(AFileName, AEncodings, AText);
    end;
end;

class function TCoreFileAccess.StatFunc: TUnitLookupFileStat;
begin
  Result :=
    function(const AFileName: string; out AStamp: TDateTime; out ASize: Int64): Boolean
    begin
      Result := Stat(AFileName, AStamp, ASize);
    end;
end;

end.
