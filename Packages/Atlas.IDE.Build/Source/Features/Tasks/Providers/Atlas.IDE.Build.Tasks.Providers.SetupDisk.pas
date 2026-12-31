/// <summary>Dateizugriff für „Projektaufgaben einrichten“ (#2298) auf der Platte.</summary>
/// <remarks>Geschrieben wird in der Kodierung der gelesenen Datei (BOM, UTF-16, ANSI wie sie ist); eine neue Datei ist
/// UTF-8 ohne BOM. Fehlende und nicht lesbare Dateien sind ein Ergebnis, keine Ausnahme.</remarks>
unit Atlas.IDE.Build.Tasks.Providers.SetupDisk;

interface

uses
  System.Generics.Collections,
  Atlas.Plugin.Files.TextFile,
  Atlas.IDE.Build.Tasks.Contract.Setup;

type
  /// <summary>Zugriff auf der Platte, der sich die Kodierung gelesener Dateien merkt.</summary>
  TAtlasTaskSetupDisk = class(TInterfacedObject, IAtlasTaskSetupDisk)
  private
    /// <summary>Gelesene Dateien mit ihrer Kodierung, je Pfad.</summary>
    FRead: TDictionary<string, TAtlasTextFileContent>;
    /// <summary>Siehe TAtlasTaskSetupListFiles.</summary>
    function ListFiles(const AFolder, AMask: string): TArray<string>;
    /// <summary>Siehe TAtlasTaskSetupReadText.</summary>
    function ReadText(const AFileName: string; out AText: string): Boolean;
    /// <summary>Siehe TAtlasTaskSetupWriteText.</summary>
    function WriteText(const AFileName, AText: string; out AError: string): Boolean;
  public
    /// <summary>Beginnt ohne gelesene Dateien.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <inheritdoc/>
    function Files: TAtlasTaskSetupFiles;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils;

{ TAtlasTaskSetupDisk }

constructor TAtlasTaskSetupDisk.Create;
begin
  inherited Create;
  FRead := TDictionary<string, TAtlasTextFileContent>.Create;
end;

destructor TAtlasTaskSetupDisk.Destroy;
begin
  FRead.Free;
  inherited Destroy;
end;

function TAtlasTaskSetupDisk.ListFiles(const AFolder, AMask: string): TArray<string>;
var
  mPath: string;
begin
  Result := nil;
  if (AFolder = '') or not TDirectory.Exists(AFolder) then
  begin
    Exit;
  end;
  try
    for mPath in TDirectory.GetFiles(AFolder, AMask) do
    begin
      Result := Result + [ExtractFileName(mPath)];
    end;
  except
    on EInOutError do
    begin
      Result := nil;
    end;
    on EArgumentException do
    begin
      Result := nil;
    end;
  end;
end;

function TAtlasTaskSetupDisk.ReadText(const AFileName: string; out AText: string): Boolean;
var
  mContent: TAtlasTextFileContent;
begin
  AText := '';
  Result := False;
  try
    mContent := TAtlasTextFile.Load(AFileName);
  except
    on E: Exception do
    begin
      if not TAtlasTextFile.IsReadError(E) then
      begin
        raise;
      end;
      Exit;
    end;
  end;
  FRead.AddOrSetValue(AFileName, mContent);
  AText := mContent.Text;
  Result := True;
end;

function TAtlasTaskSetupDisk.WriteText(const AFileName, AText: string; out AError: string): Boolean;
var
  mContent: TAtlasTextFileContent;
begin
  AError := '';
  // Eine gelesene Datei behält ihre Kodierung; eine neue ist UTF-8 ohne BOM.
  if not FRead.TryGetValue(AFileName, mContent) then
  begin
    mContent := Default(TAtlasTextFileContent);
    mContent.Encoding := TAtlasTextEncoding.Utf8;
  end;
  mContent.Text := AText;
  try
    TAtlasTextFile.Save(AFileName, mContent);
    Result := True;
  except
    on E: Exception do
    begin
      if not TAtlasTextFile.IsReadError(E) then
      begin
        raise;
      end;
      AError := E.Message;
      Result := False;
    end;
  end;
end;

function TAtlasTaskSetupDisk.Files: TAtlasTaskSetupFiles;
begin
  Result := Default(TAtlasTaskSetupFiles);
  Result.ListFiles := ListFiles;
  Result.ReadText := ReadText;
  Result.WriteText := WriteText;
  Result.FileExists :=
    function(const AFileName: string): Boolean
    begin
      Result := TFile.Exists(AFileName);
    end;
end;

end.
