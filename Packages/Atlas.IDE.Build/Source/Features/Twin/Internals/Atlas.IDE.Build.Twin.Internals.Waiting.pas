/// <summary>Warten des Bau-Zwillings: auf den eigenen Build und auf die Kopie des Arbeitsstands.</summary>
/// <remarks>
/// Hilfen des Ablaufs (Atlas.IDE.Build.Twin.Providers.Flow, #2303): Beide zählen Takte und starten selbst
/// nichts.</remarks>
unit Atlas.IDE.Build.Twin.Internals.Waiting;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.Twin.Contract.Run;

type
  /// <summary>Wartet auf das Ende eines Builds in der eigenen IDE.</summary>
  TAtlasTwinOwnBuild = class
  private const
    /// <summary>So viele Takte in Folge muss der eigene Build ruhen: Zwischen zwei Projekten einer Gruppe meldet die
    /// IDE kurz keinen.</summary>
    cFreeTicks = 3;
  private
    /// <summary>Fragt, ob ein eigener Build läuft; nil = nie.</summary>
    FBusy: TFunc<Boolean>;
    /// <summary>Wird gerade gewartet?</summary>
    FWaiting: Boolean;
    /// <summary>Takte in Folge ohne eigenen Build, seit gewartet wird.</summary>
    FFreeTicks: Integer;
    /// <summary>Läuft in der eigenen IDE ein Build?</summary>
    function Runs: Boolean;
  public
    /// <summary>ABusy fragt, ob ein eigener Build läuft; nil = nie.</summary>
    constructor Create(const ABusy: TFunc<Boolean>);
    /// <summary>Beginnt zu warten, wenn ein eigener Build läuft; True = es wird gewartet.</summary>
    function Wait: Boolean;
    /// <summary>Takt beim Warten: True, sobald der eigene Build lange genug ruht; ohne Warten nie.</summary>
    function Rested: Boolean;
    /// <summary>Nicht länger warten.</summary>
    procedure Stop;
    /// <summary>Wird gerade gewartet?</summary>
    property Waiting: Boolean read FWaiting;
  end;

  /// <summary>Die Kopie des laufenden Laufs: ihre Sperre und das Warten, solange ein anderer Lauf sie hat.</summary>
  TAtlasTwinCopyUse = class
  public const
    /// <summary>Nach so vielen Takten versucht ein wartender Lauf wieder, die Kopie zu bekommen.</summary>
    cRetryTicks = 30;
  private
    /// <summary>Sperre der eigenen Kopie; nil ohne.</summary>
    FLock: IAtlasTwinCopyLock;
    /// <summary>Takte bis zum nächsten Versuch; 0 = es wird nicht gewartet.</summary>
    FTicks: Integer;
    /// <summary>Siehe MayWait.</summary>
    FMayWait: Boolean;
  public
    /// <summary>Gibt die Kopie frei.</summary>
    destructor Destroy; override;
    /// <summary>Der Lauf hat die Kopie mit der Sperre ALock bekommen (nil = er baut ohne Kopie).</summary>
    procedure Take(const ALock: IAtlasTwinCopyLock);
    /// <summary>Beginnt zu warten.</summary>
    procedure Wait;
    /// <summary>Wird gerade gewartet?</summary>
    function Waiting: Boolean;
    /// <summary>Takt beim Warten: True, wenn es Zeit für einen neuen Versuch ist; dann endet das Warten.</summary>
    function Due: Boolean;
    /// <summary>Gibt die Kopie frei und wartet nicht länger.</summary>
    procedure Release;
    /// <summary>Darf der Lauf auf die Kopie warten? Nur ein selbsttätig ausgelöster; wer von Hand startet, bekommt
    /// gleich den Grund.</summary>
    property MayWait: Boolean read FMayWait write FMayWait;
  end;

implementation

{ TAtlasTwinOwnBuild }

constructor TAtlasTwinOwnBuild.Create(const ABusy: TFunc<Boolean>);
begin
  inherited Create;
  FBusy := ABusy;
end;

function TAtlasTwinOwnBuild.Runs: Boolean;
begin
  Result := Assigned(FBusy) and FBusy();
end;

function TAtlasTwinOwnBuild.Wait: Boolean;
begin
  FWaiting := Runs;
  FFreeTicks := 0;
  Result := FWaiting;
end;

function TAtlasTwinOwnBuild.Rested: Boolean;
begin
  if FWaiting then
  begin
    Inc(FFreeTicks);
    if Runs then
    begin
      FFreeTicks := 0;
    end;
  end;
  Result := FWaiting and (FFreeTicks >= cFreeTicks);
end;

procedure TAtlasTwinOwnBuild.Stop;
begin
  FWaiting := False;
end;

{ TAtlasTwinCopyUse }

destructor TAtlasTwinCopyUse.Destroy;
begin
  Release;
  inherited Destroy;
end;

procedure TAtlasTwinCopyUse.Take(const ALock: IAtlasTwinCopyLock);
begin
  Release;
  FLock := ALock;
end;

procedure TAtlasTwinCopyUse.Wait;
begin
  FTicks := cRetryTicks;
end;

function TAtlasTwinCopyUse.Waiting: Boolean;
begin
  Result := FTicks > 0;
end;

function TAtlasTwinCopyUse.Due: Boolean;
begin
  Result := False;
  if FTicks > 0 then
  begin
    Dec(FTicks);
    Result := FTicks = 0;
  end;
end;

procedure TAtlasTwinCopyUse.Release;
begin
  FTicks := 0;
  if FLock <> nil then
  begin
    // Ausdrücklich: Die Vorbereitung kann noch eine Referenz auf ihr Ergebnis halten.
    FLock.Release;
    FLock := nil;
  end;
end;

end.
