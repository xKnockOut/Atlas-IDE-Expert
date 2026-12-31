/// <summary>Marke „lebt noch“ für eingereihte und nebenläufige Arbeit eines Objekts.</summary>
/// <remarks>
/// Was ein Objekt über TAtlasMainThread einreiht oder an den Server fragt, kann erst nach seiner Freigabe an die
/// Reihe kommen. Die anonyme Methode hält deshalb die Marke statt nach dem Objekt zu fragen und tut nichts, sobald
/// es sie beendet hat. Alive darf jeder Thread lesen, Finish ruft der Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.LifeMark;

interface

uses
  System.SysUtils;

type
  /// <summary>Marke eines Objekts oder einer Frage; bis Finish gültig.</summary>
  IAtlasLifeMark = interface
    ['{5C0B7F0E-3C1D-4B7B-9A56-2E1D5B0E8A47}']
    /// <summary>True, bis Finish gerufen wurde.</summary>
    function Alive: Boolean;
    /// <summary>Beendet die Marke; mehrfach erlaubt.</summary>
    procedure Finish;
  end;

  TAtlasLifeMark = class(TInterfacedObject, IAtlasLifeMark)
  private
    FFinished: Boolean;
  public
    /// <inheritdoc/>
    function Alive: Boolean;
    /// <inheritdoc/>
    procedure Finish;
    /// <summary>AAction nach dem laufenden Ereignis im Hauptthread, abgesichert für die Designer-Leiste; nichts, wenn
    /// AMark bis dahin beendet ist.</summary>
    class procedure Later(const AMark: IAtlasLifeMark; const AAction: TProc); static;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread;

{ TAtlasLifeMark }

function TAtlasLifeMark.Alive: Boolean;
begin
  Result := not FFinished;
end;

procedure TAtlasLifeMark.Finish;
begin
  FFinished := True;
end;

class procedure TAtlasLifeMark.Later(const AMark: IAtlasLifeMark; const AAction: TProc);
var
  mMark: IAtlasLifeMark;
  mAction: TProc;
begin
  mMark := AMark;
  mAction := AAction;
  TAtlasMainThread.ForceQueue(TAtlasFeature.DesignerBar,
    procedure
    begin
      if mMark.Alive then
      begin
        TAtlasGuard.Run(TAtlasFeature.DesignerBar, mAction);
      end;
    end);
end;

end.
