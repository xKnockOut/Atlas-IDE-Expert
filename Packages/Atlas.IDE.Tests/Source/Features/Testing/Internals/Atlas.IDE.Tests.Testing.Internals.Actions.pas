/// <summary>Befehlstabelle des Features: zu jeder Aktion ihr Teil und ihre Sichtbarkeit.</summary>
/// <remarks>
/// Testing.Providers.Service füllt sie einmal beim Anlegen; die Teile hinter den Einträgen fragen selbst, ob es sie
/// gerade gibt.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.Actions;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tests.Testing.Contract.Service;

type
  TAtlasTestsActions = class
  private
    FRun: array[TAtlasTestsAction] of TProc;
    FVisible: array[TAtlasTestsAction] of TFunc<Boolean>;
  public
    /// <summary>AAction mit ARun belegen; AVisible nil = immer anbieten.</summary>
    procedure Put(AAction: TAtlasTestsAction; const ARun: TProc; const AVisible: TFunc<Boolean>);
    /// <summary>Ist AAction anzubieten? False ohne Eintrag.</summary>
    function Visible(AAction: TAtlasTestsAction): Boolean;
    /// <summary>AAction ausführen; nichts ohne Eintrag.</summary>
    procedure Execute(AAction: TAtlasTestsAction);
  end;

implementation

{ TAtlasTestsActions }

procedure TAtlasTestsActions.Put(AAction: TAtlasTestsAction; const ARun: TProc; const AVisible: TFunc<Boolean>);
begin
  FRun[AAction] := ARun;
  FVisible[AAction] := AVisible;
end;

function TAtlasTestsActions.Visible(AAction: TAtlasTestsAction): Boolean;
begin
  Result := Assigned(FRun[AAction]) and (not Assigned(FVisible[AAction]) or FVisible[AAction]());
end;

procedure TAtlasTestsActions.Execute(AAction: TAtlasTestsAction);
begin
  if Assigned(FRun[AAction]) then
  begin
    FRun[AAction]();
  end;
end;

end.
