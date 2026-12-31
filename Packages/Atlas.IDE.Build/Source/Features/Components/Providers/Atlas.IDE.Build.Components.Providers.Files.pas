/// <summary>Dateien des Fensters „Atlas Components“: Einstellungsdateien (atlas.json des Projekts, globale Datei) und
/// CSV-Export.</summary>
/// <remarks>
/// Fenster „Atlas Components“ (#3618): Pfad, Lesen und atomares Schreiben der Einstellungsdateien (eine Datei, die
/// schon mit BOM gespeichert ist, behält es; der Ordner entsteht bei Bedarf) und das atomare Schreiben des CSV-Exports
/// (#3886). Den Ordner der globalen Datei (in der IDE %APPDATA%) reicht die Shell herein.</remarks>
unit Atlas.IDE.Build.Components.Providers.Files;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.Components.Contract;

type
  TAtlasComponentsFiles = class(TInterfacedObject, IAtlasComponentsFiles)
  private
    FRoaming: string;
  public
    /// <summary>ARoaming ist der Ordner, unter dem die globale Einstellungsdatei liegt.</summary>
    constructor Create(const ARoaming: string);
    /// <inheritdoc/>
    function SettingsFile(const AProject: string; AGlobal: Boolean): string;
    /// <inheritdoc/>
    function ReadText(const AFileName: string; out AText: string): Boolean;
    /// <inheritdoc/>
    function WriteText(const AFileName, AText: string): Boolean;
    /// <inheritdoc/>
    function WriteFile(const AFileName: string; const ABytes: TBytes; out AError: string): Boolean;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Plugin.Files.TextFile,
  Atlas.Plugin.Settings.Layers;

{ TAtlasComponentsFiles }

constructor TAtlasComponentsFiles.Create(const ARoaming: string);
begin
  inherited Create;
  FRoaming := ARoaming;
end;

function TAtlasComponentsFiles.SettingsFile(const AProject: string; AGlobal: Boolean): string;
begin
  if AGlobal then
  begin
    Result := TAtlasSettingsFiles.GlobalFile(FRoaming);
  end
  else
  begin
    Result := TAtlasSettingsFiles.ProjectFile(AProject);
  end;
end;

function TAtlasComponentsFiles.ReadText(const AFileName: string; out AText: string): Boolean;
var
  mBom: Boolean;
begin
  AText := '';
  Result := True;
  try
    AText := TAtlasTextFile.LoadIfExists(AFileName, mBom);
  except
    on E: Exception do
    begin
      if not TAtlasTextFile.IsReadError(E) then
      begin
        raise;
      end;
      Result := False;
    end;
  end;
end;

function TAtlasComponentsFiles.WriteText(const AFileName, AText: string): Boolean;
var
  mBom: Boolean;
  mBytes: TBytes;
begin
  Result := False;
  if AFileName = '' then
  begin
    Exit;
  end;
  try
    TAtlasTextFile.LoadIfExists(AFileName, mBom);
    mBytes := TEncoding.UTF8.GetBytes(AText);
    if mBom then
    begin
      mBytes := TEncoding.UTF8.GetPreamble + mBytes;
    end;
    TDirectory.CreateDirectory(ExtractFilePath(AFileName));
    TAtlasTextFile.Replace(AFileName, mBytes);
    Result := True;
  except
    on E: Exception do
    begin
      if not TAtlasTextFile.IsReadError(E) then
      begin
        raise;
      end;
    end;
  end;
end;

function TAtlasComponentsFiles.WriteFile(const AFileName: string; const ABytes: TBytes; out AError: string): Boolean;
begin
  Result := False;
  AError := '';
  try
    TAtlasTextFile.Replace(AFileName, ABytes);
    Result := True;
  except
    on E: Exception do
    begin
      if not TAtlasTextFile.IsReadError(E) then
      begin
        raise;
      end;
      AError := E.Message;
    end;
  end;
end;

end.
