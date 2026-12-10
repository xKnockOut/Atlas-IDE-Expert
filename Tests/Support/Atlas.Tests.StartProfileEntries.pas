unit Atlas.Tests.StartProfileEntries;

// Zeilen für Tests der Startprofile: ein Profil mit Name, Quelle und den Aufgaben vor dem Start und nach dem Ende.

interface

uses
  Atlas.Plugin.StartProfiles.Store;

type
  TAtlasStartProfileEntries = class
  public
    /// <summary>Profil AName aus der Teamdatei (ATeam) oder persönlich mit den Aufgaben ABefore und AAfter.</summary>
    class function Make(const AName: string; ATeam: Boolean; const ABefore, AAfter: string): TAtlasStartProfileEntry;
      static;
  end;

implementation

{ TAtlasStartProfileEntries }

class function TAtlasStartProfileEntries.Make(const AName: string; ATeam: Boolean; const ABefore,
  AAfter: string): TAtlasStartProfileEntry;
begin
  Result := Default(TAtlasStartProfileEntry);
  Result.Profile.Name := AName;
  Result.Profile.Before := ABefore;
  Result.Profile.After := AAfter;
  if ATeam then
  begin
    Result.Source := TAtlasStartProfileSource.Team;
  end
  else
  begin
    Result.Source := TAtlasStartProfileSource.Personal;
  end;
end;

end.
