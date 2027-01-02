/// <summary>Zugang der Host-Rolle zur IDE: Installationsordner, offene Projektgruppe und Beobachter für
/// Dateien.</summary>
/// <remarks>
/// Zugang der Host-Rolle Core zur IDE über die Open Tools API (TAtlasHostIde in Atlas.IDE.Base.Core.Host):
/// Installationsordner, offene Projektgruppe und ein Beobachter für geöffnete und geschlossene Dateien. Den Rest
/// des Records (Meldungsansicht, Registrierungsschlüssel) setzt die Kompositionswurzel aus Atlas.ToolsApi.
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Base.Core.Host.Files;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Contract;

type
  TAtlasIdeHostFiles = class
  public
    /// <summary>IOTAServices.GetRootDirectory; '' ohne IDE.</summary>
    class function RootDirectory: string; static;
    /// <summary>Gruppendatei der offenen Projektgruppe, dann ihre Projekte; leer ohne Gruppe.</summary>
    class function ProjectGroup: TArray<string>; static;
    /// <summary>IOTAIDENotifier für ofnFileOpened und ofnFileClosing; die Meldungen laufen unter der Sicherung von
    /// AFeature. Liefert das Abmelden, nil ohne IDE.</summary>
    class function WatchFiles(AFeature: TAtlasFeature; const AOpened, AClosing: TProc<string>): TProc; static;
  end;

implementation

uses
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard;

type
  /// <summary>Gibt geöffnete und geschlossene Dateien weiter; nach Detach nichts mehr.</summary>
  TFileNotifier = class(TNotifierObject, IOTAIDENotifier)
  private
    FFeature: TAtlasFeature;
    FOpened: TProc<string>;
    FClosing: TProc<string>;
  public
    constructor Create(AFeature: TAtlasFeature; const AOpened, AClosing: TProc<string>);
    procedure Detach;
    procedure FileNotification(NotifyCode: TOTAFileNotification; const FileName: string; var Cancel: Boolean);
    procedure BeforeCompile(const Project: IOTAProject; var Cancel: Boolean); overload;
    procedure AfterCompile(Succeeded: Boolean); overload;
  end;

{ TFileNotifier }

constructor TFileNotifier.Create(AFeature: TAtlasFeature; const AOpened, AClosing: TProc<string>);
begin
  inherited Create;
  FFeature := AFeature;
  FOpened := AOpened;
  FClosing := AClosing;
end;

procedure TFileNotifier.Detach;
begin
  FOpened := nil;
  FClosing := nil;
end;

procedure TFileNotifier.FileNotification(NotifyCode: TOTAFileNotification; const FileName: string;
  var Cancel: Boolean);
var
  mNotify: TProc<string>;
  mName: string;
begin
  mNotify := nil;
  if NotifyCode = ofnFileOpened then
  begin
    mNotify := FOpened;
  end
  else if NotifyCode = ofnFileClosing then
  begin
    mNotify := FClosing;
  end;
  if not Assigned(mNotify) then
  begin
    Exit;
  end;
  mName := FileName;
  // Keine Exception an die IDE (#493); Fehler zählen für das Feature, das beobachtet.
  TAtlasGuard.Run(FFeature,
    procedure
    begin
      mNotify(mName);
    end);
end;

procedure TFileNotifier.BeforeCompile(const Project: IOTAProject; var Cancel: Boolean);
begin
end;

procedure TFileNotifier.AfterCompile(Succeeded: Boolean);
begin
end;

/// <summary>Beobachter abmelden: RemoveNotifier gibt die Referenz der IDE frei und damit den Beobachter (#493).
/// </summary>
function Unwatch(ANotifier: TFileNotifier; AIndex: Integer): TProc;
begin
  Result :=
    procedure
    var
      mServices: IOTAServices;
    begin
      if ANotifier = nil then
      begin
        Exit;
      end;
      ANotifier.Detach;
      if Supports(BorlandIDEServices, IOTAServices, mServices) then
      begin
        mServices.RemoveNotifier(AIndex);
      end;
      ANotifier := nil;
    end;
end;

{ TAtlasIdeHostFiles }

class function TAtlasIdeHostFiles.RootDirectory: string;
var
  mServices: IOTAServices;
begin
  Result := '';
  if Supports(BorlandIDEServices, IOTAServices, mServices) then
  begin
    Result := mServices.GetRootDirectory;
  end;
end;

class function TAtlasIdeHostFiles.ProjectGroup: TArray<string>;
var
  mModules: IOTAModuleServices;
  mGroup: IOTAProjectGroup;
  mIndex: Integer;
begin
  Result := nil;
  if not Supports(BorlandIDEServices, IOTAModuleServices, mModules) then
  begin
    Exit;
  end;
  mGroup := mModules.MainProjectGroup;
  if (mGroup = nil) or (mGroup.FileName = '') then
  begin
    Exit;
  end;
  Result := [mGroup.FileName];
  for mIndex := 0 to mGroup.ProjectCount - 1 do
  begin
    if mGroup.Projects[mIndex] <> nil then
    begin
      Result := Result + [mGroup.Projects[mIndex].FileName];
    end;
  end;
end;

class function TAtlasIdeHostFiles.WatchFiles(AFeature: TAtlasFeature;
  const AOpened, AClosing: TProc<string>): TProc;
var
  mServices: IOTAServices;
  mNotifier: TFileNotifier;
begin
  Result := nil;
  if not Supports(BorlandIDEServices, IOTAServices, mServices) then
  begin
    Exit;
  end;
  mNotifier := TFileNotifier.Create(AFeature, AOpened, AClosing);
  Result := Unwatch(mNotifier, mServices.AddNotifier(mNotifier));
end;

end.
