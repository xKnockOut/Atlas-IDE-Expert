/// <summary>Laufende Anfrage an den Tracker abbrechen.</summary>
/// <remarks>Wie TAtlasCiCancels.Cancel (Atlas.IDE.Tracker.Issues.Contract.Ci), setzt aber zusätzlich die Variable auf
/// nil.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.RequestCancel;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.Ci;

type
  /// <summary>Bricht Anfragen ab.</summary>
  TAtlasRequestCancel = class
  public
    /// <summary>Bricht die Anfrage zu ACancel ab und lässt sie los; nil bleibt nil.</summary>
    class procedure Drop(var ACancel: IAtlasCiCancel); static;
  end;

implementation

{ TAtlasRequestCancel }

class procedure TAtlasRequestCancel.Drop(var ACancel: IAtlasCiCancel);
begin
  if ACancel <> nil then
  begin
    ACancel.Cancel;
    ACancel := nil;
  end;
end;

end.
