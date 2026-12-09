unit Atlas.Tests.SbomFiles;

// Dateizugriff der Stückliste (#3613) im Speicher für Tests: Dateien mit Text oder Bytes und Änderungszeit,
// Ordner, Auflisten mit Maske. Pfade im Windows-Stil (C:\Projekt\Main.dpr); Groß- und Kleinschreibung zählt nicht.

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.RuntimeFiles.Contract,
  Atlas.Common.Sbom.Contract;

type
  TFakeSbomFiles = class(TInterfacedObject, ISbomFiles, IRuntimeFileSystem)
  private
    FNames: TDictionary<string, string>;
    FBytes: TDictionary<string, TBytes>;
    FStamps: TDictionary<string, TDateTime>;
    FFolders: TDictionary<string, Boolean>;
    function Key(const AFileName: string): string;
  public
    constructor Create;
    destructor Destroy; override;
    procedure AddText(const AFileName, AText: string; AStamp: TDateTime = 0);
    procedure AddBytes(const AFileName: string; const ABytes: TBytes; AStamp: TDateTime = 0);
    procedure AddFolder(const AFolder: string);
    { IRuntimeFileSystem }
    function FileExists(const AFileName: string): Boolean;
    function ListFiles(const AFolder, AMask: string): TArray<string>;
    function ReadBytes(const AFileName: string; out ABytes: TBytes): Boolean;
    function Sha256(const AFileName: string): string;
    { ISbomFiles }
    function FolderExists(const AFolder: string): Boolean;
    function ReadText(const AFileName: string; out AText: string): Boolean;
    function ReadLines(const AFileName: string; const AVisitor: TSbomLineVisitor): Boolean;
    function FileStamp(const AFileName: string; out AStamp: TDateTime): Boolean;
  end;

implementation

uses
  Atlas.Common.Projects.Paths,
  Atlas.Common.RuntimeFiles.Hashes,
  Atlas.Common.RuntimeFiles.Masks;

{ TFakeSbomFiles }

constructor TFakeSbomFiles.Create;
begin
  inherited Create;
  FNames := TDictionary<string, string>.Create;
  FBytes := TDictionary<string, TBytes>.Create;
  FStamps := TDictionary<string, TDateTime>.Create;
  FFolders := TDictionary<string, Boolean>.Create;
end;

destructor TFakeSbomFiles.Destroy;
begin
  FFolders.Free;
  FStamps.Free;
  FBytes.Free;
  FNames.Free;
  inherited;
end;

function TFakeSbomFiles.Key(const AFileName: string): string;
begin
  Result := LowerCase(TProjectPaths.Normalize(AFileName));
end;

procedure TFakeSbomFiles.AddBytes(const AFileName: string; const ABytes: TBytes; AStamp: TDateTime);
begin
  FNames.AddOrSetValue(Key(AFileName), AFileName);
  FBytes.AddOrSetValue(Key(AFileName), ABytes);
  FStamps.AddOrSetValue(Key(AFileName), AStamp);
end;

procedure TFakeSbomFiles.AddText(const AFileName, AText: string; AStamp: TDateTime);
begin
  AddBytes(AFileName, TEncoding.UTF8.GetBytes(AText), AStamp);
end;

procedure TFakeSbomFiles.AddFolder(const AFolder: string);
begin
  FFolders.AddOrSetValue(Key(AFolder), True);
end;

function TFakeSbomFiles.FileExists(const AFileName: string): Boolean;
begin
  Result := FBytes.ContainsKey(Key(AFileName));
end;

function TFakeSbomFiles.ListFiles(const AFolder, AMask: string): TArray<string>;
var
  mPair: TPair<string, string>;
  mList: TList<string>;
  mFolder: string;
begin
  mFolder := Key(AFolder);
  mList := TList<string>.Create;
  try
    for mPair in FNames do
    begin
      if (Key(TProjectPaths.DirectoryOf(mPair.Value)) = mFolder) and
        TRuntimeFileMasks.Matches(Copy(mPair.Value, LastDelimiter('\/', mPair.Value) + 1, MaxInt), AMask) then
      begin
        mList.Add(mPair.Value);
      end;
    end;
    mList.Sort;
    Result := mList.ToArray;
  finally
    mList.Free;
  end;
end;

function TFakeSbomFiles.ReadBytes(const AFileName: string; out ABytes: TBytes): Boolean;
begin
  Result := FBytes.TryGetValue(Key(AFileName), ABytes);
  if not Result then
  begin
    ABytes := nil;
  end;
end;

function TFakeSbomFiles.Sha256(const AFileName: string): string;
var
  mBytes: TBytes;
begin
  Result := '';
  if ReadBytes(AFileName, mBytes) then
  begin
    Result := TRuntimeHashes.Sha256(mBytes);
  end;
end;

function TFakeSbomFiles.FolderExists(const AFolder: string): Boolean;
var
  mKey, mName: string;
begin
  Result := FFolders.ContainsKey(Key(AFolder));
  mKey := Key(AFolder);
  for mName in FBytes.Keys do
  begin
    Result := Result or (Copy(mName, 1, Length(mKey) + 1) = mKey + '\') or (Copy(mName, 1, Length(mKey) + 1) = mKey + '/');
  end;
end;

function TFakeSbomFiles.ReadText(const AFileName: string; out AText: string): Boolean;
var
  mBytes: TBytes;
begin
  Result := ReadBytes(AFileName, mBytes);
  AText := '';
  if Result then
  begin
    AText := TEncoding.UTF8.GetString(mBytes);
  end;
end;

function TFakeSbomFiles.ReadLines(const AFileName: string; const AVisitor: TSbomLineVisitor): Boolean;
var
  mText, mLine: string;
begin
  Result := ReadText(AFileName, mText);
  if not Result then
  begin
    Exit;
  end;
  for mLine in mText.Replace(#13#10, #10).Split([#10]) do
  begin
    if not AVisitor(mLine) then
    begin
      Break;
    end;
  end;
end;

function TFakeSbomFiles.FileStamp(const AFileName: string; out AStamp: TDateTime): Boolean;
begin
  Result := FStamps.TryGetValue(Key(AFileName), AStamp);
  if not Result then
  begin
    AStamp := 0;
  end;
end;

end.
