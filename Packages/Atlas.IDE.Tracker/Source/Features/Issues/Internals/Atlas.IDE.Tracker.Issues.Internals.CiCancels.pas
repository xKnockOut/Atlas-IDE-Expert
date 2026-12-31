/// <summary>Laufende Anfrage abbrechen, wenn es eine gibt und ihr Transport das kann.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.CiCancels;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.Ci;

type
  /// <summary>Abbrechen über einen Transport, der es vielleicht nicht kann.</summary>
  TAtlasCiCancels = record
    /// <summary>ACancel.Cancel, wenn ACancel da ist (nil: nichts läuft oder der Transport kann nicht abbrechen).
    /// </summary>
    class procedure Cancel(const ACancel: IAtlasCiCancel); static;
  end;

implementation

{ TAtlasCiCancels }

class procedure TAtlasCiCancels.Cancel(const ACancel: IAtlasCiCancel);
begin
  if ACancel <> nil then
  begin
    ACancel.Cancel;
  end;
end;

end.
