/// <summary>Abmelden der Teile der Shell, die bei den Compile-Ereignissen der IDE mitlesen.</summary>
/// <remarks>
/// Ein Dialog-Dienst mit Meldung nach dem Build hat einen Teilnehmer an den Compile-Ereignissen von Base. Beim
/// Abmelden geht zuerst der Teilnehmer, dann der Dienst: So kommt kein Ereignis mehr in einem leeren Dienst an. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.Participants;

interface

uses
  Atlas.Plugin.Dialogs.Contract,
  Atlas.Plugin.Build.Contract.Participants;

type
  TAtlasBuildShellParticipants = class
  public
    /// <summary>Nimmt AParticipant aus den Compile-Ereignissen, lässt ihn los und meldet AService ab; fehlende Teile
    /// sind erlaubt.</summary>
    class procedure Leave(var AParticipant: IAtlasCompileParticipant; const AService: IAtlasDialogFlow); static;
  end;

implementation

uses
  Atlas.Plugin.Dialogs.Flow,
  Atlas.Plugin.Build.Events,
  Atlas.IDE.Base.Core.Host;

{ TAtlasBuildShellParticipants }

class procedure TAtlasBuildShellParticipants.Leave(var AParticipant: IAtlasCompileParticipant;
  const AService: IAtlasDialogFlow);
var
  mEvents: TAtlasCompileEvents;
begin
  mEvents := TAtlasIdeHost.CompileEvents;
  if (mEvents <> nil) and (AParticipant <> nil) then
  begin
    mEvents.Remove(AParticipant);
  end;
  AParticipant := nil;
  TAtlasDialogs.Close(AService);
end;

end.
