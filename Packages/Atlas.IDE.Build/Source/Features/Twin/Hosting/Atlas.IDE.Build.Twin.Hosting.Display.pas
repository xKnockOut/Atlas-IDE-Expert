/// <summary>Anzeige des Bau-Zwillings: führt Statusfeld und Fenster mit dem Stand des Laufs nach.</summary>
/// <remarks>
/// Anzeige des Bau-Zwillings (#2303): merkt den letzten Stand des Laufs und zeigt ihn im Statusfeld der Atlas-Leiste
/// und im Fenster „Atlas-Bau-Zwilling“; beide reicht die Shell herein. Refresh führt Alter und laufende Dauern nach.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Twin.Hosting.Display;

interface

uses
  Atlas.IDE.Build.Twin.Contract,
  Atlas.IDE.Build.Twin.Contract.Display;

type
  /// <summary>Stand des Laufs für Statusfeld und Fenster.</summary>
  TAtlasTwinDisplay = class
  private
    /// <summary>Statusfeld, Fenster und geöffnetes Projekt.</summary>
    FServices: TAtlasTwinDisplayServices;
    /// <summary>Letzter Stand.</summary>
    FState: TAtlasTwinRunState;
    /// <summary>Gezeigter Text des Statusfelds; '' = kein Feld.</summary>
    FField: string;
    /// <summary>Zeit der Uhr.</summary>
    function Time: TDateTime;
    /// <summary>Setzt das Statusfeld, wenn sich sein Text geändert hat; True, wenn das so war.</summary>
    function UpdateField: Boolean;
  public
    /// <summary>Anzeige vor dem ersten Lauf; sie nennt das geöffnete Projekt.</summary>
    constructor Create(const AServices: TAtlasTwinDisplayServices);
    /// <summary>Neuer Stand AState des Laufs.</summary>
    procedure Update(const AState: TAtlasTwinRunState);
    /// <summary>Zeit ist vergangen: Alter, laufende Dauern und vor dem ersten Lauf das geöffnete Projekt.</summary>
    procedure Refresh;
    /// <summary>Zeigt den letzten Stand im Fenster.</summary>
    procedure Present;
    /// <summary>Letzter Stand.</summary>
    property State: TAtlasTwinRunState read FState;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.Twin.Hosting.Format;

{ TAtlasTwinDisplay }

constructor TAtlasTwinDisplay.Create(const AServices: TAtlasTwinDisplayServices);
begin
  inherited Create;
  FServices := AServices;
  FState.Project := FServices.Project();
end;

function TAtlasTwinDisplay.Time: TDateTime;
begin
  if Assigned(FServices.Clock) then
  begin
    Result := FServices.Clock();
  end
  else
  begin
    Result := Now;
  end;
end;

function TAtlasTwinDisplay.UpdateField: Boolean;
var
  mText, mHint: string;
begin
  mText := TAtlasTwinFormat.Field(FState, Time);
  Result := mText <> FField;
  if not Result then
  begin
    Exit;
  end;
  FField := mText;
  mHint := '';
  if mText <> '' then
  begin
    mHint := TAtlasTwinFormat.FieldHint(FState, Time);
  end;
  FServices.ShowField(mText, mHint);
end;

procedure TAtlasTwinDisplay.Present;
begin
  FServices.ShowState(FState, Time);
end;

procedure TAtlasTwinDisplay.Update(const AState: TAtlasTwinRunState);
begin
  FState := AState;
  if FState.StartedAt = 0 then
  begin
    // Ein abgelehnter Start vor dem ersten Lauf kennt kein Projekt.
    FState.Project := FServices.Project();
  end;
  UpdateField;
  Present;
end;

procedure TAtlasTwinDisplay.Refresh;
var
  mProject: string;
  mChanged: Boolean;
begin
  mChanged := FState.Phase <> TAtlasTwinPhase.Idle;
  if FState.StartedAt = 0 then
  begin
    mProject := FServices.Project();
    mChanged := mProject <> FState.Project;
    FState.Project := mProject;
  end;
  mChanged := UpdateField or mChanged;
  if mChanged then
  begin
    Present;
  end;
end;

end.
