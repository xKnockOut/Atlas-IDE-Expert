/// <summary>Aufgaben nach dem Speichern im Zusammenspiel: Schalter, Vormerkung und Start über den Läufer.</summary>
/// <remarks>
/// Verbindet die Vormerkung (Atlas.IDE.Build.Tasks.Internals.SaveTrigger) mit den Schaltern und dem Läufer (#2299):
/// FileSaved (Speicherereignis von Base), Poll (Takt der Shell) und Discard; was die IDE und der Läufer können, reicht
/// die Shell im Host-Record herein.</remarks>
unit Atlas.IDE.Build.Tasks.Providers.SaveRuns;

interface

uses
  Atlas.IDE.Build.Tasks.Contract.Saves,
  Atlas.IDE.Build.Tasks.Internals.SaveTrigger;

type
  /// <summary>Aufgaben nach dem Speichern (#2299) im Zusammenspiel: merkt gespeicherte Dateien vor und startet die
  /// fälligen Aufgaben. Nur im Hauptthread.</summary>
  TAtlasTaskSaveRuns = class(TInterfacedObject, IAtlasTaskSaveRuns)
  private
    FHost: TAtlasTaskSaveHost;
    FTrigger: TAtlasTaskSaveTrigger;
    /// <summary>Uhr des Hosts in Millisekunden; 0 ohne Uhr.</summary>
    function ClockMs: UInt64;
  public
    /// <summary>Merkt die Dienste AHost und legt die Vormerkung an.</summary>
    constructor Create(const AHost: TAtlasTaskSaveHost);
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure FileSaved(const AFileName: string);
    /// <inheritdoc/>
    procedure Poll;
    /// <inheritdoc/>
    procedure Discard;
    /// <summary>Ist etwas vorgemerkt?</summary>
    function Pending: Boolean;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.Tasks.Contract;

{ TAtlasTaskSaveRuns }

constructor TAtlasTaskSaveRuns.Create(const AHost: TAtlasTaskSaveHost);
begin
  inherited Create;
  FHost := AHost;
  FTrigger := TAtlasTaskSaveTrigger.Create;
end;

destructor TAtlasTaskSaveRuns.Destroy;
begin
  FreeAndNil(FTrigger);
  FHost := Default(TAtlasTaskSaveHost);
  inherited Destroy;
end;

function TAtlasTaskSaveRuns.ClockMs: UInt64;
begin
  Result := 0;
  if Assigned(FHost.Clock) then
  begin
    Result := FHost.Clock();
  end;
end;

procedure TAtlasTaskSaveRuns.FileSaved(const AFileName: string);
var
  mProject, mGroup: string;
  mTasks: TAtlasTaskDefinitions;
begin
  if not Assigned(FHost.Enabled) or not FHost.Enabled() or not Assigned(FHost.Tasks) then
  begin
    Exit;
  end;
  mTasks := FHost.Tasks(mProject, mGroup);
  FTrigger.Saved(AFileName, mProject, mGroup, mTasks, ClockMs);
end;

procedure TAtlasTaskSaveRuns.Poll;
var
  mStart: TAtlasTaskSaveStart;
  mReason: string;
  mBlocked: Boolean;
begin
  if not FTrigger.Pending then
  begin
    Exit;
  end;
  if not Assigned(FHost.Enabled) or not FHost.Enabled() then
  begin
    FTrigger.Clear;
    Exit;
  end;
  mBlocked := Assigned(FHost.Blocked) and FHost.Blocked();
  for mStart in FTrigger.Take(ClockMs, mBlocked) do
  begin
    mReason := '';
    if not FHost.Run(mStart, mReason) and (mReason <> '') and Assigned(FHost.Say) then
    begin
      FHost.Say(mReason);
    end;
  end;
end;

procedure TAtlasTaskSaveRuns.Discard;
begin
  FTrigger.Clear;
end;

function TAtlasTaskSaveRuns.Pending: Boolean;
begin
  Result := FTrigger.Pending;
end;

end.
