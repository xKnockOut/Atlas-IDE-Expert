/// <summary>Auslöser des Bau-Zwillings: fragt im Takt den Stand ab und beginnt bei einem neuen einen Lauf.</summary>
/// <remarks>
/// Auslöser commit und idle (build.twin.trigger, #2303), ohne VCL und Open Tools API: Poll liest den Stand (Ordner des
/// Projekts, Marke der Arbeitskopie aus .git bzw. .svn, Zahl der Speichervorgänge, Zeit seit der letzten Eingabe,
/// eigener Build oder Debugger) und lässt TAtlasTwinAuto entscheiden. Zu einer neuen Marke fragt
/// TAtlasTwinRevisionWatch im Hintergrund nach Branch und Revision, der nächste Takt entscheidet damit. Ein Lauf auf
/// Befehl (Start) gilt auch der Entscheidung als gebaut; endet er schon in der Vorbereitung mit einem Fehler (eine
/// andere IDE baut dieselbe Kopie), holt der Auslöser seinen Stand nach (#4353).</remarks>
unit Atlas.IDE.Build.Twin.Providers.Triggers;

interface

uses
  Atlas.IDE.Build.Twin.Contract,
  Atlas.IDE.Build.Twin.Contract.Triggers,
  Atlas.IDE.Build.Twin.Internals.Auto,
  Atlas.IDE.Build.Twin.Internals.Revision;

type
  /// <summary>Einstellung, Entscheidung und Stand der Arbeitskopie. Nur im Hauptthread.</summary>
  TAtlasTwinTriggers = class(TInterfacedObject, IAtlasTwinTriggers)
  public const
    /// <summary>Ruhezeit für den Auslöser idle: eine Minute ohne Eingabe.</summary>
    cQuietMs = 60000;
  private
    /// <summary>Was die Auslöser von außen brauchen.</summary>
    FHost: TAtlasTwinTriggersHost;
    /// <summary>Einstellung, für die FAuto gilt.</summary>
    FTrigger: TAtlasTwinTrigger;
    /// <summary>Entscheidung; nil vor der ersten Prüfung.</summary>
    FAuto: TAtlasTwinAuto;
    /// <summary>Arbeitskopie des Projektordners: Marke, Branch und Revision.</summary>
    FWatch: TAtlasTwinRevisionWatch;
    /// <summary>Speichervorgänge seit dem Anlegen.</summary>
    FSaves: Integer;
    /// <summary>Ein Lauf auf Befehl begann, sein Ausgang ist noch nicht bewertet.</summary>
    FByHand: Boolean;
    /// <summary>Bewertet einen beendeten Lauf auf Befehl: Kam er nicht über die Vorbereitung hinaus, gilt sein Stand
    /// nicht als gebaut. Bricht der Benutzer ihn ab, schon.</summary>
    procedure SettleStart(const AFlow: IAtlasTwinFlow);
    /// <summary>Die Entscheidung passend zur Einstellung; bei geänderter Einstellung neu, ohne Gedächtnis.</summary>
    procedure FollowSetting;
    /// <summary>Was die Entscheidung über einen automatischen Lauf wissen muss.</summary>
    function ReadState: TAtlasTwinAutoState;
  public
    /// <summary>Auslöser mit den Diensten AHost; noch ohne gemerkten Stand.</summary>
    constructor Create(const AHost: TAtlasTwinTriggersHost);
    /// <summary>Verzichtet auf eine laufende Frage an die Versionsverwaltung.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure FileSaved;
    /// <inheritdoc/>
    procedure Poll(const AFlow: IAtlasTwinFlow);
    /// <inheritdoc/>
    function Start(const AFlow: IAtlasTwinFlow): Boolean;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasTwinTriggers }

constructor TAtlasTwinTriggers.Create(const AHost: TAtlasTwinTriggersHost);
begin
  inherited Create;
  FHost := AHost;
  FWatch := TAtlasTwinRevisionWatch.Create(AHost.OpenCopy, AHost.Background);
end;

destructor TAtlasTwinTriggers.Destroy;
begin
  FAuto.Free;
  FWatch.Free;
  inherited Destroy;
end;

procedure TAtlasTwinTriggers.FileSaved;
begin
  Inc(FSaves);
end;

procedure TAtlasTwinTriggers.FollowSetting;
var
  mTrigger: TAtlasTwinTrigger;
begin
  mTrigger := TAtlasTwinAuto.ParseTrigger(FHost.Trigger());
  if (FAuto <> nil) and (mTrigger = FTrigger) then
  begin
    Exit;
  end;
  FreeAndNil(FAuto);
  FByHand := False;
  FTrigger := mTrigger;
  FAuto := TAtlasTwinAuto.Create(mTrigger, cQuietMs);
end;

function TAtlasTwinTriggers.ReadState: TAtlasTwinAutoState;
begin
  Result := Default(TAtlasTwinAutoState);
  FWatch.Describe(ExtractFilePath(FHost.Project()), Result);
  Result.Saves := FSaves;
  Result.IdleMs := FHost.IdleMs();
  Result.Busy := FHost.Busy();
end;

procedure TAtlasTwinTriggers.SettleStart(const AFlow: IAtlasTwinFlow);
var
  mState: TAtlasTwinRunState;
begin
  if not FByHand or AFlow.Running then
  begin
    Exit;
  end;
  FByHand := False;
  mState := AFlow.State;
  // Erst nach der Vorbereitung beginnt ein Ziel.
  if (mState.Target = 0) and (mState.Error <> '') and not mState.Cancelled then
  begin
    FAuto.Revoke;
  end;
end;

procedure TAtlasTwinTriggers.Poll(const AFlow: IAtlasTwinFlow);
begin
  FollowSetting;
  SettleStart(AFlow);
  if FTrigger = TAtlasTwinTrigger.Manual then
  begin
    Exit;
  end;
  if FAuto.Poll(ReadState) then
  begin
    AFlow.Retrigger;
  end;
  FWatch.Ask;
end;

function TAtlasTwinTriggers.Start(const AFlow: IAtlasTwinFlow): Boolean;
var
  mState: TAtlasTwinAutoState;
begin
  // Vor dem Start gelesen: Was sich danach ändert, ist noch nicht gebaut.
  FollowSetting;
  SettleStart(AFlow);
  mState := ReadState;
  Result := AFlow.Start;
  if Result then
  begin
    // Sonst bräche der nächste Takt den Lauf ab oder baute denselben Stand noch einmal.
    FAuto.BeginByHand(mState);
    FByHand := True;
  end;
end;

end.
