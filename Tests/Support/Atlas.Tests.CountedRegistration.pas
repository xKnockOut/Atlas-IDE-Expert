/// <summary>Anmeldung für Tests: meldet ihr Ende an den Test.</summary>
unit Atlas.Tests.CountedRegistration;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Registration,
  Atlas.Plugin.Registration.Contract;

type
  /// <summary>Anmeldung ohne Ablage; ruft beim Lösen genau einmal den Test.</summary>
  TCountedRegistration = class(TAtlasRegistration)
  private
    /// <summary>Läuft beim Lösen.</summary>
    FOnRevoked: TProc;
  protected
    procedure DoRevoke; override;
  public
    /// <summary>Neue Anmeldung; AOnRevoked läuft beim Lösen.</summary>
    class function New(const AOnRevoked: TProc): IAtlasRegistration; static;
  end;

implementation

procedure TCountedRegistration.DoRevoke;
begin
  FOnRevoked();
end;

class function TCountedRegistration.New(const AOnRevoked: TProc): IAtlasRegistration;
var
  mRegistration: TCountedRegistration;
begin
  mRegistration := TCountedRegistration.Create;
  mRegistration.FOnRevoked := AOnRevoked;
  Result := mRegistration;
end;

end.
