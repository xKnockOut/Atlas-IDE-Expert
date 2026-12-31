/// <summary>Haken eines Moduls bei Base als Anmeldung, die dem Scope des Moduls gehört.</summary>
/// <remarks>
/// Was ein Modul nicht als Vertrag über IAtlasModuleScope.Provide anmeldet, sondern an einer Liste oder einem Platz in
/// Core, geht ebenfalls über seinen Scope (Modulregel 4): Der Platz liefert die Anmeldung von hier. Das Modul löst sie
/// beim Stoppen seines Teils; bleibt sie stehen, löst sie der Scope beim Abmelden.</remarks>
unit Atlas.IDE.Base.Core.Modules.Hook;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Registration,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.Modules;

type
  /// <summary>Anmeldung, deren Lösen einen Haken zurücknimmt.</summary>
  TAtlasModuleHook = class(TAtlasRegistration)
  private
    FUndo: TProc;
  protected
    /// <inheritdoc/>
    procedure DoRevoke; override;
  public
    /// <summary>AUndo läuft beim Lösen, genau einmal.</summary>
    constructor Create(const AUndo: TProc);
    /// <summary>Anmeldung zu AUndo, die AScope gehört; ohne Scope hält sie nur der Aufrufer. Ist der Scope schon
    /// geschlossen, läuft AUndo sofort.</summary>
    class function Own(const AScope: IAtlasModuleScope; const AUndo: TProc): IAtlasRegistration; static;
  end;

implementation

{ TAtlasModuleHook }

constructor TAtlasModuleHook.Create(const AUndo: TProc);
begin
  inherited Create;
  FUndo := AUndo;
end;

procedure TAtlasModuleHook.DoRevoke;
var
  mUndo: TProc;
begin
  // Danach hält die Anmeldung nichts mehr vom Modul, auch wenn der Scope sie noch führt.
  mUndo := FUndo;
  FUndo := nil;
  if Assigned(mUndo) then
  begin
    mUndo();
  end;
end;

class function TAtlasModuleHook.Own(const AScope: IAtlasModuleScope; const AUndo: TProc): IAtlasRegistration;
begin
  Result := TAtlasModuleHook.Create(AUndo);
  if AScope <> nil then
  begin
    AScope.Own(Result);
  end;
end;

end.
