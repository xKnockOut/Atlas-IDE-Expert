/// <summary>Datei- und Shellzugriff des Trackers, den die Umgebung öffnet und schließt.</summary>
/// <remarks>
/// Datei- und Shellzugriff des Trackers (#1455 Paket 2d), ohne VCL und Open Tools API. Beide Objekte gehören der
/// Umgebung (Atlas.IDE.Tracker.Issues.Providers.Environment) und bleiben von der Anmeldung bis nach dem Abmelden
/// dieselben; Dienste halten sie aus ihrem Konstruktor. Ohne gesetzte Umsetzung (vor dem Start, nach dem Abmelden)
/// wird nichts gelesen, geschrieben oder geöffnet, auch wenn ein Dienst den Zugriff noch hält (Regel 3). Zugriff aus
/// Hintergrund-Threads ist erlaubt.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.Files;

interface

uses
  System.SysUtils,
  System.SyncObjs,
  Atlas.IDE.Tracker.Issues.Contract.Files;

type
  /// <summary>Dateizugriff des Moduls: reicht an die gesetzte Umsetzung weiter, ohne eine geschieht nichts.</summary>
  TAtlasTrackerFiles = class(TInterfacedObject, IAtlasTrackerFiles)
  strict private
    /// <summary>Schützt FTarget: Dienste greifen aus Hintergrund-Threads zu.</summary>
    FLock: TCriticalSection;
    /// <summary>Gesetzte Umsetzung; nil ohne.</summary>
    FTarget: IAtlasTrackerFiles;
    /// <summary>Gesetzte Umsetzung, ohne die leere (nie nil).</summary>
    function Current: IAtlasTrackerFiles;
  public
    /// <summary>Ohne Umsetzung; Use setzt sie.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Umsetzung setzen; nil löst sie. Ein laufender Aufruf wird nicht unterbrochen.</summary>
    procedure Use(const AFiles: IAtlasTrackerFiles);
    /// <inheritdoc/>
    function FileExists(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function FolderExists(const AFolder: string): Boolean;
    /// <inheritdoc/>
    function ReadText(const AFileName: string; out AText: string): Boolean;
    /// <inheritdoc/>
    function ReadHead(const AFileName: string; AMaxBytes: Integer; out AData: TBytes): Boolean;
    /// <inheritdoc/>
    function ReadTail(const AFileName: string; AMaxBytes: Integer; out AData: TBytes; out ACut: Boolean): Boolean;
    /// <inheritdoc/>
    function WriteText(const AFileName, AText: string): Boolean;
    /// <inheritdoc/>
    function ReplaceText(const AFileName, AText: string): Boolean;
    /// <inheritdoc/>
    function WriteBytes(const AFileName: string; const AData: TBytes): Boolean;
    /// <inheritdoc/>
    function DeleteFile(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function DeleteFolder(const AFolder: string): Boolean;
    /// <inheritdoc/>
    function RemoveEmptyFolder(const AFolder: string): Boolean;
    /// <inheritdoc/>
    function ForceFolder(const AFolder: string): Boolean;
    /// <inheritdoc/>
    function Files(const AFolder, AMask: string): TArray<string>;
    /// <inheritdoc/>
    function Folders(const AFolder: string): TArray<string>;
    /// <inheritdoc/>
    function WriteTime(const APath: string): TDateTime;
    /// <inheritdoc/>
    function Lock(const AFileName: string; AWaitMs: Integer): IInterface;
    /// <inheritdoc/>
    function Environment(const AName: string): string;
    /// <inheritdoc/>
    function TempFolder: string;
    /// <summary>AName in AFolder (nur Text, ohne Plattenzugriff); ohne AFolder AName.</summary>
    class function Join(const AFolder, AName: string): string; static;
  end;

  /// <summary>Shellzugriff des Moduls: reicht an die gesetzte Umsetzung weiter, ohne eine öffnet nichts.</summary>
  TAtlasTrackerShell = class(TInterfacedObject, IAtlasTrackerShell)
  strict private
    /// <summary>Schützt FTarget.</summary>
    FLock: TCriticalSection;
    /// <summary>Gesetzte Umsetzung; nil ohne.</summary>
    FTarget: IAtlasTrackerShell;
    /// <summary>Gesetzte Umsetzung, ohne die leere (nie nil).</summary>
    function Current: IAtlasTrackerShell;
  public
    /// <summary>Ohne Umsetzung; Use setzt sie.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Umsetzung setzen; nil löst sie.</summary>
    procedure Use(const AShell: IAtlasTrackerShell);
    /// <inheritdoc/>
    function Open(const ATarget: string): Boolean;
    /// <inheritdoc/>
    function OpenFile(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function Reveal(const AFileName: string): Boolean;
  end;

implementation

type
  /// <summary>Leere Umsetzung ohne Anmeldung: findet nichts, schreibt nichts.</summary>
  TAtlasTrackerNoFiles = class(TInterfacedObject, IAtlasTrackerFiles)
  public
    function FileExists(const AFileName: string): Boolean;
    function FolderExists(const AFolder: string): Boolean;
    function ReadText(const AFileName: string; out AText: string): Boolean;
    function ReadHead(const AFileName: string; AMaxBytes: Integer; out AData: TBytes): Boolean;
    function ReadTail(const AFileName: string; AMaxBytes: Integer; out AData: TBytes; out ACut: Boolean): Boolean;
    function WriteText(const AFileName, AText: string): Boolean;
    function ReplaceText(const AFileName, AText: string): Boolean;
    function WriteBytes(const AFileName: string; const AData: TBytes): Boolean;
    function DeleteFile(const AFileName: string): Boolean;
    function DeleteFolder(const AFolder: string): Boolean;
    function RemoveEmptyFolder(const AFolder: string): Boolean;
    function ForceFolder(const AFolder: string): Boolean;
    function Files(const AFolder, AMask: string): TArray<string>;
    function Folders(const AFolder: string): TArray<string>;
    function WriteTime(const APath: string): TDateTime;
    function Lock(const AFileName: string; AWaitMs: Integer): IInterface;
    function Environment(const AName: string): string;
    function TempFolder: string;
  end;

  /// <summary>Leere Umsetzung ohne Anmeldung: öffnet nichts.</summary>
  TAtlasTrackerNoShell = class(TInterfacedObject, IAtlasTrackerShell)
  public
    function Open(const ATarget: string): Boolean;
    function OpenFile(const AFileName: string): Boolean;
    function Reveal(const AFileName: string): Boolean;
  end;

{ TAtlasTrackerNoFiles }

function TAtlasTrackerNoFiles.FileExists(const AFileName: string): Boolean;
begin
  Result := False;
end;

function TAtlasTrackerNoFiles.FolderExists(const AFolder: string): Boolean;
begin
  Result := False;
end;

function TAtlasTrackerNoFiles.ReadText(const AFileName: string; out AText: string): Boolean;
begin
  AText := '';
  Result := False;
end;

function TAtlasTrackerNoFiles.ReadHead(const AFileName: string; AMaxBytes: Integer; out AData: TBytes): Boolean;
begin
  AData := nil;
  Result := False;
end;

function TAtlasTrackerNoFiles.ReadTail(const AFileName: string; AMaxBytes: Integer; out AData: TBytes;
  out ACut: Boolean): Boolean;
begin
  AData := nil;
  ACut := False;
  Result := False;
end;

function TAtlasTrackerNoFiles.WriteText(const AFileName, AText: string): Boolean;
begin
  Result := False;
end;

function TAtlasTrackerNoFiles.ReplaceText(const AFileName, AText: string): Boolean;
begin
  Result := False;
end;

function TAtlasTrackerNoFiles.WriteBytes(const AFileName: string; const AData: TBytes): Boolean;
begin
  Result := False;
end;

function TAtlasTrackerNoFiles.DeleteFile(const AFileName: string): Boolean;
begin
  Result := False;
end;

function TAtlasTrackerNoFiles.DeleteFolder(const AFolder: string): Boolean;
begin
  Result := False;
end;

function TAtlasTrackerNoFiles.RemoveEmptyFolder(const AFolder: string): Boolean;
begin
  Result := False;
end;

function TAtlasTrackerNoFiles.ForceFolder(const AFolder: string): Boolean;
begin
  Result := False;
end;

function TAtlasTrackerNoFiles.Files(const AFolder, AMask: string): TArray<string>;
begin
  Result := nil;
end;

function TAtlasTrackerNoFiles.Folders(const AFolder: string): TArray<string>;
begin
  Result := nil;
end;

function TAtlasTrackerNoFiles.WriteTime(const APath: string): TDateTime;
begin
  Result := 0;
end;

function TAtlasTrackerNoFiles.Lock(const AFileName: string; AWaitMs: Integer): IInterface;
begin
  Result := nil;
end;

function TAtlasTrackerNoFiles.Environment(const AName: string): string;
begin
  Result := '';
end;

function TAtlasTrackerNoFiles.TempFolder: string;
begin
  Result := '';
end;

{ TAtlasTrackerNoShell }

function TAtlasTrackerNoShell.Open(const ATarget: string): Boolean;
begin
  Result := False;
end;

function TAtlasTrackerNoShell.OpenFile(const AFileName: string): Boolean;
begin
  Result := False;
end;

function TAtlasTrackerNoShell.Reveal(const AFileName: string): Boolean;
begin
  Result := False;
end;

{ TAtlasTrackerFiles }

constructor TAtlasTrackerFiles.Create;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
end;

destructor TAtlasTrackerFiles.Destroy;
begin
  FLock.Free;
  inherited;
end;

procedure TAtlasTrackerFiles.Use(const AFiles: IAtlasTrackerFiles);
begin
  FLock.Enter;
  try
    FTarget := AFiles;
  finally
    FLock.Leave;
  end;
end;

function TAtlasTrackerFiles.Current: IAtlasTrackerFiles;
begin
  FLock.Enter;
  try
    Result := FTarget;
  finally
    FLock.Leave;
  end;
  if Result = nil then
  begin
    Result := TAtlasTrackerNoFiles.Create;
  end;
end;

function TAtlasTrackerFiles.FileExists(const AFileName: string): Boolean;
begin
  Result := Current.FileExists(AFileName);
end;

function TAtlasTrackerFiles.FolderExists(const AFolder: string): Boolean;
begin
  Result := Current.FolderExists(AFolder);
end;

function TAtlasTrackerFiles.ReadText(const AFileName: string; out AText: string): Boolean;
begin
  Result := Current.ReadText(AFileName, AText);
end;

function TAtlasTrackerFiles.ReadHead(const AFileName: string; AMaxBytes: Integer; out AData: TBytes): Boolean;
begin
  Result := Current.ReadHead(AFileName, AMaxBytes, AData);
end;

function TAtlasTrackerFiles.ReadTail(const AFileName: string; AMaxBytes: Integer; out AData: TBytes;
  out ACut: Boolean): Boolean;
begin
  Result := Current.ReadTail(AFileName, AMaxBytes, AData, ACut);
end;

function TAtlasTrackerFiles.WriteText(const AFileName, AText: string): Boolean;
begin
  Result := Current.WriteText(AFileName, AText);
end;

function TAtlasTrackerFiles.ReplaceText(const AFileName, AText: string): Boolean;
begin
  Result := Current.ReplaceText(AFileName, AText);
end;

function TAtlasTrackerFiles.WriteBytes(const AFileName: string; const AData: TBytes): Boolean;
begin
  Result := Current.WriteBytes(AFileName, AData);
end;

function TAtlasTrackerFiles.DeleteFile(const AFileName: string): Boolean;
begin
  Result := Current.DeleteFile(AFileName);
end;

function TAtlasTrackerFiles.DeleteFolder(const AFolder: string): Boolean;
begin
  Result := Current.DeleteFolder(AFolder);
end;

function TAtlasTrackerFiles.RemoveEmptyFolder(const AFolder: string): Boolean;
begin
  Result := Current.RemoveEmptyFolder(AFolder);
end;

function TAtlasTrackerFiles.ForceFolder(const AFolder: string): Boolean;
begin
  Result := Current.ForceFolder(AFolder);
end;

function TAtlasTrackerFiles.Files(const AFolder, AMask: string): TArray<string>;
begin
  Result := Current.Files(AFolder, AMask);
end;

function TAtlasTrackerFiles.Folders(const AFolder: string): TArray<string>;
begin
  Result := Current.Folders(AFolder);
end;

function TAtlasTrackerFiles.WriteTime(const APath: string): TDateTime;
begin
  Result := Current.WriteTime(APath);
end;

function TAtlasTrackerFiles.Lock(const AFileName: string; AWaitMs: Integer): IInterface;
begin
  Result := Current.Lock(AFileName, AWaitMs);
end;

function TAtlasTrackerFiles.Environment(const AName: string): string;
begin
  Result := Current.Environment(AName);
end;

function TAtlasTrackerFiles.TempFolder: string;
begin
  Result := Current.TempFolder;
end;

class function TAtlasTrackerFiles.Join(const AFolder, AName: string): string;
begin
  if AFolder = '' then
  begin
    Exit(AName);
  end;
  Result := IncludeTrailingPathDelimiter(AFolder) + AName;
end;

{ TAtlasTrackerShell }

constructor TAtlasTrackerShell.Create;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
end;

destructor TAtlasTrackerShell.Destroy;
begin
  FLock.Free;
  inherited;
end;

procedure TAtlasTrackerShell.Use(const AShell: IAtlasTrackerShell);
begin
  FLock.Enter;
  try
    FTarget := AShell;
  finally
    FLock.Leave;
  end;
end;

function TAtlasTrackerShell.Current: IAtlasTrackerShell;
begin
  FLock.Enter;
  try
    Result := FTarget;
  finally
    FLock.Leave;
  end;
  if Result = nil then
  begin
    Result := TAtlasTrackerNoShell.Create;
  end;
end;

function TAtlasTrackerShell.Open(const ATarget: string): Boolean;
begin
  Result := Current.Open(ATarget);
end;

function TAtlasTrackerShell.OpenFile(const AFileName: string): Boolean;
begin
  Result := Current.OpenFile(AFileName);
end;

function TAtlasTrackerShell.Reveal(const AFileName: string): Boolean;
begin
  Result := Current.Reveal(AFileName);
end;

end.
