/// <summary>Beobachter für geschlossene Projekte: öffnet „Atlas-Start“, wenn kein Projekt mehr offen ist.</summary>
/// <remarks>
/// welcomePage.openWhenNoProject (#761, Vorgabe an): Beobachter der IDE für
/// geschlossene Projekte und Projektgruppen. Ist danach kein Projekt mehr offen
/// (und die IDE wird nicht beendet), öffnet er das Fenster „Atlas-Start“ über
/// die Steuerung.</remarks>
unit Atlas.IDE.Welcome.Shell.ProjectWatch;

interface

uses
  System.SysUtils;

type
  TAtlasIdeWelcomeProjectWatch = class
  private
    // Beobachter der IDE; außer der IDE hält ihn nur eine eingereihte Prüfung.
    FNotifier: TObject;
    FIndex: Integer;
    // Prüfung „noch ein Projekt offen?“ ist eingereiht.
    FQueued: Boolean;
    FOnOpenStart: TProc;
    FStartVisible: TFunc<Boolean>;
    /// <summary>Ein Projekt wird geschlossen: einmal danach über die Nachrichtenschleife prüfen.</summary>
    procedure Closing;
    /// <summary>Öffnet „Atlas-Start“, wenn kein Projekt mehr offen ist und die IDE weiterläuft.</summary>
    procedure Check;
  public
    /// <summary>AOnOpenStart: Fenster „Atlas-Start“ öffnen; AStartVisible: ist es schon zu sehen? Meldet den
    /// Beobachter an.</summary>
    constructor Create(const AOnOpenStart: TProc; const AStartVisible: TFunc<Boolean>);
    /// <summary>Meldet den Beobachter ab.</summary>
    destructor Destroy; override;
  end;

implementation

uses
  System.Classes,
  Vcl.Forms,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Welcome.Shell.Settings,
  Atlas.IDE.Welcome.Core.AutoOpen,
  Atlas.IDE.Welcome.Shell.PageAccess;

type
  // Meldet das Schließen von Projekten und Projektgruppen (#1114).
  TClosedNotifier = class(TNotifierObject, IOTAIDENotifier)
  private
    FOwner: TAtlasIdeWelcomeProjectWatch;
  public
    procedure FileNotification(NotifyCode: TOTAFileNotification; const FileName: string; var Cancel: Boolean);
    procedure BeforeCompile(const Project: IOTAProject; var Cancel: Boolean); overload;
    procedure AfterCompile(Succeeded: Boolean); overload;
  end;

function OpenProjectCount: Integer;
var
  mServices: IOTAModuleServices;
  mGroup: IOTAProjectGroup;
begin
  Result := -1;
  if Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    mGroup := mServices.MainProjectGroup;
    Result := 0;
    if mGroup <> nil then
    begin
      Result := mGroup.ProjectCount;
    end;
  end;
end;

function IdeRunning: Boolean;
begin
  // Beim Beenden schließt die IDE alle Projekte; dann kein Fenster mehr anlegen.
  Result := not Application.Terminated and (Application.MainForm <> nil) and Application.MainForm.Visible and
    not (csDestroying in Application.MainForm.ComponentState);
end;

{ TClosedNotifier }

procedure TClosedNotifier.FileNotification(NotifyCode: TOTAFileNotification; const FileName: string;
  var Cancel: Boolean);
var
  mOwner: TAtlasIdeWelcomeProjectWatch;
begin
  mOwner := FOwner;
  if (mOwner = nil) or (NotifyCode <> ofnFileClosing) then
  begin
    Exit;
  end;
  // Keine Exception an die IDE (#493), auch nicht aus der Prüfung des Dateinamens.
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    begin
      if TAtlasPageRules.Hits.IsProjectFile(FileName) then
      begin
        mOwner.Closing;
      end;
    end);
end;

procedure TClosedNotifier.BeforeCompile(const Project: IOTAProject; var Cancel: Boolean);
begin
end;

procedure TClosedNotifier.AfterCompile(Succeeded: Boolean);
begin
end;

{ TAtlasIdeWelcomeProjectWatch }

constructor TAtlasIdeWelcomeProjectWatch.Create(const AOnOpenStart: TProc;
  const AStartVisible: TFunc<Boolean>);
var
  mServices: IOTAServices;
  mNotifier: TClosedNotifier;
begin
  inherited Create;
  FOnOpenStart := AOnOpenStart;
  FStartVisible := AStartVisible;
  FIndex := -1;
  if Supports(BorlandIDEServices, IOTAServices, mServices) then
  begin
    mNotifier := TClosedNotifier.Create;
    mNotifier.FOwner := Self;
    FNotifier := mNotifier;
    FIndex := mServices.AddNotifier(mNotifier);
  end;
end;

destructor TAtlasIdeWelcomeProjectWatch.Destroy;
var
  mServices: IOTAServices;
begin
  if FNotifier <> nil then
  begin
    TClosedNotifier(FNotifier).FOwner := nil;
    // RemoveNotifier gibt die Referenz der IDE frei und damit den Beobachter (#493).
    if (FIndex >= 0) and Supports(BorlandIDEServices, IOTAServices, mServices) then
    begin
      mServices.RemoveNotifier(FIndex);
    end;
    FNotifier := nil;
    FIndex := -1;
  end;
  FOnOpenStart := nil;
  FStartVisible := nil;
  inherited;
end;

procedure TAtlasIdeWelcomeProjectWatch.Closing;
var
  mCheck: TThreadProcedure;
  mNotifier: TClosedNotifier;
  mKeep: IInterface;
begin
  // ofnFileClosing kommt, bevor das Projekt weg ist; eine Gruppe schließt mehrere Projekte nacheinander.
  // Darum einmal danach über die Nachrichtenschleife prüfen.
  if FQueued then
  begin
    Exit;
  end;
  FQueued := True;
  // Lebt der Beobachter noch, wenn die Prüfung drankommt? Das weiß sein Gegenüber bei der IDE (FOwner).
  mNotifier := TClosedNotifier(FNotifier);
  mKeep := mNotifier;
  mCheck :=
    procedure
    begin
      if (mKeep <> nil) and (mNotifier.FOwner <> nil) then
      begin
        mNotifier.FOwner.Check;
      end;
    end;
  TAtlasMainThread.ForceQueue(TAtlasFeature.WelcomePage, mCheck);
end;

procedure TAtlasIdeWelcomeProjectWatch.Check;
var
  mCurrent: TAtlasPluginSettings;
begin
  FQueued := False;
  mCurrent := TAtlasSettings.Current;
  if TAtlasWelcomeAutoOpen.AfterProjectClosed(mCurrent.WelcomePage,
    TAtlasWelcomeSettings.From(mCurrent).WelcomePageOpenWhenNoProject, OpenProjectCount, IdeRunning,
    FStartVisible()) and Assigned(FOnOpenStart) then
  begin
    FOnOpenStart();
  end;
end;

end.
