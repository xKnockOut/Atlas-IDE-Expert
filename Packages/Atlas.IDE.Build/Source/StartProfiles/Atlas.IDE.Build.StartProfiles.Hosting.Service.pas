/// <summary>Startprofile in der IDE, Teil mit VCL und Open Tools API: Takt, Auswahlfenster, Namensabfrage und
/// Startoptionen.</summary>
/// <remarks>
/// Startprofile in der IDE (#575), Teil mit VCL und Open Tools API. Den Ablauf (Atlas.IDE.Build.StartProfiles.
/// Coordinator) verbindet die Shell mit diesen Bausteinen:
/// - TAtlasIdeStartProfileTicker: Zeitgeber, der jede Sekunde im Hauptthread tickt, solange ein Projekt offen ist
///   (ohne Projekt lief der Takt sonst auch auf der Willkommensseite); beim Öffnen und Schließen sofort.
/// - TAtlasIdeStartProfileWindows: Auswahlfenster (Palette über dem Statusfeld bzw. unten links), Namensabfrage
///   und Datei im Editor öffnen.
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Build.StartProfiles.Hosting.Service;

interface

uses
  System.SysUtils,
  System.Types,
  Vcl.ExtCtrls,
  Atlas.Plugin.Commands.Palette;

type
  /// <summary>Takt der Startprofile; AOnTick läuft geschützt (keine Exception an die IDE, #493).</summary>
  TAtlasIdeStartProfileTicker = class
  public const
    cCheckMs = 1000;
  private
    FTimer: TTimer;
    FOnTick: TProc;
    /// <summary>Anmeldung bei TAtlasIdeOpenWatch: ohne Projekt ruht der Takt.</summary>
    FOpenHandle: Integer;
    /// <summary>Projekt geöffnet oder geschlossen: schaltet den Takt danach und tickt sofort.</summary>
    procedure OpenChanged;
    /// <summary>Ruft den Takt geschützt im Hauptthread.</summary>
    procedure TimerTick(Sender: TObject);
  public
    /// <summary>Legt den Zeitgeber an, der läuft, solange ein Projekt offen ist.</summary>
    constructor Create(const AOnTick: TProc);
    destructor Destroy; override;
  end;

  TAtlasIdeStartProfileWindows = class
  public
    /// <summary>Auswahlfenster mit ACommands über AArea; AOnPick bekommt die Kennung des gewählten Eintrags.
    /// </summary>
    class procedure ShowPicker(const ACommands: TArray<TAtlasCommand>; const AOnPick: TProc<string>;
      const AArea: TRect); static;
    /// <summary>Namen abfragen; False bei Abbruch.</summary>
    class function AskName(const ATitle, APrompt: string; var AName: string): Boolean; static;
    /// <summary>AFileName im Editor der IDE öffnen.</summary>
    class procedure OpenFile(const AFileName: string); static;
  end;

implementation

uses
  Vcl.Forms,
  Vcl.Dialogs,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Files.OpenWatch,
  Atlas.ToolsApi.Theme.Style,
  Atlas.Vcl.Commands.Palette;

{ TAtlasIdeStartProfileTicker }

constructor TAtlasIdeStartProfileTicker.Create(const AOnTick: TProc);
begin
  inherited Create;
  FOnTick := AOnTick;
  FTimer := TTimer.Create(nil);
  FTimer.Interval := cCheckMs;
  FTimer.OnTimer := TimerTick;
  FOpenHandle := TAtlasIdeOpenWatch.Register(OpenChanged);
  FTimer.Enabled := TAtlasIdeOpenWatch.ProjectOpen;
end;

destructor TAtlasIdeStartProfileTicker.Destroy;
begin
  TAtlasIdeOpenWatch.Unregister(FOpenHandle);
  FTimer.Free;
  FOnTick := nil;
  inherited Destroy;
end;

procedure TAtlasIdeStartProfileTicker.OpenChanged;
begin
  FTimer.Enabled := TAtlasIdeOpenWatch.ProjectOpen;
  // Gleich prüfen: beim Öffnen das Profil setzen, beim Schließen das Statusfeld leeren (letzter Takt).
  TimerTick(nil);
end;

procedure TAtlasIdeStartProfileTicker.TimerTick(Sender: TObject);
var
  mOnTick: TProc;
begin
  mOnTick := FOnTick;
  if Assigned(mOnTick) then
  begin
    TAtlasGuard.Run(TAtlasFeature.Build, mOnTick);
  end;
end;

{ TAtlasIdeStartProfileWindows }

class procedure TAtlasIdeStartProfileWindows.ShowPicker(const ACommands: TArray<TAtlasCommand>;
  const AOnPick: TProc<string>; const AArea: TRect);
var
  mWindow: TAtlasPaletteWindow;
  mOnPick: TProc<string>;
begin
  mOnPick := AOnPick;
  mWindow := TAtlasPaletteWindow.CreatePalette(Application, ACommands, nil, TAtlasIdeStyle.Colors);
  mWindow.KeepOrder := True;
  mWindow.OnExecute :=
    procedure(ACommand: TAtlasCommand)
    begin
      mOnPick(ACommand.Id);
    end;
  mWindow.ShowOver(AArea);
end;

class function TAtlasIdeStartProfileWindows.AskName(const ATitle, APrompt: string; var AName: string): Boolean;
begin
  Result := InputQuery(ATitle, APrompt, AName);
end;

class procedure TAtlasIdeStartProfileWindows.OpenFile(const AFileName: string);
var
  mActions: IOTAActionServices;
begin
  if Supports(BorlandIDEServices, IOTAActionServices, mActions) then
  begin
    mActions.OpenFile(AFileName);
  end;
end;

end.
